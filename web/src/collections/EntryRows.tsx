// The collection editor's rows (PLAN's S18d), as the app's `CollectionEntryRows` draws them: a section
// heading, its title edited in place, its chevron, Section defaults, its body depth, whose first choice says what it
// follows (S33c), and the section's menu; a document, a report of its identity and chips with Configure, at Selected
// passages the chip that says what it prints (S33d); a note block, its rich text
// edited in place; a frozen excerpt; an apparatus block; and an entry a newer build wrote, inert. Each
// row's menu, the web's way to the app's context menu, holds what the app's does, Move Up and Move
// Down among them, and the remove the app gives by a swipe or a trash button. A viewer of a team (S39c), whose rows have no
// actions, reads each: a heading's title as text with its chevron, and a document's row with its way to the document.
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { Link, useNavigate } from '@tanstack/react-router';
import { Component, lazy, type ReactNode, Suspense, useEffect, useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import {
  collectionPassagesQuery,
  type CollectionDetail,
  type CollectionEntry,
  type CollectionEntryKind,
  type EntryChanges,
  type PassagesChip,
} from '../api/collections';
import type { NoteRun } from '../api/types';
import { copy } from '../copy';
import { readsAs, runsText } from '../editor/runs';
import { MenuButton, type MenuEntry } from '../shell/MenuButton';
import { NotSaved } from '../shell/NotSaved';
import { handBack } from '../shell/focus';
import { whose } from '../shell/space';
import { keptIn, useSavedText, useSaver } from '../shell/useSaver';
import { ChosenSelect } from './chosen';
import { bodyDepthChoices, entryChips, passagesSignature, type EntryChip } from './collectionRules';
import { entryField } from './savedFields';

const RichTextEditor = lazy(() => import('../editor/RichTextEditor'));

/** What a row can do, each absent where the app's row offers nothing; a viewer of a team's rows have none of it. */
export interface RowActions {
  onMoveUp?: () => void;
  onMoveDown?: () => void;
  /**
   * The row's delete, which asks first where the row holds the reader's work: a note block passes the text its
   * editor holds and has not yet had answered, which the server's reading of the block does not hold yet.
   */
  onRemove?: (typed?: string) => void;
  /** The collection's version as the page holds it, which a row's typed change names while the row shows it (S38d). */
  version: number | undefined;
  onChange: (changes: EntryChanges, version?: number) => Promise<unknown>;
}

/**
 * The row's menu: what the row offers, then Move Up and Move Down, then its removes, the app's trash button's
 * words for the row's kind (Remove document, Delete note block, Remove excerpt, Remove block), its help the item's
 * tip, for any row but a heading, whose two deletes the app's section menu gives.
 */
function RowMenu({
  label,
  kind,
  actions,
  before = [],
  removes,
}: {
  label: string;
  kind: CollectionEntryKind;
  actions: RowActions;
  before?: MenuEntry[];
  removes?: MenuEntry[];
}) {
  // The app names a kind it does not know as a document (`.document, .unrecognized`); a heading's deletes are its
  // section menu's.
  const removing = kind === 'prose' || kind === 'excerpt' || kind === 'generated' ? kind : 'document';
  const remove = copy.collectionEditor.remove[removing];
  const removeHint = copy.collectionEditor.removeHelp[removing];
  const entries: MenuEntry[] = [...before];
  if (actions.onMoveUp || actions.onMoveDown) {
    if (entries.length > 0) entries.push({ kind: 'separator' });
    if (actions.onMoveUp) entries.push({ kind: 'item', label: copy.collectionEditor.moveUp, onSelect: actions.onMoveUp });
    if (actions.onMoveDown) entries.push({ kind: 'item', label: copy.collectionEditor.moveDown, onSelect: actions.onMoveDown });
  }
  const { onRemove } = actions;
  const last = removes ?? (onRemove ? [{ kind: 'item' as const, label: remove, hint: removeHint, onSelect: () => onRemove(), destructive: true }] : []);
  if (last.length > 0) {
    if (entries.length > 0) entries.push({ kind: 'separator' });
    entries.push(...last);
  }
  if (entries.length === 0) return null;
  return (
    <MenuButton className="row-menu" label={copy.collectionEditor.actions} accessibleLabel={`${copy.collectionEditor.actions}: ${label}`} entries={entries}>
      <span aria-hidden="true">⋯</span>
    </MenuButton>
  );
}

function chipText(chip: EntryChip): string {
  const words = copy.collectionEditor.chips;
  switch (chip.kind) {
    case 'bodyDepth':
      return words.bodyDepth[chip.depth] ?? chip.depth;
    case 'passages':
      return chip.chip;
    case 'notesOff':
      return words.notesOff;
    case 'notes':
      return words.notes(chip.count);
    case 'highlightsOff':
      return words.highlightsOff;
    case 'headnote':
      return words.headnote;
    case 'seeAlso':
      return words.seeAlso;
  }
}

/**
 * A document's chip at Selected passages (L46), the app's `EntryPassagesChip`: what the document prints once it is read,
 * until then what the entry offers, as if each of its passages printed, which the detail says; read as the sentence its
 * settings print. As the app's chip keeps its read while it reads again, it keeps the last read while the collection's
 * is read again, so a change to one row leaves the others' chips as they are; drawn afresh, as its row comes to the
 * depth, it starts from the offer.
 */
function PassagesChipText({ entry, offered, collection }: { entry: CollectionEntry; offered: PassagesChip; collection: CollectionDetail }) {
  const read = useQuery({ ...collectionPassagesQuery(collection.id, passagesSignature(collection)), placeholderData: keepPreviousData });
  const shown = read.data?.entries.find((item) => item.entryId === entry.id)?.passages ?? offered;
  return (
    <>
      <span aria-hidden="true">{shown.chip}</span>
      <span className="visually-hidden">{shown.sentence}</span>
    </>
  );
}

/**
 * A document's row, a report (`EntryRow`): its header or id, its volume line, the duplicate badge and the chips, with
 * Configure; its menu opens the document, and since S33f gives its settings to others (L47) where the collection offers it.
 */
export function DocumentRow({
  entry,
  collection,
  actions,
  onConfigure,
  onSameSettings,
}: {
  entry: CollectionEntry;
  collection: CollectionDetail;
  actions: RowActions | null;
  onConfigure: () => void;
  /** Same Settings for Others…, absent where the row offers none (`sameSettingsAction(for:)`). */
  onSameSettings?: () => void;
}) {
  const navigate = useNavigate();
  // The row's first line: a title of the author's, else the indexed header, else the raw id, with the volume's
  // heading under a title of the author's, as the app's row has it since FRUS-Explorer#2038.
  const override = entry.titleOverride?.trim() || undefined;
  const title = override ?? entry.header ?? entry.documentId;
  const line = [entry.header ? entry.documentId : undefined, entry.volumeTitle ?? entry.volumeId, entry.dateISO].filter(Boolean).join(' · ');
  const chips = entryChips(entry, collection);
  return (
    <div className="entry document-entry" role="group" aria-label={copy.collectionEditor.documentLabel(title)}>
      <div className="entry-body">
        <p className="entry-title">{title}</p>
        {override && entry.header && <p className="meta entry-heading">{entry.header}</p>}
        <p className="meta">{line}</p>
        {entry.isDuplicate && <p className="badge-line">{copy.collectionEditor.duplicate}</p>}
        {chips.length > 0 && (
          <ul className="chips entry-chips">
            {chips.map((chip) => (
              <li key={chip.kind} className="chip">
                {chip.kind === 'passages' ? <PassagesChipText entry={entry} offered={chip} collection={collection} /> : chipText(chip)}
              </li>
            ))}
          </ul>
        )}
      </div>
      {actions ? (
        <div className="entry-actions">
          <button type="button" className="configure" aria-label={`${copy.collectionEditor.configure}: ${title}`} title={copy.collectionEditor.configureHint} onClick={onConfigure}>
            {copy.collectionEditor.configure}
          </button>
          <RowMenu
            label={title}
            kind="document"
            actions={actions}
            before={[
              {
                kind: 'item',
                label: copy.collectionEditor.openDocument,
                onSelect: () =>
                  void navigate({ to: '/doc/$volumeId/$documentId', params: { volumeId: entry.volumeId, documentId: entry.documentId } }),
              },
              ...(onSameSettings ? [{ kind: 'item' as const, label: copy.collectionEditor.sameSettings, onSelect: onSameSettings }] : []),
            ]}
          />
        </div>
      ) : (
        // The one thing a viewer's row does, out of the menu that would hold it alone.
        <div className="entry-actions">
          <Link
            to="/doc/$volumeId/$documentId"
            params={{ volumeId: entry.volumeId, documentId: entry.documentId }}
            aria-label={`${copy.collectionEditor.openDocument}: ${title}`}
          >
            {copy.collectionEditor.openDocument}
          </Link>
        </div>
      )}
    </div>
  );
}

/** The mark that opens and closes a section, in its heading's row. */
function Chevron({ collapsed, onToggle }: { collapsed: boolean; onToggle: () => void }) {
  return (
    <button
      type="button"
      className="chevron"
      aria-expanded={!collapsed}
      aria-label={collapsed ? copy.collectionEditor.expandSection : copy.collectionEditor.collapseSection}
      onClick={onToggle}
    >
      <span aria-hidden="true">{collapsed ? '▸' : '▾'}</span>
    </button>
  );
}

/** A section heading's row as a viewer of a team reads it (S39c): its title, the body depth it sets, and the section opened and closed. */
export function HeadingReading({
  entry,
  collapsed,
  hiddenCount,
  onToggle,
}: {
  entry: CollectionEntry;
  collapsed: boolean;
  hiddenCount: number;
  onToggle: () => void;
}) {
  const text = entry.text ?? '';
  const title = text.trim() === '' ? copy.collectionEditor.untitledSection : text;
  const level = Math.min(Math.max(entry.depth, 1), 3);
  const body = entry.bodyDepthOverride;
  return (
    <div className={`entry heading-entry level-${level}`} role="group" aria-label={copy.collectionEditor.sectionLabel(title, level)}>
      <div className="heading-line">
        <Chevron collapsed={collapsed} onToggle={onToggle} />
        <span className="heading-mark" aria-hidden="true">
          #
        </span>
        <span className="heading-title">{title}</span>
        {collapsed && hiddenCount > 0 && <span className="hidden-count">{copy.collectionEditor.hidden(hiddenCount)}</span>}
      </div>
      {body && (
        <p className="meta">
          {copy.collectionSettings.bodyDepth}: {copy.collectionSettings.bodyDepths[body] ?? body}
        </p>
      )}
    </div>
  );
}

/** A section heading's row (`CollectionHeadingRow`). */
export function HeadingRow({
  entry,
  collection,
  actions,
  collapsed,
  hiddenCount,
  onToggle,
  onIndent,
  onOutdent,
  onDefaults,
  onDeleteSection,
  autoFocus,
}: {
  entry: CollectionEntry;
  collection: CollectionDetail;
  actions: RowActions;
  collapsed: boolean;
  hiddenCount: number;
  onToggle: () => void;
  onIndent: () => void;
  onOutdent: () => void;
  onDefaults: () => void;
  onDeleteSection: () => void;
  autoFocus: boolean;
}) {
  const field = useRef<HTMLInputElement>(null);
  const bodyId = useId();
  // Summary only, which the server offers only where a document of the collection has a summary stored.
  const summaryOnlyRefused = !collection.bodyDepths.includes('summaryOnly') && entry.bodyDepthOverride !== 'summaryOnly';
  const [focused, setFocused] = useState(false);
  const [bodyFailure, setBodyFailure] = useState<string | null>(null);
  const saved = useSavedText({
    called: entryField(collection, entry.id, 'text', copy.collectionEditor.headingPlaceholder),
    held: entry.text ?? '',
    version: actions.version,
    save: (text, read) => actions.onChange({ text }, read),
    focused,
  });
  useEffect(() => {
    if (autoFocus) field.current?.focus();
  }, [autoFocus]);
  const title = saved.text.trim() === '' ? copy.collectionEditor.headingPlaceholder : saved.text;
  const level = Math.min(Math.max(entry.depth, 1), 3);
  // Rename, the menu's, puts focus in the title once the menu has gone.
  function rename() {
    handBack(() => field.current);
  }
  return (
    // Its level, which the indent draws, is in its name: what comes after it, to the next section as high, is in it.
    <div className={`entry heading-entry level-${level}`} role="group" aria-label={copy.collectionEditor.sectionLabel(title, level)}>
      <div className="heading-line">
        <Chevron collapsed={collapsed} onToggle={onToggle} />
        <span className="heading-mark" aria-hidden="true">
          #
        </span>
        <input
          ref={field}
          type="text"
          className="heading-title"
          value={saved.text}
          data-unsaved={saved.unsaved}
          placeholder={copy.collectionEditor.headingPlaceholder}
          aria-label={copy.collectionEditor.headingPlaceholder}
          aria-describedby={saved.nowReads !== null ? `${bodyId}-now` : undefined}
          onFocus={() => setFocused(true)}
          onBlur={() => {
            setFocused(false);
            saved.leave();
          }}
          onChange={(event) => saved.type(event.target.value)}
        />
        {collapsed && hiddenCount > 0 && <span className="hidden-count">{copy.collectionEditor.hidden(hiddenCount)}</span>}
        <button type="button" className="configure" title={copy.collectionEditor.sectionDefaultsHelp} onClick={onDefaults}>
          {copy.collectionEditor.sectionDefaults}
        </button>
        <RowMenu
          label={title}
          kind="heading"
          actions={actions}
          before={[
            { kind: 'item', label: copy.collectionEditor.rename, onSelect: rename },
            { kind: 'item', label: copy.collectionEditor.sectionDefaultsMenu, onSelect: onDefaults },
            { kind: 'item', label: copy.collectionEditor.indent, onSelect: onIndent, disabled: !entry.canIndent },
            { kind: 'item', label: copy.collectionEditor.outdent, onSelect: onOutdent, disabled: !entry.canOutdent },
          ]}
          removes={[
            { kind: 'item', label: copy.collectionEditor.deleteHeadingOnly, onSelect: () => actions.onRemove?.(), destructive: true },
            { kind: 'item', label: copy.collectionEditor.deleteSection, onSelect: onDeleteSection, destructive: true },
          ]}
        />
      </div>
      <div className="section-body">
        <label htmlFor={bodyId}>{copy.collectionSettings.bodyDepth}</label>
        <ChosenSelect
          id={bodyId}
          value={entry.bodyDepthOverride ?? ''}
          aria-describedby={summaryOnlyRefused ? `${bodyId}-reason` : undefined}
          onChoose={(chosen) => {
            setBodyFailure(null);
            actions
              .onChange({ bodyDepthOverride: chosen === '' ? null : chosen })
              .catch((error: unknown) => setBodyFailure(errorMessage(error)));
          }}
        >
          {/* What it follows where it sets none (L44), "Follow the collection: Full document", the server's in the kit's words. */}
          <option value="">{entry.bodyDepthFollows}</option>
          {bodyDepthChoices(collection.bodyDepths, entry.bodyDepthOverride).map(({ depth, disabled }) => (
            <option key={depth} value={depth} disabled={disabled}>
              {copy.collectionSettings.bodyDepths[depth] ?? depth}
            </option>
          ))}
        </ChosenSelect>
        {/* Summary only, listed but not offered (S18f): the row is short, so its reason is the picker's description. */}
        {summaryOnlyRefused && (
          <span id={`${bodyId}-reason`} className="visually-hidden">
            {copy.collectionSettings.summaryOnlyUnavailable} {copy.collectionSettings.summaryOnlyReason}
          </span>
        )}
      </div>
      <NotSaved id={`${bodyId}-now`} failure={saved.failure ?? bodyFailure} nowReads={saved.nowReads} />
    </div>
  );
}

/** The editor's code, or, when it could not be loaded, nothing but its line. */
class EditorBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  override state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  override render() {
    return this.state.failed ? <p className="error">{copy.collectionEditor.proseFailed}</p> : this.props.children;
  }
}

