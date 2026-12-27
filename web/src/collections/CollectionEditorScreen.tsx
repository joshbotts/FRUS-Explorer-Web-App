// A collection's editor (PLAN's S18d), as the app's iPad editor lays it out: its name over the toolbar's
// Add menu, Sort by Date, Collection settings and Export…; Contents, the outline the kit derives, three
// deep, each row the app's, a collapsed heading hiding its section, with Add Documents… under it; and,
// since S18e, the live preview beside it, the collection as its HTML export renders it. Narrower than
// 900 px the two are the iPhone's Outline | Preview. A smart collection says what it is first and takes
// nothing by hand but its apparatus. A row that holds the reader's work asks before its delete, as the
// app's has since FRUS-Explorer#1941 (`requestDelete(at:)`), and any other goes at once. From PLAN's S30d the
// Add menu's Add to Archives Visit…, as the iPad's places it: the collection's reading list, its saved search's results
// for a smart one, else its documents and excerpts, resolved on the server, opens the plan picker over it with both
// halves on and the collection's name for a plan made from it; a search that cannot run says why. From PLAN's S33f a
// document's menu gives its settings to others of the collection (L47), where the app's does: in a collection that takes
// hand-added entries, with another document in it. A viewer of a team (S39c) reads the outline beside the preview, and
// exports the collection: nothing here adds, moves, sets or removes. From PLAN's S42b Sort by Date says what it did to the
// order, with Undo (`CollectionDateSortLine`, L173), under the toolbar it is chosen from, whichever pane is shown, and until
// the order it left changes.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { getRouteApi } from '@tanstack/react-router';
import { useEffect, useId, useRef, useState, useSyncExternalStore } from 'react';
import { errorMessage } from '../api/client';
import { pdfServiceQuery } from '../api/pdf';
import {
  addBlock,
  collectionGone,
  collectionQuery,
  deleteEntry,
  deleteSection,
  generatedBlockTypes,
  indentSection,
  removeEntriesFromBeforeLink,
  moveEntryBy,
  sortByDate,
  undoSortByDate,
  updateEntry,
  whenAnswered,
  type CollectionDetail,
  type CollectionEdit,
  type CollectionEntry,
  type DateSortOrders,
  type EntryHolding,
} from '../api/collections';
import type { EditorClient } from '../api/roles';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { handBack, noteFocus, restoreFocus, useKeptFocus } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { closeAtOnce, Modal } from '../shell/Modal';
import { MenuButton } from '../shell/MenuButton';
import { changedRecordOf } from '../shell/recordChanged';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { collectionSeeds } from '../api/visits';
import { AddToVisitFailure, PlanPicker, type PlanPickerRequest } from '../visits/PlanPicker';
import { AddDocuments } from './AddDocuments';
import { AddHighlights } from './AddHighlights';
import { CollectionExportSheet } from './CollectionExportSheet';
import { CollectionPreview } from './CollectionPreview';
import { CollectionSettings } from './CollectionSettings';
import {
  canMoveDown,
  contentsRows,
  dateSortStands,
  deletionHolding,
  earlierCaption,
  earlierTitle,
  entriesFromBeforeLink,
  rowName,
  moveDown,
  moveRequest,
  moveUp,
  outlineSteps,
  sortIsOffered,
  type ContentsRow,
} from './collectionRules';
import { EntryInspector } from './EntryInspector';
import { SameSettingsSheet } from './SameSettingsSheet';
import { SettingsReading } from './SettingsReading';
import {
  DocumentRow,
  ExcerptRow,
  GeneratedRow,
  HeadingReading,
  HeadingRow,
  ProseReading,
  ProseRow,
  type RowActions,
  UnrecognizedRow,
} from './EntryRows';

const route = getRouteApi('/collections/$collectionId');

/** Below the width the iPad's two columns need, the iPhone's one pane at a time, as the reader's rail goes. */
const narrowQuery = '(max-width: 899.98px)';

function subscribeToWidth(onChange: () => void): () => void {
  const list = window.matchMedia?.(narrowQuery);
  list?.addEventListener('change', onChange);
  return () => list?.removeEventListener('change', onChange);
}

