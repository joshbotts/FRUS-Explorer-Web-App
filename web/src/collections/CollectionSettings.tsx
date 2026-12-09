// Collection settings (PLAN's S18d), the iPad editor's ⚙ sheet, in the app's order and words since L44
// (FRUS-Explorer#2058, PLAN's S33a): the name; Template, whose row 1 · Documents opens step 1 under it, as the Mac's
// popover opens a step in place, with its six templates and the seven settings a template sets, and See also; 1.0's
// Analysis & apparatus, until S33b's step 2 takes its place; the note; the title page and introduction; Citations &
// wording; and the Smart Collection rows. Each field saves as it is typed and each switch as it is turned, as the app's
// commits each field from its binding.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { Component, Fragment, lazy, type ReactNode, Suspense, useEffect, useId, useRef, useState } from 'react';
import {
  applyPreset,
  type CollectionChanges,
  type CollectionDetail,
  type DocumentFields,
  linkSavedSearch,
  type Opening,
  openings,
  type PresetId,
  tocStyles,
  undoPreset,
  updateCollection,
} from '../api/collections';
import { errorMessage } from '../api/client';
import { type SavedSearch, savedSearchesQuery } from '../api/searchSets';
import type { CitationStyleName, NoteRun } from '../api/types';
import { projectsQuery } from '../api/userData';
import { copy } from '../copy';
import { runsText } from '../editor/runs';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useActiveProjectId } from '../shell/ProjectPicker';
import { ChosenCheckbox, ChosenSelect } from './chosen';
import { bodyDepthChoices } from './collectionRules';
import { useSaver } from './useSaver';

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
 * each edit sent a moment after the typing stops, or when it is left.
 */
export function SavedText({
  label,
  value,
  placeholder,
  multiline = false,
  hideLabel = false,
  focusOnShow = false,
  onSave,
}: {
  label: string;
  value: string;
  placeholder?: string;
  multiline?: boolean;
  /** Whether the label is read rather than shown, as a field the app names by its prompt alone. */
  hideLabel?: boolean;
  /** Whether the field takes focus when it is first drawn, as one a button has just shown does. */
  focusOnShow?: boolean;
  onSave: (value: string) => Promise<unknown>;
}) {
  const id = useId();
  const field = useRef<HTMLInputElement & HTMLTextAreaElement>(null);
  useEffect(() => {
    if (focusOnShow) field.current?.focus();
  }, [focusOnShow]);
  const [text, setText] = useState(value);
  const [focused, setFocused] = useState(false);
  const saver = useSaver(onSave);
  if (!focused && !saver.pending && value !== text) setText(value);
  const shared = {
    ref: field,
    id,
    value: text,
    placeholder,
    onFocus: () => setFocused(true),
    onBlur: () => {
      setFocused(false);
      saver.flush();
    },
  };
  return (
    <div className="field">
      <label htmlFor={id} className={hideLabel ? 'visually-hidden' : undefined}>
        {label}
      </label>
      {multiline ? (
        <textarea
          {...shared}
          rows={3}
          onChange={(event) => {
            setText(event.target.value);
            saver.change(event.target.value);
          }}
        />
      ) : (
        <input
          {...shared}
          type="text"
          onChange={(event) => {
            setText(event.target.value);
            saver.change(event.target.value);
          }}
        />
      )}
      {saver.failure && (
        <p className="error" role="alert">
          {saver.failure}
        </p>
      )}
    </div>
  );
}

/** A switch, as the note editor's Formatting is drawn. */
export function Switch({
  label,
  detail,
  checked,
  disabled,
  onChange,
}: {
  label: string;
  detail?: string;
  checked: boolean;
  disabled?: boolean;
  onChange: (on: boolean) => void;
}) {
  const detailId = useId();
  return (
    <div className="switch-row">
      <label className="switch">
        <ChosenCheckbox
          role="switch"
          checked={checked}
          disabled={disabled}
          aria-describedby={detail ? detailId : undefined}
          onChoose={onChange}
        />{' '}
        {label}
      </label>
      {detail && (
        <p id={detailId} className="note">
          {detail}
        </p>
      )}
    </div>
  );
}