/** A note block's row as a viewer of a team reads it (S39c), whole, since no editor opens on the rest of it. */
export function ProseReading({ entry }: { entry: CollectionEntry }) {
  const text = entry.text ?? '';
  const empty = text.trim() === '';
  return (
    <div className="entry prose-entry">
      <div className="entry-body">
        <p className={empty ? 'prose-text empty' : 'prose-text whole'}>{empty ? copy.collectionEditor.proseEmpty : text}</p>
      </div>
    </div>
  );
}

/** A note block's words with their formatting. */
interface ProseBody {
  text: string;
  runs: NoteRun[] | null;
}
const bodyOf = (entry: CollectionEntry): ProseBody => ({ text: entry.text ?? '', runs: entry.runs ?? null });

/**
 * A note block's row (`CollectionProseRow`): its text at rest, at most six lines, and its editor in place. What was typed in it
 * is its text until the block has it, though it was refused, and what the editor opens on again.
 */
export function ProseRow({
  entry,
  collection,
  actions,
  autoFocus,
}: {
  entry: CollectionEntry;
  collection: CollectionDetail;
  actions: RowActions;
  autoFocus: boolean;
}) {
  const called = entryField(collection, entry.id, 'text', copy.collectionEditor.proseLabel);
  // A block the formatting editor cannot show as its text reads is edited plain, as a note is.
  const [plain, setPlain] = useState<string | null>(null);
  const plainField = useRef<HTMLTextAreaElement>(null);
  const [editing, setEditing] = useState(autoFocus);
  // The block as its editor took it, which it shows until something is typed in it.
  const [opened, setOpened] = useState(entry);
  const edit = () => {
    setOpened(entry);
    setEditing(true);
  };
  // A note block just added opens its editor, as the app's opens in place.
  const [asked, setAsked] = useState(autoFocus);
  if (autoFocus !== asked) {
    setAsked(autoFocus);
    if (autoFocus) edit();
  }
  const editorId = useId();
  const editButton = useRef<HTMLButtonElement>(null);
  // What was typed last, over the block as the page then held it, until the page reads the block again; from the first, what was
  // typed before the row last went, if the block hasn't it yet.
  const [typed, setTyped] = useState<(ProseBody & { over: CollectionEntry }) | null>(() => {
    const kept = keptIn<ProseBody>(called);
    return kept ? { ...kept, over: entry } : null;
  });
  const reads = (body: ProseBody) => readsAs(body, bodyOf(entry));
  // The block has formatting that its editor can't show, and which came after what the editor shows.
  const formattingUnseen = entry.formattingKept && (typed !== null || (editing && !opened.formattingKept));
  // The editor takes the block's text as it opens: its saves name the version of the collection that last held it (S38d).
  const saver = useSaver(called, (body: ProseBody, read: number | undefined) => actions.onChange(body, read), {
    version: actions.version,
    held: bodyOf(entry),
    same: readsAs,
    shown: !formattingUnseen && reads(typed ?? bodyOf(editing ? opened : entry)),
    holds: (body) => !entry.formattingKept && reads(body),
  });
  if (typed !== null && !editing && !saver.pending && typed.over !== entry) setTyped(null);
  const save = (body: ProseBody) => {
    setTyped({ ...body, over: entry });
    saver.change(body);
  };
  const { onRemove } = actions;
  const rowActions: RowActions = {
    ...actions,
    // What is typed goes first, so the delete that may follow comes after it, and the question reads it.
    onRemove:
      onRemove &&
      (() => {
        const pending = saver.pending;
        saver.flush();
        onRemove(pending ? typed?.text : undefined);
      }),
  };
  const text = typed?.text ?? entry.text ?? '';
  const isPlain = plain !== null;
  useEffect(() => {
    if (isPlain) plainField.current?.focus();
  }, [isPlain]);
  const label = text.trim() === '' ? copy.collectionEditor.proseEmpty : text;
  return (
    <div className="entry prose-entry">
      {editing ? (
        <div className="prose-editor">
          {plain !== null ? (
            <>
              <p className="note">{copy.collectionEditor.proseUnreadable}</p>
              <textarea
                ref={plainField}
                id={editorId}
                className="note-body plain"
                aria-label={copy.collectionEditor.proseLabel}
                value={plain}
                data-unsaved={saver.pending}
                rows={6}
                // Typed plain, the formatting goes, as the note editor's plain field drops it.
                onChange={(event) => {
                  const value = event.target.value.replace(/\0/g, ' ');
                  setPlain(value);
                  save({ text: value, runs: null });
                }}
              />
            </>
          ) : (
            <>
              {entry.formattingKept && typed === null && <p className="note">{copy.collectionEditor.proseKept}</p>}
              <EditorBoundary>
                <Suspense fallback={<p role="status">{copy.collectionEditor.proseLoading}</p>}>
                  <RichTextEditor
                    id={editorId}
                    label={copy.collectionEditor.proseLabel}
                    runs={typed ? typed.runs : (entry.runs ?? null)}
                    text={text}
                    unsaved={saver.pending}
                    autoFocus
                    onChange={(runs) => save({ text: runsText(runs), runs })}
                    onDiscard={() => {
                      saver.flush();
                      // It says that they aren't saved, and stays with them until Done is pressed.
                      if (saver.inDoubt()) return;
                      setEditing(false);
                      handBack(() => editButton.current);
                    }}
                    onUnreadable={() => setPlain(text)}
                  />
                </Suspense>
              </EditorBoundary>
            </>
          )}
          <button
            type="button"
            onClick={() => {
              saver.submit();
              setEditing(false);
              setPlain(null);
              handBack(() => editButton.current);
            }}
          >
            {copy.collectionEditor.proseDone}
          </button>
        </div>
      ) : (
        <div className="entry-body">
          <p className={`prose-text${text.trim() === '' ? ' empty' : ''}`} data-unsaved={saver.pending && text.trim() !== ''}>
            {label}
          </p>
        </div>
      )}
      <div className="entry-actions">
        {!editing && (
          <button ref={editButton} type="button" aria-label={`${copy.collectionEditor.proseEdit}: ${copy.collectionEditor.proseLabel}`} onClick={edit}>
            {copy.collectionEditor.proseEdit}
          </button>
        )}
        <RowMenu label={copy.collectionEditor.proseLabel} kind="prose" actions={rowActions} />
      </div>
      <NotSaved id={`${editorId}-now`} failure={saver.failure} nowReads={saver.stale ? (entry.text ?? '') : null} />
    </div>
  );
}

