// The entry inspector (PLAN's S18d), the app's `CollectionEntryInspector` as the iPad's Configure sheet
// shows it: for a document, its identity, title override and date line, the reader's annotations with what
// the entry includes, New Note… and Insert as Excerpt, its export overrides, its headnote's choice and card,
// its excerpts here and its provenance; for a section heading, its section defaults, its headnote default
// among them. Each control writes as it is changed. From S18f the headnote card, the app's: the summary the
// headnote shows, with who wrote it, which Edit writes over, with no Generate, since the server writes no
// summary; New Note…, the app's inline sheet, which a partial selection of notes takes; and Summary only
// offered for a document only where it has a summary stored, the line under the picker the web's own. From
// S33c (FRUS-Explorer#2053, #2058, #2099, #2144, #2154 and #2178) the app's two steps' settings: each choice
// named by the kit's setting, its first item what it follows ("Follow the section: On"); the section sheet's
// headnote default; the date line; Write Your Own, which saves the compiler's own; the chip that names
// whose headnote it is; the notes' and passages' checkboxes named by their opening words; and the Title
// override's placeholder the citation in the collection's style, plain. From S33d (FRUS-Explorer#2069 and #2192), at
// Selected passages: the highlights as the document's passages, with their caption; the passages a collection file
// brought; the sentence of what the document prints; and Left out on each passage the export leaves out.
import { useQuery } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import { errorMessage } from '../api/client';
import {
  addExcerpts,
  type CascadingSetting,
  type CollectionDetail,
  collectionQuery,
  type EntryChanges,
  entryInspectorQuery,
  type EntryInspector as Inspected,
  type HeadnoteWriter,
  saveHeadnote,
  updateEntry,
} from '../api/collections';
import type { EditorClient } from '../api/roles';
import type { HighlightColor } from '../api/types';
import { createNote, projectsQuery } from '../api/userData';
import { copy } from '../copy';
import { SummaryReadingText } from '../research/SummaryReadingText';
import { announce } from '../shell/announce';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useActiveProjectId } from '../shell/ProjectPicker';
import { handBack, restoreFocus } from '../shell/focus';
import { whose } from '../shell/space';
import { keptIn } from '../shell/useSaver';
import { doneWith } from '../shell/whoseWords';
import { ChosenCheckbox, ChosenSelect } from './chosen';
import { bodyDepthChoices, isBlank } from './collectionRules';
import { SavedText } from './CollectionSettings';
import { entryField } from './savedFields';

type Tri = boolean | null;

/**
 * A three-way choice for one of an entry's own switches (`overridePicker(_:_:)`, L44), named by the kit's setting: what
 * it follows, "Follow the section: On", which leaves it unset so that a later change above it reaches it; On; and Off,
 * each set on purpose.
 */
function OverridePicker({
  label,
  value,
  follows,
  onChange,
}: {
  label: string;
  value: boolean | undefined;
  /** The first item, what the entry follows where it sets none, the server's in the kit's words. */
  follows: string;
  onChange: (value: Tri) => void;
}) {
  const id = useId();
  const words = copy.collectionSettings;
  return (
    <div className="field override">
      <label htmlFor={id}>{label}</label>
      <ChosenSelect
        id={id}
        value={value === undefined ? '' : value ? 'on' : 'off'}
        onChoose={(chosen) => onChange(chosen === '' ? null : chosen === 'on')}
      >
        <option value="">{follows}</option>
        <option value="on">{words.on}</option>
        <option value="off">{words.off}</option>
      </ChosenSelect>
    </div>
  );
}

