// Collections (PLAN's S18d), under /api/v1/me/collections: the user's collections, one with its entries
// as the editor shows it, and every change the editor makes, each answered with the collection as it
// then stands, which takes the place of the one held. The Collections list, the Add to Collection
// picker and the Research rail's Collections section are read again after a change, and after an
// import, which can bring collections (`researchImported`). Since S18e, a collection's live preview,
// a page of the server's for the editor's frame, its exports, which the history keeps, and the
// quotation check its export sheet runs. Since S18f, a `.fruscollection` file both ways, a smart
// collection's link to a saved search and its results, Create Static Snapshot, and the headnote card. Since S33f,
// the templates the user saves of step 1's seven, under /api/v1/me/collection-templates, and Same Settings for
// Others…, a document's eight given to others of its collection.
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { servedPath } from './base';
import { counted, ifStillTheirs, underWay } from './changes';
import { ApiError, getJSON, sendFile, sendForFile } from './client';
import type { CitationStyleName, NoteRun, RecordStamp, SummaryReading } from './types';
import { noteOwnVersion, putAnswer, versionToSend } from './recordVersions';
import type { EditorClient } from './roles';
import { change, recordChanged, searchesChanged, withToken } from './userData';

const segment = encodeURIComponent;

/** A collection in the Collections list and the Add to Collection picker. */
export interface CollectionListItem {
  id: string;
  name: string;
  /** What a row prints: the name trimmed, or Untitled Collection. */
  listName: string;
  /** Its document entries. */
  documentCount: number;
  /** What a row says of them, "1 document" or "1,234 documents", in the kit's words. */
  countLine: string;
  /** Linked to a saved search: its row says Smart collection where another counts its documents. */
  isSmart: boolean;
  /** The saved search it is linked to, which supplies its documents. */
  savedSearchId?: string;
  projectIds: string[];
  createdAt?: string;
  lastModified?: string;
  /** Its version, which a change of it names (S38d), and who made it and changed it last; absent only in a test's stand-in. */
  version?: RecordStamp;
}

export interface CollectionList {
  total: number;
  items: CollectionListItem[];
}

/** The kinds of entry, as the kit reads them: `unrecognized` for one a newer build wrote. */
export type CollectionEntryKind = 'document' | 'heading' | 'prose' | 'excerpt' | 'generated' | 'unrecognized';

/** The nine apparatus blocks, in the kit's order (`CollectionGeneratedBlockType.allCases`), which is step 2's. */
export const generatedBlockTypes = [
  'bibliography',
  'chronology',
  'archivalSources',
  'personsIndex',
  'thematicIndex',
  'documentsCited',
  'abbreviations',
  'archivalFilesCited',
  'noteOnTheText',
] as const;
export type GeneratedBlockType = (typeof generatedBlockTypes)[number];

/**
 * The body depths the server takes, in the kit's order (`CollectionBodyDepth.allCases`), Selected passages the fourth
 * since S33d (FRUS-Explorer#2069).
 */
export const bodyDepths = ['full', 'summaryOnly', 'index', 'selectedPassages'] as const;
export type BodyDepth = (typeof bodyDepths)[number];

/**
 * The six templates, in the kit's order (`CollectionPreset.allCases`), named for what they do since FRUS-Explorer#1952,
 * and three renamed by L44 (FRUS-Explorer#2058): `summaries`, `citationsWithSourceNotes` and `fullTextWithEverything`.
 */
export type PresetId =
  | 'fullTextAsPrinted'
  | 'fullTextWithAnnotations'
  | 'summaries'
  | 'citationsWithNotes'
  | 'citationsWithSourceNotes'
  | 'fullTextWithEverything';

/** The contents list's two styles (`CollectionToCStyle.allCases`). */
export const tocStyles = ['citation', 'headerAndDateline'] as const;
export type TocStyle = (typeof tocStyles)[number];

/** Step 1's two openings, in its picker's order (`[CollectionDocumentPlan.Opening.volumeHeading, .citation]`, L43). */
export const openings = ['volumeHeading', 'citation'] as const;
export type Opening = (typeof openings)[number];

/** Between documents' two choices, the kit's `CollectionDocumentBreak` in its order, beside Each format’s own (L48). */
export const documentBreaks = ['newPage', 'runOn'] as const;
export type DocumentBreak = (typeof documentBreaks)[number];

/** The two papers a PDF and a Word file are laid out on, the kit's `CollectionPaperSize` in its order (L48). */
export const paperSizes = ['letter', 'a4'] as const;
export type PaperSize = (typeof paperSizes)[number];

/** One entry, as stored, with what its row shows and the outline's facts for it. */
export interface CollectionEntry {
  id: string;
  kind: CollectionEntryKind;
  sortOrder: number;
  level: number;
  /** The outline's depth: a heading's resolved level, any other entry its heading's, 0 before any. */
  depth: number;
  documentId: string;
  volumeId: string;
  text?: string;
  /** A note block's formatting; absent for none, or for RTF kept until it is edited (`formattingKept`). */
  runs?: NoteRun[];
  formattingKept: boolean;
  titleOverride?: string;
  /** A document's date line (L43), which prints under a title of the reader's. */
  dateLine?: string;
  bodyDepthOverride?: string;
  applyHighlightsOverride?: boolean;
  includeNotesOverride?: boolean;
  includeSourceNoteOverride?: boolean;
  includeFootnotesOverride?: boolean;
  summaryPromptIdOverride?: string;
  includeRelatedDocuments?: boolean;
  includeHeadnote?: boolean;
  /** A heading's headnote default for the documents of its section (L43). */
  headnoteDefault?: boolean;
  /** For a heading: its body depth choice's first item, what it follows, "Follow the collection: Full document" (L44). */
  bodyDepthFollows?: string;
  /** For a document: the headnote default of the section it is in, which its Headnote chip reads after its own (L43). */
  sectionHeadnoteDefault?: boolean;
  headnoteSummaryId?: string;
  researchNoteId?: string;
  selectedNoteIds: string[];
  selectedHighlightIds: string[];
  excerptStart?: number;
  excerptEnd?: number;
  excerptRenderingVersion?: string;
  excerptColorTag?: string;
  generatedBlockType?: string;
  /** A heading's section: the position after its last entry. */
  sectionEnd?: number;
  canIndent: boolean;
  canOutdent: boolean;
  /** A smart collection leaves it out of everything it produces. */
  leftOut: boolean;
  /** Another document entry holds the same document. */
  isDuplicate: boolean;
  header?: string;
  volumeTitle?: string;
  dateISO?: string;
  /** For a document: how many notes its document has. */
  noteCount?: number;
  /** What it holds of the reader's that its delete would take, which its row asks about first; absent for a row that goes at once. */
  holds?: EntryHolding;
  /**
   * For a document of a static collection at Selected passages, its own depth or the one it follows (L46): its row's chip
   * before its document is read, what the entry offers as if each of its passages printed; `collectionPassagesQuery` reads
   * what prints.
   */
  passages?: PassagesChip;
}