export function CollectionEditorScreen() {
  const { collectionId } = route.useParams();
  const query = useQuery(collectionQuery(collectionId));
  // Asked as the editor opens, so that its export sheet knows at once whether to offer PDF (S25a).
  useQuery(pdfServiceQuery);
  const gone = collectionGone(query.error);
  const detail = query.data;
  const title = gone ? copy.collectionEditor.unavailableTitle : (detail?.listName ?? copy.collections.title);
  useDocumentTitle(title);
  useHeadingReady(!query.isPending);
  return (
    <section className="screen collection-editor">
      {/* Focused once it names the collection, not while it says Collections. */}
      <h1 tabIndex={-1} data-loading={query.isPending ? 'true' : undefined}>
        {title}
      </h1>
      {gone ? (
        <p>{whose(copy.collectionEditor.unavailableDetail, copy.spaces.teams.collectionUnavailable)}</p>
      ) : query.isError && !detail ? (
        // One that fails once the collection is here leaves it, with what is typed on it.
        <p className="error" role="alert">
          {errorMessage(query.error)}
        </p>
      ) : !detail ? (
        <p role="status">{copy.collectionEditor.loading}</p>
      ) : (
        // Made again for another collection, so no state of one names another's entries.
        <Editor key={detail.id} detail={detail} />
      )}
    </section>
  );
}

/** The last Sort by Date, while its line may be drawn (`CollectionDateSort`). */
interface DateSort {
  /** One more than the last's, so that the same words are said again for another sort. */
  serial: number;
  sentence: string;
  /** What its Undo sends, none where the documents were in date order already. */
  undo?: DateSortOrders;
  /** Every entry's id in the order it left. */
  order: string[];
  /** The version of the collection from which the order that stands decides whether the line does: the sort's own. */
  version: number;
}

