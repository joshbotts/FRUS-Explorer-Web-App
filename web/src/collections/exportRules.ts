// The lines of the app's preview and export sheet the browser app mirrors (PLAN's S18e), held to the
// app's source by FRUSParityTests' CollectionExportParityTests: the sheet's sentence of what an export
// carries (`Collection.compositionSummarySentence`), the bar the preview shows past its cap
// (`CollectionPreviewView.capBar`'s condition) and the time the preview waits for edits to settle; and
// from S18f the grid's formats for a smart collection (`ExportFormat.gridFormats(smartCollection:)`),
// with PDF from S25a while the server's PDF service answers; from S33e the paper the PDF and the Word
// file are laid out on (`CollectionPaperSizeMemory`), which this browser keeps where the app's device does; and from
// S33f the format each collection last exported as (`CollectionExportFormatMemory`), kept in this browser too.
import {
  exportFormats,
  paperSizes,
  previewDocumentCap,
  type CollectionDetail,
  type ExportFormat,
  type PaperSize,
} from '../api/collections';
import { copy } from '../copy';

const words = copy.collectionExport;

/**
 * `Collection.compositionSummarySentence`: the default body depth, then what the composition turns on,
 * in its order, joined as the app's `ListFormatter` joins them in US English.
 */
export function compositionSentence(detail: CollectionDetail): string {
  const lead = words.lead[detail.defaultBodyDepth] ?? words.lead.full!;
  const included: string[] = [];
  if (detail.defaultIncludeHeadnote) included.push(words.included.headnotes);
  if (detail.includeNotes) included.push(words.included.notes);
  if (detail.includeFootnotes) included.push(words.included.footnotes);
  if (detail.includeSourceNote) included.push(words.included.sourceNotes);
  if (detail.applyHighlights) included.push(words.included.highlights);
  if (detail.includeWordCloud) included.push(words.included.wordCloud);
  if (included.length === 0) return `${lead}.`;
  return words.withIncluded(lead, new Intl.ListFormat('en-US', { style: 'long', type: 'conjunction' }).format(included));
}

/**
 * `CollectionPreviewView`'s cap bar: shown until Render All, for more documents than the preview resolves,
 * a smart collection's its results' count.
 */
export function showsCapBar(documentCount: number, renderAll: boolean): boolean {
  return !renderAll && documentCount > previewDocumentCap;
}

/**
 * `ExportFormat.gridFormats(smartCollection:)`: the grid in the app's order, the native file dropped for a
 * smart collection, whose documents no file carries; and, the web's own, PDF dropped unless the server's
 * PDF service answers (S25a), which the app's grid always offers.
 */
export function gridFormats(smartCollection: boolean, pdf: boolean): readonly ExportFormat[] {
  const formats = smartCollection ? exportFormats.filter((format) => format !== 'fruscollection') : exportFormats;
  return pdf ? formats : formats.filter((format) => format !== 'pdf');
}

/** `CollectionPreviewView.refresh()`'s debounce: how long edits settle before the page is built again. */
export const previewSettleMilliseconds = 1_000;

/**
 * `CollectionPaperSizeMemory.defaultsKey` (L48): where this browser keeps its paper, the app's own key, one choice for
 * every collection, as the app's device keeps one.
 */
export const paperSizeKey = 'frus.collections.paperSize';

/**
 * `CollectionPaperSizeMemory.paperSize(in:)`: the paper this browser chose, or null for none, which a value this build
 * does not know reads as too.
 */
export function storedPaperSize(): PaperSize | null {
  try {
    const stored = window.localStorage.getItem(paperSizeKey);
    return paperSizes.find((size) => size === stored) ?? null;
  } catch {
    return null;
  }
}

/** `CollectionPaperSizeMemory.remember(_:in:)`: keeps `paper` as this browser's, or forgets the choice for null. */
export function storePaperSize(paper: PaperSize | null): void {
  try {
    if (paper === null) window.localStorage.removeItem(paperSizeKey);
    else window.localStorage.setItem(paperSizeKey, paper);
  } catch {
    // A browser that keeps nothing lays this export out on the paper chosen, and has none when the sheet opens again.
  }
}

/**
 * `CollectionExportFormatMemory.defaultsKey` (L35): where this browser keeps the format each collection last exported as,
 * the app's own key, a map from a collection's id, as the app's `uuidString` writes it, to the format's raw value.
 */
export const exportFormatKey = 'frus.collections.exportFormatById';

/** The map this browser keeps, or none where it keeps nothing readable. */
function storedFormats(): Record<string, unknown> {
  try {
    const stored: unknown = JSON.parse(window.localStorage.getItem(exportFormatKey) ?? '{}');
    return typeof stored === 'object' && stored !== null && !Array.isArray(stored) ? (stored as Record<string, unknown>) : {};
  } catch {
    return {};
  }
}

/**
 * `CollectionExportFormatMemory.format(for:offered:)`: the format `collectionId` last exported as in this browser, if the
 * sheet offers it among `offered`; else the grid's first, where the app's opens on PDF, the first of its grid, which the
 * web's offers only while the server's PDF service answers.
 */
export function rememberedFormat(collectionId: string, offered: readonly ExportFormat[]): ExportFormat {
  const stored = storedFormats()[collectionId.toUpperCase()];
  return offered.find((format) => format === stored) ?? offered[0]!;
}

/**
 * `CollectionExportFormatMemory.remember(_:for:)`: keeps `format` as the one `collectionId` last exported as here. Only an
 * export made with the sheet's Export is kept, never the Zotero row's send.
 */
export function rememberFormat(collectionId: string, format: ExportFormat): void {
  try {
    window.localStorage.setItem(exportFormatKey, JSON.stringify({ ...storedFormats(), [collectionId.toUpperCase()]: format }));
  } catch {
    // A browser that keeps nothing opens the sheet on the grid's first next time.
  }
}

/**
 * `CollectionPaperSizeMemory.caption(for:format:)`: the line under the control, what the format chosen prints on
 * until a choice is made, and where the choice is kept.
 */
export function paperCaption(paper: PaperSize | null, format: ExportFormat): string {
  if (paper !== null) return words.paperCaptionChosen;
  return format === 'docx' ? words.paperCaptionNotChosenWord : words.paperCaptionNotChosenPdf;
}