/** A document row's chip at Selected passages (L46, `EntryPassagesChip`): its words, and what it says in full, which it is read as. */
export interface PassagesChip {
  chip: string;
  sentence: string;
}

/** What each document of a static collection at Selected passages prints (L46), read as its export resolves it. */
export interface CollectionPassages {
  entries: { entryId: string; passages: PassagesChip }[];
}

/** What a row holds that its delete would take, the app's `CollectionEntryDeletion.Holding` (FRUS-Explorer#1941). */
export type EntryHolding = 'noteBlockText' | 'sectionDefaults' | 'documentHeadnote' | 'documentSettings';

/** One collection, as its editor shows it. */
export interface CollectionDetail {
  id: string;
  name: string;
  listName: string;
  note?: string;
  subtitle?: string;
  authorLine?: string;
  introductionText?: string;
  introductionRuns?: NoteRun[];
  introductionFormattingKept: boolean;
  includeColophon: boolean;
  includeProjectProvenance: boolean;
  includeMethodAppendix: boolean;
  projectIds: string[];
  savedSearchId?: string;
  /** The linked saved search's name; absent for none, or for one the user no longer has. */
  savedSearchName?: string;
  /** Whether that search filters by a tag the user has deleted since, which leaves the collection with no documents. */
  savedSearchTagDeleted?: boolean;
  takesHandAddedEntries: boolean;
  defaultBodyDepth: string;
  includeFootnotes: boolean;
  includeSourceNote: boolean;
  tocStyle: string;
  applyHighlights: boolean;
  includeNotes: boolean;
  includeWordCloud: boolean;
  defaultIncludeHeadnote: boolean;
  summaryPromptId?: string;
  /** Whether a document of it has a stored summary: only then are Summary only and Summaries with overview offered. */
  summariesAvailable: boolean;
  /** The body depths a picker offers. */
  bodyDepths: string[];
  /**
   * The body depths whose body prints no text (`CollectionBodyDepth.printsText`), at which Highlights in body, which needs
   * the text (L46), is dimmed: read with the depth shown, which a change sets before the server answers.
   */
  bodyDepthsWithoutText: string[];
  /** The templates offered, with whether each is in force: its seven step-1 settings the collection's (L44). */
  presets: { id: PresetId; active: boolean }[];
  /**
   * The templates the user saved (L47), listed under the six as Your Templates in the kit's order, each with its card's
   * line, the kit's, and whether it is in force: its seven the collection's.
   */
  savedTemplates: SavedTemplate[];
  /** Why Save as Template… is not offered, the kit's line under it: a template has these seven already. */
  saveRefusal?: string;
  /** Step 1's row's words, the kit's: the template in force, one of the six or a saved one, or the nearest and how many differ. */
  documentsSummary: string;
  /** The kit's line under step 1's templates for documents no template's, naming each setting that differs. */
  documentsDifferences?: string;
  /** Which line leads a document with no title of the author's (L43). */
  opening: Opening;
  /** See also for the collection (L43). */
  defaultIncludeRelatedDocuments: boolean;
  /** The style every citation in its exports prints in (L43). */
  citationStyle: CitationStyleName;
  /** Between documents (L48): where its exports break the page between documents; absent for Each format’s own. */
  documentBreak?: DocumentBreak;
  /** Page numbers in Word (L48): whether the Word file numbers its pages. */
  pageNumbersInWord: boolean;
  /** Step 2's row's words, the kit's: the contents list's style, the word cloud where it prints, and the blocks (L44). */
  apparatusSummary: string;
  /** The blocks the outline has a row of, in step 2's order: step 2's ticks. */
  apparatusBlocks: string[];
  /** Each block's line of coverage, the kit's, where it has one: under its tick and on its row (L50). */
  blockCoverage: { type: string; line: string }[];
  /** Whether step 2 says under the Note on the Text's tick what the Note would say (L58). */
  wantsNoteOnTheText: boolean;
  /** Suggested for…'s templates, the one for these documents first, each with its shortcut's name, the kit's. */
  apparatusSuggestions: { template: PresetId; title: string }[];
  /** The one tap under step 2's row: the template whose suggested set it adds, and its label, the kit's; absent for none. */
  apparatusOffer?: { template: PresetId; label: string };
  /** Wording's labels in the kit's order, each with the app's word and the collection's own (L43). */
  wording: { label: string; appWord: string; ownWord?: string }[];
  /** The user's summary prompts, by name. */
  prompts: { id: string; name: string }[];
  /**
   * Step 1's "2 set their own" under each setting some of its sections or documents set for themselves (L44), in the
   * kit's order: the rows that do, each named and with its value. A setting no row sets is absent.
   */
  ownSettings: OwnSetting[];
  documentCount: number;
  /** The volumes of its documents the server's folder lacks, which the preview shows as citations (S18e). */
  volumesNotHeld: string[];
  /** The preview's bar over them, the kit's sentence in the server's words; absent for none. */
  volumesNotHeldLine?: string;
  entries: CollectionEntry[];
  createdAt?: string;
  lastModified?: string;
  /**
   * Its version, which each of the editor's changes names (S38d), and who made it and changed it last: its entries are
   * its parts. Absent only in a test's stand-in.
   */
  version?: RecordStamp;
}

/** A template the user saved, as step 1's card shows it (L47). */
export interface SavedTemplate {
  id: string;
  name: string;
  /** What the card says it writes, the kit's: "Full text · footnotes · notes · the volume’s heading leads". */
  line: string;
  active: boolean;
}

/** A template's seven, by the names the server gives them. */
export interface TemplateDocuments {
  opening: string;
  bodyDepth: string;
  footnotes: boolean;
  sourceNote: boolean;
  notes: boolean;
  highlights: boolean;
  headnotes: boolean;
}

/** A template the user saved, as the server keeps it (L47). */
export interface CollectionTemplate {
  id: string;
  name: string;
  line: string;
  documents: TemplateDocuments;
  createdAt?: string;
  lastModified?: string;
  /** Its version, which a change of it names (S38d), and who made it and changed it last; absent only in a test's stand-in. */
  version?: RecordStamp;
}

/** What Save Template did: the template, the kit's line, and the collection it was saved from as it then stands. */
export interface TemplateSave {
  template: CollectionTemplate;
  sentence: string;
  collection: CollectionDetail;
}

/** What a deleted template's Undo sends back to save it again under its id. */
export interface TemplateRestore {
  name: string;
  documents: TemplateDocuments;
  createdAt?: string;
}

/** What Delete Template did: the kit's line, and what its Undo sends back. */
export interface TemplateDeletion {
  sentence: string;
  restore: TemplateRestore;
}

/**
 * What Same Settings for Others… shows of a document (L47): its name as its row in a setting's list names it, each of the
 * eight it gives with its choice in the words its settings show, and the documents that can take them.
 */
