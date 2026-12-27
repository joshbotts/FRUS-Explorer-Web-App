// Browse's Working Corpora axis (S17e), as the Mac's lists and opens them (`CorporaIndexView`,
// `CorpusDocumentsView`): the user's corpora, the most recently captured first, each with its count,
// where it came from and when, and the kit's line for a capture that was not every match; and a corpus
// opened, its coverage on this server once at the top, its documents in one section a volume, those of
// a volume the server holds opening in the reader and the rest named, never a dead end. Browse lists and
// opens corpora; Search captures them. Rename and Delete are the web's own, where the Mac keeps them in
// its Settings.
//
// Since PLAN's S34a a corpus is made from others here, as the app's list and a corpus's screen make one
// (`CorpusDocumentsView`, `WorkingCorpusActions`): Select, and in the list Combine…, Documents in Common… and
// Subtract…, or on a corpus's screen the documents chosen, a volume at a time or one by one, saved as a
// corpus, or the rest of it (`CorpusDerivation.tsx`). A corpus's screen opens its Word Cloud (L65). A viewer of a team (S39c)
// opens the corpora and their clouds, and chooses nothing, since what is chosen is only ever saved.
import { useQuery } from '@tanstack/react-query';
import { getRouteApi, Link, useNavigate } from '@tanstack/react-router';
import { useId, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import {
  type CorpusDerivationRequest,
  deleteCorpus,
  renameCorpus,
  workingCorporaQuery,
  workingCorpusQuery,
  type WorkingCorpus,
  type WorkingCorpusDetail,
} from '../api/searchSets';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import type { MenuEntry } from '../shell/MenuButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useVersionRead } from '../shell/recordChanged';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { corpusName } from '../search/WorkingCorpora';
import { BrowseAxes } from './BrowseAxes';
import { Breadcrumb } from './Breadcrumb';
import { SelectButton, SelectionBar, SubtractDialog, useChoosing, useDerivation } from './CorpusDerivation';

/** A day as the Mac's lists print one, abbreviated: Oct 24, 2026. */
export function shortDate(text: string | undefined): string | undefined {
  if (!text) return undefined;
  const date = new Date(text);
  return Number.isNaN(date.getTime()) ? undefined : date.toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' });
}

/** A corpus row's caption, as `CorporaAxis.rowCaption` gives it: count · origin · capture date. */
export function corpusCaption(corpus: WorkingCorpus): string {
  const parts = [copy.corpora.rowCount(corpus.documentCount)];
  if (corpus.sourceDescription) parts.push(corpus.sourceDescription);
  else if (corpus.sourceQuery) parts.push(copy.corpora.capturedFrom(corpus.quotableSourceQuery ?? corpus.sourceQuery));
  const captured = shortDate(corpus.capturedAt);
  if (captured) parts.push(captured);
  return parts.join(' · ');
}

/** A document's key in a corpus, `volumeId/documentId`, as the corpus holds it. */
function documentKey(document: { volumeId: string; documentId: string }): string {
  return `${document.volumeId}/${document.documentId}`;
}

export function CorporaScreen() {
  const corpora = useQuery(workingCorporaQuery);
  useDocumentTitle(copy.corpora.title);
  useHeadingReady(!corpora.isPending);
  const items = corpora.data?.items;
  const editor = useEditorClient();
  const choosing = useChoosing();
  const selecting = editor !== null && choosing.selecting;
  const derivation = useDerivation(editor, choosing);
  const [subtracting, setSubtracting] = useState<{ first: WorkingCorpus; second: WorkingCorpus; opener: HTMLElement | null } | null>(null);
  // The corpora chosen, in the list's order, as the app's actions take them (`WorkingCorpusSelectionMenu`).
  const chosen = (items ?? []).filter((corpus) => choosing.chosen.has(corpus.id));
  const ids = chosen.map((corpus) => corpus.id);
  const [first, second] = chosen;
  const entries: MenuEntry[] = [
    {
      kind: 'item',
      label: copy.corpora.combine,
      hint: copy.corpora.combineHelp,
      disabled: chosen.length < 2,
      onSelect: () => void derivation.derive({ action: 'combine', corpora: ids }),
    },
    {
      kind: 'item',
      label: copy.corpora.inCommon,
      hint: copy.corpora.inCommonHelp,
      disabled: chosen.length < 2,
      onSelect: () => void derivation.derive({ action: 'inCommon', corpora: ids }),
    },
    {
      kind: 'item',
      label: copy.corpora.subtract,
      hint: copy.corpora.subtractHelp,
      disabled: chosen.length !== 2,
      onSelect: () => {
        // The menu has given the keyboard back to Actions, where Cancel returns it.
        if (first && second && chosen.length === 2) setSubtracting({ first, second, opener: document.activeElement as HTMLElement | null });
      },
    },
  ];
  return (
    <section className="screen browse corpora">
      <h1 tabIndex={-1}>{copy.corpora.title}</h1>
      <BrowseAxes current="corpora" />
      {corpora.isError ? (
        <p className="error" role="alert">
          {errorMessage(corpora.error)}
        </p>
      ) : !items ? (
        <p role="status">{copy.browse.loading}</p>
      ) : items.length === 0 ? (
        <div className="empty">
          <h2>{copy.corpora.emptyTitle}</h2>
          <p>{editor ? copy.corpora.emptyDetail : copy.spaces.viewer.noCorpora}</p>
        </div>
      ) : (
        <>
          {selecting ? (
            <SelectionBar choosing={choosing} count={chosen.length} entries={entries} />
          ) : (
            editor && (
              <div className="manage">
                <SelectButton choosing={choosing} />
              </div>
            )
          )}
          {derivation.view}
          <ul className={selecting ? 'volume-list choosing' : 'volume-list'} aria-label={copy.corpora.title}>
            {items.map((corpus) =>
              selecting ? (
                // While choosing, a press anywhere on the row chooses it or lets it go, as the app's row toggles
                // (`WorkingCorpusChoiceRow`), and the row opens nothing.
                <li key={corpus.id} className="volume-row choice-row">
                  <label>
                    <input
                      type="checkbox"
                      checked={choosing.chosen.has(corpus.id)}
                      aria-label={copy.corpora.rowLabel(corpusName(corpus), corpus.documentCount)}
                      onChange={() => choosing.toggle(corpus.id)}
                    />
                    <span className="choice-text">
                      <span className="name">{corpusName(corpus)}</span>
                      <span className="meta">{corpusCaption(corpus)}</span>
                      {corpus.truncationLine && <span className={corpus.truncationWarns ? 'meta warning' : 'meta'}>{corpus.truncationLine}</span>}
                    </span>
                  </label>
                </li>
              ) : (
                <li key={corpus.id} className="volume-row">
                  <Link
                    to="/browse/corpora/$corpusId"
                    params={{ corpusId: corpus.id }}
                    title={copy.corpora.rowHelp}
                    aria-label={copy.corpora.rowLabel(corpusName(corpus), corpus.documentCount)}
                  >
                    {corpusName(corpus)}
                  </Link>
                  <p className="meta">{corpusCaption(corpus)}</p>
                  {corpus.truncationLine && <p className={corpus.truncationWarns ? 'meta warning' : 'meta'}>{corpus.truncationLine}</p>}
                </li>
              ),
            )}
          </ul>
          <p className="note">{editor ? whose(copy.corpora.listFooter, copy.spaces.teams.corporaFooter) : copy.spaces.viewer.corporaFooter}</p>
          {subtracting && editor && (
            <SubtractDialog
              first={subtracting.first}
              second={subtracting.second}
              onClose={(request: CorpusDerivationRequest | null) => {
                const opener = subtracting.opener;
                setSubtracting(null);
                if (request) void derivation.derive(request);
                else opener?.focus();
              }}
            />
          )}
        </>
      )}
    </section>
  );
}

const corpusRoute = getRouteApi('/browse/corpora/$corpusId');

export function CorpusScreen() {
  const { corpusId } = corpusRoute.useParams();
  const detail = useQuery(workingCorpusQuery(corpusId));
  const corpus = detail.data?.corpus;
  const title = corpus ? corpusName(corpus) : copy.corpora.title;
  useDocumentTitle(title);
  useHeadingReady(!detail.isPending);
  const gone = detail.error instanceof ApiError && detail.error.code === 'CORPUS_NOT_FOUND';
  const [dialog, setDialog] = useState<'rename' | 'delete' | null>(null);
  const opener = useRef<HTMLButtonElement>(null);
  const navigate = useNavigate();
  const editor = useEditorClient();
  const choosing = useChoosing();
  const selecting = editor !== null && choosing.selecting;
  const derivation = useDerivation(editor, choosing);
  // Its documents' keys, in the list's order, and those chosen, as the app's bar offers its two saves.
  const keys = (detail.data?.sections ?? []).flatMap((section) => section.documents.map(documentKey));
  const chosenKeys = keys.filter((key) => choosing.chosen.has(key));
  const part = (kept: 'chosen' | 'rest'): CorpusDerivationRequest => ({
    action: 'part',
    corpora: [corpus?.id ?? corpusId],
    chosen: chosenKeys,
    kept,
  });
  const entries: MenuEntry[] = [
    {
      kind: 'item',
      label: copy.corpora.saveChosen,
      disabled: chosenKeys.length === 0,
      onSelect: () => void derivation.derive(part('chosen')),
    },
    {
      kind: 'item',
      label: copy.corpora.saveRest,
      // None chosen, or every one it names, a key the list passes over among them, would leave nothing to save
      // (`chosen.isSuperset(of: corpus.documentKeys)`).
      disabled: chosenKeys.length === 0 || chosenKeys.length === (corpus?.documentCount ?? keys.length),
      onSelect: () => void derivation.derive(part('rest')),
    },
  ];
  // The cloud reads indexed text, so a corpus none of whose documents is indexed has none (`WorkingCorpusCloudChoice`).
  const cloudable = (corpus?.coverage?.indexedCount ?? 0) > 0;
  return (
    <section className="screen browse corpus">
      <Breadcrumb crumbs={[{ label: copy.corpora.title, axis: 'corpora' }]} current={title} />
      <h1 tabIndex={-1} data-loading={detail.isPending ? 'true' : undefined}>
        {gone ? copy.corpora.unavailableTitle : title}
      </h1>
      {gone ? (
        <p>{copy.corpora.unavailableDetail}</p>
      ) : detail.isError ? (
        <p className="error" role="alert">
          {errorMessage(detail.error)}
        </p>
      ) : !detail.data || !corpus ? (
        <p role="status">{copy.browse.loading}</p>
      ) : (
        <>
          <p className="meta">{corpusCaption(corpus)}</p>
          {corpus.coverage && (
            // Once, at the top, in the resolver's words; the list below never blocks.
            <p className={corpus.coverage.isComplete ? 'count' : 'count warning'}>
              {copy.corpora.coverage(corpus.coverage.indexedCount, corpus.coverage.totalCount)}
            </p>
          )}
          {corpus.truncationLine && <p className={corpus.truncationWarns ? 'note warning' : 'note'}>{corpus.truncationLine}</p>}
          <div className="manage">
            {cloudable ? (
              <Link to="/cloud" search={{ scope: `workingcorpus:${corpus.id}` }} title={copy.corpora.wordCloudHelp}>
                {copy.corpora.wordCloud}
              </Link>
            ) : (
              <a role="link" aria-disabled="true" title={copy.corpora.wordCloudHelp}>
                {copy.corpora.wordCloud}
              </a>
            )}
            {editor && (
              <>
                {!selecting && <SelectButton choosing={choosing} />}
                <button
                  type="button"
                  onClick={(event) => {
                    opener.current = event.currentTarget;
                    setDialog('rename');
                  }}
                >
                  {copy.corpora.rename}
                </button>
                <button
                  type="button"
                  className="destructive"
                  onClick={(event) => {
                    opener.current = event.currentTarget;
                    setDialog('delete');
                  }}
                >
                  {copy.corpora.delete}
                </button>
              </>
            )}
            <CopyMenu of={{ kind: 'workingCorpus', id: corpus.id, name: title }} />
          </div>
          {selecting && <SelectionBar choosing={choosing} count={choosing.chosen.size} entries={entries} />}
          {derivation.view}
          {detail.data.sections.map((section) => (
            <CorpusVolume key={section.volumeId} section={section} choosing={choosing} selecting={selecting} />
          ))}
          {dialog === 'rename' && editor && (
            <RenameCorpusDialog
              editor={editor}
              corpus={corpus}
              onClose={() => {
                setDialog(null);
                opener.current?.focus();
              }}
            />
          )}
          {dialog === 'delete' && editor && (
            <DeleteCorpusDialog
              editor={editor}
              corpus={corpus}
              onClose={(deleted) => {
                setDialog(null);
                if (deleted) void navigate({ to: '/browse/corpora' });
                else opener.current?.focus();
              }}
            />
          )}
        </>
      )}
    </section>
  );
}

/**
 * A volume's run of a corpus's documents (`volumeSection`): those of a volume the server holds opening in the reader and
 * the rest named. While choosing, its header chooses the whole run at once, or lets it go once all of it is chosen, and a
 * row is its title and date where its volume is indexed and its ids where not, chosen by a press anywhere on it, and
 * opens nothing (`chosenRow`).
 */
function CorpusVolume({
  section,
  choosing,
  selecting,
}: {
  section: WorkingCorpusDetail['sections'][number];
  choosing: ReturnType<typeof useChoosing>;
  selecting: boolean;
}) {
  const heading = `corpus-${section.volumeId}`;
  const keys = section.documents.map(documentKey);
  const allChosen = keys.every((key) => choosing.chosen.has(key));
  return (
    <section className="corpus-volume" aria-labelledby={heading}>
      <div className="corpus-volume-header">
        <h2 id={heading}>{section.title ?? section.volumeId}</h2>
        {selecting && (
          <button type="button" aria-describedby={heading} onClick={() => choosing.chooseAll(keys, !allChosen)}>
            {allChosen ? copy.corpora.unchooseVolume : copy.corpora.chooseVolume}
          </button>
        )}
      </div>
      <ol className="document-list">
        {section.documents.map((document) =>
          selecting ? (
            <li key={document.documentId} className="choice-row">
              <label>
                <input type="checkbox" checked={choosing.chosen.has(documentKey(document))} onChange={() => choosing.toggle(documentKey(document))} />
                {section.indexed ? (
                  <span className="choice-text">
                    <span>{document.displayTitle ?? document.documentId}</span>
                    {document.dateISO && (
                      <>
                        {' '}
                        <span className="meta">{document.dateISO}</span>
                      </>
                    )}
                  </span>
                ) : (
                  <span className="choice-text not-indexed">
                    {document.volumeId} · {document.documentId}
                  </span>
                )}
              </label>
            </li>
          ) : section.indexed ? (
            <li key={document.documentId}>
              <Link to="/doc/$volumeId/$documentId" params={{ volumeId: document.volumeId, documentId: document.documentId }}>
                {document.displayTitle ?? document.documentId}
              </Link>
              {document.dateISO && <p className="meta">{document.dateISO}</p>}
            </li>
          ) : (
            <li key={document.documentId} className="not-indexed">
              <span>
                {document.volumeId} · {document.documentId}
              </span>
              <p className="meta">{copy.corpora.notIndexed}</p>
            </li>
          ),
        )}
      </ol>
    </section>
  );
}

function RenameCorpusDialog({ editor, corpus, onClose }: { editor: EditorClient; corpus: WorkingCorpus; onClose: () => void }) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const body = useRef<HTMLDivElement>(null);
  const [name, setName] = useState(corpus.name);
  const [failure, setFailure] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const [version, refused] = useVersionRead(corpus.version?.number);
  function close() {
    body.current?.closest('dialog')?.close();
  }
  async function save() {
    if (name.trim() === '' || busy) return;
    setBusy(true);
    try {
      await renameCorpus(editor, corpus.id, name, version);
      closeAtOnce(close);
      announce(copy.said.renamed(name.trim()));
    } catch (error) {
      setBusy(false);
      refused(error);
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal className="rename-corpus" labelledBy={headingId} initial={field} onCancel={close} onClose={onClose}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {copy.corpora.renameTitle}
        </h2>
        <form
          onSubmit={(event) => {
            event.preventDefault();
            void save();
          }}
        >
          <input
            ref={field}
            type="text"
            value={name}
            aria-label={copy.corpora.nameHeader}
            placeholder={copy.corpora.namePlaceholder}
            onChange={(event) => setName(event.target.value)}
          />
        </form>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.corpora.cancel}
          </button>
          <HeldButton type="button" off={name.trim() === '' || busy} onClick={() => void save()}>
            {copy.corpora.saveButton}
          </HeldButton>
        </div>
      </div>
    </Modal>
  );
}

function DeleteCorpusDialog({
  editor,
  corpus,
  onClose,
}: {
  editor: EditorClient;
  corpus: WorkingCorpus;
  onClose: (deleted: boolean) => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const deleted = useRef(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [version, refused] = useVersionRead(corpus.version?.number);
  function close() {
    cancel.current?.closest('dialog')?.close();
  }
  async function remove() {
    try {
      await deleteCorpus(editor, corpus.id, version);
      deleted.current = true;
      closeAtOnce(close);
      announce(copy.said.deleted(corpusName(corpus)));
    } catch (error) {
      refused(error);
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={close}
      onClose={() => onClose(deleted.current)}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.corpora.deleteTitle(corpusName(corpus))}
      </h2>
      <p id={messageId}>{whose(copy.corpora.deleteMessage, copy.spaces.teams.corpusDeleteMessage)}</p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" onClick={close}>
          {copy.corpora.cancel}
        </button>
        <button type="button" className="destructive" onClick={() => void remove()}>
          {copy.corpora.deleteConfirm}
        </button>
      </div>
    </Modal>
  );
}