function Editor({ detail }: { detail: CollectionDetail }) {
  const client = useQueryClient();
  const editor = useEditorClient();
  const [collapsed, setCollapsed] = useState<ReadonlySet<string>>(new Set());
  const [dialog, setDialog] = useState<null | 'settings' | 'documents' | 'highlights' | 'export'>(null);
  // Render All, kept while the editor is open, as the app's editor keeps it across its panes.
  const [renderAll, setRenderAll] = useState(false);
  const narrow = useSyncExternalStore(subscribeToWidth, () => window.matchMedia?.(narrowQuery).matches ?? false, () => false);
  const [pane, setPane] = useState<'outline' | 'preview'>('outline');
  const [inspecting, setInspecting] = useState<string | null>(null);
  // The document whose settings Same Settings for Others… gives, by its entry's id, while its sheet is open.
  const [sameSettings, setSameSettings] = useState<string | null>(null);
  const [deletingSection, setDeletingSection] = useState<CollectionEntry | null>(null);
  // A row's delete waiting on its question, by the entry's id, which a delete elsewhere does not move.
  const [deleting, setDeleting] = useState<{ entryId: string; holding: EntryHolding } | null>(null);
  const [removingEarlier, setRemovingEarlier] = useState(false);
  const removeEarlier = useRef<HTMLButtonElement>(null);
  const contentsHeading = useRef<HTMLHeadingElement>(null);
  const [focusEntry, setFocusEntry] = useState<string | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const [said, setSaid] = useState<string | null>(null);
  const list = useRef<HTMLOListElement>(null);
  const addMenu = useRef<HTMLDivElement>(null);
  // What opened the dialog showing, which focus goes back to when it closes: Modal leaves that to us.
  const opener = useRef<HTMLElement | null>(null);
  const contentsId = useId();
  const entries = detail.entries;
  const rows = contentsRows(detail, collapsed);
  const hand = detail.takesHandAddedEntries;
  const documents = entries.filter((entry) => entry.kind === 'document');
  const sortable = sortIsOffered(detail);
  const sortMenu = useRef<HTMLDivElement>(null);
  const sortLine = useRef<HTMLDivElement>(null);
  const [dateSort, setDateSort] = useState<DateSort | null>(null);
  // Its orders, which the next sort is sent with; gone with the line.
  const lastSort = useRef<DateSortOrders | undefined>(undefined);
  // The line is drawn while the order the sort left stands, and goes for good with the first change to it, so that a row
  // moved away and back does not bring it back (`CollectionDateSortFollow`). A copy of the collection from before the sort,
  // which the page may draw once more as its answer comes, says nothing of that order.
  const sortRead = dateSort !== null && (detail.version?.number ?? 0) >= dateSort.version;
  const sortStands = sortRead && dateSortStands(entries, dateSort.order);
  if (sortRead && !sortStands) setDateSort(null);
  const sorted = editor && sortStands ? dateSort : null;
  useEffect(() => {
    if (!dateSort) lastSort.current = undefined;
  }, [dateSort]);
  // Undo goes as it is pressed, or by itself once someone else's change of the order is read: the keyboard goes back to the menu.
  useKeptFocus(
    sortLine,
    () => null,
    () => sortMenu.current?.querySelector('button'),
  );
  const [planning, setPlanning] = useState<PlanPickerRequest | null>(null);
  const [addToVisitError, setAddToVisitError] = useState<string | null>(null);
  // Content or a saved search, the export sheet's own rule: excerpts carry real document provenance, and a smart
  // collection's membership comes from its search.
  const offersVisit =
    documents.length > 0 ||
    entries.some((entry) => entry.kind === 'excerpt' && entry.volumeId !== '' && entry.documentId !== '') ||
    detail.savedSearchId != null;

  /** `TripPacketSeed.resolve`, on the server, then the picker over the reading list; a search that cannot run, its alert. */
  async function addToVisit() {
    try {
      const seeds = await collectionSeeds(detail.id);
      setPlanning({
        documents: seeds.documents,
        includeSource: true,
        includeExternalRefs: true,
        basis: copy.visits.basisCollection(seeds.listName),
        suggestedName: seeds.suggestedName,
      });
    } catch (error) {
      setAddToVisitError(errorMessage(error));
    }
  }

  /**
   * A change the editor makes, its refusal said above the outline; one refused because the collection changed after the
   * page read it (S38d) says who changed it and when, and that the page, reading it again, shows it as it now stands.
   */
  async function run<T>(work: () => Promise<T>): Promise<T | undefined> {
    setFailure(null);
    try {
      return await work();
    } catch (error) {
      setFailure(changedRecordOf(error) ? `${errorMessage(error)} ${copy.recordChanged.shown}` : errorMessage(error));
      return undefined;
    }
  }

  const adds = useRef(0);

  /**
   * A row added, which takes the focus once it is drawn, the last of them where several are asked for, or is said to a
   * reader who has gone on while it was made, to a dialog perhaps, which is all that is read while it is open.
   */
  async function added(made: Promise<CollectionEdit>) {
    const mine = ++adds.current;
    const unmoved = noteFocus();
    const answer = await run(() => made);
    const id = answer?.entryIds[0];
    if (!id) return;
    const entry = answer.collection.entries.find((each) => each.id === id);
    if (mine === adds.current && unmoved()) setFocusEntry(id);
    else if (entry) announce(copy.said.added(rowName(entry)));
  }

  function openDialog(which: 'settings' | 'documents' | 'highlights' | 'export') {
    opener.current = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    setDialog(which);
  }

  function closeDialog() {
    setDialog(null);
    handBack(() => opener.current);
  }

  /** Says `text` in the live region, again when it is what it last said. */
  function say(text: string) {
    setSaid(null);
    requestAnimationFrame(() => setSaid(text));
  }

  /**
   * `sameSettingsAction(for:)`: Same Settings for Others… with `entry` as the source, or nothing where the row offers none:
   * a smart collection's documents take no settings of their own in an export, and with no other document there is
   * nothing to give them to.
   */
  function sameSettingsAction(entry: CollectionEntry): (() => void) | undefined {
    if (!hand || !documents.some((other) => other.id !== entry.id)) return undefined;
    return () => setSameSettings(entry.id);
  }

  /** The row's menu button. */
  function rowMenu(entryId: string) {
    return list.current?.querySelector<HTMLElement>(`li[data-id="${CSS.escape(entryId)}"] .row-menu > button`);
  }

  /**
   * Move Up or Move Down, worked out as it is sent, from the collection the moves before it left;
   * React places a moved row anew, which can take focus from its menu's button, so a focus the move
   * dropped goes back to it once the rows are drawn.
   */
  function move(editor: EditorClient, entryId: string, direction: 'up' | 'down') {
    const held = collapsed;
    void run(async () => {
      const answer = await moveEntryBy(editor, detail.id, (latest) => {
        const latestRows = contentsRows(latest, held);
        const at = latestRows.findIndex((row) => row.entry.id === entryId);
        if (at < 0) return null;
        const outline = direction === 'up' ? moveUp(latestRows, at, latest.entries.length) : moveDown(latestRows, latest.entries, at);
        return outline ? moveRequest(latest.entries, outline) : null;
      });
      restoreFocus(() => rowMenu(entryId));
      if (answer) {
        const moved = contentsRows(answer, held);
        say(copy.said.movedTo(moved.findIndex((row) => row.entry.id === entryId) + 1, moved.length));
      }
      return answer;
    });
  }

  /**
   * After a row goes, focus goes to the next row's menu, else the one before, else the Add menu; never the removed row's.
   * A reader still on the removed row goes on from it at once, and one who has gone on from it stays where they are.
   */
  function focusAfter(removedIds: readonly string[], pos: number) {
    const on = document.activeElement?.closest<HTMLElement>('li[data-id]')?.dataset.id;
    const give = on !== undefined && removedIds.includes(on) ? handBack : restoreFocus;
    give(() => {
      const menus = [...(list.current?.querySelectorAll<HTMLElement>('li[data-id] .row-menu > button') ?? [])].filter(
        (button) => !removedIds.includes(button.closest('li')?.dataset.id ?? ''),
      );
      return menus[pos] ?? menus[pos - 1] ?? addMenu.current?.querySelector('button');
    });
  }

  /** Where the row's menu sits among the rows' menus now, which focus goes on from once the row goes. */
  function menuPosition(entryId: string): number {
    const menus = [...(list.current?.querySelectorAll<HTMLElement>('li[data-id] .row-menu > button') ?? [])];
    return Math.max(0, menus.findIndex((button) => button.closest('li')?.dataset.id === entryId));
  }

  /** Deletes a row, with the headnote draft it owns; refused, the row stays, and its menu takes focus back. */
  async function remove(editor: EditorClient, entryId: string) {
    const pos = menuPosition(entryId);
    const entry = entries.find((each) => each.id === entryId);
    const answer = await run(() => deleteEntry(editor, detail.id, entryId));
    if (answer) {
      focusAfter([entryId], pos);
      if (entry) say(copy.said.removed(rowName(entry)));
    } else restoreFocus(() => rowMenu(entryId));
  }

  /** Sort by Date, with the line that says what it did to the order, and its Undo (`CollectionDateSort.apply`, L173). */
  async function sort(editor: EditorClient, scope: 'wholeCollection' | 'withinSections') {
    const answer = await run(() => sortByDate(editor, detail.id, scope, lastSort));
    if (!answer) return;
    setDateSort((last) => ({
      serial: (last?.serial ?? 0) + 1,
      sentence: answer.sentence,
      undo: answer.undo,
      order: answer.collection.entries.map((entry) => entry.id),
      version: answer.collection.version?.number ?? 0,
    }));
  }

  /**
   * Undo (`undoDateSort()`): the line and its button go at once, so that a second press, a double click's among them, sends
   * nothing. They come back where the server refuses it, once the page has read what the refusal says was changed, and only
   * over the order the sort left.
   */
  async function undoSort(editor: EditorClient, made: DateSort, undo: DateSortOrders) {
    setDateSort(null);
    // Pressed by a pointer in Safari, the button never had the focus, which is left nowhere.
    restoreFocus(() => sortMenu.current?.querySelector('button'));
    const undone = await run(async () => {
      try {
        return await undoSortByDate(editor, detail.id, undo, lastSort);
      } catch (error) {
        lastSort.current ??= undo;
        setDateSort((later) => later ?? { ...made, version: changedRecordOf(error)?.version.number ?? made.version });
        throw error;
      }
    });
    if (undone) say(copy.said.sortUndone);
  }

  /** Indent or Outdent: the level the heading is at now. */
  async function setLevel(editor: EditorClient, entryId: string, indent: boolean) {
    const answer = await run(() => indentSection(editor, detail.id, entryId, indent));
    const heading = answer?.entries.find((entry) => entry.id === entryId);
    if (heading) say(copy.said.atLevel(heading.depth));
  }

  /**
   * A row's delete, a heading's Delete Heading Only among them: at once, or after the row's question when it holds the
   * reader's work, as the app's `requestDelete(at:)`. Asked of the entry as the server holds it once every change
   * sent to the collection is answered, which says what it holds, and of the text a note block has not yet sent.
   */
  async function requestRemove(editor: EditorClient, entryId: string, typed?: string) {
    await whenAnswered(detail.id);
    const latest = client.getQueryData<CollectionDetail>(collectionQuery(detail.id).queryKey);
    const entry = latest?.entries.find((each) => each.id === entryId);
    if (!entry) return;
    const holding = deletionHolding(entry, typed);
    if (!holding) {
      await remove(editor, entryId);
      return;
    }
    // One question at a time, as the app's asks one, and none over a dialog opened while the answers came, whose
    // page would be inert under it: a second row that holds work stays, as the app's Edit leaves one, to be chosen again.
    if (document.querySelector('dialog[open]')) return;
    setDeleting((current) => current ?? { entryId, holding });
  }

  function actions(editor: EditorClient, row: ContentsRow, pos: number): RowActions {
    const unrecognized = row.entry.kind === 'unrecognized';
    const id = row.entry.id;
    return {
      onMoveUp: unrecognized || !moveUp(rows, pos, entries.length) ? undefined : () => move(editor, id, 'up'),
      onMoveDown: unrecognized || !canMoveDown(rows, entries, pos) ? undefined : () => move(editor, id, 'down'),
      onRemove: unrecognized ? undefined : (typed) => void requestRemove(editor, id, typed),
      version: detail.version?.number,
      onChange: (changes, version) => updateEntry(editor, detail.id, row.entry.id, changes, version),
    };
  }

  // A new entry a collapsed section hides asks nothing, so its row does not take focus when the
  // section is opened later.
  if (focusEntry && entries.some((entry) => entry.id === focusEntry) && !rows.some((row) => row.entry.id === focusEntry)) {
    setFocusEntry(null);
  }

  // Nor does one the narrow window's Preview hides with the whole outline: nothing there takes it.
  if (focusEntry && narrow && pane !== 'outline') setFocusEntry(null);

  // A new entry takes focus once it is drawn: a heading's title, a note block's editor.
  useEffect(() => {
    if (!focusEntry) return;
    const row = list.current?.querySelector<HTMLElement>(`li[data-id="${CSS.escape(focusEntry)}"]`);
    if (!row) return;
    // A heading's row and a note block's take it themselves; any other row's menu takes it.
    const kind = entries.find((entry) => entry.id === focusEntry)?.kind;
    if (kind !== 'heading' && kind !== 'prose') row.querySelector<HTMLElement>('.row-menu > button')?.focus();
    setFocusEntry(null);
  }, [focusEntry, entries]);

  /** Add's heading, note block and apparatus, which an editor's menu alone offers. */
  function add(block: Parameters<typeof addBlock>[2]) {
    if (editor) void added(addBlock(editor, detail.id, block));
  }

  const addEntries = [
    { kind: 'item' as const, label: copy.collectionEditor.addDocuments, onSelect: () => openDialog('documents'), disabled: !hand },
    { kind: 'separator' as const },
    {
      kind: 'item' as const,
      label: copy.collectionEditor.addHeading,
      onSelect: () => add({ kind: 'heading' }),
      disabled: !hand,
    },
    {
      kind: 'item' as const,
      label: copy.collectionEditor.addProse,
      onSelect: () => add({ kind: 'prose' }),
      disabled: !hand,
    },
    {
      kind: 'item' as const,
      label: copy.collectionEditor.addHighlights,
      onSelect: () => openDialog('highlights'),
      disabled: documents.length === 0 || !hand,
    },
    { kind: 'separator' as const },
    { kind: 'item' as const, label: copy.collectionEditor.addToVisit, onSelect: () => void addToVisit(), disabled: !offersVisit },
    {
      kind: 'group' as const,
      label: copy.collectionEditor.apparatus,
      items: generatedBlockTypes.map((type) => ({
        label: copy.collectionEditor.blocks[type]!,
        onSelect: () => add({ generatedBlockType: type }),
      })),
    },
  ];

  return (
    <>
      <div className="editor-toolbar">
        {editor && (
          <>
            <div ref={addMenu}>
              <MenuButton label={copy.collectionEditor.add} accessibleLabel={copy.collectionEditor.addLabel} entries={addEntries}>
                <span aria-hidden="true">+</span> {copy.collectionEditor.add}
              </MenuButton>
            </div>
            <div ref={sortMenu}>
              <MenuButton
                label={copy.collectionEditor.sortByDate}
                entries={[
                  {
                    kind: 'item',
                    label: copy.collectionEditor.sortWhole,
                    detail: copy.collectionEditor.sortWholeDetail,
                    disabled: !sortable,
                    onSelect: () => void sort(editor, 'wholeCollection'),
                  },
                  {
                    kind: 'item',
                    label: copy.collectionEditor.sortSections,
                    detail: copy.collectionEditor.sortSectionsDetail,
                    disabled: !sortable,
                    onSelect: () => void sort(editor, 'withinSections'),
                  },
                ]}
              />
            </div>
            <button type="button" onClick={() => openDialog('settings')}>
              {copy.collectionEditor.settings}
            </button>
          </>
        )}
        <button type="button" onClick={() => openDialog('export')}>
          {copy.collectionEditor.export}
        </button>
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <p className="visually-hidden" role="status">
        {said}
      </p>
      <div ref={sortLine} className="sort-line">
        {/* `CollectionDateSortLine`: a status region there before its words, so that each sort's line is said as it appears. */}
        <div role="status" className="change-line">
          {sorted && (
            <p key={sorted.serial} id={`${contentsId}-sorted`}>
              {sorted.sentence}
            </p>
          )}
        </div>
        {editor && sorted?.undo && (
          <button
            type="button"
            className="change-undo"
            aria-describedby={`${contentsId}-sorted`}
            onClick={() => void undoSort(editor, sorted, sorted.undo!)}
          >
            {copy.collectionSettings.undo}
          </button>
        )}
      </div>
      {narrow && (
        <fieldset className="pane-picker">
          <legend className="visually-hidden">{copy.collectionEditor.pane}</legend>
          {(['outline', 'preview'] as const).map((each) => (
            <label key={each}>
              <input type="radio" name={`${contentsId}-pane`} checked={each === pane} onChange={() => setPane(each)} />
              <span>{copy.collectionEditor[each]}</span>
            </label>
          ))}
        </fieldset>
      )}
      <div className="editor-panes">
        {(!narrow || pane === 'outline') && (
          <div className="editor-outline">
            <section className="contents" aria-labelledby={`${contentsId}-heading`}>
              <h2 ref={contentsHeading} id={`${contentsId}-heading`} tabIndex={-1}>
                {copy.collectionEditor.contents}
              </h2>
              {!hand && <p className="smart-sentence">{copy.collections.smartSentence}</p>}
              {entries.length === 0 && hand && (
                <p className="note">{editor ? copy.collectionEditor.empty : copy.spaces.viewer.emptyCollection}</p>
              )}
              {rows.length > 0 && (
                <ol ref={list} id={contentsId} className="contents-list" aria-labelledby={`${contentsId}-heading`}>
                  {rows.map((row, pos) => {
                    const entry = row.entry;
                    const toggle = () =>
                      setCollapsed((held) => {
                        const next = new Set(held);
                        if (next.has(entry.id)) next.delete(entry.id);
                        else next.add(entry.id);
                        return next;
                      });
                    const hiddenCount = entry.kind === 'heading' ? Math.max(0, (entry.sectionEnd ?? row.index + 1) - row.index - 1) : 0;
                    return (
                      <li key={entry.id} data-id={entry.id} className={`contents-row indent-${outlineSteps(row)} kind-${entry.kind}`}>
                        {entry.kind === 'document' ? (
                          <DocumentRow
                            entry={entry}
                            collection={detail}
                            actions={editor && actions(editor, row, pos)}
                            onConfigure={() => setInspecting(entry.id)}
                            onSameSettings={sameSettingsAction(entry)}
                          />
                        ) : entry.kind === 'heading' && editor === null ? (
                          <HeadingReading entry={entry} collapsed={collapsed.has(entry.id)} hiddenCount={hiddenCount} onToggle={toggle} />
                        ) : entry.kind === 'heading' && editor ? (
                          <HeadingRow
                            entry={entry}
                            collection={detail}
                            actions={actions(editor, row, pos)}
                            collapsed={collapsed.has(entry.id)}
                            hiddenCount={hiddenCount}
                            onToggle={toggle}
                            onIndent={() => void setLevel(editor, entry.id, true)}
                            onOutdent={() => void setLevel(editor, entry.id, false)}
                            onDefaults={() => setInspecting(entry.id)}
                            onDeleteSection={() => setDeletingSection(entry)}
                            autoFocus={focusEntry === entry.id}
                          />
                        ) : entry.kind === 'prose' ? (
                          editor ? (
                            <ProseRow entry={entry} actions={actions(editor, row, pos)} autoFocus={focusEntry === entry.id} />
                          ) : (
                            <ProseReading entry={entry} />
                          )
                        ) : entry.kind === 'excerpt' ? (
                          <ExcerptRow entry={entry} actions={editor && actions(editor, row, pos)} />
                        ) : entry.kind === 'generated' ? (
                          <GeneratedRow entry={entry} collection={detail} actions={editor && actions(editor, row, pos)} />
                        ) : (
                          <UnrecognizedRow />
                        )}
                      </li>
                    );
                  })}
                </ol>
              )}
              {entriesFromBeforeLink(detail).length > 0 && (
                // A smart collection's entries from before its link, apart, dimmed, with the button that removes them
                // once the reader confirms (`SmartCollectionEntriesFromBeforeLink`).
                <section className="earlier-entries" aria-labelledby={`${contentsId}-earlier`}>
                  <h3 id={`${contentsId}-earlier`}>{copy.collectionEditor.earlierHeading}</h3>
                  <ul aria-label={copy.collectionEditor.earlierLabel}>
                    {entriesFromBeforeLink(detail).map((entry) => (
                      <li key={entry.id} className={`earlier-row kind-${entry.kind}`}>
                        <span className="earlier-title">{earlierTitle(entry)}</span>
                        {earlierCaption(entry) && <span className="meta">{earlierCaption(entry)}</span>}
                      </li>
                    ))}
                  </ul>
                  {editor && (
                    <button ref={removeEarlier} type="button" className="destructive" onClick={() => setRemovingEarlier(true)}>
                      {copy.collectionEditor.earlierRemove}
                    </button>
                  )}
                </section>
              )}
            </section>
            {hand && editor && (
              <div className="add-documents">
                <button type="button" onClick={() => openDialog('documents')}>
                  {copy.collectionEditor.addDocuments}
                </button>
                <p className="note">{copy.collectionEditor.addDocumentsFooter}</p>
              </div>
            )}
            {!editor && <SettingsReading detail={detail} />}
          </div>
        )}
        {(!narrow || pane === 'preview') && (
          <CollectionPreview detail={detail} renderAll={renderAll} onRenderAll={() => setRenderAll(true)} />
        )}
      </div>
      {dialog === 'settings' && editor && <CollectionSettings editor={editor} detail={detail} onClose={closeDialog} />}
      {dialog === 'export' && <CollectionExportSheet detail={detail} onClose={closeDialog} />}
      {dialog === 'documents' && editor && (
        <AddDocuments
          editor={editor}
          detail={detail}
          onClose={(count) => {
            closeDialog();
            if (count) say(count === 1 ? copy.collectionEditor.addedOne : copy.collectionEditor.addedMany(count));
          }}
        />
      )}
      {dialog === 'highlights' && editor && (
        <AddHighlights
          editor={editor}
          detail={detail}
          onClose={(count) => {
            closeDialog();
            if (count) say(copy.said.passagesAdded(count));
          }}
        />
      )}
      {inspecting && editor && (
        <EntryInspector
          editor={editor}
          detail={detail}
          entryId={inspecting}
          onClose={() => {
            const id = inspecting;
            setInspecting(null);
            handBack(() => list.current?.querySelector<HTMLElement>(`li[data-id="${CSS.escape(id)}"] button.configure`));
          }}
        />
      )}
      {sameSettings && editor && (
        <SameSettingsSheet
          editor={editor}
          detail={detail}
          entryId={sameSettings}
          onClose={() => {
            const id = sameSettings;
            setSameSettings(null);
            handBack(() => rowMenu(id));
          }}
        />
      )}
      {removingEarlier && editor && (
        <RemoveEarlierEntries
          count={entriesFromBeforeLink(detail).length}
          onClose={async (confirmed) => {
            setRemovingEarlier(false);
            if (!confirmed) {
              handBack(() => removeEarlier.current);
              return;
            }
            const earlier = entriesFromBeforeLink(detail).length;
            const answer = await run(() => removeEntriesFromBeforeLink(editor, detail.id));
            // The group goes with them, and focus to Contents; refused, it stays, with its button.
            restoreFocus(() => (answer ? contentsHeading : removeEarlier).current);
            if (answer) say(copy.said.entriesRemoved(earlier));
          }}
        />
      )}
      {deletingSection && editor && (
        <DeleteSection
          count={Math.max(0, (deletingSection.sectionEnd ?? 0) - entries.findIndex((entry) => entry.id === deletingSection.id) - 1)}
          onClose={async (confirmed) => {
            const heading = deletingSection;
            setDeletingSection(null);
            if (!confirmed) {
              handBack(() => rowMenu(heading.id));
              return;
            }
            const at = rows.findIndex((row) => row.entry.id === heading.id);
            const start = entries.findIndex((entry) => entry.id === heading.id);
            const removed = entries.slice(start, heading.sectionEnd ?? start + 1).map((entry) => entry.id);
            const answer = await run(() => deleteSection(editor, detail.id, heading.id));
            // Refused, the heading stays, and its menu takes focus back.
            if (answer) {
              focusAfter(removed, at);
              say(copy.said.entriesRemoved(removed.length));
            } else restoreFocus(() => rowMenu(heading.id));
          }}
        />
      )}
      {deleting && editor && (
        <DeleteEntry
          holding={deleting.holding}
          onClose={async (confirmed) => {
            const { entryId } = deleting;
            setDeleting(null);
            // Kept, the row's menu takes focus back.
            if (!confirmed) handBack(() => rowMenu(entryId));
            else await remove(editor, entryId);
          }}
        />
      )}
      {planning && editor && (
        <PlanPicker
          editor={editor}
          request={planning}
          onClose={() => {
            setPlanning(null);
            handBack(() => addMenu.current?.querySelector<HTMLElement>('button'));
          }}
        />
      )}
      {addToVisitError !== null && (
        <AddToVisitFailure
          message={addToVisitError}
          onClose={() => {
            setAddToVisitError(null);
            handBack(() => addMenu.current?.querySelector<HTMLElement>('button'));
          }}
        />
      )}
    </>
  );
}

