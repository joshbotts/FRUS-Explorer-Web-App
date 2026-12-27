// The reader's Research rail (SPEC, Reader and Research rail), the app's RESEARCH panel beside the
// text: from S14c its Tags section, which the app's rail keeps closed until it is opened, and
// remembers. The section shows the document's tags, each with the × that takes it off, and Add Tag,
// which opens the tag picker. From S15c a Highlights section above it, the web's own: the
// document's highlights, as the app's review sheet lists them, each with its colour to change,
// which the app has no way to do, and Remove…, which asks as a tap on the highlight does and is the
// keyboard's way to remove one: the app's review sheet removes a stale one, but the app has no
// keyboard way to remove one that is not. From S15d, above them, the app's Summary and Notes
// sections, open until they are closed, as the app's are. From S18d, below Tags, the app's Collections
// section: the collections that hold the document, by name, and Add to Collection. From S21g, below Collections,
// Classification, the app's control from its Document tools: the document's classification, and a curator's
// correction of it. From S40a, after Notes, what the reader's teams have on the document, in their own space alone. For a viewer
// of a team (S39c) each section is the team's to read, without what changes it, and one that has nothing says so.
import { useQuery } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { useEffect, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import { documentCollectionsQuery } from '../api/collections';
import type { EditorClient } from '../api/roles';
import { CollectionPicker } from '../collections/CollectionPicker';
import { type Highlight, type HighlightColor, highlightColors, type UserTag } from '../api/types';
import {
  documentHighlightsQuery,
  documentNotesQuery,
  documentSummariesQuery,
  documentTagsQuery,
  recolorHighlight,
  removeDocumentTag,
} from '../api/userData';
import { CopyMenu } from '../copies/CopyMenu';
import { copy } from '../copy';
import { reviewOrder, staleLine } from '../reader/highlightRules';
import { RemoveHighlight } from '../reader/RemoveHighlight';
import {
  useCollectionsSectionOpen,
  useHighlightsSectionOpen,
  useNotesSectionOpen,
  useSummarySectionOpen,
  useTagsSectionOpen,
} from '../settings/preferences';
import { ClassificationSection } from './ClassificationSection';
import { NotesSection } from './NotesSection';
import { noteCount, summaryPreview } from './notesRules';
import { shownSummaries, SummarySection } from './SummarySection';
import { TagPicker } from './TagPicker';
import { TeamNotes } from './TeamNotes';
import { useNamedNote } from './useNamedNote';
import { announce } from '../shell/announce';
import { handBack, restoreFocus } from '../shell/focus';
import { useEditorClient } from '../shell/role';

export function ResearchRail({
  volumeId,
  documentId,
  documentNumber,
  undrawnHighlights = new Set(),
  pendingHighlightId,
  onPendingUsed,
  namedNoteId,
  autoFocus,
  onClose,
  onClassificationChanged,
}: {
  volumeId: string;
  documentId: string;
  /** The printed number, which the tag picker's title names, as the app's does. */
  documentNumber?: string;
  /** The ids of the highlights the reader's page could not draw. */
  undrawnHighlights?: ReadonlySet<string>;
  /** The highlight made last on this document, which Add Note to Highlight makes a note for. */
  pendingHighlightId?: string | null;
  onPendingUsed?: () => void;
  /** The note the address names, which the rail goes to (S40a). */
  namedNoteId?: string;
  /** Whether opening it takes focus to it: when the reader opens it, not when a page loads with it open. */
  autoFocus: boolean;
  onClose: () => void;
  /** Told once a curator's correction of the document's classification is applied (S21g). */
  onClassificationChanged?: () => void;
}) {
  const heading = useRef<HTMLHeadingElement>(null);
  const summaryToggle = useRef<HTMLButtonElement>(null);
  const notesToggle = useRef<HTMLButtonElement>(null);
  const highlightsToggle = useRef<HTMLButtonElement>(null);
  const [summaryOpen, setSummaryOpen] = useSummarySectionOpen();
  const [notesOpen, setNotesOpen] = useNotesSectionOpen();
  const [tagsOpen, setTagsOpen] = useTagsSectionOpen();
  const [highlightsOpen, setHighlightsOpen] = useHighlightsSectionOpen();
  const [collectionsOpen, setCollectionsOpen] = useCollectionsSectionOpen();
  // Closed until it is opened, the web's own, as the app keeps its control one step away in an info popover.
  const [classificationOpen, setClassificationOpen] = useState(false);
  const summaries = useQuery(documentSummariesQuery(volumeId, documentId));
  const notes = useQuery(documentNotesQuery(volumeId, documentId));
  const tags = useQuery(documentTagsQuery(volumeId, documentId));
  const highlights = useQuery(documentHighlightsQuery(volumeId, documentId));
  const collections = useQuery(documentCollectionsQuery(volumeId, documentId));
  const collectionCount = collections.data?.items.length ?? 0;
  const count = tags.data?.items.length ?? 0;
  const highlightCount = highlights.data?.items.length ?? 0;
  const notesCount = notes.data?.items.length ?? 0;
  // The summary shown, the newest at first, and again on another document.
  const documentKey = `${volumeId}/${documentId}`;
  const [summaryAt, setSummaryAt] = useState({ documentKey, index: 0 });
  const summaryItems = summaries.data?.items.slice(0, shownSummaries);
  const summaryIndex = summaryAt.documentKey === documentKey ? Math.min(summaryAt.index, Math.max((summaryItems?.length ?? 1) - 1, 0)) : 0;
  const shownSummary = summaryItems?.[summaryIndex];
  // A structured summary's fields on one line, not its JSON (FRUS-Explorer#1824).
  const summaryPreviewed = summaryOpen !== 'open' && shownSummary ? summaryPreview(shownSummary.reading.line) : null;
  const [focusOnOpen] = useState(autoFocus);
  useEffect(() => {
    if (focusOnOpen) heading.current?.focus({ preventScroll: true });
  }, [focusOnOpen]);
  const named = useNamedNote({
    id: namedNoteId,
    notes,
    above: !summaries.isPending,
    heading,
    open: notesOpen === 'open',
    onOpen: () => setNotesOpen('open'),
  });

  return (
    <aside
      id="research-panel"
      className="rail"
      aria-labelledby="research-heading"
      // Escape closes the rail, as Close does; a dialog open over it takes Escape first.
      onKeyDown={(event) => {
        if (event.key === 'Escape' && !event.defaultPrevented) {
          event.stopPropagation();
          onClose();
        }
      }}
    >
      <div className="rail-header">
        <h2 id="research-heading" ref={heading} tabIndex={-1}>
          {copy.research.title}
        </h2>
        <button type="button" onClick={onClose}>
          {copy.research.close}
        </button>
      </div>
      <section className="rail-section">
        <h3>
          <button
            ref={summaryToggle}
            type="button"
            className="disclosure"
            aria-expanded={summaryOpen === 'open'}
            aria-controls="research-summary"
            // Named outright, as the badges are, when it shows its preview.
            aria-label={summaryPreviewed ? `${copy.summary.title}, ${summaryPreviewed}` : undefined}
            onClick={() => setSummaryOpen(summaryOpen === 'open' ? 'closed' : 'open')}
          >
            <span className="disclosure-mark" aria-hidden="true">
              {summaryOpen === 'open' ? '▾' : '▸'}
            </span>
            {copy.summary.title}
            {/* Closed, the header previews the summary shown, as the app's does. */}
            {summaryPreviewed && (
              <span className="disclosure-preview" aria-hidden="true">
                {summaryPreviewed}
              </span>
            )}
          </button>
        </h3>
        {summaryOpen === 'open' && (
          <div id="research-summary">
            {/* Made again for another document, as Notes is, so a dialog left open by Back or Forward writes to no other. */}
            <SummarySection
              key={documentKey}
              volumeId={volumeId}
              documentId={documentId}
              summaries={summaryItems}
              error={summaries.error}
              index={summaryIndex}
              onIndex={(index) => setSummaryAt({ documentKey, index })}
              toggle={summaryToggle}
            />
          </div>
        )}
      </section>
      <section className="rail-section">
        <h3>
          <button
            ref={notesToggle}
            type="button"
            className="disclosure"
            aria-expanded={notesOpen === 'open'}
            aria-controls="research-notes"
            aria-label={notesCount > 0 ? `${copy.notes.title}, ${noteCount(notesCount)}` : undefined}
            onClick={() => setNotesOpen(notesOpen === 'open' ? 'closed' : 'open')}
          >
            <span className="disclosure-mark" aria-hidden="true">
              {notesOpen === 'open' ? '▾' : '▸'}
            </span>
            {copy.notes.title}
            {notesCount > 0 && (
              <span className="badge" aria-hidden="true">
                {notesCount.toLocaleString('en-US')}
              </span>
            )}
          </button>
        </h3>
        {notesOpen === 'open' && (
          <div id="research-notes">
            {/* Made again for another document, as the bar's editor is closed, so one left open by Back or Forward saves to no other. */}
            <NotesSection
              key={documentKey}
              volumeId={volumeId}
              documentId={documentId}
              notes={notes.data?.items}
              error={notes.error}
              pendingHighlightId={pendingHighlightId}
              onPendingUsed={onPendingUsed}
              namedNoteId={namedNoteId}
              namedNoteMissing={named.missing}
              onDeleted={named.onDeleted}
              toggle={notesToggle}
            />
          </div>
        )}
      </section>
      <TeamNotes key={documentKey} volumeId={volumeId} documentId={documentId} toggle={notesToggle} />
      <section className="rail-section">
        <h3>
          <button
            ref={highlightsToggle}
            type="button"
            className="disclosure"
            aria-expanded={highlightsOpen === 'open'}
            aria-controls="research-highlights"
            aria-label={highlightCount > 0 ? `${copy.highlights.section}, ${copy.highlights.count(highlightCount)}` : undefined}
            onClick={() => setHighlightsOpen(highlightsOpen === 'open' ? 'closed' : 'open')}
          >
            <span className="disclosure-mark" aria-hidden="true">
              {highlightsOpen === 'open' ? '▾' : '▸'}
            </span>
            {copy.highlights.section}
            {highlightCount > 0 && (
              <span className="badge" aria-hidden="true">
                {highlightCount.toLocaleString('en-US')}
              </span>
            )}
          </button>
        </h3>
        {highlightsOpen === 'open' && (
          <div id="research-highlights">
            <HighlightsSection
              highlights={highlights.data?.items}
              error={highlights.error}
              undrawn={undrawnHighlights}
              toggle={highlightsToggle}
            />
          </div>
        )}
      </section>
      <section className="rail-section">
        <h3>
          <button
            type="button"
            className="disclosure"
            aria-expanded={tagsOpen === 'open'}
            aria-controls="research-tags"
            // Named outright: a browser reads the badge's parts with spaces of its own between them.
            aria-label={count > 0 ? `${copy.research.tags}, ${copy.research.tagCount(count)}` : undefined}
            onClick={() => setTagsOpen(tagsOpen === 'open' ? 'closed' : 'open')}
          >
            {/* The mark is drawn, not read: aria-expanded says it. */}
            <span className="disclosure-mark" aria-hidden="true">
              {tagsOpen === 'open' ? '▾' : '▸'}
            </span>
            {copy.research.tags}
            {count > 0 && (
              <span className="badge" aria-hidden="true">
                {count.toLocaleString('en-US')}
              </span>
            )}
          </button>
        </h3>
        {tagsOpen === 'open' && (
          <div id="research-tags">
            <TagsSection
              volumeId={volumeId}
              documentId={documentId}
              documentNumber={documentNumber}
              tags={tags.data?.items}
              version={tags.data?.version?.number}
              error={tags.error}
            />
          </div>
        )}
      </section>
      <section className="rail-section">
        <h3>
          <button
            type="button"
            className="disclosure"
            aria-expanded={collectionsOpen === 'open'}
            aria-controls="research-collections"
            aria-label={collectionCount > 0 ? `${copy.collections.railTitle}, ${copy.collections.railCount(collectionCount)}` : undefined}
            onClick={() => setCollectionsOpen(collectionsOpen === 'open' ? 'closed' : 'open')}
          >
            <span className="disclosure-mark" aria-hidden="true">
              {collectionsOpen === 'open' ? '▾' : '▸'}
            </span>
            {copy.collections.railTitle}
            {collectionCount > 0 && (
              <span className="badge" aria-hidden="true">
                {collectionCount.toLocaleString('en-US')}
              </span>
            )}
          </button>
        </h3>
        {collectionsOpen === 'open' && (
          <div id="research-collections">
            <CollectionsSection
              key={documentKey}
              volumeId={volumeId}
              documentId={documentId}
              items={collections.data?.items}
              error={collections.error}
            />
          </div>
        )}
      </section>
      <section className="rail-section">
        <h3>
          <button
            type="button"
            className="disclosure"
            aria-expanded={classificationOpen}
            aria-controls="research-classification"
            onClick={() => setClassificationOpen(!classificationOpen)}
          >
            <span className="disclosure-mark" aria-hidden="true">
              {classificationOpen ? '▾' : '▸'}
            </span>
            {copy.classification.title}
          </button>
        </h3>
        {classificationOpen && (
          <div id="research-classification">
            <ClassificationSection key={documentKey} volumeId={volumeId} documentId={documentId} onChanged={onClassificationChanged} />
          </div>
        )}
      </section>
    </aside>
  );
}

/**
 * The rail's Collections section, as the app's: the collections holding the document among their
 * documents, by the name each row prints, each a link to its editor, the web's own; or the app's line
 * for none; and Add to Collection.
 */
function CollectionsSection({
  volumeId,
  documentId,
  items,
  error,
}: {
  volumeId: string;
  documentId: string;
  items?: { id: string; listName: string }[];
  error: unknown;
}) {
  const addButton = useRef<HTMLButtonElement>(null);
  const [picking, setPicking] = useState(false);
  const editor = useEditorClient();
  if (error) {
    return (
      <p className="error" role="alert">
        {errorMessage(error)}
      </p>
    );
  }
  if (!items) return <p role="status">{copy.collections.railLoading}</p>;
  return (
    <>
      {items.length === 0 ? (
        <p className="note">{copy.collections.railEmpty}</p>
      ) : (
        <ul className="rail-collections">
          {items.map((item) => (
            <li key={item.id}>
              <Link to="/collections/$collectionId" params={{ collectionId: item.id }}>
                {item.listName}
              </Link>
            </li>
          ))}
        </ul>
      )}
      {editor && (
        <button ref={addButton} type="button" className="add-to-collection" onClick={() => setPicking(true)}>
          {copy.collections.railAdd}
        </button>
      )}
      {picking && editor && (
        <CollectionPicker
          editor={editor}
          document={{ volumeId, documentId }}
          onClose={() => {
            setPicking(false);
            handBack(() => addButton.current);
          }}
        />
      )}
    </>
  );
}

function TagsSection({
  volumeId,
  documentId,
  documentNumber,
  tags,
  version,
  error,
}: {
  volumeId: string;
  documentId: string;
  documentNumber?: string;
  tags?: UserTag[];
  /** The version of the document's tags, which a change of them names (S38d). */
  version?: number;
  error: unknown;
}) {
  const addButton = useRef<HTMLButtonElement>(null);
  const [picking, setPicking] = useState(false);
  const editor = useEditorClient();
  const [failure, setFailure] = useState<string | null>(null);

  async function remove(client: EditorClient, tag: UserTag) {
    setFailure(null);
    try {
      await removeDocumentTag(client, volumeId, documentId, tag.id, version);
      // The chip is gone; focus goes to Add Tag, which stays.
      restoreFocus(() => addButton.current);
      announce(copy.said.tagRemoved(tag.name));
    } catch (problem) {
      setFailure(errorMessage(problem));
    }
  }

  if (error) {
    return (
      <p className="error" role="alert">
        {errorMessage(error)}
      </p>
    );
  }
  if (!tags) return <p role="status">{copy.research.loading}</p>;
  if (!editor) {
    if (tags.length === 0) return <p className="note">{copy.spaces.viewer.noTags}</p>;
    return (
      <ul className="chips tag-chips" aria-label={copy.research.tags}>
        {tags.map((tag) => (
          <li key={tag.id} className="chip">
            {tag.name}
          </li>
        ))}
      </ul>
    );
  }
  return (
    <>
      <div className="chips tag-chips" role="group" aria-label={copy.research.tags}>
        {tags.map((tag) => (
          <button key={tag.id} type="button" className="chip tag-chip" aria-label={copy.research.removeTag(tag.name)} onClick={() => void remove(editor, tag)}>
            {tag.name} <span aria-hidden="true">×</span>
          </button>
        ))}
        {/* With tags shown, the app's button is a plus alone; its name stays Add Tag. */}
        <button ref={addButton} type="button" className="chip add-tag" onClick={() => setPicking(true)}>
          <span aria-hidden="true">+</span>{' '}
          <span className={tags.length > 0 ? 'visually-hidden' : undefined}>{copy.research.addTag}</span>
        </button>
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {picking && (
        <TagPicker
          editor={editor}
          volumeId={volumeId}
          documentId={documentId}
          documentNumber={documentNumber}
          applied={tags}
          version={version}
          onClose={() => {
            setPicking(false);
            handBack(() => addButton.current);
          }}
        />
      )}
    </>
  );
}

function HighlightsSection({
  highlights,
  error,
  undrawn,
  toggle,
}: {
  highlights?: Highlight[];
  error: unknown;
  undrawn: ReadonlySet<string>;
  /** The section's disclosure, which takes focus when the last highlight is removed. */
  toggle: { current: HTMLButtonElement | null };
}) {
  const list = useRef<HTMLUListElement>(null);
  const [removing, setRemoving] = useState<{ highlight: Highlight; index: number } | null>(null);
  const editor = useEditorClient();
  // The rows whose colour is being changed: each waits for its own change alone.
  const [recolouring, setRecolouring] = useState<ReadonlySet<string>>(new Set());
  const [failure, setFailure] = useState<string | null>(null);
  const rows = highlights ? reviewOrder(highlights) : undefined;

  async function recolour(client: EditorClient, highlight: Highlight, color: HighlightColor) {
    if (recolouring.has(highlight.id) || highlight.colorTag === color) return;
    setRecolouring((rows) => new Set(rows).add(highlight.id));
    setFailure(null);
    try {
      await recolorHighlight(client, highlight, color);
    } catch (problem) {
      setFailure(errorMessage(problem));
    } finally {
      setRecolouring((rows) => {
        const left = new Set(rows);
        left.delete(highlight.id);
        return left;
      });
    }
  }

  /**
   * After a removal, focus goes to the next row's Remove…, else the one before it, else the section.
   * The removed row's own is passed over: the rows are the reader's, drawn again only once its list is
   * read again.
   */
  function focusAfterRemoving(removedId: string, index: number) {
    handBack(() => {
      const buttons = [...(list.current?.querySelectorAll<HTMLButtonElement>('button.remove-highlight') ?? [])].filter(
        (button) => button.dataset.id !== removedId,
      );
      return buttons[index] ?? buttons[index - 1] ?? toggle.current;
    });
  }

  if (error) {
    return (
      <p className="error" role="alert">
        {errorMessage(error)}
      </p>
    );
  }
  if (!rows) return <p role="status">{copy.highlights.loading}</p>;
  return (
    <>
      {rows.length > 0 && (
        <ul ref={list} className="highlight-list">
          {rows.map((highlight, index) => (
            <HighlightRow
              key={highlight.id}
              highlight={highlight}
              undrawn={undrawn.has(highlight.id)}
              busy={recolouring.has(highlight.id)}
              edits={
                editor && {
                  onRecolour: (color) => void recolour(editor, highlight, color),
                  onRemove: () => setRemoving({ highlight, index }),
                }
              }
            />
          ))}
        </ul>
      )}
      {editor ? (
        <p className="note">{copy.highlights.keys}</p>
      ) : (
        rows.length === 0 && <p className="note">{copy.spaces.viewer.noHighlights}</p>
      )}
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {removing && editor && (
        <RemoveHighlight
          editor={editor}
          highlight={removing.highlight}
          onClose={(removed) => {
            const { highlight, index } = removing;
            setRemoving(null);
            // Once the question has gone: while a modal dialog is open, all else is inert.
            if (removed) {
              focusAfterRemoving(highlight.id, index);
              announce(copy.said.highlightRemoved);
            } else
              handBack(() =>
                list.current?.querySelector<HTMLButtonElement>(`button.remove-highlight[data-id="${CSS.escape(highlight.id)}"]`),
              );
          }}
        />
      )}
    </>
  );
}

/**
 * One highlight, as the app's review sheet shows it: its words, or Highlighted passage when it stored
 * none; the sheet's line when it was made against an earlier version of the text; its colour, which
 * the web can change, and Remove…, or for a viewer of a team its colour's name; and a copy of it, for anyone in a team (S39b).
 */
function HighlightRow({
  highlight,
  undrawn,
  busy,
  edits,
}: {
  highlight: Highlight;
  undrawn: boolean;
  busy: boolean;
  /** What an editor may do with it; null for a viewer. */
  edits: { onRecolour: (color: HighlightColor) => void; onRemove: () => void } | null;
}) {
  const textId = useId();
  const stale = staleLine(highlight);
  return (
    <li className={`highlight-row hl-${highlight.colorTag}`}>
      <p id={textId} className="highlight-text">
        {/* For a viewer, whom no colour's button tells it: the row's edge shows it to the eye alone. */}
        {!edits && (
          <span className="visually-hidden">{copy.researchPage.highlightColor(copy.highlights.colors[highlight.colorTag as HighlightColor])}</span>
        )}
        {highlight.selectedText === '' ? <em>{copy.highlights.noPassage}</em> : highlight.selectedText}
      </p>
      {stale && <p className="highlight-status">{copy.highlights[stale]}</p>}
      {undrawn && <p className="highlight-status">{copy.highlights.notDrawn}</p>}
      <div className="highlight-actions">
        {edits && (
          <>
            <div className="highlight-colors" role="group" aria-label={copy.highlights.color} aria-describedby={textId}>
              {highlightColors.map((color) => (
                <button
                  key={color}
                  type="button"
                  className={`highlight-color hl-${color}`}
                  aria-pressed={highlight.colorTag === color}
                  aria-describedby={textId}
                  // aria-disabled, not disabled, so the button pressed by keyboard keeps its focus.
                  aria-disabled={busy}
                  onClick={() => edits.onRecolour(color)}
                >
                  {copy.highlights.colors[color]}
                </button>
              ))}
            </div>
            <button type="button" className="remove-highlight" data-id={highlight.id} aria-describedby={textId} onClick={edits.onRemove}>
              {copy.highlights.remove}
            </button>
          </>
        )}
        <CopyMenu of={{ kind: 'highlight', id: highlight.id }} describedBy={textId} />
      </div>
    </li>
  );
}
