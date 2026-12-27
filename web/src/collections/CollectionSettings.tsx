// Collection settings (PLAN's S18d), the iPad editor's ⚙ sheet, in the app's order and words since L44
// (FRUS-Explorer#2058, PLAN's S33a and S33b): the name; Template, whose rows 1 · Documents and 2 · Apparatus each open
// their step under them, one at a time, as the Mac's popover opens a step in place, with the one tap under them that
// adds the blocks the template in force suggests; step 1's six templates, from S33f the templates the user saved
// (L47) with Save as Template…, and the seven settings a template sets, and
// See also, each with the count of the sections and documents that set it for themselves, which opens their list
// with Clear (S33c); step 2's shortcuts, contents list and word cloud, a tick for each of the nine blocks, and the three switches
// no shortcut sets; the note; the title page and introduction; Citations & wording; the page (S33e); and the Smart
// Collection rows. Each field saves as it is typed and each switch as it is turned, as the app's commits each field from
// its binding.
import { useQuery } from '@tanstack/react-query';
import { Component, Fragment, lazy, type ReactNode, Suspense, useEffect, useId, useRef, useState } from 'react';
import {
  applyApparatus,
  applyPreset,
  applyTemplate,
  type ApparatusChoice,
  type ApparatusUndo,
  type CascadingSetting,
  clearOwnSettings,
  type CollectionChanges,
  type CollectionDetail,
  documentBreaks,
  deleteTemplate,
  type DocumentFields,
  generatedBlockTypes,
  type GeneratedBlockType,
  linkSavedSearch,
  type Opening,
  openings,
  type PresetId,
  renameTemplate,
  restoreTemplate,
  type SavedTemplate,
  saveTemplate,
  tocStyles,
  undoApparatus,
  undoPreset,
  updateCollection,
} from '../api/collections';
import { errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import { type SavedSearch, savedSearchesQuery } from '../api/searchSets';
import type { CitationStyleName, NoteRun } from '../api/types';
import { projectsQuery } from '../api/userData';
import { useCopying } from '../copies/CopyMenu';
import { copy } from '../copy';
import { readsAs, runsText } from '../editor/runs';
import { MenuButton } from '../shell/MenuButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { NotSaved } from '../shell/NotSaved';
import { useActiveProjectId } from '../shell/ProjectPicker';
import { focusIsAt, handBack, noteFocus, restoreFocus, useKeptFocus } from '../shell/focus';
import { whose } from '../shell/space';
import type { FieldName } from '../shell/unsaved';
import { keptIn, sameTrimmed, useSavedText, useSaver } from '../shell/useSaver';
import { doneWith } from '../shell/whoseWords';
import { ChosenCheckbox, ChosenSelect } from './chosen';
import { bodyDepthChoices, printsASummary } from './collectionRules';
import { collectionField } from './savedFields';

const RichTextEditor = lazy(() => import('../editor/RichTextEditor'));

class EditorBoundary extends Component<{ children: ReactNode }, { failed: boolean }> {
  override state = { failed: false };

  static getDerivedStateFromError() {
    return { failed: true };
  }

  override render() {
    return this.state.failed ? <p className="error">{copy.collectionEditor.proseFailed}</p> : this.props.children;
  }
}

/**
 * A text field that saves as it is typed: what the server holds while it is not being typed in, and
 * each edit sent a moment after the typing stops, or when it is left, naming the version of the record its text was
 * read from (S38d).
 */
export function SavedText({
  called,
  label,
  value,
  version,
  placeholder,
  multiline = false,
  hideLabel = false,
  focusOnShow = false,
  same,
  onType,
  onSave,
}: {
  called: FieldName;
  label: string;
  value: string;
  /** The version of the record `value` is, as the page holds it. */
  version: number | undefined;
  placeholder?: string;
  multiline?: boolean;
  /** Whether the label is read rather than shown, as a field the app names by its prompt alone. */
  hideLabel?: boolean;
  /** Whether the field takes focus when it is first drawn, as one a button has just shown does. */
  focusOnShow?: boolean;
  /** Whether two texts are one to the record, where that isn't only the same text. */
  same?: (one: string, other: string) => boolean;
  /** Told each text as it is typed, before it is saved, for what the page shows by it at once. */
  onType?: (value: string) => void;
  onSave: (value: string, version: number | undefined) => Promise<unknown>;
}) {
  const id = useId();
  const field = useRef<HTMLInputElement & HTMLTextAreaElement>(null);
  useEffect(() => {
    if (focusOnShow) field.current?.focus();
  }, [focusOnShow]);
  const [focused, setFocused] = useState(false);
  const saved = useSavedText({ called, held: value, version, save: onSave, same, focused });
  const type = (words: string) => {
    onType?.(words);
    saved.type(words);
  };
  const shared = {
    ref: field,
    id,
    value: saved.text,
    placeholder,
    'data-unsaved': saved.unsaved,
    'aria-describedby': saved.nowReads !== null ? `${id}-now` : undefined,
    onFocus: () => setFocused(true),
    onBlur: () => {
      setFocused(false);
      saved.leave();
    },
  };
  return (
    <div className="field">
      <label htmlFor={id} className={hideLabel ? 'visually-hidden' : undefined}>
        {label}
      </label>
      {multiline ? (
        <textarea {...shared} rows={3} onChange={(event) => type(event.target.value)} />
      ) : (
        <input {...shared} type="text" onChange={(event) => type(event.target.value)} />
      )}
      <NotSaved id={`${id}-now`} failure={saved.failure} nowReads={saved.nowReads} />
    </div>
  );
}

/** A switch, as the note editor's Formatting is drawn, with the lines under it, each said with it. */
export function Switch({
  label,
  detail,
  checked,
  disabled,
  onChange,
}: {
  label: string;
  detail?: string | readonly string[];
  checked: boolean;
  disabled?: boolean;
  onChange: (on: boolean) => void;
}) {
  const detailId = useId();
  const lines = detail === undefined ? [] : typeof detail === 'string' ? [detail] : detail;
  return (
    <div className="switch-row">
      <label className="switch">
        <ChosenCheckbox
          role="switch"
          checked={checked}
          disabled={disabled}
          aria-describedby={lines.length > 0 ? lines.map((_, index) => `${detailId}-${index}`).join(' ') : undefined}
          onChoose={onChange}
        />{' '}
        {label}
      </label>
      {lines.map((line, index) => (
        <p key={line} id={`${detailId}-${index}`} className="note">
          {line}
        </p>
      ))}
    </div>
  );
}

/** The citation styles, in the kit's order (`CitationStyle.allCases`), as Settings ▸ Reading offers them. */
const citationStyles: CitationStyleName[] = ['historyAtState', 'chicago', 'turabian'];

export function CollectionSettings({ editor: client, detail, onClose }: { editor: EditorClient; detail: CollectionDetail; onClose: () => void }) {
  const headingId = useId();
  const introductionId = useId();
  const done = useRef<HTMLButtonElement>(null);
  const steps = useRef<HTMLElement>(null);
  const apparatusRow = useRef<HTMLButtonElement>(null);
  const offerButton = useRef<HTMLButtonElement>(null);
  const offerUndoButton = useRef<HTMLButtonElement>(null);
  const projects = useQuery(projectsQuery);
  const active = useActiveProjectId(projects.data);
  const project = projects.data?.items.find((item) => item.id === active);
  const words = copy.collectionSettings;
  // The note's field, once shown, stays while the sheet is open, though its text is cleared; and what was typed in it before the
  // sheet last closed, if the collection hasn't it yet, shows it.
  const noteField = collectionField(detail, 'note', words.noteLabel);
  const [noteShown, setNoteShown] = useState<'held' | 'added' | null>(() =>
    (detail.note ?? '') !== '' || keptIn(noteField) !== undefined ? 'held' : null,
  );
  // An introduction the formatting editor cannot show as its text reads is edited plain.
  const [plainIntroduction, setPlainIntroduction] = useState<string | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // What the introduction's editor shows, which takes the text once, as the sheet opens: what it opened with, or what has
  // been typed in it since, or was before the sheet last closed, if the collection hasn't that yet; its saves name the version
  // of the collection it was read from (S38d).
  const introductionField = collectionField(detail, 'introduction', words.introduction);
  const introductionHeld = { text: detail.introductionText ?? '', runs: detail.introductionRuns ?? null };
  const [introductionOpened] = useState({ ...introductionHeld, formattingKept: detail.introductionFormattingKept });
  const [introductionTyped, setIntroductionTyped] = useState<typeof introductionHeld | null>(
    () => keptIn<typeof introductionHeld>(introductionField) ?? null,
  );
  const introductionShown = introductionTyped ?? introductionHeld;
  const typeIntroduction = (body: typeof introductionHeld) => {
    setIntroductionTyped(body);
    introduction.change(body);
  };
  const introduction = useSaver(
    introductionField,
    (body: { text: string; runs: NoteRun[] | null }, version: number | undefined) =>
      updateCollection(client, detail.id, { introductionText: body.text, introductionRuns: body.runs }, version),
    {
      version: detail.version?.number,
      held: introductionHeld,
      same: readsAs,
      // Not once it has formatting that its editor can't show, and which came after what the editor shows.
      shown:
        !(detail.introductionFormattingKept && (introductionTyped !== null || !introductionOpened.formattingKept)) &&
        readsAs(introductionTyped ?? introductionOpened, introductionHeld),
      holds: (body) => !detail.introductionFormattingKept && readsAs(body, introductionHeld),
    },
  );
  // The step open under the rows, one at a time, as the Mac's popover opens a step in place; none, as the app's starts.
  const [openStep, setOpenStep] = useState<'documents' | 'apparatus' | null>(null);
  // The one tap's line of what it added, and its Undo, while the sheet is open (`offerUndo`).
  const [offerUndo, setOfferUndo] = useState<{ sentence: string; undo: ApparatusUndo } | null>(null);
  // Where the keyboard goes once the one tap, or its Undo, has drawn what takes the pressed control's place: the
  // tap's Undo; the tap again, once the answer that offers it again is drawn; or the step's row, where none is offered.
  // A place not drawn yet is waited for over one more drawing, the answer's, and then the row takes the keyboard, so
  // that where a change queued behind the answer leaves nothing to offer, no later offer takes the keyboard instead.
  const focusAfterOffer = useRef<{ to: 'undo' | 'offer' | 'row'; waited: boolean; unmoved: () => boolean } | null>(null);
  // Whether the row has the keyboard because the tap went by itself from under it, a press of it unanswered perhaps, not
  // because the reader went to the row.
  const rowStandsIn = useRef(false);

  useEffect(() => {
    const pending = focusAfterOffer.current;
    if (!pending) return;
    const place = { undo: offerUndoButton.current, offer: offerButton.current, row: apparatusRow.current }[pending.to];
    if (!place && !pending.waited) {
      pending.waited = true;
      return;
    }
    focusAfterOffer.current = null;
    // From the control pressed, or the row that stands in for it: a reader who has gone on while it was answered keeps
    // their place.
    const stoodIn = rowStandsIn.current && document.activeElement === apparatusRow.current;
    if (pending.unmoved() || stoodIn) (place ?? apparatusRow.current)?.focus();
  }, [offerUndo, detail]);

  // The one tap goes by itself too, where the answer to a word being saved brings in what another tab has made of the
  // collection, with nothing left to offer: the step's row has the keyboard then, until a tap pressed before that is
  // answered with its Undo (PLAN's S36c).
  useKeptFocus(
    steps,
    (element) => element === offerButton.current,
    (offered) => {
      if (!offered || focusAfterOffer.current) return null;
      rowStandsIn.current = true;
      return apparatusRow.current;
    },
  );

  /** The one tap (`CollectionApparatusSettings.offer`): the template's suggested blocks added, with the line it writes. */
  async function addOffered() {
    setFailure(null);
    rowStandsIn.current = false;
    const unmoved = noteFocus();
    try {
      const edit = await applyApparatus(client, detail.id, { offer: true });
      focusAfterOffer.current = { to: 'undo', waited: false, unmoved };
      setOfferUndo({ sentence: edit.sentence, undo: edit.undo });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function undoOffered(kept: { undo: ApparatusUndo }) {
    setFailure(null);
    rowStandsIn.current = false;
    const unmoved = noteFocus();
    try {
      const answer = await undoApparatus(client, detail.id, kept.undo);
      focusAfterOffer.current = { to: answer.apparatusOffer ? 'offer' : 'row', waited: false, unmoved };
      setOfferUndo(null);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  function close() {
    introduction.flush();
    onClose();
  }

  return (
    <Modal className="collection-settings" labelledBy={headingId} initial={done} onCancel={close} onClose={() => {}}>
      <div className="dialog-header">
        <h2 id={headingId} tabIndex={-1}>
          {words.title}
        </h2>
        <button ref={done} type="button" className="primary" onClick={() => doneWith(close)}>
          {words.done}
        </button>
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <section aria-labelledby={`${headingId}-name`}>
        <h3 id={`${headingId}-name`}>{words.nameHeader}</h3>
        <SavedText
          called={collectionField(detail, 'name', words.nameLabel)}
          label={words.nameLabel}
          hideLabel
          value={detail.name}
          version={detail.version?.number}
          placeholder={words.namePlaceholder}
          same={sameTrimmed}
          onSave={(name, version) => updateCollection(client, detail.id, { name }, version)}
        />
      </section>
      <section ref={steps} aria-labelledby={`${headingId}-steps`}>
        <h3 id={`${headingId}-steps`}>{words.stepsHeader}</h3>
        {/* `CollectionSettingsSteps`' rows: each its number and name over what it holds, named Step 1, Documents. */}
        <button
          type="button"
          className="step-row"
          aria-expanded={openStep === 'documents'}
          aria-label={words.stepName(1, words.documents)}
          aria-describedby={`${headingId}-documents-value`}
          onClick={() => setOpenStep((open) => (open === 'documents' ? null : 'documents'))}
        >
          <span className="step-title">{words.step(1, words.documents)}</span>
          <span id={`${headingId}-documents-value`} className="step-value">
            {detail.documentsSummary}
          </span>
        </button>
        <button
          ref={apparatusRow}
          type="button"
          className="step-row"
          aria-expanded={openStep === 'apparatus'}
          aria-label={words.stepName(2, words.apparatus)}
          aria-describedby={`${headingId}-apparatus-value`}
          onClick={() => setOpenStep((open) => (open === 'apparatus' ? null : 'apparatus'))}
        >
          <span className="step-title">{words.step(2, words.apparatus)}</span>
          <span id={`${headingId}-apparatus-value`} className="step-value">
            {detail.apparatusSummary}
          </span>
        </button>
        {/*
         * The one tap under the rows: its line and Undo once tapped, while the sheet is open, else the template's suggested
         * blocks to add, where the collection lacks any. A status region there before its words, so the line is said as it
         * appears.
         */}
        <div role="status" className="change-line">
          {offerUndo && <p>{offerUndo.sentence}</p>}
        </div>
        {offerUndo ? (
          <button ref={offerUndoButton} type="button" className="change-undo" onClick={() => void undoOffered(offerUndo)}>
            {words.undo}
          </button>
        ) : (
          detail.apparatusOffer && (
            <>
              <button
                ref={offerButton}
                type="button"
                className="apparatus-offer"
                aria-describedby={`${headingId}-offer-hint`}
                onClick={() => void addOffered()}
              >
                <span aria-hidden="true">+</span> {detail.apparatusOffer.label}
              </button>
              <p id={`${headingId}-offer-hint`} className="visually-hidden">
                {words.offerHint(words.presets[detail.apparatusOffer.template].name)}
              </p>
            </>
          )
        )}
        <p className="note">{words.stepsFooter}</p>
      </section>
      {openStep === 'documents' && (
        <DocumentsStep
          editor={client}
          detail={detail}
          onNext={() => {
            setOpenStep('apparatus');
            apparatusRow.current?.focus();
          }}
        />
      )}
      {openStep === 'apparatus' && <ApparatusStep editor={client} detail={detail} />}
      <section aria-labelledby={`${headingId}-note`}>
        <h3 id={`${headingId}-note`}>{words.noteHeader}</h3>
        {noteShown || (detail.note ?? '') !== '' ? (
          <SavedText
            called={noteField}
            label={words.noteLabel}
            hideLabel
            multiline
            focusOnShow={noteShown === 'added'}
            value={detail.note ?? ''}
            version={detail.version?.number}
            placeholder={words.notePlaceholder}
            same={sameTrimmed}
            onSave={(note, version) => updateCollection(client, detail.id, { note }, version)}
          />
        ) : (
          // Named by the words it shows; the app's longer name is its hint.
          <button type="button" title={words.addNoteLabel} onClick={() => setNoteShown('added')}>
            {words.addNote}
          </button>
        )}
      </section>
      <section aria-labelledby={`${headingId}-front`}>
        <h3 id={`${headingId}-front`}>{words.frontMatterHeader}</h3>
        <SavedText
          called={collectionField(detail, 'subtitle', words.subtitleLabel)}
          label={words.subtitleLabel}
          hideLabel
          value={detail.subtitle ?? ''}
          version={detail.version?.number}
          placeholder={words.subtitlePlaceholder}
          same={sameTrimmed}
          onSave={(subtitle, version) => updateCollection(client, detail.id, { subtitle }, version)}
        />
        {/* The project's name as a suggestion only, never saved unless typed. */}
        <SavedText
          called={collectionField(detail, 'authorLine', words.authorLabel)}
          label={words.authorLabel}
          hideLabel
          value={detail.authorLine ?? ''}
          version={detail.version?.number}
          placeholder={project && project.name !== '' ? project.name : words.authorPlaceholder}
          same={sameTrimmed}
          onSave={(authorLine, version) => updateCollection(client, detail.id, { authorLine }, version)}
        />
        <div className="field">
          <p id={introductionId} className="field-label">
            {words.introduction}
          </p>
          {plainIntroduction !== null ? (
            <>
              <p className="note">{words.introductionUnreadable}</p>
              <textarea
                id={`${introductionId}-text`}
                className="note-body plain"
                aria-label={words.introduction}
                value={plainIntroduction}
                data-unsaved={introduction.pending}
                rows={5}
                // Typed plain, the formatting goes, as the note editor's plain field drops it.
                onChange={(event) => {
                  const value = event.target.value.replace(/\0/g, ' ');
                  setPlainIntroduction(value);
                  typeIntroduction({ text: value, runs: null });
                }}
              />
            </>
          ) : (
            <>
              {detail.introductionFormattingKept && <p className="note">{words.introductionKept}</p>}
              <EditorBoundary>
                <Suspense fallback={<p role="status">{words.introductionLoading}</p>}>
                  <RichTextEditor
                    id={`${introductionId}-text`}
                    label={words.introduction}
                    runs={introductionShown.runs}
                    text={introductionShown.text}
                    unsaved={introduction.pending}
                    autoFocus={false}
                    onChange={(runs) => typeIntroduction({ text: runsText(runs), runs })}
                    onDiscard={close}
                    onUnreadable={() => setPlainIntroduction(introductionShown.text)}
                  />
                </Suspense>
              </EditorBoundary>
            </>
          )}
          <NotSaved id={`${introductionId}-now`} failure={introduction.failure} nowReads={introduction.stale ? introductionHeld.text : null} />
        </div>
        {/* L44 (decision 170): the colophon, the project stamp and the query log are step 2's, under its blocks. */}
        <p className="note">{words.frontMatterFooter}</p>
      </section>
      <CitationsRows editor={client} detail={detail} />
      <PageRows editor={client} detail={detail} />
      <SmartCollectionRows editor={client} detail={detail} />
    </Modal>
  );
}

/** What a template needs to print as its name says, where it needs anything (`CollectionPreset.needs`). */
function needs(id: PresetId): string | undefined {
  const template = copy.collectionSettings.presets[id];
  return 'needs' in template ? template.needs : undefined;
}

/** A template's card as the app's reads it: Active while it is in force, else what it prints and what it needs. */
function templateValue(id: PresetId, active: boolean): string {
  const words = copy.collectionSettings;
  const template = words.presets[id];
  return active ? words.presetActive : [template.subtitle, needs(id)].filter(Boolean).join('. ');
}

/**
 * The cards two to a row, as the app's grid draws them on the Mac and the iPad (`templateRows`, `columns`), the last row
 * short where they do not pair.
 */
function templateRows<T>(templates: T[]): T[][] {
  const rows: T[][] = [];
  for (let start = 0; start < templates.length; start += 2) rows.push(templates.slice(start, start + 2));
  return rows;
}

/** Where Your Templates sends the keyboard after a change: a saved card's menu, Save as Template…, or the line's Undo. */
type FocusTarget = { menu: string } | 'save' | 'undo';

/** A template chosen in step 1 (`CollectionDocumentsStep.Choice`): its card, the kit's line, and the fields before it. */
interface Choice {
  /** The card: one of the six's id, or a saved template's. */
  card: string;
  /** Whether the card is a saved template's (`ChosenTemplate.saved`, L47), whose line goes under Your Templates' rows. */
  saved: boolean;
  sentence: string;
  before: DocumentFields;
}

/**
 * Your Templates (`CollectionDocumentsStep.savedTemplatesSection`, L47, FRUS-Explorer#2092): a card for each template the
 * user saved, two to a row as the six are, in the kit's order, chosen as one of the six is, with a menu of Rename… and
 * Delete Template, the web's way to the app's context menu; Save as Template…, which opens the name field in its place,
 * or where a template has these seven already, the kit's line under it, which the button is described by; and the line a
 * save or a delete writes, with Undo, while the step is open: a save's Undo deletes the template, and a delete's saves it
 * again under its id, its name and its seven. A rename says nothing, as the app's. A delete changes no collection, since
 * a collection never records which template set it.
 */
function YourTemplates({
  editor: client,
  detail,
  stepId,
  choice,
  cardRef,
  onChoose,
  onUndoChoice,
  onDeleted,
}: {
  editor: EditorClient;
  detail: CollectionDetail;
  stepId: string;
  /** The step's last choice, where a saved template made it: its line goes under that card's row. */
  choice: Choice | null;
  cardRef: (id: string, card: HTMLButtonElement | null) => void;
  onChoose: (template: SavedTemplate) => void;
  onUndoChoice: (choice: Choice) => void;
  /** A template deleted here, whose choice's line goes with it, as the app's `lastChoice` does. */
  onDeleted: (id: string) => void;
}) {
  const fieldId = useId();
  const words = copy.collectionSettings;
  const saveButton = useRef<HTMLButtonElement>(null);
  const changeUndo = useRef<HTMLButtonElement>(null);
  const menus = useRef(new Map<string, HTMLDivElement>());
  // What the name field is for (`NameEditor`): a new template of the collection's seven, or a saved one's new name.
  const [editor, setEditor] = useState<{ kind: 'new' } | { kind: 'rename'; id: string; name: string } | null>(null);
  const [draft, setDraft] = useState('');
  // The last save or delete while the step is open (`TemplateChange`): its line, its Undo, and where Undo leaves the keyboard.
  const [change, setChange] = useState<{ sentence: string; undo: () => Promise<unknown>; then: FocusTarget } | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const [busy, setBusy] = useState(false);
  const saved = detail.savedTemplates;
  const rows = templateRows(saved);
  // The row whose card made the step's last choice, as the six's: the last row's where that card is gone.
  const chosenRow = choice === null ? -1 : rows.findIndex((row) => row.some((template) => template.id === choice.card));
  const lineRow = choice === null ? -1 : chosenRow === -1 ? rows.length - 1 : chosenRow;
  // `CollectionSavedTemplates.validName`: the text trimmed, which neither Save nor Rename writes empty.
  const name = draft.trim();
  const refusal = detail.saveRefusal ?? null;

  /** Runs one change to the templates at a time, saying a refusal in the step. */
  async function run(work: () => Promise<void>) {
    if (busy) return;
    setBusy(true);
    setFailure(null);
    try {
      await work();
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setBusy(false);
    }
  }

  // Where the keyboard goes once the step is drawn again, since what it goes to may be drawn only once the collection
  // is read again after a change: a saved card's menu, Save as Template…, or the line's Undo. A reader who has gone on
  // meanwhile keeps their place.
  const focusNext = useRef<{ to: FocusTarget; unmoved: () => boolean } | null>(null);
  useEffect(() => {
    const next = focusNext.current;
    if (next === null) return;
    const { to, unmoved } = next;
    const target =
      to === 'save' ? saveButton.current : to === 'undo' ? changeUndo.current : (menus.current.get(to.menu)?.querySelector('button') ?? null);
    if (target) {
      focusNext.current = null;
      if (unmoved()) target.focus();
    }
  });

  /** The name's field goes, unless it has been opened since for another: an answer closes the one it was asked from. */
  function closeEditor(unmoved = noteFocus()) {
    const open = editor;
    setEditor((held) => (held === open ? null : held));
    focusNext.current = { to: open?.kind === 'rename' ? { menu: open.id } : 'save', unmoved };
  }

  /** `commitName(_:)`: a new template of the collection's seven, said with Undo, or a saved one renamed. */
  async function commit() {
    if (!editor || name === '') return;
    const unmoved = noteFocus();
    await run(async () => {
      if (editor.kind === 'new') {
        const answer = await saveTemplate(client, detail.id, name);
        const id = answer.template.id;
        setChange({ sentence: answer.sentence, undo: () => deleteTemplate(client, detail.id, id), then: 'save' });
      } else {
        await renameTemplate(client, detail.id, editor.id, name);
      }
      closeEditor(unmoved);
    });
  }

  /** `delete(_:)`: the template deleted, said with Undo, which saves it again under its id, its name and its seven. */
  async function remove(template: SavedTemplate) {
    const unmoved = noteFocus();
    await run(async () => {
      const answer = await deleteTemplate(client, detail.id, template.id);
      onDeleted(template.id);
      setEditor((held) => (held?.kind === 'rename' && held.id === template.id ? null : held));
      setChange({
        sentence: answer.sentence,
        undo: () => restoreTemplate(client, detail.id, template.id, answer.restore),
        then: { menu: template.id },
      });
      // The card and its menu go, so the keyboard goes to the line's Undo, which brings them back.
      focusNext.current = { to: 'undo', unmoved };
    });
  }

  async function undoChange() {
    if (!change) return;
    const held = change;
    const unmoved = noteFocus();
    await run(async () => {
      await held.undo();
      setChange(null);
      focusNext.current = { to: held.then, unmoved };
    });
  }

  function beginRename(template: SavedTemplate) {
    setDraft(template.name);
    setEditor({ kind: 'rename', id: template.id, name: template.name });
  }

  const choiceLine = (line: Choice | null) => (
    <>
      <div role="status" className="change-line">
        {line && <p>{line.sentence}</p>}
      </div>
      {line && (
        <button type="button" className="change-undo" onClick={() => onUndoChoice(line)}>
          {words.undo}
        </button>
      )}
    </>
  );

  return (
    <section aria-labelledby={`${stepId}-saved`}>
      <h3 id={`${stepId}-saved`}>{whose(words.savedTemplatesHeader, copy.spaces.teams.templates)}</h3>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="preset-grid">
        {rows.map((row, index) => (
          <Fragment key={row.map((template) => template.id).join(' ')}>
            <div className="preset-row">
              {row.map((template) => (
                <div key={template.id} className="saved-template">
                  <button
                    ref={(card) => cardRef(template.id, card)}
                    type="button"
                    className={`preset-card${template.active ? ' active' : ''}`}
                    aria-pressed={template.active}
                    aria-labelledby={`${stepId}-${template.id}`}
                    aria-describedby={`${stepId}-${template.id}-value ${stepId}-hint`}
                    onClick={() => onChoose(template)}
                  >
                    <span id={`${stepId}-${template.id}`} className="preset-name">
                      {template.name}
                    </span>
                    <span className="preset-subtitle">{template.line}</span>
                    <span id={`${stepId}-${template.id}-value`} className="visually-hidden">
                      {template.active ? words.presetActive : template.line}
                    </span>
                  </button>
                  <div
                    ref={(menu) => {
                      if (menu) menus.current.set(template.id, menu);
                      else menus.current.delete(template.id);
                    }}
                    className="template-menu"
                  >
                    <TemplateMenu template={template} onRename={() => beginRename(template)} onDelete={() => void remove(template)} />
                  </div>
                </div>
              ))}
            </div>
            {choiceLine(index === lineRow ? choice : null)}
          </Fragment>
        ))}
        {/* A saved template's choice whose card went elsewhere with every other: its line, and its Undo, stay. */}
        {rows.length === 0 && choice && choiceLine(choice)}
      </div>
      {editor ? (
        <div key={editor.kind === 'new' ? 'new' : editor.id} className="template-name">
          <label htmlFor={`${fieldId}-name`}>{editor.kind === 'new' ? words.templateNameNew : words.templateNameRename(editor.name)}</label>
          <input
            id={`${fieldId}-name`}
            type="text"
            autoComplete="off"
            value={draft}
            placeholder={words.templateNamePrompt}
            // The field opens where its button was, and takes the keyboard's focus as the app's does as it appears.
            autoFocus
            onChange={(event) => setDraft(event.target.value)}
            onKeyDown={(event) => {
              if (event.key === 'Enter' && !event.nativeEvent.isComposing) {
                event.preventDefault();
                void commit();
              } else if (event.key === 'Escape' && !event.nativeEvent.isComposing) {
                // The field's Cancel, not the sheet's.
                event.preventDefault();
                event.stopPropagation();
                closeEditor();
              }
            }}
          />
          <div className="template-name-actions">
            <button type="button" onClick={() => closeEditor()}>
              {words.templateNameCancel}
            </button>
            {/* aria-disabled, not disabled, so the button keeps its focus while the name is written. */}
            <button type="button" aria-disabled={name === '' || busy} onClick={() => void commit()}>
              {editor.kind === 'new' ? words.templateNameSave : words.templateNameRenameButton}
            </button>
          </div>
        </div>
      ) : (
        <>
          {/* aria-disabled where a template has these seven already, so that the keyboard still reaches it and its reason. */}
          <button
            ref={saveButton}
            type="button"
            className="save-template"
            aria-disabled={refusal !== null || busy}
            aria-describedby={`${fieldId}-save`}
            onClick={() => {
              if (refusal !== null || busy) return;
              setDraft('');
              setEditor({ kind: 'new' });
            }}
          >
            {words.saveTemplate}
          </button>
          {refusal !== null ? (
            <p id={`${fieldId}-save`} className="note">
              {refusal}
            </p>
          ) : (
            <span id={`${fieldId}-save`} className="visually-hidden">
              {words.saveTemplateHint}
            </span>
          )}
        </>
      )}
      <div role="status" className="change-line">
        {change && <p>{change.sentence}</p>}
      </div>
      {change && (
        <button ref={changeUndo} type="button" className="change-undo" onClick={() => void undoChange()}>
          {words.undo}
        </button>
      )}
      <p className="note">{words.savedTemplatesFooter}</p>
    </section>
  );
}

/** A template's menu on its card: renamed or deleted, or copied to another of the reader's spaces or to a teammate (S39b). */
function TemplateMenu({ template, onRename, onDelete }: { template: SavedTemplate; onRename: () => void; onDelete: () => void }) {
  const words = copy.collectionSettings;
  const copies = useCopying({ kind: 'collectionTemplate', id: template.id, name: template.name });
  return (
    <>
      <MenuButton
        className="row-menu"
        label={copy.collectionEditor.actions}
        accessibleLabel={`${copy.collectionEditor.actions}: ${template.name}`}
        entries={[
          { kind: 'item', label: words.templateRename, onSelect: onRename },
          ...copies.entries,
          { kind: 'item', label: words.templateDelete, onSelect: onDelete, destructive: true },
        ]}
      >
        <span aria-hidden="true">⋯</span>
      </MenuButton>
      {copies.dialog}
    </>
  );
}

/**
 * Step 1, Documents (`CollectionDocumentsStep`, L44): the six templates, a card each, the one in force drawn chosen, and
 * since S33f Your Templates under them (L47), and the seven settings a template sets, with the summary prompt and See
 * also, which no template sets. A card, one of the six or a saved one, writes its seven and nothing else, and a line under
 * its row says what changed, with Undo, which writes the fields back as they were, while the step is open; where no
 * template is in force, a line under the six names what differs.
 * Under each setting some sections or documents set for themselves, their count, which opens their list in place, one
 * list at a time (`ownCount(_:)`, S33c). It ends with Next: Apparatus, which opens step 2 in its place.
 */
function DocumentsStep({ editor: client, detail, onNext }: { editor: EditorClient; detail: CollectionDetail; onNext: () => void }) {
  const stepId = useId();
  const openingId = useId();
  const depthId = useId();
  const promptId = useId();
  const words = copy.collectionSettings;
  // Every card, one of the six's by its id and a saved template's by its own, which no preset's id can be.
  const cards = useRef(new Map<string, HTMLButtonElement>());
  // The one list of the rows that set their own open under its setting (`openOwnList`).
  const [openOwn, setOpenOwn] = useState<CascadingSetting | null>(null);
  const own = (setting: CascadingSetting, name: string) => (
    <OwnCount
      editor={client}
      detail={detail}
      setting={setting}
      name={name}
      open={openOwn === setting}
      onToggle={() => setOpenOwn((open) => (open === setting ? null : setting))}
    />
  );
  // The last template chosen while the step is open, one of the six or a saved one (`ChosenTemplate`, L47), by its card,
  // the kit's line of what it changed, and the fields before it.
  const [lastChoice, setLastChoice] = useState<Choice | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // Summary only, which the server offers only where a document has a summary stored, and the collection does not hold.
  const summaryOnlyRefused = !detail.bodyDepths.includes('summaryOnly') && detail.defaultBodyDepth !== 'summaryOnly';
  const summaries = printsASummary(detail);
  // The prompt chosen here is one this server lacks (L174). Without an item for it the menu would read as if none were.
  const promptGone = detail.summaryPromptId !== undefined && !detail.prompts.some((held) => held.id === detail.summaryPromptId);
  // `.disabled(!bodyDepth.wrappedValue.printsText)`: by the depth shown, which a change sets at once (L46).
  const bodyPrintsText = !detail.bodyDepthsWithoutText.includes(detail.defaultBodyDepth);
  const rows = templateRows(detail.presets);
  // The row whose card made the last choice, under which its line goes: the last row's, where that card is no longer
  // offered, so that its Undo stays. A saved template's line goes under Your Templates' rows.
  const presetChoice = lastChoice?.saved === false ? lastChoice : null;
  const chosenRow = presetChoice === null ? -1 : rows.findIndex((row) => row.some((offered) => offered.id === presetChoice.card));
  const lineRow = presetChoice === null ? -1 : chosenRow === -1 ? rows.length - 1 : chosenRow;

  async function change(changes: CollectionChanges) {
    setFailure(null);
    try {
      await updateCollection(client, detail.id, changes);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function choose(preset: PresetId) {
    setFailure(null);
    try {
      const choice = await applyPreset(client, detail.id, preset);
      setLastChoice({ card: preset, saved: false, sentence: choice.sentence, before: choice.before });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  /** A saved template's card (L47): its seven written as one of the six's are. */
  async function chooseSaved(template: SavedTemplate) {
    setFailure(null);
    try {
      const choice = await applyTemplate(client, detail.id, template.id);
      setLastChoice({ card: template.id, saved: true, sentence: choice.sentence, before: choice.before });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function undo(choice: Choice) {
    setFailure(null);
    const unmoved = noteFocus();
    try {
      await undoPreset(client, detail.id, choice.before);
      setLastChoice(null);
      // The line and its Undo go, so the keyboard goes back to the card that made the change, unless the reader has gone on.
      if (unmoved()) cards.current.get(choice.card)?.focus();
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  function cardRef(id: string, card: HTMLButtonElement | null) {
    if (card) cards.current.set(id, card);
    else cards.current.delete(id);
  }

  return (
    <>
      <section aria-labelledby={`${stepId}-templates`}>
        <h3 id={`${stepId}-templates`}>{words.templatesHeader}</h3>
        <p id={`${stepId}-hint`} className="visually-hidden">
          {words.templateHint}
        </p>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="preset-grid">
          {rows.map((row, index) => {
            const line = index === lineRow ? lastChoice : null;
            return (
              <Fragment key={row.map((offered) => offered.id).join(' ')}>
                <div className="preset-row">
                  {row.map((offered) => {
                    const template = words.presets[offered.id];
                    return (
                      <button
                        key={offered.id}
                        ref={(card) => cardRef(offered.id, card)}
                        type="button"
                        className={`preset-card${offered.active ? ' active' : ''}`}
                        aria-pressed={offered.active}
                        aria-labelledby={`${stepId}-${offered.id}`}
                        aria-describedby={`${stepId}-${offered.id}-value ${stepId}-hint`}
                        onClick={() => void choose(offered.id)}
                      >
                        <span id={`${stepId}-${offered.id}`} className="preset-name">
                          {template.name}
                        </span>
                        <span className="preset-subtitle">{template.subtitle}</span>
                        {needs(offered.id) && <span className="preset-needs">{needs(offered.id)}</span>}
                        <span id={`${stepId}-${offered.id}-value`} className="visually-hidden">
                          {templateValue(offered.id, offered.active)}
                        </span>
                      </button>
                    );
                  })}
                </div>
                {/*
                 * `CollectionChangeLine`, under the row of the card that made the choice, as the app's: a status region under
                 * each row, there before its words, so that the line is said as it appears, and its Undo the stop after the
                 * row's cards.
                 */}
                <div role="status" className="change-line">
                  {line && <p>{line.sentence}</p>}
                </div>
                {line && (
                  <button type="button" className="change-undo" onClick={() => void undo(line)}>
                    {words.undo}
                  </button>
                )}
              </Fragment>
            );
          })}
        </div>
        {!lastChoice && detail.documentsDifferences && <p className="note">{detail.documentsDifferences}</p>}
        <p className="note">{words.templatesFooter}</p>
      </section>
      <YourTemplates
        editor={client}
        detail={detail}
        stepId={stepId}
        choice={lastChoice?.saved ? lastChoice : null}
        cardRef={cardRef}
        onChoose={(template) => void chooseSaved(template)}
        onUndoChoice={(choice) => void undo(choice)}
        onDeleted={(id) => setLastChoice((choice) => (choice?.card === id ? null : choice))}
      />
      <section aria-labelledby={`${stepId}-content`}>
        <h3 id={`${stepId}-content`}>{words.documentContent}</h3>
        <div className="field">
          <label htmlFor={openingId}>{words.opening}</label>
          <ChosenSelect id={openingId} value={detail.opening} onChoose={(opening) => void change({ opening: opening as Opening })}>
            {openings.map((opening) => (
              <option key={opening} value={opening}>
                {words.openings[opening]}
              </option>
            ))}
          </ChosenSelect>
        </div>
        <div className="field">
          <label htmlFor={depthId}>{words.bodyDepth}</label>
          <ChosenSelect
            id={depthId}
            value={detail.defaultBodyDepth}
            aria-describedby={summaryOnlyRefused ? `${depthId}-reason` : undefined}
            onChoose={(defaultBodyDepth) => void change({ defaultBodyDepth })}
          >
            {bodyDepthChoices(detail.bodyDepths, detail.defaultBodyDepth).map(({ depth, disabled }) => (
              <option key={depth} value={depth} disabled={disabled}>
                {words.bodyDepths[depth] ?? depth}
              </option>
            ))}
          </ChosenSelect>
          {summaryOnlyRefused && (
            <p id={`${depthId}-reason`} className="note">
              {words.summaryOnlyUnavailable} {words.summaryOnlyReason}
            </p>
          )}
        </div>
        {own('bodyDepth', words.bodyDepth)}
        {/*
          * Shown too where a section or a document alone prints a summary, which follows this prompt unless it sets its own
          * (L174): an export that lacks a prompt sends the reader here.
          */}
        {summaries && (
          <div className="field">
            <label htmlFor={promptId}>{words.summaryPrompt}</label>
            <ChosenSelect
              id={promptId}
              value={detail.summaryPromptId ?? ''}
              aria-describedby={`${promptId}-hint`}
              onChoose={(value) => void change({ summaryPromptId: value === '' ? null : value })}
            >
              <option value="">{words.summaryPromptNone}</option>
              {detail.prompts.map((prompt) => (
                <option key={prompt.id} value={prompt.id}>
                  {prompt.name}
                </option>
              ))}
              {promptGone && <option value={detail.summaryPromptId}>{words.promptNotFound}</option>}
            </ChosenSelect>
            <p id={`${promptId}-hint`} className="note">
              {words.summaryPromptHint}
            </p>
          </div>
        )}
        {summaries && own('summaryPrompt', words.summaryPrompt)}
        <Switch label={words.footnotes} checked={detail.includeFootnotes} onChange={(on) => void change({ includeFootnotes: on })} />
        {own('footnotes', words.footnotes)}
        <Switch label={words.sourceNote} checked={detail.includeSourceNote} onChange={(on) => void change({ includeSourceNote: on })} />
        {own('sourceNote', words.sourceNote)}
        <Switch
          label={words.seeAlso}
          detail={words.seeAlsoSubtitle}
          checked={detail.defaultIncludeRelatedDocuments}
          onChange={(on) => void change({ defaultIncludeRelatedDocuments: on })}
        />
        {own('seeAlso', words.seeAlso)}
      </section>
      <section aria-labelledby={`${stepId}-annotations`}>
        <h3 id={`${stepId}-annotations`}>{whose(words.annotations, copy.spaces.teams.annotations)}</h3>
        <Switch label={words.notes} checked={detail.includeNotes} onChange={(on) => void change({ includeNotes: on })} />
        {own('notes', words.notes)}
        <Switch
          label={words.highlights}
          checked={detail.applyHighlights}
          disabled={!bodyPrintsText}
          onChange={(on) => void change({ applyHighlights: on })}
        />
        {own('highlights', words.highlights)}
        <Switch label={words.headnotes} checked={detail.defaultIncludeHeadnote} onChange={(on) => void change({ defaultIncludeHeadnote: on })} />
        {own('headnotes', words.headnotes)}
      </section>
      <div className="step-next">
        <button type="button" onClick={onNext}>
          {words.documentsNext}
        </button>
      </div>
    </>
  );
}

/**
 * "2 set their own" under a setting some of the collection's sections or documents set for themselves (`ownCount(_:)`,
 * L44; the design's §4.2), as the Mac's popover shows it in place: a button with those words, read with what it opens,
 * which opens the list of them under it. Nothing where no row sets its own, but the place it holds, through which the
 * keyboard goes back to the setting's control when a Clear leaves no row that sets one.
 *
 * The button is described by the app's hint, which the app gives only the row the iPhone and the iPad push
 * (`.pushed`); the Mac's in-place button has none. The web gives it its in-place button too, and names the button for
 * its setting after the words it shows, since "2 set their own" alone does not say which setting's rows it lists, and
 * stands under another setting as well (S37b).
 */
function OwnCount({
  editor,
  detail,
  setting,
  name,
  open,
  onToggle,
}: {
  editor: EditorClient;
  detail: CollectionDetail;
  setting: CascadingSetting;
  /** The setting's name, the kit's. */
  name: string;
  open: boolean;
  onToggle: () => void;
}) {
  const place = useRef<HTMLDivElement>(null);
  const listId = useId();
  const hintId = useId();
  const own = detail.ownSettings.find((held) => held.setting === setting);
  const words = copy.collectionSettings;
  return (
    <div ref={place} className="own-settings">
      {own && (
        <>
          <button
            type="button"
            className="own-count"
            aria-expanded={open}
            aria-controls={open ? listId : undefined}
            aria-label={words.ownCountA11y(own.count, name)}
            aria-describedby={hintId}
            onClick={onToggle}
          >
            {own.count}
          </button>
          <span id={hintId} className="visually-hidden">
            {words.ownCountHint(name)}
          </span>
          {open && (
            <OwnSettingsList
              editor={editor}
              id={listId}
              detail={detail}
              setting={setting}
              name={name}
              rows={own.rows}
              onEmptied={(unmoved) => {
                // The list and its count go with the last row that set its own: the keyboard goes to the setting, or,
                // where its control is dimmed (Highlights in body, while the body prints no text), to the control after it.
                // So it does for a reader who has gone on to what goes with them, once it has gone.
                const control = (element: Element | null | undefined) =>
                  element?.querySelector<HTMLElement>('input:not(:disabled), select:not(:disabled)');
                const next = () => control(place.current?.previousElementSibling) ?? control(place.current?.nextElementSibling);
                if (unmoved) next()?.focus();
                else restoreFocus(next);
              }}
            />
          )}
        </>
      )}
    </div>
  );
}

/**
 * The rows that set one setting for themselves (`CollectionOwnSettingsList`, L44), each with its name and the value it
 * sets, chosen by a press; Choose All, Choose None where every one is chosen; and Clear, which returns the ones chosen
 * to following, dimmed while none is.
 */
function OwnSettingsList({
  editor: client,
  id,
  detail,
  setting,
  name,
  rows,
  onEmptied,
}: {
  editor: EditorClient;
  id: string;
  detail: CollectionDetail;
  setting: CascadingSetting;
  name: string;
  rows: { entryId: string; name: string; value: string }[];
  /** The last row that set its own follows now, the reader still where Clear left them, or gone on. */
  onEmptied: (unmoved: boolean) => void;
}) {
  const hintId = useId();
  const [chosen, setChosen] = useState<ReadonlySet<string>>(new Set());
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const words = copy.collectionSettings;
  // The rows chosen that still set their own, the ones Clear sends.
  const chosenRows = rows.filter((row) => chosen.has(row.entryId));
  const everyOne = rows.length > 0 && chosenRows.length === rows.length;

  async function clear() {
    if (chosenRows.length === 0 || busy) return;
    const unmoved = noteFocus();
    setBusy(true);
    setFailure(null);
    try {
      const answer = await clearOwnSettings(
        client,
        detail.id,
        setting,
        chosenRows.map((row) => row.entryId),
      );
      setChosen(new Set());
      if (!answer.ownSettings.some((held) => held.setting === setting)) onEmptied(unmoved());
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setBusy(false);
    }
  }

  return (
    <div id={id} className="own-list">
      <ul aria-label={name}>
        {rows.map((row) => (
          <li key={row.entryId}>
            <button
              type="button"
              aria-pressed={chosen.has(row.entryId)}
              onClick={() =>
                setChosen((held) => {
                  const next = new Set(held);
                  if (next.has(row.entryId)) next.delete(row.entryId);
                  else next.add(row.entryId);
                  return next;
                })
              }
            >
              <span className="own-text">
                <span className="own-name">{row.name}</span>{' '}
                <span className="own-value">{row.value}</span>
              </span>
            </button>
          </li>
        ))}
      </ul>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="own-actions">
        <button type="button" onClick={() => setChosen(everyOne ? new Set() : new Set(rows.map((row) => row.entryId)))}>
          {everyOne ? words.ownChooseNone : words.ownChooseAll}
        </button>
        {/* aria-disabled, not disabled, so Clear pressed by keyboard keeps its focus while the rows stay. */}
        <button type="button" aria-disabled={chosenRows.length === 0 || busy} aria-describedby={hintId} onClick={() => void clear()}>
          {words.ownClear}
        </button>
        <span id={hintId} className="visually-hidden">
          {words.ownClearHint}
        </span>
      </div>
    </div>
  );
}

/** Which of step 2's shortcuts made a change: the one its Undo gives the keyboard back to. */
type ShortcutSource = 'suggested' | 'all' | 'none';

/** A shortcut's change while the step is open: the shortcut, the line it wrote and what its Undo puts back. */
interface ShortcutChange {
  source: ShortcutSource;
  sentence: string;
  undo: ApparatusUndo;
}

/**
 * Step 2, Apparatus (`CollectionApparatusStep`, L44): the three shortcuts, *Suggested for…* a template, the one for these
 * documents first, *All* and *None*, each of which adds and removes in view, and the line under them that says what
 * changed, with Undo, while the step is open; the contents list's style and the word cloud; a tick for each block, which
 * says the outline has that block's row and keeps no Undo, with what the Note on the Text would say under its tick where
 * the collection has none (L58) and each block's line of coverage (L50); and the colophon, the project stamp and the
 * query log, which no shortcut sets (decision 170).
 */
function ApparatusStep({ editor: client, detail }: { editor: EditorClient; detail: CollectionDetail }) {
  const stepId = useId();
  const tocId = useId();
  const words = copy.collectionSettings;
  const suggested = useRef<HTMLDivElement>(null);
  const all = useRef<HTMLButtonElement>(null);
  const none = useRef<HTMLButtonElement>(null);
  // The last shortcut's line and Undo, while the step is open, and the shortcut that made it.
  const [lastChange, setLastChange] = useState<ShortcutChange | null>(null);
  const [failure, setFailure] = useState<string | null>(null);

  async function change(changes: CollectionChanges) {
    setFailure(null);
    try {
      await updateCollection(client, detail.id, changes);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function shortcut(source: ShortcutSource, choice: ApparatusChoice) {
    setFailure(null);
    try {
      const edit = await applyApparatus(client, detail.id, choice);
      setLastChange({ source, sentence: edit.sentence, undo: edit.undo });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function undo(kept: ShortcutChange) {
    setFailure(null);
    // The line and its Undo go at once, as the app's do (`CollectionChangeLine`), and the keyboard goes back to the
    // shortcut that made the change, so that a second press, a double click's among them, sends no second Undo, which
    // would put the rows the change removed back twice. They come back where the server refuses it.
    setLastChange(null);
    const back = { suggested: suggested.current?.querySelector('button'), all: all.current, none: none.current }[kept.source];
    back?.focus();
    try {
      await undoApparatus(client, detail.id, kept.undo);
    } catch (error) {
      setLastChange((current) => current ?? kept);
      setFailure(errorMessage(error));
    }
  }

  async function tick(block: GeneratedBlockType, ticked: boolean) {
    setFailure(null);
    try {
      await applyApparatus(client, detail.id, { block, ticked });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  return (
    <>
      <section aria-labelledby={`${stepId}-shortcuts`}>
        <h3 id={`${stepId}-shortcuts`}>{words.shortcutsHeader}</h3>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="apparatus-shortcuts">
          <div ref={suggested}>
            <MenuButton
              label={words.suggestedMenu}
              entries={detail.apparatusSuggestions.map((offered) => ({
                kind: 'item' as const,
                label: offered.title,
                onSelect: () => void shortcut('suggested', { suggested: offered.template }),
              }))}
            />
          </div>
          <button ref={all} type="button" onClick={() => void shortcut('all', { shortcut: 'all' })}>
            {words.shortcutAll}
          </button>
          <button ref={none} type="button" onClick={() => void shortcut('none', { shortcut: 'none' })}>
            {words.shortcutNone}
          </button>
        </div>
        {/* `CollectionChangeLine`: a status region there before its words, so that the line is said as it appears. */}
        <div role="status" className="change-line">
          {lastChange && <p>{lastChange.sentence}</p>}
        </div>
        {lastChange && (
          <button type="button" className="change-undo" onClick={() => void undo(lastChange)}>
            {words.undo}
          </button>
        )}
        <p className="note">{words.shortcutsFooter}</p>
      </section>
      <section aria-labelledby={`${stepId}-contents`}>
        <h3 id={`${stepId}-contents`}>{words.contentsHeader}</h3>
        <div className="field">
          <label htmlFor={tocId}>{words.tocStyle}</label>
          <ChosenSelect id={tocId} value={detail.tocStyle} onChoose={(tocStyle) => void change({ tocStyle })}>
            {tocStyles.map((style) => (
              <option key={style} value={style}>
                {words.tocStyles[style]}
              </option>
            ))}
          </ChosenSelect>
        </div>
        <Switch label={words.wordCloud} checked={detail.includeWordCloud} onChange={(on) => void change({ includeWordCloud: on })} />
      </section>
      <section aria-labelledby={`${stepId}-blocks`}>
        <h3 id={`${stepId}-blocks`}>{words.blocksHeader}</h3>
        {generatedBlockTypes.map((type) => {
          const ticked = detail.apparatusBlocks.includes(type);
          // Said with the block's name, as the app's are in its label: what the Note would say, where the collection has
          // none, and what the collection's volumes give the block, ticked or not.
          const lines = [
            type === 'noteOnTheText' && !ticked && detail.wantsNoteOnTheText ? whose(words.noteOnTheTextLine, copy.spaces.teams.noteOnTheTextLine) : undefined,
            detail.blockCoverage.find((coverage) => coverage.type === type)?.line,
          ].filter((line): line is string => line !== undefined);
          return (
            <Switch
              key={type}
              label={copy.collectionEditor.blocks[type]!}
              detail={lines}
              checked={ticked}
              onChange={(on) => void tick(type, on)}
            />
          );
        })}
        <p className="note">{words.blocksFooter}</p>
      </section>
      <section aria-labelledby={`${stepId}-export`}>
        <h3 id={`${stepId}-export`}>{words.exportHeader}</h3>
        <Switch label={words.colophon} checked={detail.includeColophon} onChange={(on) => void change({ includeColophon: on })} />
        <Switch
          label={words.projectProvenance}
          checked={detail.includeProjectProvenance}
          onChange={(on) => void change({ includeProjectProvenance: on })}
        />
        <Switch
          label={words.methodAppendix}
          detail={whose(words.methodAppendixDetail, copy.spaces.teams.methodAppendixDetail)}
          checked={detail.includeMethodAppendix}
          onChange={(on) => void change({ includeMethodAppendix: on })}
        />
      </section>
    </>
  );
}

/**
 * Citations & wording (`CollectionCitationsRows`, L43, in the place L44 gives them): the style every citation in the
 * collection's exports prints in, and Wording, a row that opens under it, as the Mac's popover opens it, a field for each
 * label an export prints, each showing the app's word, which prints where the field is left empty. The page's two
 * choices follow, under these, as the app places them (`PageRows`).
 */
function CitationsRows({ editor: client, detail }: { editor: EditorClient; detail: CollectionDetail }) {
  const headingId = useId();
  const styleId = useId();
  const [wordingOpen, setWordingOpen] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const words = copy.collectionSettings;

  async function chooseStyle(citationStyle: CitationStyleName) {
    setFailure(null);
    try {
      await updateCollection(client, detail.id, { citationStyle });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  return (
    <section aria-labelledby={`${headingId}-citations`}>
      <h3 id={`${headingId}-citations`}>{words.citationsHeader}</h3>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="field">
        <label htmlFor={styleId}>{words.citationStyle}</label>
        <ChosenSelect id={styleId} value={detail.citationStyle} onChoose={(style) => void chooseStyle(style as CitationStyleName)}>
          {citationStyles.map((style) => (
            <option key={style} value={style}>
              {copy.reading.styles[style]}
            </option>
          ))}
        </ChosenSelect>
      </div>
      <button
        type="button"
        className="step-row"
        aria-expanded={wordingOpen}
        aria-labelledby={`${headingId}-wording`}
        aria-describedby={`${headingId}-wording-subtitle`}
        onClick={() => setWordingOpen((open) => !open)}
      >
        <span id={`${headingId}-wording`} className="step-title">
          {words.wording}
        </span>
        <span id={`${headingId}-wording-subtitle`} className="step-value">
          {whose(words.wordingSubtitle, copy.spaces.teams.wordingSubtitle)}
        </span>
      </button>
      {wordingOpen && (
        <div className="wording-fields">
          {detail.wording.map((label) => (
            <WordingField key={label.label} editor={client} detail={detail} label={label} />
          ))}
        </div>
      )}
    </section>
  );
}

/**
 * The page (`CollectionPageRows`, L48), the two choices of it the collection keeps: Between documents, Each format’s own
 * until a choice is made, with the line under it that says what the choice prints in each format that prints pages,
 * said with the picker, as the app's label says it; and Page numbers in Word, with its line. The page's third choice,
 * its paper, is this browser's, chosen in the export sheet, as the section's footer says.
 */
function PageRows({ editor: client, detail }: { editor: EditorClient; detail: CollectionDetail }) {
  const headingId = useId();
  const breakId = useId();
  const [failure, setFailure] = useState<string | null>(null);
  const words = copy.collectionSettings;

  async function change(changes: CollectionChanges) {
    setFailure(null);
    try {
      await updateCollection(client, detail.id, changes);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  return (
    <section aria-labelledby={`${headingId}-page`}>
      <h3 id={`${headingId}-page`}>{words.pageHeader}</h3>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="field">
        <label htmlFor={breakId}>{words.documentBreak}</label>
        <ChosenSelect
          id={breakId}
          value={detail.documentBreak ?? ''}
          aria-describedby={`${breakId}-sentence`}
          onChoose={(value) => void change({ documentBreak: documentBreaks.find((each) => each === value) ?? null })}
        >
          <option value="">{words.documentBreaks.formatDefault}</option>
          {documentBreaks.map((choice) => (
            <option key={choice} value={choice}>
              {words.documentBreaks[choice]}
            </option>
          ))}
        </ChosenSelect>
        <p id={`${breakId}-sentence`} className="note">
          {words.documentBreakSentences[detail.documentBreak ?? 'formatDefault']}
        </p>
      </div>
      <Switch
        label={words.pageNumbersInWord}
        detail={words.pageNumbersInWordSubtitle}
        checked={detail.pageNumbersInWord}
        onChange={(on) => void change({ pageNumbersInWord: on })}
      />
      <p className="note">{words.pageFooter}</p>
    </section>
  );
}

/**
 * One label's field (`CollectionWordingFields`): the app's word beside it, which it shows while empty, named "Contents,
 * printed as"; the collection's own word saved as it is typed, an empty one printing the app's.
 */
function WordingField({
  editor: client,
  detail,
  label,
}: {
  editor: EditorClient;
  detail: CollectionDetail;
  label: CollectionDetail['wording'][number];
}) {
  const id = useId();
  const [focused, setFocused] = useState(false);
  const words = copy.collectionSettings;
  const saved = useSavedText({
    called: collectionField(detail, `wording/${label.label}`, copy.wordsLeft.wording(label.appWord)),
    held: label.ownWord ?? '',
    version: detail.version?.number,
    save: (value, read) => updateCollection(client, detail.id, { wording: { [label.label]: value } }, read),
    focused,
  });
  return (
    <div className="wording-field">
      <span aria-hidden="true">{label.appWord}</span>
      <input
        id={id}
        type="text"
        autoComplete="off"
        value={saved.text}
        data-unsaved={saved.unsaved}
        placeholder={label.appWord}
        aria-label={words.wordingField(label.appWord)}
        aria-describedby={saved.nowReads !== null ? `${id}-now` : undefined}
        onFocus={() => setFocused(true)}
        onBlur={() => {
          setFocused(false);
          saved.leave();
        }}
        onChange={(event) => saved.type(event.target.value)}
      />
      <NotSaved id={`${id}-now`} failure={saved.failure} nowReads={saved.nowReads} />
    </div>
  );
}

/**
 * The Smart Collection rows, last in the iPad's sheet: a linked collection's search, or Saved search not
 * found, with Unlink and what the link does (`SmartCollectionLinkRows`); else Link to Saved Search…, dimmed
 * with the app's line when no search is saved (`SmartCollectionLinkButton`), which opens the picker. Focus
 * goes to the row that takes the pressed one's place once the change is answered.
 */
function SmartCollectionRows({ editor: client, detail }: { editor: EditorClient; detail: CollectionDetail }) {
  const headingId = useId();
  const searches = useQuery(savedSearchesQuery);
  const [picking, setPicking] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  // The row that takes the pressed one's place, focused once the answer has drawn it.
  const focusNext = useRef<'link' | 'unlink' | null>(null);
  const linking = useRef(false);
  const linkButton = useRef<HTMLButtonElement>(null);
  const unlinkButton = useRef<HTMLButtonElement>(null);
  const words = copy.collectionSettings;
  const held = searches.data?.items ?? [];
  const linked = Boolean(detail.savedSearchId);

  useEffect(() => {
    const next = focusNext.current;
    if (next === null || (next === 'unlink') !== linked) return;
    focusNext.current = null;
    // Unless the reader has gone on while it was answered.
    if (focusIsAt(linkButton.current, unlinkButton.current)) (linked ? unlinkButton : linkButton).current?.focus();
  }, [linked]);

  /** Links or unlinks once the answer comes, the picker open until then, holding the pressed row's focus. */
  async function link(savedSearchId: string | null) {
    if (linking.current) return;
    linking.current = true;
    setFailure(null);
    try {
      await linkSavedSearch(client, detail.id, savedSearchId);
      focusNext.current = savedSearchId ? 'unlink' : 'link';
      closeAtOnce(() => setPicking(false));
    } catch (error) {
      // Refused, the rows stay as they were: a pick goes back to Link to Saved Search…, and Unlink keeps its focus.
      closeAtOnce(() => setPicking(false));
      setFailure(errorMessage(error));
      if (savedSearchId) linkButton.current?.focus();
    } finally {
      linking.current = false;
    }
  }

  return (
    <section aria-labelledby={`${headingId}-smart`}>
      <h3 id={`${headingId}-smart`}>{words.smartHeader}</h3>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {detail.savedSearchId ? (
        <>
          <div className="smart-link">
            <p className={detail.savedSearchName === undefined ? 'note' : undefined}>{detail.savedSearchName ?? words.smartMissing}</p>
            <button ref={unlinkButton} type="button" className="destructive" onClick={() => void link(null)}>
              {words.smartUnlink}
            </button>
          </div>
          <p className="note">
            {detail.savedSearchName === undefined
              ? words.smartMissingExplanation
              : detail.savedSearchTagDeleted
                ? words.smartDeletedTag
                : words.smartExplanation}
          </p>
        </>
      ) : (
        <>
          {/* aria-disabled, not disabled, so that the line under it is reached with it. */}
          <button
            ref={linkButton}
            type="button"
            aria-disabled={held.length === 0}
            aria-describedby={searches.data && held.length === 0 ? `${headingId}-none` : undefined}
            onClick={() => held.length > 0 && setPicking(true)}
          >
            {words.smartLink}
          </button>
          {searches.data && held.length === 0 && (
            <p id={`${headingId}-none`} className="note">
              {words.smartNoSearches}
            </p>
          )}
        </>
      )}
      {picking && (
        <LinkSavedSearchPicker
          searches={held}
          onLink={(id) => void link(id)}
          onCancel={() => {
            setPicking(false);
            handBack(() => linkButton.current);
          }}
        />
      )}
    </section>
  );
}

/** `LinkSavedSearchPicker`: the saved searches, newest first, each its name over its words, and Cancel. */
function LinkSavedSearchPicker({
  searches,
  onLink,
  onCancel,
}: {
  searches: readonly SavedSearch[];
  onLink: (id: string) => void;
  onCancel: () => void;
}) {
  const headingId = useId();
  const words = copy.collectionSettings;
  return (
    <Modal className="link-saved-search" labelledBy={headingId} onCancel={onCancel} onClose={() => {}}>
      <h2 id={headingId} tabIndex={-1}>
        {words.smartPickerTitle}
      </h2>
      <ul className="saved-search-picker">
        {searches.map((search) => (
          <li key={search.id}>
            <button type="button" onClick={() => onLink(search.id)}>
              <span className="search-name">{search.name}</span>
              {search.queryText !== '' && <span className="meta">{search.queryText}</span>}
            </button>
          </li>
        ))}
      </ul>
      <div className="dialog-actions">
        <button type="button" onClick={onCancel}>
          {words.smartPickerCancel}
        </button>
      </div>
    </Modal>
  );
}
