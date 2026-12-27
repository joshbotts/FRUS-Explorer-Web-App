// Project Home (PLAN's S17f), as the app's `ProjectHomeView` lays it out: the project's name, its
// research question, saved as it is typed, and its date focus; the summary's tiles, with a tile for
// each corpus its searches ran inside; its focus subjects, where the server has their vocabulary, with
// their editor (FocusSubjects.tsx, PLAN's S25c); its focus tags, once the reader has tags, with their
// editor; Suggested Next, the leads the server finds (S23d) or an import brought, each with the opening
// of its document's text, where the served index holds it, and Dismiss, with Refresh, which has the
// server find them again, and "Finding leads…" while it does; under them Beyond your library, the volumes the
// project reaches that the server does not serve (ProjectReach.tsx, PLAN's S26d); Recent Activity; and the quick ways
// to Research and Search. The app's Collections section waits for a row that brings it, and its weighting for a row of
// its own. Plan a Visit (PLAN's S30d), its button, follows the tiles where that section would begin: it opens the
// project's plan, or makes one from the project's engaged documents, and is offered with either. A viewer of a team (S39c)
// reads the question, the subjects and the tags, opens a plan the project has, and changes none of it. In a team's space the
// page has nothing of its members' histories, each of which is its reader's own: neither the tiles that count what was read
// and searched, nor those lists of Recent Activity's.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { getRouteApi, Link, useNavigate } from '@tanstack/react-router';
import { useId, useRef, useState } from 'react';
import { underWay } from '../api/changes';
import { errorMessage } from '../api/client';
import { dismissLead, findingLeads, projectHomeQuery, type ProjectHome, refreshLeads, updateProject } from '../api/research';
import type { EditorClient } from '../api/roles';
import { meQuery, tagsQuery } from '../api/userData';
import { planVisit, projectVisitQuery } from '../api/visits';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { restoreFocus } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { useSentOnLeaving } from '../shell/leaving';
import { Modal } from '../shell/Modal';
import { useNotePage } from '../shell/notePage';
import { changedRecordOf, useVersionRead } from '../shell/recordChanged';
import { useEditorClient } from '../shell/role';
import { useSpace, whose } from '../shell/space';
import { useDraft } from '../shell/unsaved';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { FocusSubjects } from './FocusSubjects';
import { ProjectReach } from './ProjectReach';
import { dateFocusText, leadContext, trimmedQuestion } from './projectRules';

const route = getRouteApi('/projects/$projectId');

/** How long the research question waits after a key before it is saved: the app saves each edit. */
const questionPause = 600;

export function ProjectHomeScreen() {
  const { projectId } = route.useParams();
  const client = useQueryClient();
  const me = useQuery(meQuery);
  const keepsUserData = me.data?.userData === true;
  // While its leads are found, Project Home is read again every two seconds, as the admin's Jobs pane reads its list.
  const home = useQuery({
    ...projectHomeQuery(projectId),
    enabled: keepsUserData,
    refetchInterval: (query) => (findingLeads(query.state.data) ? 2000 : false),
  });
  const project = home.data?.project;
  useDocumentTitle(project?.name ?? copy.projectHome.title);
  useHeadingReady(!home.isPending || me.data?.userData === false);

  let body;
  if (me.data && !keepsUserData) {
    body = <p>{copy.settings.userDataOff}</p>;
  } else if (home.isError && !home.data) {
    // A read that failed while the workspace is on show, as one of the reads while the leads are found,
    // keeps it on show, and its focus, until the next.
    body = (
      <>
        <h2>{copy.projectHome.missingTitle}</h2>
        <p>{copy.projectHome.missingDetail}</p>
        <p className="error" role="alert">
          {errorMessage(home.error)}
        </p>
      </>
    );
  } else if (!home.data) {
    body = <p role="status">{copy.projectHome.loading}</p>;
  } else {
    // Keyed by the project, so a draft or an editor of one project is never another's, when the route
    // moves to a project whose Home is already read.
    body = (
      <Workspace
        key={home.data.project.id}
        home={home.data}
        onFailure={() => void client.invalidateQueries({ queryKey: ['projectHome', projectId] })}
      />
    );
  }

  return (
    <div className="project-home">
      <h1 tabIndex={-1} data-loading={home.isPending && keepsUserData ? 'true' : undefined}>
        {project?.name ?? copy.projectHome.title}
      </h1>
      {body}
    </div>
  );
}