export function EntryInspector({
  editor: client,
  detail,
  entryId,
  onClose,
}: {
  editor: EditorClient;
  detail: CollectionDetail;
  entryId: string;
  onClose: () => void;
}) {
  const headingId = useId();
  const done = useRef<HTMLButtonElement>(null);
  const inspected = useQuery(entryInspectorQuery(detail.id, entryId));
  const entry = detail.entries.find((candidate) => candidate.id === entryId);
  const [failure, setFailure] = useState<string | null>(null);
  const [inserted, setInserted] = useState<ReadonlySet<string>>(new Set());
  const [creatingNote, setCreatingNote] = useState(false);
  const newNoteButton = useRef<HTMLButtonElement>(null);
  const words = copy.collectionInspector;
  const settings = copy.collectionSettings;
  const heading = entry?.kind === 'heading';
  // The collection's name, the generic role while it has none (`collectionDisplayTitle`).
  const title = detail.name !== '' ? detail.name : heading ? words.sectionTitle : words.documentTitle;

  async function change(changes: EntryChanges) {
    setFailure(null);
    try {
      await updateEntry(client, detail.id, entryId, changes);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  // The highlights being inserted, set at the press, so a second press before the answer adds none.
  const inserting = useRef(new Set<string>());

  async function insert(highlightId: string) {
    if (inserting.current.has(highlightId)) return;
    inserting.current.add(highlightId);
    setFailure(null);
    try {
      await addExcerpts(client, detail.id, { highlightIds: [highlightId] });
      setInserted((held) => new Set(held).add(highlightId));
      announce(copy.collectionInspector.inserted);
    } catch (error) {
      inserting.current.delete(highlightId);
      setFailure(errorMessage(error));
    }
  }

  const data: Inspected | undefined = inspected.data;
  // A document's Summary only, offered only where its document has a summary stored.
  const documentDepths = data?.summaryOnlyOffered === false ? detail.bodyDepths.filter((depth) => depth !== 'summaryOnly') : detail.bodyDepths;
  const summaryOnlyRefused = !documentDepths.includes('summaryOnly') && entry?.bodyDepthOverride !== 'summaryOnly';
  // `dateLineField`: offered once the document has a title, and still shown where a date line was given and the title has
  // since been cleared, with the line that says it does not print. The title is read as it is typed, as the app's field,
  // bound to the model, reads it, so the date line is there for the keyboard's next stop before the title is saved; the
  // typed text gives way to the server's once the two are both blank or both not.
  // Either is drawn, too, for what was typed in it before the inspector last closed, if the entry hasn't it yet.
  const fieldOf = (field: string, label: string) => entryField(detail, entryId, field, copy.wordsLeft.ofDocument(label, entry?.documentId ?? ''));
  const titleField = fieldOf('titleOverride', words.titleOverride);
  const dateField = fieldOf('dateLine', words.dateLine);
  const [typedTitle, setTypedTitle] = useState<string | null>(() => keptIn<string>(titleField) ?? null);
  const [dateKept] = useState(() => keptIn(dateField) !== undefined);
  if (typedTitle !== null && isBlank(typedTitle) === isBlank(entry?.titleOverride)) setTypedTitle(null);
  const hasTitle = !isBlank(typedTitle ?? entry?.titleOverride);
  const hasDateLine = dateKept || !isBlank(entry?.dateLine);

  /** What the entry follows for `setting`, its choice's first item. */
  const follows = (setting: CascadingSetting) => data?.follows[setting] ?? '';

  /**
   * The six controls a document's overrides and a section's defaults share (`overrideControls`): highlights, notes, the
   * source note, footnotes, the summary prompt and See also, with See also's line under them.
   */
  function overrideControls() {
    if (!entry) return null;
    const prompt = entry.summaryPromptIdOverride;
    // An override naming a prompt this server lacks, which no prompt's item names (L174).
    const promptGone = prompt !== undefined && !detail.prompts.some((held) => held.id === prompt);
    return (
      <>
        <OverridePicker
          label={settings.highlights}
          value={entry.applyHighlightsOverride}
          follows={follows('highlights')}
          onChange={(value) => void change({ applyHighlightsOverride: value })}
        />
        <OverridePicker
          label={settings.notes}
          value={entry.includeNotesOverride}
          follows={follows('notes')}
          onChange={(value) => void change({ includeNotesOverride: value })}
        />
        <OverridePicker
          label={settings.sourceNote}
          value={entry.includeSourceNoteOverride}
          follows={follows('sourceNote')}
          onChange={(value) => void change({ includeSourceNoteOverride: value })}
        />
        <OverridePicker
          label={settings.footnotes}
          value={entry.includeFootnotesOverride}
          follows={follows('footnotes')}
          onChange={(value) => void change({ includeFootnotesOverride: value })}
        />
        <div className="field override">
          <label htmlFor={`${headingId}-prompt`}>{settings.summaryPrompt}</label>
          <ChosenSelect
            id={`${headingId}-prompt`}
            value={prompt ?? ''}
            onChoose={(chosen) => void change({ summaryPromptIdOverride: chosen === '' ? null : chosen })}
          >
            <option value="">{follows('summaryPrompt')}</option>
            {detail.prompts.map((held) => (
              <option key={held.id} value={held.id}>
                {held.name}
              </option>
            ))}
            {promptGone && <option value={prompt}>{settings.promptNotFound}</option>}
          </ChosenSelect>
        </div>
        <OverridePicker
          label={settings.seeAlso}
          value={entry.includeRelatedDocuments}
          follows={follows('seeAlso')}
          onChange={(value) => void change({ includeRelatedDocuments: value })}
        />
        <p className="note">{words.relatedCaption}</p>
      </>
    );
  }

  return (
    <Modal className="entry-inspector" labelledBy={headingId} initial={done} onCancel={onClose} onClose={() => {}}>
      <div className="dialog-header">
        <h2 id={headingId} tabIndex={-1}>
          {title}
        </h2>
        <button ref={done} type="button" className="primary" onClick={() => doneWith(onClose)}>
          {words.done}
        </button>
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {!entry ? null : inspected.isError ? (
        <p className="error" role="alert">
          {errorMessage(inspected.error)}
        </p>
      ) : !data ? (
        <p role="status">{words.loading}</p>
      ) : heading ? (
        <>
          <section aria-label={words.section}>
            <dl className="facts">
              <dt>{words.section}</dt>
              <dd>{data.sectionTitle}</dd>
            </dl>
          </section>
          {/* `sectionDefaultsSection`: the section's seven, its body depth staying on its row, and its headnote default (L43). */}
          <section aria-labelledby={`${headingId}-defaults`}>
            <h3 id={`${headingId}-defaults`}>{words.sectionDefaults}</h3>
            {overrideControls()}
            <OverridePicker
              label={settings.headnotes}
              value={entry.headnoteDefault}
              follows={follows('headnotes')}
              onChange={(value) => void change({ headnoteDefault: value })}
            />
            <p className="note">{words.sectionDefaultsCaption}</p>
          </section>
        </>
      ) : (
        <>
          <section aria-label={words.document}>
            {data.header && <p className="inspector-header">{data.header}</p>}
            <dl className="facts">
              <dt>{words.document}</dt>
              <dd>{data.documentId}</dd>
              <dt>{words.volume}</dt>
              <dd>{data.volumeTitle ?? data.volumeId}</dd>
            </dl>
            <SavedText
              called={titleField}
              label={words.titleOverride}
              value={entry.titleOverride ?? ''}
              version={detail.version?.number}
              placeholder={data.derivedTitle}
              onType={setTypedTitle}
              onSave={(titleOverride, version) => updateEntry(client, detail.id, entryId, { titleOverride }, version)}
            />
            <p className="note">{words.titleOverrideCaption}</p>
            {(hasTitle || hasDateLine) && (
              <>
                <SavedText
                  called={dateField}
                  label={words.dateLine}
                  value={entry.dateLine ?? ''}
                  version={detail.version?.number}
                  placeholder={words.dateLinePlaceholder}
                  onSave={(dateLine, version) => updateEntry(client, detail.id, entryId, { dateLine }, version)}
                />
                <p className="note">
                  {hasTitle
                    ? whose(words.dateLineCaption, copy.spaces.teams.dateLineCaption)
                    : whose(words.dateLineWithoutTitle, copy.spaces.teams.dateLineWithoutTitle)}
                </p>
              </>
            )}
          </section>
          <section aria-labelledby={`${headingId}-annotations`}>
            <h3 id={`${headingId}-annotations`}>{whose(words.yourAnnotations, copy.spaces.teams.inspectorAnnotations)}</h3>
            {data.notes.length === 0 ? (
              <p className="note">{words.noNotes}</p>
            ) : (
              <>
                <ul className="inclusions">
                  {data.notes.map((note) => (
                    <li key={note.id}>
                      <label>
                        <ChosenCheckbox
                          checked={note.included}
                          aria-label={words.noteInclude(note.opening)}
                          onChoose={(included) => void change({ note: { id: note.id, included } })}
                        />{' '}
                        {note.preview}
                      </label>
                    </li>
                  ))}
                </ul>
                <p className="note">{words.noteCaption}</p>
              </>
            )}
            <button ref={newNoteButton} type="button" onClick={() => setCreatingNote(true)}>
              {words.newNote}
            </button>
            <p>{words.highlightCount(data.highlights.length)}</p>
            {data.highlights.length > 0 && (
              <ul className="inclusions">
                {data.highlights.map((highlight) => (
                  <li key={highlight.id} className={`hl-row hl-${highlight.colorTag}`}>
                    <label>
                      <ChosenCheckbox
                        checked={highlight.included}
                        aria-label={
                          highlight.opening !== undefined
                            ? words.highlightInclude(highlight.opening)
                            : words.highlightIncludeColour(copy.highlights.colors[highlight.colorTag as HighlightColor] ?? highlight.colorTag)
                        }
                        aria-describedby={highlight.leftOut ? `${headingId}-left-out-${highlight.id}` : undefined}
                        onChoose={(included) => void change({ highlight: { id: highlight.id, included } })}
                      />{' '}
                      <span className={`color-dot hl-${highlight.colorTag}`} aria-hidden="true" />
                      {highlight.text ?? <em>{words.noText}</em>}
                    </label>
                    {highlight.text && detail.takesHandAddedEntries && (
                      // One button, which says Inserted once pressed, so the focus it holds stays.
                      <button
                        type="button"
                        className={inserted.has(highlight.id) ? 'inserted' : undefined}
                        aria-disabled={inserted.has(highlight.id) || undefined}
                        aria-label={`${inserted.has(highlight.id) ? words.inserted : words.insertExcerpt}: ${highlight.opening ?? highlight.text.slice(0, 40)}`}
                        onClick={() => !inserted.has(highlight.id) && void insert(highlight.id)}
                      >
                        {inserted.has(highlight.id) ? words.inserted : words.insertExcerpt}
                      </button>
                    )}
                    {highlight.leftOut && <LeftOutMark id={`${headingId}-left-out-${highlight.id}`} />}
                  </li>
                ))}
              </ul>
            )}
            {data.passages ? (
              // L46: the passages are the selected highlights, and Highlights in body is their colours alone; with none
              // selected the document prints its heading only, or, where it keeps a collection file's passages, those
              // (FRUS-Explorer#2217).
              <>
                {data.highlights.length > 0 && (
                  <p className="note">{data.passages.fromFile.length > 0 ? words.passagesCaptionFileKept : words.passagesCaption}</p>
                )}
                {data.passages.fromFile.length > 0 && (
                  <>
                    <p>{words.fromFile}</p>
                    <ul className="inclusions">
                      {data.passages.fromFile.map((passage, index) => (
                        <li key={index} className={`hl-row hl-${passage.colorTag}`}>
                          <span>
                            <span className={`color-dot hl-${passage.colorTag}`} aria-hidden="true" />
                            {passage.text}
                          </span>
                          {passage.leftOut && <LeftOutMark />}
                        </li>
                      ))}
                    </ul>
                    <p className="note">{data.passages.fromFilePrints
                        ? whose(words.fromFilePrints, copy.spaces.teams.fromFilePrints)
                        : whose(words.fromFileKept, copy.spaces.teams.fromFileKept)}</p>
                  </>
                )}
                <p className={data.passages.notFound ? 'note warning' : 'note'}>{data.passages.sentence}</p>
              </>
            ) : (
              data.highlights.length > 0 && <p className="note">{words.highlightCaption}</p>
            )}
            {data.tags.length > 0 && (
              <p>
                <span className="visually-hidden">{words.tags}: </span>
                {data.tags.join(', ')}
              </p>
            )}
            {data.summary && (
              <div className="inspector-summary">
                <p className="note">{data.summary.promptName ? words.summaryFromPrompt(data.summary.promptName) : words.summary}</p>
                <p className="summary-preview">
                  <SummaryReadingText reading={data.summary.reading} />
                </p>
              </div>
            )}
          </section>
          <section aria-labelledby={`${headingId}-overrides`}>
            <h3 id={`${headingId}-overrides`}>{words.overrides}</h3>
            <div className="field override">
              <label htmlFor={`${headingId}-depth`}>{settings.bodyDepth}</label>
              <ChosenSelect
                id={`${headingId}-depth`}
                value={entry.bodyDepthOverride ?? ''}
                aria-describedby={summaryOnlyRefused ? `${headingId}-depth-reason` : undefined}
                onChoose={(chosen) => void change({ bodyDepthOverride: chosen === '' ? null : chosen })}
              >
                <option value="">{follows('bodyDepth')}</option>
                {bodyDepthChoices(documentDepths, entry.bodyDepthOverride).map(({ depth, disabled }) => (
                  <option key={depth} value={depth} disabled={disabled}>
                    {settings.bodyDepths[depth] ?? depth}
                  </option>
                ))}
              </ChosenSelect>
              {summaryOnlyRefused && (
                <p id={`${headingId}-depth-reason`} className="note">
                  {words.summaryOnlyUnavailable} {settings.summaryOnlyReason}
                </p>
              )}
            </div>
            {overrideControls()}
            <p className="note">{words.overridesCaption}</p>
          </section>
          <section aria-labelledby={`${headingId}-headnote`}>
            <h3 id={`${headingId}-headnote`}>{words.headnote}</h3>
            <OverridePicker
              label={settings.headnotes}
              value={entry.includeHeadnote}
              follows={follows('headnotes')}
              onChange={(value) => void change({ includeHeadnote: value })}
            />
            {(entry.includeHeadnote ?? data.followsHeadnote ?? false) && (
              <HeadnoteCard
                editor={client}
                collectionId={detail.id}
                entryId={entryId}
                headnote={data.headnote}
                editSavesAsAnEdit={data.headnoteEditAuthorship === 'aiEdited'}
              />
            )}
          </section>
          {data.excerpts.length > 0 && (
            <section aria-labelledby={`${headingId}-excerpts`}>
              <h3 id={`${headingId}-excerpts`}>{words.excerpts}</h3>
              <ul className="inspector-excerpts">
                {data.excerpts.map((excerpt) => (
                  <li key={excerpt.id}>
                    <blockquote>{excerpt.text}</blockquote>
                  </li>
                ))}
              </ul>
              <p className="note">{words.excerptsCaption}</p>
            </section>
          )}
          <section aria-labelledby={`${headingId}-provenance`}>
            <h3 id={`${headingId}-provenance`}>{words.provenance}</h3>
            <p>{data.sourceNote && data.sourceNote !== '' ? data.sourceNote : words.noSource}</p>
          </section>
        </>
      )}
      {creatingNote && entry && (
        <NewNoteSheet
          editor={client}
          volumeId={entry.volumeId}
          documentId={entry.documentId}
          onCreated={async (noteId) => {
            // The note is on this document, so an entry with every note (none chosen) already takes it; a
            // partial selection is given it, as the app's sheet appends it.
            if (entry.selectedNoteIds.length > 0) await change({ note: { id: noteId, included: true } });
            else {
              // Every note is the entry's already: the inspector, and the collection, whose row counts the
              // document's notes and whose preview shows them, are read again.
              void client.invalidateQueries({ queryKey: entryInspectorQuery(detail.id, entryId).queryKey });
              void client.invalidateQueries({ queryKey: collectionQuery(detail.id).queryKey });
            }
          }}
          onClose={(created) => {
            setCreatingNote(false);
            handBack(() => newNoteButton.current);
            if (created) announce(copy.said.noteListed);
          }}
        />
      )}
    </Modal>
  );
}

/**
 * The mark on a passage the export leaves out (`leftOutMark`, #2090, L113), as the Review Changes sheet marks a highlight
 * it cannot find: under the passage's words, in the warning's colour. How many are left out, and why, is the sentence under
 * the list, so the mark says only which.
 */
function LeftOutMark({ id }: { id?: string }) {
  return (
    <span id={id} className="left-out-mark warning">
      <span aria-hidden="true">⚠ </span>
      {copy.collectionInspector.leftOut}
    </span>
  );
}

/**
 * The chip's words (`HeadnoteWriterChip.text`, L69): Apple Intelligence's draft; a person by name; an edit of the draft by
 * a person, by name or by nobody; the reader's own; or a headnote whose file named nobody.
 */
export function headnoteChipText(writer: HeadnoteWriter): string {
  const chip = copy.collectionInspector.headnoteChip;
  switch (writer.kind) {
    case 'appleIntelligence':
      return chip.ai;
    case 'person':
      return writer.name ?? chip.unnamed;
    case 'personFromDraft':
      return writer.name !== undefined ? chip.aiEditedBy(writer.name) : chip.aiEdited;
    case 'unnamedFromDraft':
      return chip.aiEdited;
    case 'yours':
      return whose(chip.user, copy.spaces.teams.userWritten);
    case 'unnamed':
      return chip.unnamed;
  }
}

/** `HeadnoteWriterChip.isAIAssisted`: whether Apple Intelligence had a part, which draws the chip in the headnote's purple. */
const aiAssisted = (writer: HeadnoteWriter) => ['appleIntelligence', 'personFromDraft', 'unnamedFromDraft'].includes(writer.kind);

/**
 * The headnote card (`headnoteCard`): Key takeaway · headnote, the chip that names whose headnote it is (L69), read as
 * the line its export prints under it, its text as the reader shows it, a structured summary's fields, or the app's
 * line for none; Edit, which opens on the text to change, a structured summary's fields as *Label: text* paragraphs
 * (`headnoteSeedText(_:)`); Write Your Own (L83), offered where Edit's save would be an edit of Apple Intelligence's
 * draft, which opens blank and saves the compiler's own; the editor's line where its save is such an edit; and Cancel
 * and Save, Save dimmed while the text is empty. What it saves is the server's, `commitHeadnote(seed:)`'s rule, stamped
 * with the collection's author line.
 */
function HeadnoteCard({
  editor: client,
  collectionId,
  entryId,
  headnote,
  editSavesAsAnEdit,
}: {
  editor: EditorClient;
  collectionId: string;
  entryId: string;
  headnote: Inspected['headnote'];
  /** Whether Edit's save is an edit of Apple Intelligence's draft (`headnoteSaveAuthorship`), where Write Your Own is offered. */
  editSavesAsAnEdit: boolean;
}) {
  const fieldId = useId();
  const captionId = useId();
  const editButton = useRef<HTMLButtonElement>(null);
  const writeButton = useRef<HTMLButtonElement>(null);
  const field = useRef<HTMLTextAreaElement>(null);
  // The editor, and whether it opened blank, by Write Your Own, whose button takes the focus back.
  const [editing, setEditing] = useState<'edit' | 'blank' | null>(null);
  const [draft, setDraft] = useState('');
  const [saving, setSaving] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const words = copy.collectionInspector;
  const empty = draft.trim() === '';
  // The editor's line, where its save keeps Apple Intelligence's part: never after Write Your Own.
  const savesAsAnEdit = editing === 'edit' && editSavesAsAnEdit;

  /** Opens the editor on the card's text, or blank (`openHeadnoteEditor(on:blank:)`). */
  function open(blank: boolean) {
    setDraft(blank ? '' : (headnote?.reading.text ?? ''));
    setEditing(blank ? 'blank' : 'edit');
    handBack(() => field.current);
  }

  /**
   * Leaves editing, drawn at once, so that the button that opened it, which takes the editor's place, takes its focus;
   * Edit where Write Your Own is no longer offered, as after the reader's own text is saved. A reader who has gone on while
   * it was saved keeps their place.
   */
  function leave(writeOffered = editSavesAsAnEdit) {
    const opener = editing;
    closeAtOnce(() => setEditing(null));
    restoreFocus(() => (opener === 'blank' && writeOffered ? (writeButton.current ?? editButton.current) : editButton.current));
  }

  async function save() {
    if (empty || saving || editing === null) return;
    setSaving(true);
    setFailure(null);
    try {
      await saveHeadnote(client, collectionId, entryId, draft, editing === 'blank');
      // The card shows what was saved, and who wrote it, before it leaves editing, so a second Edit starts from it.
      const { queryKey } = entryInspectorQuery(collectionId, entryId);
      await client.refetchQueries({ queryKey });
      leave(client.getQueryData(queryKey)?.headnoteEditAuthorship === 'aiEdited');
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="headnote-card">
      <div className="headnote-header">
        <p className="headnote-title">{words.headnoteKeyTakeaway}</p>
        {headnote && (
          // Read as the line the export prints under the headnote where it prints one, else as its words, as VoiceOver
          // reads the app's chip.
          <span className={`headnote-chip${aiAssisted(headnote.writer) ? ' ai' : ''}`}>
            {headnote.writer.exportLine ? (
              <>
                <span aria-hidden="true">{headnoteChipText(headnote.writer)}</span>
                <span className="visually-hidden">{headnote.writer.exportLine}</span>
              </>
            ) : (
              headnoteChipText(headnote.writer)
            )}
          </span>
        )}
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {editing !== null ? (
        <>
          <label htmlFor={fieldId} className="visually-hidden">
            {words.headnoteText}
          </label>
          <textarea
            ref={field}
            id={fieldId}
            rows={4}
            value={draft}
            aria-describedby={savesAsAnEdit ? captionId : undefined}
            onChange={(event) => setDraft(event.target.value)}
          />
          {savesAsAnEdit && (
            <p id={captionId} className="note">
              {words.headnoteEditsDraft}
            </p>
          )}
          <div className="dialog-actions">
            <button type="button" onClick={() => leave()}>
              {words.headnoteCancel}
            </button>
            {/* aria-disabled, not disabled, so Save pressed by keyboard keeps its focus while it is saved. */}
            <button type="button" className="primary" aria-disabled={empty || saving} onClick={() => void save()}>
              {words.headnoteSave}
            </button>
          </div>
        </>
      ) : (
        <>
          {headnote ? (
            <p className="headnote-text">
              <SummaryReadingText reading={headnote.reading} />
            </p>
          ) : (
            <p className="note">{words.headnoteEmpty}</p>
          )}
          <div className="headnote-actions">
            <button ref={editButton} type="button" onClick={() => open(false)}>
              {words.headnoteEdit}
            </button>
            {editSavesAsAnEdit && (
              <button ref={writeButton} type="button" onClick={() => open(true)}>
                {words.headnoteWriteYourOwn}
              </button>
            )}
          </div>
        </>
      )}
    </div>
  );
}

/**
 * New Note…'s sheet, the app's `InlineNoteCreateSheet`: New Research Note, the note's text, Cancel and Save
 * Note, dimmed until the text holds more than spaces; the note made on the document, its text trimmed, in
 * the project the user works in.
 */
function NewNoteSheet({
  editor: client,
  volumeId,
  documentId,
  onCreated,
  onClose,
}: {
  editor: EditorClient;
  volumeId: string;
  documentId: string;
  onCreated: (noteId: string) => Promise<void>;
  /** Closed, and whether with a note made. */
  onClose: (created?: boolean) => void;
}) {
  const headingId = useId();
  const fieldId = useId();
  const field = useRef<HTMLTextAreaElement>(null);
  const projects = useQuery(projectsQuery);
  const active = useActiveProjectId(projects.data);
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const words = copy.collectionInspector;
  const trimmed = text.trim();

  async function save() {
    if (trimmed === '' || busy) return;
    setBusy(true);
    setFailure(null);
    try {
      const note = await createNote(client, volumeId, documentId, {
        bodyText: trimmed,
        runs: null,
        userTagIds: [],
        projectIds: active ? [active] : [],
        selectedSummaryIds: [],
      });
      await onCreated(note.id);
      closeAtOnce(() => onClose(true));
    } catch (error) {
      setFailure(errorMessage(error));
      setBusy(false);
    }
  }

  return (
    <Modal className="new-note" labelledBy={headingId} initial={field} onCancel={() => onClose()} onClose={() => {}}>
      <h2 id={headingId} tabIndex={-1}>
        {words.newNoteTitle}
      </h2>
      <label htmlFor={fieldId} className="visually-hidden">
        {words.newNoteText}
      </label>
      <textarea ref={field} id={fieldId} rows={6} value={text} onChange={(event) => setText(event.target.value)} />
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="dialog-actions">
        <button type="button" onClick={() => onClose()}>
          {words.newNoteCancel}
        </button>
        <button type="button" className="primary" aria-disabled={trimmed === '' || busy} onClick={() => void save()}>
          {words.newNoteSave}
        </button>
      </div>
    </Modal>
  );
}