export interface SameSettingsSheet {
  entryId: string;
  sourceName: string;
  settings: { setting: CascadingSetting; label: string; value: string }[];
  targets: { entryId: string; name: string; volumeId: string; documentId: string }[];
}

/** A document's own choices for the eight, each absent where it follows (`CollectionEntryChoices`). */
export interface EntryChoiceValues {
  bodyDepth?: string;
  summaryPromptId?: string;
  footnotes?: boolean;
  sourceNote?: boolean;
  seeAlso?: boolean;
  notes?: boolean;
  highlights?: boolean;
  headnote?: boolean;
}

/** What a copy's Undo writes back: each target's eight as they were. */
export interface SameSettingsUndo {
  before: { entryId: string; choices: EntryChoiceValues }[];
}

/** What Give These Settings did: the collection then, the kit's line, and what Undo writes back. */
export interface SameSettingsEdit {
  collection: CollectionDetail;
  sentence: string;
  undo: SameSettingsUndo;
}

/** A setting a section or a document sets for itself, the kit's `CollectionSetting` but the opening (L44). */
export type CascadingSetting =
  | 'bodyDepth'
  | 'summaryPrompt'
  | 'footnotes'
  | 'sourceNote'
  | 'seeAlso'
  | 'notes'
  | 'highlights'
  | 'headnotes';

/** The rows that set one setting for themselves, which step 1 counts under it and lists with Clear (L44). */
export interface OwnSetting {
  setting: CascadingSetting;
  /** "1 sets its own", "2 set their own", the app's. */
  count: string;
  /** Each row's id, its name (a section's heading, a document's title or heading) and the value it sets. */
  rows: { entryId: string; name: string; value: string }[];
}

/** A collection after a change that added entries, with the ids it added. */
export interface CollectionEdit {
  collection: CollectionDetail;
  entryIds: string[];
}

/**
 * A Sort by Date's two orders, each every entry's id in its place (`CollectionDateSort`, L173): the reader's own, which its
 * Undo puts back, and the one the sort left, which the Undo is offered while it stands.
 */
export interface DateSortOrders {
  before: string[];
  after: string[];
}

/** What a Sort by Date did: the collection, the app's line that says it, and its Undo's orders, none where nothing moved. */
export interface DateSortEdit {
  collection: CollectionDetail;
  sentence: string;
  undo?: DateSortOrders;
}

/** What the inspector shows of a document entry, or of a heading's section defaults. */
export interface EntryInspector {
  entryId: string;
  kind: 'document' | 'heading';
  sectionTitle?: string;
  documentId: string;
  volumeId: string;
  header?: string;
  volumeTitle?: string;
  /** The Title override's placeholder: the citation in the collection's style, plain, else the volume and the document's id. */
  derivedTitle?: string;
  /** Each note, with the opening words of its preview, which name its checkbox. */
  notes: { id: string; preview: string; opening: string; included: boolean }[];
  /**
   * Each highlight, with its passage's opening words, which name its checkbox; a passage's colour names one with none.
   * `leftOut` marks a passage the export leaves out at Selected passages (L113).
   */
  highlights: { id: string; colorTag: string; text?: string; opening?: string; included: boolean; leftOut: boolean }[];
  tags: string[];
  /** The AI summary row's: its text as stored, its prompt's name, and as the row shows it, `readerText`. */
  summary?: { text: string; promptName?: string; reading: SummaryReading };
  /**
   * Each choice's first item, what it follows where the entry sets none (L44), by setting: "Follow the section: On",
   * "Follow the collection: Full document". A section's follows the sections around it, a document's the sections it is in.
   */
  follows: Record<CascadingSetting, string>;
  /** For a document: whether the headnote it follows is on, its section's default else the collection's. */
  followsHeadnote?: boolean;
  excerpts: { id: string; text: string }[];
  sourceNote?: string;
  /** For a document: whether it has a summary stored, without which Summary only is not offered. */
  summaryOnlyOffered?: boolean;
  /** For a document: the summary its headnote card shows, with who wrote it and the chip that says so (L69). */
  headnote?: {
    summaryId: string;
    text: string;
    reading: SummaryReading;
    authorship: string;
    isDraft: boolean;
    writer: HeadnoteWriter;
  };
  /**
   * For a document: whose headnote Edit's save is (L83), `aiEdited` over Apple Intelligence's text or an edit of it, where
   * Write Your Own is offered and the editor says so, else `userWritten`.
   */
  headnoteEditAuthorship?: 'aiEdited' | 'userWritten';
  /**
   * For a document at Selected passages, its own depth or the one it follows (L46): the passages a collection file brought,
   * each with whether the export leaves it out, marked only while they print; whether they print, which they do until a
   * highlight is selected; and what the export prints of the document, `notFound` where a passage's words are not found.
   */
  passages?: {
    fromFile: { text: string; colorTag: string; leftOut: boolean }[];
    fromFilePrints: boolean;
    sentence: string;
    notFound: boolean;
  };
}

/** The headnote card's chip (L69): who wrote the headnote, and the line its export prints under it, which it is read as. */
export interface HeadnoteWriter {
  kind: 'appleIntelligence' | 'person' | 'personFromDraft' | 'unnamedFromDraft' | 'yours' | 'unnamed';
  /** The person's name, for `person` and `personFromDraft`. */
  name?: string;
  /** "Headnote by Ana Ruiz", in the collection's word for a headnote; absent where the export prints none. */
  exportLine?: string;
}

/** The collections that hold a document among their documents. */
export interface DocumentCollections {
  volumeId: string;
  documentId: string;
  items: { id: string; listName: string }[];
}

/** A collection's own fields as the editor sends a change to them. */
export interface CollectionChanges {
  name?: string;
  note?: string;
  subtitle?: string;
  authorLine?: string;
  introductionText?: string;
  introductionRuns?: NoteRun[] | null;
  includeColophon?: boolean;
  includeProjectProvenance?: boolean;
  includeMethodAppendix?: boolean;
  defaultBodyDepth?: string;
  includeFootnotes?: boolean;
  includeSourceNote?: boolean;
  tocStyle?: string;
  applyHighlights?: boolean;
  includeNotes?: boolean;
  includeWordCloud?: boolean;
  defaultIncludeHeadnote?: boolean;
  summaryPromptId?: string | null;
  /** Link to Saved Search…'s pick, or null for Unlink. */
  savedSearchId?: string | null;
  opening?: Opening;
  defaultIncludeRelatedDocuments?: boolean;
  citationStyle?: CitationStyleName;
  /** Wording's fields, a label's name to its text: an empty one, or the app's word, prints the app's word. */
  wording?: Record<string, string>;
  /** Between documents (L48), or null for Each format’s own. */
  documentBreak?: DocumentBreak | null;
  pageNumbersInWord?: boolean;
}

/**
 * The stored fields step 1's seven are read from, as a template's choice found them, each absent where it was unset:
 * its Undo writes them back exactly (`Collection.DocumentFields`, L44).
 */