function Workspace({ home, onFailure }: { home: ProjectHome; onFailure: () => void }) {
  const team = useSpace();
  const editor = useEditorClient();
  const project = home.project;
  const dateFocus = dateFocusText(project);
  return (
    <>
      {editor ? (
        <Question editor={editor} projectId={project.id} question={project.researchQuestion ?? ''} version={project.version?.number} />
      ) : (
        project.researchQuestion && (
          <p className="research-question-text">
            <span className="visually-hidden">{copy.projects.questionField}: </span>
            {project.researchQuestion}
          </p>
        )
      )}
      {dateFocus && <p className="date-focus">{dateFocus}</p>}
      <ul className="stat-tiles" aria-label={copy.projectHome.title}>
        <Tile label={copy.projectHome.statCollections} value={home.counts.collections} />
        <Tile label={copy.projectHome.statNotes} value={home.counts.notes} />
        {/* A history is its reader's own, and is filed under no project of a team's (S38c). */}
        {!team && (
          <>
            <Tile label={copy.projectHome.statVisited} value={home.counts.documentsVisited} />
            <Tile label={copy.projectHome.statSearches} value={home.counts.searches} />
          </>
        )}
        {home.coverage.map((tile) => (
          <li key={tile.corpusId} className="tile coverage" aria-label={`${tile.corpusName}: ${tile.description}`}>
            <span className="tile-label">{tile.corpusName}</span>
            <span className="tile-value">
              {tile.engagedCount.toLocaleString('en-US')}/{tile.totalCount.toLocaleString('en-US')}
            </span>
            <span className="tile-caption">{tile.untouched}</span>
            {tile.truncationLine && <span className={tile.truncationWarns ? 'tile-caption warn' : 'tile-caption'}>{tile.truncationLine}</span>}
          </li>
        ))}
      </ul>
      <PlanVisit projectId={project.id} />
      {home.focusSubjects && <FocusSubjects home={home} />}
      {home.hasTags && <FocusTags home={home} />}
      <Leads home={home} onFailure={onFailure} />
      <ProjectReach home={home} />
      <Recent home={home} />
      <nav className="quick-actions" aria-label={copy.projectHome.title}>
        <Link to="/research">{copy.projectHome.actionResearch}</Link>
        <Link to="/search">{copy.projectHome.actionSearch}</Link>
      </nav>
    </>
  );
}

/**
 * Plan a Visit (`planVisit(_:)`): the project's plan opened, the most recently changed that names it, or one made from its
 * engaged documents with both halves on, in its editor. Offered while the project engages a document or has a plan, which
 * can always be opened (#1457's gate), the engaged set read afresh where the plan is made. A viewer of a team, who makes none,
 * has a link to the one there is (S39c).
 */
function PlanVisit({ projectId }: { projectId: string }) {
  const editor = useEditorClient();
  const navigate = useNavigate();
  const notePage = useNotePage();
  const visit = useQuery(projectVisitQuery(projectId));
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const offered = visit.data !== undefined && (visit.data.engagedDocuments > 0 || visit.data.planId != null);
  async function plan(editor: EditorClient) {
    setBusy(true);
    setFailure(null);
    const onPage = notePage();
    try {
      const answer = await planVisit(editor, projectId);
      if (onPage()) void navigate({ to: '/visits/$planId', params: { planId: answer.plan.id } });
    } catch (error) {
      setFailure(errorMessage(error));
      setBusy(false);
    }
  }
  if (!editor) {
    const planId = visit.data?.planId;
    return planId == null ? null : (
      <div className="project-visit">
        <Link to="/visits/$planId" params={{ planId }}>
          {copy.spaces.viewer.openVisit}
        </Link>
      </div>
    );
  }
  return (
    <div className="project-visit">
      <HeldButton type="button" off={!offered || busy} onClick={() => void plan(editor)}>
        {copy.projectHome.planVisit}
      </HeldButton>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
    </div>
  );
}

function Tile({ label, value }: { label: string; value: number }) {
  return (
    <li className="tile">
      <span className="tile-label">{label}</span>
      <span className="tile-value">{value}</span>
    </li>
  );
}

const sameQuestion = (one: string, other: string) => trimmedQuestion(one) === trimmedQuestion(other);