/** What a row's delete says it takes: the app's words, or a team's for a document, whose notes and highlights are every member's. */
const entryDeleteMessage: Record<EntryHolding, string> = {
  ...copy.collectionEditor.entryDeleteMessage,
  documentHeadnote: whose(copy.collectionEditor.entryDeleteMessage.documentHeadnote, copy.spaces.teams.entryDeleteHeadnote),
  documentSettings: whose(copy.collectionEditor.entryDeleteMessage.documentSettings, copy.spaces.teams.entryDeleteSettings),
};

/**
 * A row's question before its delete takes the reader's work, the app's `CollectionEntryDeletion` in the Delete Section
 * dialog's form: what the row holds names its title, its message and its action; Cancel first, as the web's questions
 * have it.
 */
function DeleteEntry({ holding, onClose }: { holding: EntryHolding; onClose: (confirmed: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={() => onClose(false)}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.collectionEditor.entryDeleteTitle[holding]}
      </h2>
      <p id={messageId}>{entryDeleteMessage[holding]}</p>
      <div className="dialog-actions">
        <button ref={cancel} type="button" onClick={() => onClose(false)}>
          {copy.collectionEditor.entryDeleteCancel}
        </button>
        <button type="button" className="destructive" onClick={() => closeAtOnce(() => onClose(true))}>
          {copy.collectionEditor.entryDeleteAction[holding]}
        </button>
      </div>
    </Modal>
  );
}