export interface DocumentFields {
  opening?: string;
  defaultBodyDepth?: string;
  footnoteStyle?: string;
  includeFootnotes?: boolean;
  includeSourceNote?: boolean;
  includeNotes?: boolean;
  applyHighlights?: boolean;
  defaultIncludeHeadnote?: boolean;
}

/** A template chosen in step 1: the collection then, the kit's line of what changed, and what Undo writes back. */
export interface TemplateChoice {
  collection: CollectionDetail;
  sentence: string;
  before: DocumentFields;
}

/**
 * What a change in step 2 put back on Undo (`CollectionApparatusRows.Undo`, L44): each block row it removed, by its place
 * and type, the rows it inserted, and the contents list's style and the word cloud as they were stored.
 */
export interface ApparatusUndo {
  removed: { index: number; type: string }[];
  added: string[];
  tocStyle?: string;
  includeWordCloud?: boolean;
}

/** A change in step 2: the collection then, the kit's line of what changed, and what Undo puts back. */
export interface ApparatusEdit {
  collection: CollectionDetail;
  sentence: string;
  undo: ApparatusUndo;
}

/**
 * One of step 2's changes: a shortcut, All or None; Suggested for… a template; a block's tick; or the one tap under its
 * row, which adds the suggested set of the template in force.
 */
export type ApparatusChoice =
  | { shortcut: 'all' | 'none' }
  | { suggested: PresetId }
  | { block: GeneratedBlockType; ticked: boolean }
  | { offer: true };

/** An entry's fields as its row and the inspector send a change to them; null follows the section or the collection. */
export interface EntryChanges {
  text?: string;
  runs?: NoteRun[] | null;
  titleOverride?: string;
  /** A document's date line; empty clears it. */
  dateLine?: string;
  bodyDepthOverride?: string | null;
  applyHighlightsOverride?: boolean | null;
  includeNotesOverride?: boolean | null;
  includeSourceNoteOverride?: boolean | null;
  includeFootnotesOverride?: boolean | null;
  summaryPromptIdOverride?: string | null;
  includeRelatedDocuments?: boolean | null;
  includeHeadnote?: boolean | null;
  /** A heading's headnote default for its section. */
  headnoteDefault?: boolean | null;
  highlight?: { id: string; included: boolean };
  note?: { id: string; included: boolean };
}

export interface DocumentRef {
  volumeId: string;
  documentId: string;
}

const base = '/api/v1/me/collections';
const templatesBase = '/api/v1/me/collection-templates';

/** A collection's id as the cache and the queues hold it, in the Mac's uppercase, whatever case an address gives it. */
const keyOf = (id: string) => id.toUpperCase();

/** The user's collections, the most recently changed first. */
export const collectionsQuery = queryOptions({
  queryKey: ['collections'],
  queryFn: ({ signal }) => getJSON<CollectionList>(base, undefined, signal),
  staleTime: 30_000,
  retry: false,
});

/** One collection, as the editor shows it. */
export function collectionQuery(id: string) {
  return queryOptions({
    queryKey: ['collection', keyOf(id)],
    queryFn: ({ signal }) => getJSON<CollectionDetail>(`${base}/${segment(id)}`, undefined, signal),
    staleTime: 30_000,
    retry: false,
  });
}

/** The inspector of one entry, read afresh each time it opens. */
export function entryInspectorQuery(collectionId: string, entryId: string) {
  return queryOptions({
    queryKey: ['collectionInspector', keyOf(collectionId), keyOf(entryId)],
    queryFn: ({ signal }) =>
      getJSON<EntryInspector>(`${base}/${segment(collectionId)}/entries/${segment(entryId)}/inspector`, undefined, signal),
    staleTime: 0,
    retry: false,
  });
}

/**
 * What each document of a collection at Selected passages prints (L46), which its rows' chips show once it is read, as the
 * app's chip reads its document when it appears; `signature` is what the read depends on, as the detail says it
 * (`passagesSignature`), so that a changed row is read again.
 */
export function collectionPassagesQuery(collectionId: string, signature: string) {
  return queryOptions({
    queryKey: ['collectionPassages', keyOf(collectionId), signature],
    queryFn: ({ signal }) => getJSON<CollectionPassages>(`${base}/${segment(collectionId)}/passages`, undefined, signal),
    staleTime: 30_000,
    retry: false,
  });
}

/** The collections that hold a document, for the Research rail. */
export function documentCollectionsQuery(volumeId: string, documentId: string) {
  return queryOptions({
    queryKey: ['documentCollections', volumeId, documentId],
    queryFn: ({ signal }) =>
      getJSON<DocumentCollections>(
        `/api/v1/me/volumes/${segment(volumeId)}/documents/${segment(documentId)}/collections`,
        undefined,
        signal,
      ),
    staleTime: 30_000,
    retry: false,
  });
}

/**
 * Same Settings for Others… of one document, read afresh each time it opens and whenever the collection's `version`
 * changes, once the changes sent are answered.
 */
export function sameSettingsQuery(collectionId: string, entryId: string, version: number) {
  return queryOptions({
    queryKey: ['collectionSameSettings', keyOf(collectionId), keyOf(entryId), version],
    queryFn: async ({ signal }) => {
      await whenAnswered(collectionId);
      return getJSON<SameSettingsSheet>(`${base}/${segment(collectionId)}/entries/${segment(entryId)}/same-settings`, undefined, signal);
    },
    staleTime: 0,
    retry: false,
  });
}

/** Whether the server has no such collection: deleted elsewhere. */
export const collectionGone = (error: unknown) => error instanceof ApiError && error.code === 'COLLECTION_NOT_FOUND';

/**
 * The formats a collection exports to here, the app's `ExportFormat` raw values, in its grid's order:
 * PDF while the server's PDF service answers (S25a).
 */
export const exportFormats = ['pdf', 'html', 'docx', 'bibtex', 'zoteroJSON', 'fruscollection'] as const;
export type ExportFormat = (typeof exportFormats)[number];

/**
 * `ExportFormat.printsOnPaper` (L48): the PDF and the Word file are laid out on paper, Letter or A4; a web page is
 * printed on the paper its browser's print dialog chooses, and the other three print no pages.
 */
export const printsOnPaper = (format: ExportFormat): boolean => format === 'pdf' || format === 'docx';

/** `ExportFormat.drawsWordCloud`: the app's PDF, web page and Word file draw the collection's word cloud; the other three have no place for one. */
export const drawsWordCloud = (format: ExportFormat): boolean => format === 'pdf' || format === 'html' || format === 'docx';

/** A smart collection's results, which the preview's bar counts. */
export interface SmartResults {
  total: number;
  items: DocumentRef[];
}

/** A smart collection's results, run again each time the preview is built. */
export function smartResultsQuery(id: string) {
  return queryOptions({
    queryKey: ['collectionResults', keyOf(id)],
    queryFn: async ({ signal }) => {
      await whenAnswered(id);
      return getJSON<SmartResults>(`${base}/${segment(id)}/results`, undefined, signal);
    },
    staleTime: 0,
    retry: false,
  });
}