/**
 * The research question, saved as it is typed, as the app saves each edit, trimmed, and none when empty. The project's as it is
 * read again, once someone else in the team has changed it, unless words typed over it are still to be saved.
 */
function Question({ editor, projectId, question, version }: { editor: EditorClient; projectId: string; question: string; version?: number }) {
  const { draft, unsaved, type, taken: noteTaken } = useDraft(question, sameQuestion);
  // The version of the project the words were read from, which their save names (S38d): the project's while the field
  // shows its question, kept while it shows words of its own, so that words typed over another window's question are
  // refused; then the refusal's, once the question as it now stands has been said.
  const [read, refused] = useVersionRead(version, sameQuestion(draft, question));
  const [failure, setFailure] = useState<string | null>(null);
  // Refused because the project changed after the page read it (S38d): what was typed waits for the reader's next
  // keystroke, a leave sending nothing, and the question as it now stands is said under it.
  const [stale, setStale] = useState(false);
  const nowReadsId = useId();
  const nowReads = stale && !sameQuestion(question, draft);
  /** The question last sent, which may be on its way, and the one the last save that succeeded left the project; the project's, as the typing begins. */
  const saved = useRef(trimmedQuestion(question));
  const taken = useRef(trimmedQuestion(question));
  const timer = useRef<number | undefined>(undefined);

  async function commit(text: string) {
    window.clearTimeout(timer.current);
    const trimmed = trimmedQuestion(text);
    if (trimmed === saved.current) {
      // The project's again, or on its way to it.
      if (trimmed === taken.current) {
        noteTaken(text);
        setFailure(null);
      }
      return;
    }
    saved.current = trimmed;
    try {
      setFailure(null);
      await updateProject(editor, projectId, { researchQuestion: trimmed }, read);
      taken.current = trimmed;
      noteTaken(text);
    } catch (error) {
      // Not saved, so the next commit of the same words tries again.
      if (saved.current === trimmed) saved.current = taken.current;
      refused(error);
      const changed = changedRecordOf(error) !== null;
      setStale(changed);
      setFailure(changed ? `${errorMessage(error)} ${copy.recordChanged.keptTyped}` : errorMessage(error));
    }
  }
  useSentOnLeaving(
    () => {
      if (unsaved && !stale) void commit(draft);
    },
    () => unsaved && trimmedQuestion(draft) !== saved.current,
  );

  return (
    <div className="research-question">
      <textarea
        value={draft}
        rows={2}
        placeholder={copy.projectHome.questionPlaceholder}
        aria-label={copy.projects.questionField}
        aria-describedby={nowReads ? nowReadsId : undefined}
        data-unsaved={unsaved}
        onChange={(event) => {
          const text = event.target.value;
          if (!unsaved) saved.current = taken.current = trimmedQuestion(question);
          type(text);
          setStale(false);
          window.clearTimeout(timer.current);
          timer.current = window.setTimeout(() => void commit(text), questionPause);
        }}
        onBlur={() => {
          if (unsaved && !stale) void commit(draft);
        }}
      />
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {nowReads && (
        <p id={nowReadsId} className="note">
          {copy.recordChanged.nowReads(question)}
        </p>
      )}
    </div>
  );
}

function FocusTags({ home }: { home: ProjectHome }) {
  const editor = useEditorClient();
  const [editing, setEditing] = useState(false);
  const opener = useRef<HTMLButtonElement>(null);
  const headingId = useId();
  return (
    <section className="focus-tags" aria-labelledby={headingId}>
      <div className="section-header">
        <h2 id={headingId}>{copy.projectHome.focusTags}</h2>
        {editor && (
          <button ref={opener} type="button" aria-haspopup="dialog" aria-describedby={headingId} onClick={() => setEditing(true)}>
            {home.focusTags.length === 0 ? copy.projectHome.focusAdd : copy.projectHome.focusEdit}
          </button>
        )}
      </div>
      {home.focusTags.length === 0 ? (
        <p className="note">{editor ? copy.projectHome.focusEmpty : copy.spaces.viewer.noFocusTags}</p>
      ) : (
        <ul className="chips">
          {home.focusTags.map((tag) => (
            <li key={tag.id}>{tag.name}</li>
          ))}
        </ul>
      )}
      {editing && editor && (
        <FocusTagsEditor
          editor={editor}
          projectId={home.project.id}
          version={home.project.version?.number}
          chosen={home.focusTags.map((tag) => tag.id)}
          onClose={() => {
            setEditing(false);
            opener.current?.focus();
          }}
        />
      )}
    </section>
  );
}