/** The citation styles, in the kit's order (`CitationStyle.allCases`), as Settings ▸ Reading offers them. */
const citationStyles: CitationStyleName[] = ['historyAtState', 'chicago', 'turabian'];

export function CollectionSettings({ detail, onClose }: { detail: CollectionDetail; onClose: () => void }) {
  const client = useQueryClient();
  const headingId = useId();
  const tocId = useId();
  const introductionId = useId();
  const done = useRef<HTMLButtonElement>(null);
  const projects = useQuery(projectsQuery);
  const active = useActiveProjectId(projects.data);
  const project = projects.data?.items.find((item) => item.id === active);
  // The note's field, once shown, stays while the sheet is open, though its text is cleared.
  const [noteShown, setNoteShown] = useState<'held' | 'added' | null>((detail.note ?? '') !== '' ? 'held' : null);
  // An introduction the formatting editor cannot show as its text reads is edited plain.
  const [plainIntroduction, setPlainIntroduction] = useState<string | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const introduction = useSaver((body: { text: string; runs: NoteRun[] | null }) =>
    updateCollection(client, detail.id, { introductionText: body.text, introductionRuns: body.runs }),
  );
  // Step 1, open under the row, as the Mac's popover opens a step in place; closed, as the app's starts.
  const [documentsOpen, setDocumentsOpen] = useState(false);
  const words = copy.collectionSettings;

  async function change(changes: CollectionChanges) {
    setFailure(null);
    try {
      await updateCollection(client, detail.id, changes);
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
        <button ref={done} type="button" className="primary" onClick={close}>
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
          label={words.nameLabel}
          hideLabel
          value={detail.name}
          placeholder={words.namePlaceholder}
          onSave={(name) => updateCollection(client, detail.id, { name })}
        />
      </section>
      <section aria-labelledby={`${headingId}-steps`}>
        <h3 id={`${headingId}-steps`}>{words.stepsHeader}</h3>
        {/* `CollectionSettingsSteps`' row: its number and name over what it holds, named Step 1, Documents. */}
        <button
          type="button"
          className="step-row"
          aria-expanded={documentsOpen}
          aria-label={words.stepName(1, words.documents)}
          aria-describedby={`${headingId}-documents-value`}
          onClick={() => setDocumentsOpen((open) => !open)}
        >
          <span className="step-title">{words.step(1, words.documents)}</span>
          <span id={`${headingId}-documents-value`} className="step-value">
            {detail.documentsSummary}
          </span>
        </button>
        <p className="note">{words.stepsFooter}</p>
      </section>
      {documentsOpen && <DocumentsStep detail={detail} />}
      <section aria-labelledby={`${headingId}-analysis`}>
        <h3 id={`${headingId}-analysis`}>{words.analysis}</h3>
        <p className="note">{words.analysisHelp}</p>
        <Switch label={words.wordCloud} checked={detail.includeWordCloud} onChange={(on) => void change({ includeWordCloud: on })} />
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
      </section>
      <section aria-labelledby={`${headingId}-note`}>
        <h3 id={`${headingId}-note`}>{words.noteHeader}</h3>
        {noteShown || (detail.note ?? '') !== '' ? (
          <SavedText
            label={words.noteLabel}
            hideLabel
            multiline
            focusOnShow={noteShown === 'added'}
            value={detail.note ?? ''}
            placeholder={words.notePlaceholder}
            onSave={(note) => updateCollection(client, detail.id, { note })}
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
          label={words.subtitleLabel}
          hideLabel
          value={detail.subtitle ?? ''}
          placeholder={words.subtitlePlaceholder}
          onSave={(subtitle) => updateCollection(client, detail.id, { subtitle })}
        />
        {/* The project's name as a suggestion only, never saved unless typed. */}
        <SavedText
          label={words.authorLabel}
          hideLabel
          value={detail.authorLine ?? ''}
          placeholder={project && project.name !== '' ? project.name : words.authorPlaceholder}
          onSave={(authorLine) => updateCollection(client, detail.id, { authorLine })}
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
                rows={5}
                // Typed plain, the formatting goes, as the note editor's plain field drops it.
                onChange={(event) => {
                  const value = event.target.value.replace(/\0/g, ' ');
                  setPlainIntroduction(value);
                  introduction.change({ text: value, runs: null });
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
                    runs={detail.introductionRuns ?? null}
                    text={detail.introductionText ?? ''}
                    autoFocus={false}
                    onChange={(runs) => introduction.change({ text: runsText(runs), runs })}
                    onDiscard={close}
                    onUnreadable={() => setPlainIntroduction(detail.introductionText ?? '')}
                  />
                </Suspense>
              </EditorBoundary>
            </>
          )}
          {introduction.failure && (
            <p className="error" role="alert">
              {introduction.failure}
            </p>
          )}
        </div>
        <Switch label={words.colophon} checked={detail.includeColophon} onChange={(on) => void change({ includeColophon: on })} />
        <Switch
          label={words.projectProvenance}
          checked={detail.includeProjectProvenance}
          onChange={(on) => void change({ includeProjectProvenance: on })}
        />
        <Switch
          label={words.methodAppendix}
          detail={words.methodAppendixDetail}
          checked={detail.includeMethodAppendix}
          onChange={(on) => void change({ includeMethodAppendix: on })}
        />
        <p className="note">{words.frontMatterFooter}</p>
      </section>
      <CitationsRows detail={detail} />
      <SmartCollectionRows detail={detail} />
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

/**
 * Step 1, Documents (`CollectionDocumentsStep`, L44): the six templates, a card each, the one in force drawn chosen, and
 * under them the seven settings a template sets, with the summary prompt and See also, which no template sets. A card
 * writes its seven and nothing else, and a line under its row says what changed, with Undo, which writes the fields
 * back as they were, while the step is open; where no template is in force, a line under the cards names what differs.
 * A section's or a document's own settings, their counts and lists, are S33c's; Next: Apparatus is S33b's.
 */
function DocumentsStep({ detail }: { detail: CollectionDetail }) {
  const client = useQueryClient();
  const stepId = useId();
  const openingId = useId();
  const depthId = useId();
  const promptId = useId();
  const words = copy.collectionSettings;
  const cards = useRef(new Map<PresetId, HTMLButtonElement>());
  // The last template chosen while the step is open, the kit's line of what it changed, and the fields before it.
  const [lastChoice, setLastChoice] = useState<{ preset: PresetId; sentence: string; before: DocumentFields } | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  // Summary only, which the server offers only where a document has a summary stored, and the collection does not hold.
  const summaryOnlyRefused = !detail.bodyDepths.includes('summaryOnly') && detail.defaultBodyDepth !== 'summaryOnly';
  // `.disabled(!bodyDepth.wrappedValue.printsText)`: by the depth shown, which a change sets at once (L46).
  const bodyPrintsText = !detail.bodyDepthsWithoutText.includes(detail.defaultBodyDepth);
  const rows = templateRows(detail.presets);
  // The row whose card made the last choice, under which its line goes: the last row's, where that card is no longer
  // offered, so that its Undo stays.
  const chosenRow = lastChoice === null ? -1 : rows.findIndex((row) => row.some((offered) => offered.id === lastChoice.preset));
  const lineRow = lastChoice === null ? -1 : chosenRow === -1 ? rows.length - 1 : chosenRow;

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
      setLastChoice({ preset, sentence: choice.sentence, before: choice.before });
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function undo(choice: { preset: PresetId; before: DocumentFields }) {
    setFailure(null);
    try {
      await undoPreset(client, detail.id, choice.before);
      setLastChoice(null);
      // The line and its Undo go, so the keyboard goes back to the card that made the change.
      cards.current.get(choice.preset)?.focus();
    } catch (error) {
      setFailure(errorMessage(error));
    }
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
                        ref={(card) => {
                          if (card) cards.current.set(offered.id, card);
                          else cards.current.delete(offered.id);
                        }}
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
        {detail.defaultBodyDepth === 'summaryOnly' && (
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
            </ChosenSelect>
            <p id={`${promptId}-hint`} className="note">
              {words.summaryPromptHint}
            </p>
          </div>
        )}
        <Switch label={words.footnotes} checked={detail.includeFootnotes} onChange={(on) => void change({ includeFootnotes: on })} />
        <Switch label={words.sourceNote} checked={detail.includeSourceNote} onChange={(on) => void change({ includeSourceNote: on })} />
        <Switch
          label={words.seeAlso}
          detail={words.seeAlsoSubtitle}
          checked={detail.defaultIncludeRelatedDocuments}
          onChange={(on) => void change({ defaultIncludeRelatedDocuments: on })}
        />
      </section>
      <section aria-labelledby={`${stepId}-annotations`}>
        <h3 id={`${stepId}-annotations`}>{words.annotations}</h3>
        <Switch label={words.notes} checked={detail.includeNotes} onChange={(on) => void change({ includeNotes: on })} />
        <Switch
          label={words.highlights}
          checked={detail.applyHighlights}
          disabled={!bodyPrintsText}
          onChange={(on) => void change({ applyHighlights: on })}
        />
        <Switch label={words.headnotes} checked={detail.defaultIncludeHeadnote} onChange={(on) => void change({ defaultIncludeHeadnote: on })} />
      </section>
    </>
  );
}

/**
 * Citations & wording (`CollectionCitationsRows`, L43, in the place L44 gives them): the style every citation in the
 * collection's exports prints in, and Wording, a row that opens under it, as the Mac's popover opens it, a field for each
 * label an export prints, each showing the app's word, which prints where the field is left empty. The page's two
 * choices, which the app places under these, are S33e's.
 */
function CitationsRows({ detail }: { detail: CollectionDetail }) {
  const client = useQueryClient();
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
          {words.wordingSubtitle}
        </span>
      </button>
      {wordingOpen && (
        <div className="wording-fields">
          {detail.wording.map((label) => (
            <WordingField key={label.label} collectionId={detail.id} label={label} />
          ))}
        </div>
      )}
    </section>
  );
}

/**
 * One label's field (`CollectionWordingFields`): the app's word beside it, which it shows while empty, named "Contents,
 * printed as"; the collection's own word saved as it is typed, an empty one printing the app's.
 */
function WordingField({ collectionId, label }: { collectionId: string; label: CollectionDetail['wording'][number] }) {
  const client = useQueryClient();
  const id = useId();
  const [text, setText] = useState(label.ownWord ?? '');
  const [focused, setFocused] = useState(false);
  const saver = useSaver((value: string) => updateCollection(client, collectionId, { wording: { [label.label]: value } }));
  if (!focused && !saver.pending && (label.ownWord ?? '') !== text) setText(label.ownWord ?? '');
  const words = copy.collectionSettings;
  return (
    <div className="wording-field">
      <span aria-hidden="true">{label.appWord}</span>
      <input
        id={id}
        type="text"
        value={text}
        placeholder={label.appWord}
        aria-label={words.wordingField(label.appWord)}
        onFocus={() => setFocused(true)}
        onBlur={() => {
          setFocused(false);
          saver.flush();
        }}
        onChange={(event) => {
          setText(event.target.value);
          saver.change(event.target.value);
        }}
      />
      {saver.failure && (
        <p className="error" role="alert">
          {saver.failure}
        </p>
      )}
    </div>
  );
}

/**
 * The Smart Collection rows, last in the iPad's sheet: a linked collection's search, or Saved search not
 * found, with Unlink and what the link does (`SmartCollectionLinkRows`); else Link to Saved Search…, dimmed
 * with the app's line when no search is saved (`SmartCollectionLinkButton`), which opens the picker. Focus
 * goes to the row that takes the pressed one's place once the change is answered.
 */
function SmartCollectionRows({ detail }: { detail: CollectionDetail }) {
  const client = useQueryClient();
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
    if (focusNext.current === 'unlink' && linked) unlinkButton.current?.focus();
    else if (focusNext.current === 'link' && !linked) linkButton.current?.focus();
    else return;
    focusNext.current = null;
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
          <p className="note">{detail.savedSearchName === undefined ? words.smartMissingExplanation : words.smartExplanation}</p>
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
            requestAnimationFrame(() => linkButton.current?.focus());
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