/** `CollectionPreviewView.initialDocumentCap`: the documents the preview shows until Render All. */
export const previewDocumentCap = 20;

/** What the export sheet's check of a collection's quotations says. */
export interface ExcerptCheck {
  /** The sentence above Export, or none when there is nothing to say. */
  summary?: string;
  /** A quotation was not found in the document it names. */
  hasFailures: boolean;
  verified: number;
}

/** What each export of a collection prints, one for each format it exports to. */
export interface ExportSentences {
  formats: ExportSentence[];
}

/** What an export in one format prints, in the kit's sentence over what the server counted. */
export interface ExportSentence {
  format: ExportFormat;
  sentence: string;
  /** What the server lacks for it, in the words the export would stop with, or none when nothing stops it. */
  lacks?: string;
}

/** The browser's time zone, which an export's dates are read in, as the app reads them in the device's. */
export function browserTimeZone(): string {
  try {
    return Intl.DateTimeFormat().resolvedOptions().timeZone || 'UTC';
  } catch {
    // A browser that names no zone gets UTC's dates, as the method appendix does.
    return 'UTC';
  }
}

/**
 * The address of a collection's live preview, the server's page for the editor's frame: the first 20
 * documents, or all of them after Render All. The frame is sent to it again after each change.
 */
export function previewURL(id: string, renderAll: boolean): string {
  const query = new URLSearchParams({ renderAll: String(renderAll), timeZone: browserTimeZone() });
  return `${servedPath(`${base}/${segment(id)}/preview`)}?${query.toString()}`;
}

/**
 * What each export prints, counted each time the export sheet opens, as the app's sheet counts it, over the collection the
 * server holds once the changes sent are answered.
 */
export function exportSentencesQuery(id: string) {
  return queryOptions({
    queryKey: ['collectionExportSentences', keyOf(id)],
    queryFn: async ({ signal }) => {
      await whenAnswered(id);
      return getJSON<ExportSentences>(`${base}/${segment(id)}/export-sentences`, undefined, signal);
    },
    staleTime: 0,
    gcTime: 0,
    retry: false,
  });
}

/** The quotation check, run each time the export sheet opens, as the app's sheet runs its own, over the collection the server holds once the changes sent are answered. */
export function excerptCheckQuery(id: string) {
  return queryOptions({
    queryKey: ['collectionExcerptCheck', keyOf(id)],
    queryFn: async ({ signal }) => {
      await whenAnswered(id);
      return getJSON<ExcerptCheck>(`${base}/${segment(id)}/excerpt-check`, undefined, signal);
    },
    staleTime: 0,
    gcTime: 0,
    retry: false,
  });
}

/**
 * Exports a collection as the sheet's chosen format, once the changes sent to it are answered: the
 * file the server's exporter writes, with the name it gives, which the history then lists. The native
 * file carries the reader's notes when the sheet's switch says so; a PDF and a Word file are laid out on
 * the paper this browser keeps, once it has chosen one (S33e), as the app's sheet passes the device's.
 */
export async function exportCollection(
  client: QueryClient,
  id: string,
  format: ExportFormat,
  { includeNotes = false, paperSize = null }: { includeNotes?: boolean; paperSize?: PaperSize | null } = {},
): Promise<{ blob: Blob; name: string }> {
  const body = {
    format,
    timeZone: browserTimeZone(),
    ...(format === 'fruscollection' ? { includeNotes } : {}),
    ...(printsOnPaper(format) && paperSize !== null ? { paperSize } : {}),
  };
  const path = `${base}/${segment(id)}/export`;
  const file = await onceAnswered(id, () => counted(() => withToken(client, (token) => sendForFile(path, token, body, 'Untitled Collection'))));
  void client.invalidateQueries({ queryKey: ['history'] });
  return file;
}

/**
 * After a change to a collection: the one held takes the answer's place, and the lists that name
 * collections are read again where they are next shown: the list, the rail's memberships, Project
 * Home's tally of what a project files.
 */
function collectionChanged(client: QueryClient, detail?: CollectionDetail) {
  if (detail) putAnswer(client, collectionQuery(detail.id).queryKey, shown(detail.id, detail));
  void client.invalidateQueries({ queryKey: ['collections'] });
  void client.invalidateQueries({ queryKey: ['documentCollections'] });
  void client.invalidateQueries({ queryKey: ['collectionInspector'] });
  // The rows' read at Selected passages: the one a changed row needs is read under its new signature, and those held
  // are read again where they are next shown.
  void client.invalidateQueries({ queryKey: ['collectionPassages'], refetchType: 'none' });
  void client.invalidateQueries({ queryKey: ['collectionResults'] });
  void client.invalidateQueries({ queryKey: ['projectHome'] });
  void client.invalidateQueries({ queryKey: ['projects'], refetchType: 'none' });
}

/**
 * Each collection's changes, one at a time: a change is sent once the one before it is answered, so
 * the answers come in the order the changes were made, and the newest stands, as the editor's live
 * saves one after another leave the model. Each is under way from when it is made, for the way to
 * another space (S39a).
 */
const queues = new Map<string, Promise<unknown>>();

function inTurn<T>(id: string, send: () => Promise<T>): Promise<T> {
  const key = keyOf(id);
  const before = queues.get(key) ?? Promise.resolve();
  const sends = ifStillTheirs(send);
  const next = underWay(() => before.then(sends, sends));
  const settled = next.then(
    () => undefined,
    () => undefined,
  );
  queues.set(key, settled);
  void settled.then(() => {
    if (queues.get(key) === settled) queues.delete(key);
  });
  return next;
}

/** Once every change sent to the collection so far is answered, so that what the server holds is what was shown. */
export function whenAnswered(id: string): Promise<void> {
  return queues.get(keyOf(id))?.then(() => undefined) ?? Promise.resolve();
}

/** `send`, made of the collection as it is shown now, once every change sent to it so far is answered. */
export function onceAnswered<T>(id: string, send: () => Promise<T>): Promise<T> {
  return whenAnswered(id).then(ifStillTheirs(send));
}

/**
 * The changes sent and not yet answered, for each collection, each shown at once over the copy held,
 * so that a switch or a choice shows what was chosen, and a second press reads it, until the server's
 * answer stands; an answer to an earlier change is shown with the later ones over it.
 */
const unanswered = new Map<string, ((detail: CollectionDetail) => CollectionDetail)[]>();

/** `detail` with the collection's unanswered changes over it. */
function shown(id: string, detail: CollectionDetail): CollectionDetail {
  return (unanswered.get(keyOf(id)) ?? []).reduce((held, patch) => patch(held), detail);
}

/**
 * The version of the collection the page shows, which a change made now was made from (S38d), carried past the page's
 * own changes answered since as it is sent (`api/recordVersions.ts`); none where the page holds none.
 */
function versionShown(client: QueryClient, id: string): number | undefined {
  return client.getQueryData<CollectionDetail>(collectionQuery(id).queryKey)?.version?.number;
}