/** The focus tags' editor, as the app's `ProjectFocusTagsEditor`: each of the reader's tags a switch, saved at once. */
function FocusTagsEditor({
  editor: client,
  projectId,
  version,
  chosen,
  onClose,
}: {
  editor: EditorClient;
  projectId: string;
  /** The version of the project the page shows as the editor opens, which the switches are read from (S38d). */
  version?: number;
  chosen: string[];
  onClose: () => void;
}) {
  const tags = useQuery(tagsQuery);
  const headingId = useId();
  const [ids, setIds] = useState(chosen);
  const [failure, setFailure] = useState<string | null>(null);
  const body = useRef<HTMLDivElement>(null);
  /** The tags the server last took, and the version of the project they were read from (S38d). */
  const held = useRef(chosen);
  const read = useRef(version);
  /** The switches pressed and not yet saved: one after another, since each is saved as the whole list. */
  const saving = useRef({ last: Promise.resolve(), count: 0 });

  function toggle(id: string, on: boolean) {
    setIds((shown) => (on ? [...shown, id] : shown.filter((each) => each !== id)));
    setFailure(null);
    const { current } = saving;
    current.count += 1;
    const save = async () => {
      const next = [...held.current.filter((each) => each !== id), ...(on ? [id] : [])];
      try {
        await updateProject(client, projectId, { defaultUserTagIds: next }, read.current);
        held.current = next;
      } catch (error) {
        setFailure(errorMessage(error));
        // Changed elsewhere since the switches were read: they read the project again, and stand as it now does, the next
        // switch made from that.
        if (changedRecordOf(error)) {
          const home = await client.fetchQuery({ ...projectHomeQuery(projectId), staleTime: 0 }).catch(() => undefined);
          if (home) {
            held.current = home.focusTags.map((tag) => tag.id);
            read.current = home.project.version?.number;
          }
        }
      }
      current.count -= 1;
      // The switches stand as the server has them, not as they were pressed, once it has answered for every one.
      if (current.count === 0) setIds(held.current);
    };
    // Under way from the press, for the way to another space (S39a).
    const before = current.last;
    current.last = underWay(() => before.then(save));
  }

  const close = () => body.current?.closest('dialog')?.close();
  const items = tags.data?.items ?? [];
  return (
    <Modal className="focus-tags-editor" labelledBy={headingId} onCancel={close} onClose={onClose}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {copy.projectHome.focusTagsTitle}
        </h2>
        {tags.data && items.length === 0 ? (
          <>
            <h3>{copy.projectHome.focusTagsNoneTitle}</h3>
            <p>{copy.projectHome.focusTagsNone}</p>
          </>
        ) : (
          <>
            <ul className="toggles">
              {items.map((tag) => (
                <li key={tag.id}>
                  <label>
                    <input type="checkbox" checked={ids.includes(tag.id)} onChange={(event) => toggle(tag.id, event.target.checked)} /> {tag.name}
                  </label>
                </li>
              ))}
            </ul>
            <p className="note">{whose(copy.projectHome.focusTagsFooter, copy.spaces.teams.focusTagsFooter)}</p>
          </>
        )}
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.projectHome.focusTagsDone}
          </button>
        </div>
      </div>
    </Modal>
  );
}