/** A frozen excerpt's row (`CollectionExcerptRow`): its passage, its colour and its provenance. */
export function ExcerptRow({ entry, actions }: { entry: CollectionEntry; actions: RowActions | null }) {
  const text = entry.text ?? '';
  const provenance = [entry.documentId || undefined, entry.volumeTitle ?? (entry.volumeId || undefined)].filter(Boolean).join(' · ');
  const color = entry.excerptColorTag && ['yellow', 'green', 'blue', 'pink'].includes(entry.excerptColorTag) ? entry.excerptColorTag : null;
  return (
    <div className="entry excerpt-entry" aria-label={copy.collectionEditor.excerptLabel(entry.documentId, text)} role="group">
      <div className="entry-body">
        <blockquote className="excerpt-text">{text}</blockquote>
        <p className="meta">
          {color && <span className={`color-dot hl-${color}`} role="img" aria-label={copy.highlights.colors[color as 'yellow']} />}
          {provenance}
        </p>
      </div>
      {actions && (
        <div className="entry-actions">
          <RowMenu label={copy.collectionEditor.excerptLabel(entry.documentId, text.slice(0, 40))} kind="excerpt" actions={actions} />
        </div>
      )}
    </div>
  );
}

/**
 * An apparatus block's row (`CollectionGeneratedEntryRow`), with the documents a bibliography or chronology lists, what
 * the Note on the Text is written from (L58), and under the caption the block's line of coverage, where the collection's
 * volumes give it nothing or only part (L50).
 */