/**
 * The version a change names: `explicit` where the caller held the collection's version itself (a list's row), none
 * where it holds none to name (`null`, an add from a screen that shows no collection), else the version the page shows.
 */
type VersionRead = number | null | undefined;

function versionRead(client: QueryClient, id: string, explicit: VersionRead): number | undefined {
  return explicit === null ? undefined : (explicit ?? versionShown(client, id));
}

/** What a collection's change is answered with: the collection as it then stands, or that with what the change made. */
type CollectionAnswer = CollectionDetail | CollectionEdit | TemplateChoice | ApparatusEdit | TemplateSave | SameSettingsEdit | DateSortEdit;

/**
 * Sends a collection's change, its answer taking the held one's place; one deleted elsewhere leaves; one refused because
 * the collection changed after the version it names (S38d) is read again, so the page shows it as it stands.
 */
async function send<T extends CollectionAnswer>(
  client: EditorClient,
  id: string,
  method: 'POST' | 'PUT' | 'PATCH' | 'DELETE',
  path: string,
  body?: unknown,
  settle?: () => void,
  read?: number,
): Promise<T> {
  const version = versionToSend('collection', id, read);
  try {
    const answer = (await change<T>(client, method, path, body, version))!;
    settle?.();
    const made: CollectionDetail | { collection: CollectionDetail } = answer;
    const detail = 'collection' in made ? made.collection : made;
    noteOwnVersion('collection', id, version, detail.version?.number);
    collectionChanged(client, detail);
    return answer;
  } catch (error) {
    settle?.();
    if (collectionGone(error)) {
      client.removeQueries({ queryKey: collectionQuery(id).queryKey });
      collectionChanged(client);
    }
    if (recordChanged(error)) {
      void client.invalidateQueries({ queryKey: collectionQuery(id).queryKey });
      collectionChanged(client);
    }
    throw error;
  }
}

/** A collection's change, sent in its turn, from the version the page shows as it is made, or `version`. */
function changed<T extends CollectionAnswer>(
  client: EditorClient,
  id: string,
  method: 'POST' | 'PUT' | 'PATCH' | 'DELETE',
  path: string,
  body?: unknown,
  version?: VersionRead,
): Promise<T> {
  const read = versionRead(client, id, version);
  return inTurn(id, () => send<T>(client, id, method, path, body, undefined, read));
}

/**
 * A change shown at once, `patch` over the copy held until its answer comes; a refusal reads the
 * collection again, as the server holds it. It names `version`, the one a field's text was read from, or else the
 * version the page shows as it is made.
 */
function showing<T extends CollectionDetail | ApparatusEdit = CollectionDetail>(
  client: EditorClient,
  id: string,
  patch: (detail: CollectionDetail) => CollectionDetail,
  method: 'POST' | 'PATCH',
  path: string,
  body: unknown,
  version?: number,
): Promise<T> {
  const key = keyOf(id);
  const read = versionRead(client, id, version);
  unanswered.set(key, [...(unanswered.get(key) ?? []), patch]);
  const query = collectionQuery(id).queryKey;
  const held = client.getQueryData<CollectionDetail>(query);
  if (held) client.setQueryData(query, patch(held));
  const settle = () => {
    const rest = (unanswered.get(key) ?? []).filter((pending) => pending !== patch);
    if (rest.length > 0) unanswered.set(key, rest);
    else unanswered.delete(key);
  };
  return inTurn(id, () => send<T>(client, id, method, path, body, settle, read)).catch((error: unknown) => {
    // One that was never sent has settled nothing yet.
    settle();
    void client.invalidateQueries({ queryKey: query });
    throw error;
  });
}

/** The fields of a collection's own a switch or a choice sets, which a change shows at once. */
const shownCollectionFields = [
  'includeColophon',
  'includeProjectProvenance',
  'includeMethodAppendix',
  'defaultBodyDepth',
  'includeFootnotes',
  'includeSourceNote',
  'tocStyle',
  'applyHighlights',
  'includeNotes',
  'includeWordCloud',
  'defaultIncludeHeadnote',
  'summaryPromptId',
  'opening',
  'defaultIncludeRelatedDocuments',
  'citationStyle',
  'documentBreak',
  'pageNumbersInWord',
] as const;

/** An entry's own settings, which a change shows at once; null follows, which the entry holds as none. */
const shownEntryFields = [
  'bodyDepthOverride',
  'applyHighlightsOverride',
  'includeNotesOverride',
  'includeSourceNoteOverride',
  'includeFootnotesOverride',
  'summaryPromptIdOverride',
  'includeRelatedDocuments',
  'includeHeadnote',
  'headnoteDefault',
] as const;

/** The Mac's New Collection: a name, in the project the user works in. */
export async function createCollection(client: EditorClient, name: string): Promise<CollectionDetail> {
  const made = (await change<CollectionDetail>(client, 'POST', base, { name }))!;
  collectionChanged(client, made);
  return made;
}

export function updateCollection(client: EditorClient, id: string, changes: CollectionChanges, version?: number): Promise<CollectionDetail> {
  const patch = (detail: CollectionDetail): CollectionDetail => {
    const next: Record<string, unknown> = { ...detail };
    for (const field of shownCollectionFields) {
      if (field in changes) next[field] = changes[field] ?? undefined;
    }
    return next as unknown as CollectionDetail;
  };
  return showing(client, id, patch, 'PATCH', `${base}/${segment(id)}`, changes, version);
}

/**
 * The list's Rename, the app's Rename Collection alert (FRUS-Explorer#1831), sent in its turn: the server
 * commits the name as the alert's Save does, and a name left empty keeps the old one. From `version`, the
 * row's, which the list read.
 */
export function renameCollection(client: EditorClient, id: string, name: string, version?: number): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/rename`, { name }, version);
}

/**
 * Deletes a collection, its entries and their headnote drafts, from `version`, the row's; one deleted elsewhere is
 * deleted, and one changed since its row was read is not (S38d), and the list is read again.
 */
export async function deleteCollection(client: EditorClient, id: string, version?: number): Promise<void> {
  try {
    await change(client, 'DELETE', `${base}/${segment(id)}`, undefined, versionToSend('collection', id, version));
  } catch (error) {
    if (recordChanged(error)) collectionChanged(client);
    if (!collectionGone(error)) throw error;
  }
  client.removeQueries({ queryKey: collectionQuery(id).queryKey });
  collectionChanged(client);
}

export async function duplicateCollection(client: EditorClient, id: string): Promise<CollectionDetail> {
  const made = (await change<CollectionDetail>(client, 'POST', `${base}/${segment(id)}/duplicate`))!;
  collectionChanged(client, made);
  return made;
}

/** Import Collection…: a `.fruscollection` file as it is, which becomes a new collection, with any notes it carries. */
export async function importCollectionFile(client: EditorClient, file: Blob): Promise<CollectionDetail> {
  const made = await counted(() => withToken(client, (token) => sendFile<CollectionDetail>(`${base}/import`, token, file, 'application/json')));
  collectionChanged(client, made);
  // The notes it brought are the reader's now, on their documents, and the search finds them.
  for (const key of ['notes', 'documentNotes', 'note']) void client.invalidateQueries({ queryKey: [key] });
  searchesChanged(client);
  return made;
}

/** Create Static Snapshot: the smart collection's results now, as a new collection of their documents. */
export async function snapshotCollection(client: EditorClient, id: string): Promise<CollectionDetail> {
  // Of the collection as the server holds it once the changes sent are answered, its name among them.
  const made = (await onceAnswered(id, () => change<CollectionDetail>(client, 'POST', `${base}/${segment(id)}/snapshot`)))!;
  collectionChanged(client, made);
  return made;
}

/** Link to Saved Search…'s pick, or null for Unlink, which changes what the collection takes. */
export function linkSavedSearch(client: EditorClient, id: string, savedSearchId: string | null): Promise<CollectionDetail> {
  return changed(client, id, 'PATCH', `${base}/${segment(id)}`, { savedSearchId });
}

/** A template's card in step 1: its seven settings written and nothing else, with the line of what changed (L44). */
export function applyPreset(client: EditorClient, id: string, preset: PresetId): Promise<TemplateChoice> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/preset`, { preset });
}