function Leads({ home, onFailure }: { home: ProjectHome; onFailure: () => void }) {
  const editor = useEditorClient();
  const headingId = useId();
  const heading = useRef<HTMLHeadingElement>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const [asking, setAsking] = useState(false);
  const finding = asking || findingLeads(home);

  async function refresh(editor: EditorClient) {
    if (finding) return;
    setFailure(null);
    setAsking(true);
    try {
      await refreshLeads(editor, home.project.id);
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setAsking(false);
    }
  }

  async function dismiss(editor: EditorClient, lead: ProjectHome['leads'][number], index: number, list: HTMLElement | null) {
    setFailure(null);
    try {
      await dismissLead(editor, home.project.id, lead.id);
      // The focus goes on to the next lead's ×, or the last, or the section's heading for none.
      restoreFocus(() => {
        const buttons = [...(list?.querySelectorAll<HTMLButtonElement>('button.dismiss') ?? [])].filter(
          (button) => button.dataset.lead !== lead.id,
        );
        return buttons[index] ?? buttons[index - 1] ?? heading.current;
      });
      announce(copy.said.dismissed(lead.title));
    } catch (error) {
      setFailure(errorMessage(error));
      onFailure();
    }
  }

  return (
    <section className="leads" aria-labelledby={headingId}>
      <h2 id={headingId} ref={heading} tabIndex={-1}>
        {copy.projectHome.leadsTitle}
      </h2>
      {home.leads.length === 0 ? (
        <p className="note">{whose(copy.projectHome.leadsPlaceholder, copy.spaces.teams.leadsPlaceholder)}</p>
      ) : (
        <ul className="lead-list">
          {home.leads.map((lead, index) => (
            <li key={lead.id}>
              <div className="lead">
                <Link to="/doc/$volumeId/$documentId" params={{ volumeId: lead.volumeId, documentId: lead.documentId }}>
                  {lead.title}
                </Link>
                {lead.isNew && <span className="badge">{copy.projectHome.leadNew}</span>}
                <span className="lead-context">{leadContext(lead)}</span>
                {lead.snippet && <span className="lead-snippet">{lead.snippet}</span>}
              </div>
              {editor && (
                <button
                  type="button"
                  className="dismiss"
                  data-lead={lead.id}
                  aria-label={copy.projectHome.dismissNamed(lead.title)}
                  title={copy.projectHome.dismiss}
                  onClick={(event) => void dismiss(editor, lead, index, event.currentTarget.closest('ul'))}
                >
                  <span aria-hidden="true">×</span>
                </button>
              )}
            </li>
          ))}
        </ul>
      )}
      {/* Refresh stays where it is while the leads are found, so the focus does, the web's own. */}
      <div className="leads-footer">
        {editor && (
          <button type="button" aria-disabled={finding} onClick={() => void refresh(editor)}>
            {copy.projectHome.leadsRefresh}
          </button>
        )}
        <p className="note" role="status">
          {finding ? copy.projectHome.leadsComputing : ''}
        </p>
      </div>
      {/* Said where it is seen, not announced at each visit: a computation an import asked for fails as well. */}
      {home.leadsRefresh?.state === 'failed' && !finding && (
        <p className="note warning">{copy.projectHome.leadsRefreshFailed(home.leadsRefresh.error ?? copy.projectHome.leadsRefreshUnexplained)}</p>
      )}
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
    </section>
  );
}

function Recent({ home }: { home: ProjectHome }) {
  const team = useSpace();
  const headingId = useId();
  return (
    <section className="recent" aria-labelledby={headingId}>
      <h2 id={headingId}>{copy.projectHome.recentTitle}</h2>
      {/* In a team's, its notes are all there can be. */}
      {(team ? home.recentNotes.length === 0 : home.isEmpty) ? (
        <p className="note">{whose(copy.projectHome.recentEmpty, copy.spaces.teams.recentEmpty)}</p>
      ) : (
        <>
          {home.recentVisits.length > 0 && (
            <>
              <h3>{copy.projectHome.recentDocuments}</h3>
              <ul>
                {home.recentVisits.map((visit) => (
                  <li key={`${visit.volumeId}/${visit.documentId}`}>
                    <Link to="/doc/$volumeId/$documentId" params={{ volumeId: visit.volumeId, documentId: visit.documentId }}>
                      {visit.title}
                    </Link>
                  </li>
                ))}
              </ul>
            </>
          )}
          {home.recentNotes.length > 0 && (
            <>
              <h3>{copy.projectHome.recentNotes}</h3>
              <ul>
                {home.recentNotes.map((note) => (
                  <li key={note.id}>
                    <Link to="/doc/$volumeId/$documentId" params={{ volumeId: note.volumeId, documentId: note.documentId }}>
                      {`${note.volumeId} · ${note.documentId}`}
                    </Link>
                  </li>
                ))}
              </ul>
            </>
          )}
          {home.recentSearches.length > 0 && (
            <>
              <h3>{copy.projectHome.recentSearches}</h3>
              <ul>
                {home.recentSearches.map((search) => (
                  <li key={search.id}>
                    <span>{search.queryText === '' ? copy.projectHome.untitledSearch : search.queryText}</span>{' '}
                    <span className="note">{copy.projectHome.results(search.resultCount)}</span>
                  </li>
                ))}
              </ul>
            </>
          )}
        </>
      )}
    </section>
  );
}