export function GeneratedRow({
  entry,
  collection,
  actions,
}: {
  entry: CollectionEntry;
  collection: CollectionDetail;
  actions: RowActions | null;
}) {
  const known = entry.generatedBlockType ? copy.collectionEditor.blocks[entry.generatedBlockType] : undefined;
  const title = known ?? copy.collectionEditor.generatedUnsupported;
  const counted =
    collection.takesHandAddedEntries && (entry.generatedBlockType === 'bibliography' || entry.generatedBlockType === 'chronology')
      ? `${copy.collectionEditor.generatedCount(collection.documentCount)} `
      : '';
  const caption = !known
    ? copy.collectionEditor.generatedUnsupportedDetail
    : entry.generatedBlockType === 'noteOnTheText'
      ? whose(copy.collectionEditor.generatedNoteCaption, copy.spaces.teams.generatedNoteCaption)
      : `${counted}${copy.collectionEditor.generatedCaption}`;
  const coverage = known ? collection.blockCoverage.find((line) => line.type === entry.generatedBlockType)?.line : undefined;
  return (
    <div className="entry generated-entry" role="group" aria-label={copy.collectionEditor.generatedLabel(title)}>
      <div className="entry-body">
        <p className="entry-title">{title}</p>
        <p className="meta">{caption}</p>
        {coverage && <p className="meta">{coverage}</p>}
      </div>
      {actions && (
        <div className="entry-actions">
          <RowMenu label={title} kind="generated" actions={actions} />
        </div>
      )}
    </div>
  );
}

/** An entry a newer build wrote (`UnrecognizedEntryRow`), which offers nothing. */
export function UnrecognizedRow() {
  return (
    <div className="entry unrecognized-entry">
      <div className="entry-body">
        <p className="entry-title">{copy.collectionEditor.unrecognizedTitle}</p>
        <p className="meta">{copy.collectionEditor.unrecognizedDetail}</p>
      </div>
    </div>
  );
}