/** The choice's Undo: the fields written back as the choice found them. */
export function undoPreset(client: EditorClient, id: string, before: DocumentFields): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/preset/undo`, { before });
}

/** A saved template's card in step 1 (L47): its seven written, as one of the six's are, with the line and its Undo's fields. */
export function applyTemplate(client: EditorClient, id: string, templateId: string): Promise<TemplateChoice> {
  return readAgainIfStale(client, changed(client, id, 'POST', `${base}/${segment(id)}/preset`, { template: templateId }));
}

/**
 * A refusal that says step 1 was drawn from a read gone stale, where the app's cards follow its store as it changes: a
 * template deleted in another window, saved there with the same seven, or saved again there after its delete.
 */
const templatesStale = (error: unknown) =>
  error instanceof ApiError && (error.code === 'TEMPLATE_NOT_FOUND' || error.code === 'TEMPLATE_REFUSED' || error.code === 'TEMPLATE_EXISTS');

/** `work`, after whose stale refusal every collection is read again, so that step 1's cards show the templates as they are. */
async function readAgainIfStale<T>(client: QueryClient, work: Promise<T>): Promise<T> {
  try {
    return await work;
  } catch (error) {
    if (templatesStale(error)) void client.invalidateQueries({ queryKey: ['collection'] });
    throw error;
  }
}

/**
 * Save Template (L47): the collection's seven, as the server holds them once the changes sent before are answered, kept
 * under `name`, with the kit's line; every other collection's step 1 lists it where it is next shown.
 */
export async function saveTemplate(client: EditorClient, id: string, name: string): Promise<TemplateSave> {
  const saved = await readAgainIfStale(client, changed<TemplateSave>(client, id, 'POST', templatesBase, { name, collection: id }));
  templatesChanged(client, id);
  return saved;
}

/** Rename (L47): the saved template's new name, from a collection's step 1. */
export function renameTemplate(client: EditorClient, id: string, templateId: string, name: string): Promise<CollectionTemplate> {
  return templateChanged<CollectionTemplate>(client, id, 'POST', `${templatesBase}/${segment(templateId)}/rename`, { name });
}

/** Delete Template (L47), with the kit's line and what its Undo sends back. Every collection keeps the settings it has. */
export function deleteTemplate(client: EditorClient, id: string, templateId: string): Promise<TemplateDeletion> {
  return templateChanged<TemplateDeletion>(client, id, 'DELETE', `${templatesBase}/${segment(templateId)}`);
}

/** A delete's Undo: the template saved again under its id, its name and its seven. */
export function restoreTemplate(client: EditorClient, id: string, templateId: string, restore: TemplateRestore): Promise<CollectionTemplate> {
  return templateChanged<CollectionTemplate>(client, id, 'POST', `${templatesBase}/${segment(templateId)}/restore`, restore);
}

/**
 * A change to the user's templates from a collection's step 1, sent in that collection's turn, and the collection read
 * again once it is answered, so that its cards show it; every other collection is read again where it is next shown.
 */
function templateChanged<T>(
  client: EditorClient,
  id: string,
  method: 'POST' | 'DELETE',
  path: string,
  body?: unknown,
): Promise<T> {
  return inTurn(id, async () => {
    const answer = (await readAgainIfStale(client, change<T>(client, method, path, body)))!;
    try {
      client.setQueryData(collectionQuery(id).queryKey, shown(id, await getJSON<CollectionDetail>(`${base}/${segment(id)}`)));
    } catch {
      void client.invalidateQueries({ queryKey: collectionQuery(id).queryKey });
    }
    templatesChanged(client, id);
    return answer;
  });
}

/** After a change to the templates: every collection's step 1 but `answered`'s, which its answer gave, read again. */
function templatesChanged(client: QueryClient, answered: string) {
  void client.invalidateQueries({ queryKey: ['collection'], predicate: (query) => query.queryKey[1] !== keyOf(answered) });
}

/**
 * Give These Settings (L47): the source's eight given to the documents chosen, with the kit's line and what Undo writes
 * back. Titles, date lines, selected notes and highlights, and headnote text are never changed.
 */
export function giveSameSettings(client: EditorClient, id: string, entryId: string, targets: string[]): Promise<SameSettingsEdit> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/entries/${segment(entryId)}/same-settings`, { targets });
}

/** A copy's Undo: each target's eight written back as they were. */
export function undoSameSettings(client: EditorClient, id: string, undo: SameSettingsUndo): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/same-settings/undo`, { undo });
}

/**
 * One of step 2's changes (L44), applied as the app's editor applies one: every row of a block the apparatus does not
 * have removed, a row of each it has and the outline does not inserted at its usual place, and the contents list's style
 * and the word cloud written; with the line of what changed and what Undo puts back.
 */
export function applyApparatus(client: EditorClient, id: string, choice: ApparatusChoice): Promise<ApparatusEdit> {
  const path = `${base}/${segment(id)}/apparatus`;
  if (!('block' in choice)) return changed(client, id, 'POST', path, choice);
  // A tick shows at once, as the app's toggle binds it: the block among the ticked, in step 2's order, until the answer.
  const patch = (detail: CollectionDetail): CollectionDetail => {
    const ticked = new Set(detail.apparatusBlocks);
    if (choice.ticked) ticked.add(choice.block);
    else ticked.delete(choice.block);
    return { ...detail, apparatusBlocks: generatedBlockTypes.filter((type) => ticked.has(type)) };
  };
  return showing<ApparatusEdit>(client, id, patch, 'POST', path, choice);
}

/** A change's Undo in step 2: the rows it inserted removed, those it removed put back in their places. */
export function undoApparatus(client: EditorClient, id: string, undo: ApparatusUndo): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/apparatus/undo`, { undo });
}