/** Remove These Entries' question, the app's `confirmationDialog`. */
function RemoveEarlierEntries({ count, onClose }: { count: number; onClose: (confirmed: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={() => onClose(false)}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.collectionEditor.earlierRemoveTitle}
      </h2>
      <p id={messageId}>{copy.collectionEditor.earlierRemoveMessage(count)}</p>
      <div className="dialog-actions">
        <button ref={cancel} type="button" onClick={() => onClose(false)}>
          {copy.collectionEditor.earlierRemoveCancel}
        </button>
        <button type="button" className="destructive" onClick={() => closeAtOnce(() => onClose(true))}>
          {copy.collectionEditor.earlierRemove}
        </button>
      </div>
    </Modal>
  );
}

/** The heading's Delete Section question, the app's. */
function DeleteSection({ count, onClose }: { count: number; onClose: (confirmed: boolean) => void }) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  return (
    <Modal
      className="confirm"
      role="alertdialog"
      labelledBy={headingId}
      describedBy={messageId}
      initial={cancel}
      onCancel={() => onClose(false)}
      onClose={() => {}}
    >
      <h2 id={headingId} tabIndex={-1}>
        {copy.collectionEditor.deleteSectionTitle}
      </h2>
      <p id={messageId}>{copy.collectionEditor.deleteSectionMessage(count)}</p>
      <div className="dialog-actions">
        <button ref={cancel} type="button" onClick={() => onClose(false)}>
          {copy.collectionEditor.deleteSectionCancel}
        </button>
        <button type="button" className="destructive" onClick={() => closeAtOnce(() => onClose(true))}>
          {copy.collectionEditor.deleteSectionAction}
        </button>
      </div>
    </Modal>
  );
}