/** Add Documents: each at the end, in the order chosen, one the collection holds added again. */
export function addDocuments(client: EditorClient, id: string, documents: DocumentRef[]): Promise<CollectionEdit> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/documents`, { documents });
}

/** The Add to Collection picker's add of one document; whether the collection took it, or held it already. */
export async function addDocumentToCollection(
  client: EditorClient,
  id: string,
  document: DocumentRef,
): Promise<{ added: boolean; collection: CollectionListItem }> {
  const answer = (await inTurn(id, () =>
    change<{ added: boolean; collection: CollectionListItem }>(client, 'POST', `${base}/${segment(id)}/document`, document),
  ))!;
  void client.invalidateQueries({ queryKey: collectionQuery(id).queryKey });
  collectionChanged(client);
  return answer;
}

/** Add Section Heading, Add Note Block, or an apparatus block. */
export function addBlock(
  client: EditorClient,
  id: string,
  block: { kind: 'heading' | 'prose' } | { generatedBlockType: GeneratedBlockType },
): Promise<CollectionEdit> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/blocks`, block);
}

/**
 * A selection's excerpt, frozen from the page the frame holds, or highlights' excerpts; `version` null from a screen that
 * shows no collection, the Add to Collection picker's, whose add names none (S38d).
 */
export function addExcerpts(
  client: EditorClient,
  id: string,
  excerpt:
    | { volumeId: string; documentId: string; startOffset: number; endOffset: number; renderingVersion: string }
    | { highlightIds: string[] },
  version?: VersionRead,
): Promise<CollectionEdit> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/excerpts`, excerpt, version);
}

/**
 * A row moved before another, or to the end, a heading with its section: worked out by `request` from
 * the collection as it stands once the changes before it are answered, so a move pressed again before
 * the last one's answer moves the row on from where that one left it. Nothing is sent where the row
 * can move no further.
 */
export function moveEntryBy(
  client: EditorClient,
  id: string,
  request: (detail: CollectionDetail) => { entryId: string; before: string | null } | null,
): Promise<CollectionDetail | undefined> {
  // From the order the page showed when it was pressed: another window's move since refuses it (S38d).
  const read = versionShown(client, id);
  return inTurn(id, async () => {
    const held = client.getQueryData<CollectionDetail>(collectionQuery(id).queryKey);
    const asked = held ? request(held) : null;
    return asked ? send<CollectionDetail>(client, id, 'POST', `${base}/${segment(id)}/move`, asked, undefined, read) : undefined;
  });
}

/** The orders of the last sort whose line the page shows, if any, kept by the page from one sort to the next. */
interface LastSort {
  current: DateSortOrders | undefined;
}

/**
 * Sort by Date in `scope`, with what it did to the order. Sorts in a row are one change to the reader's own order
 * (`CollectionDateSort.apply(…after:)`): each is sent with the orders of the one before, as they are once that is answered,
 * so that the last says what became of that order, and its Undo puts it back.
 */
export function sortByDate(
  client: EditorClient,
  id: string,
  scope: 'wholeCollection' | 'withinSections',
  last: LastSort,
): Promise<DateSortEdit> {
  const read = versionShown(client, id);
  return inTurn(id, async () => {
    const edit = await send<DateSortEdit>(client, id, 'POST', `${base}/${segment(id)}/sort`, { scope, last: last.current }, undefined, read);
    last.current = edit.undo;
    return edit;
  });
}

/**
 * The sort's Undo: the reader's own order put back, from the version the page shows. The server refuses one made after
 * someone else's change (S38d), or where another order stands. A sort pressed just before it and answered since is undone
 * with the one `undo` is of.
 */
export function undoSortByDate(client: EditorClient, id: string, undo: DateSortOrders, last: LastSort): Promise<CollectionDetail> {
  const read = versionShown(client, id);
  return inTurn(id, () =>
    send<CollectionDetail>(client, id, 'POST', `${base}/${segment(id)}/sort/undo`, { undo: last.current ?? undo }, undefined, read),
  );
}

export function updateEntry(
  client: EditorClient,
  id: string,
  entryId: string,
  changes: EntryChanges,
  version?: number,
): Promise<CollectionDetail> {
  const patch = (detail: CollectionDetail): CollectionDetail => ({
    ...detail,
    entries: detail.entries.map((entry) => {
      if (keyOf(entry.id) !== keyOf(entryId)) return entry;
      const next: Record<string, unknown> = { ...entry };
      for (const field of shownEntryFields) {
        if (field in changes) next[field] = changes[field] ?? undefined;
      }
      return next as unknown as CollectionEntry;
    }),
  });
  // The inspector's inclusions, shown at once in its rows until it is read again.
  const inclusion = changes.note ?? changes.highlight;
  if (inclusion) {
    const rows = changes.note ? 'notes' : 'highlights';
    client.setQueryData<EntryInspector>(entryInspectorQuery(id, entryId).queryKey, (held) =>
      held
        ? { ...held, [rows]: held[rows].map((row) => (keyOf(row.id) === keyOf(inclusion.id) ? { ...row, included: inclusion.included } : row)) }
        : held,
    );
  }
  return showing(client, id, patch, 'PATCH', `${base}/${segment(id)}/entries/${segment(entryId)}`, changes, version);
}

/** A smart collection's Remove These Entries: those added before its link, which it leaves out. */
export function removeEntriesFromBeforeLink(client: EditorClient, id: string): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/entries-from-before-link/remove`);
}

/**
 * The headnote card's Save: the researcher's text, a draft of the entry's own, stamped with the collection's author line;
 * `startedBlank` for one written by Write Your Own, which is theirs whatever the card showed (L83).
 */
export function saveHeadnote(
  client: EditorClient,
  id: string,
  entryId: string,
  text: string,
  startedBlank = false,
): Promise<CollectionDetail> {
  return changed(client, id, 'PUT', `${base}/${segment(id)}/entries/${segment(entryId)}/headnote`, {
    text,
    ...(startedBlank ? { startedBlank } : {}),
  });
}

/** Step 1's Clear under a setting's list of the rows that set their own: the rows chosen follow again (L44). */
export function clearOwnSettings(
  client: EditorClient,
  id: string,
  setting: CascadingSetting,
  entryIds: string[],
): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/own-settings/clear`, { setting, entryIds });
}

/** A row's delete: the one entry, a heading alone. */
export function deleteEntry(client: EditorClient, id: string, entryId: string): Promise<CollectionDetail> {
  return changed(client, id, 'DELETE', `${base}/${segment(id)}/entries/${segment(entryId)}`);
}

export function deleteSection(client: EditorClient, id: string, entryId: string): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/entries/${segment(entryId)}/delete-section`);
}

export function indentSection(client: EditorClient, id: string, entryId: string, indent: boolean): Promise<CollectionDetail> {
  return changed(client, id, 'POST', `${base}/${segment(id)}/entries/${segment(entryId)}/${indent ? 'indent' : 'outdent'}`);
}
