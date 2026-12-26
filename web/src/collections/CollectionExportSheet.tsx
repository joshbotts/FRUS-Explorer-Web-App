// The export sheet (PLAN's S18e), the app's `ExportSheetView`: what an export in the format chosen prints, in the
// kit's sentence over what the server counted, with what the server lacks for it (FRUS-Explorer#2273, PLAN's S38a);
// the format grid, HTML, Word, BibTeX, RIS and from S18f `.fruscollection`, which a smart collection's
// grid drops, and Export {Format}, which saves the file the server writes, the kit's; for the native
// file, the app's switch that includes the reader's notes, off until turned on, and what the file
// carries; the quotation check, run as the sheet opens, warning without blocking, in orange when a
// quotation is not found, as the app's; and a refusal in red, in the app's words. From S25a, PDF first,
// the app's choice as the sheet opens, while the server's PDF service answers, which the sheet asks
// before it shows the grid; without it the grid has no PDF and opens on HTML. The saved file's line and
// the word cloud's note are the web's own. From PLAN's S22e, Send to Zotero Library, the app's row under
// the grid: with the user's Zotero key it sends the collection's documents, else it saves the RIS file. Export
// and the row hold each other while either works, as the app's one `isExporting` holds both, and Export takes
// away a failed send's error and its Save a Zotero file instead as it starts, as the app's `runExport()` does.
// From PLAN's S33e, the paper under the PDF's and Word's cards, Not chosen, Letter or A4, with the line under
// it, kept in this browser for every collection, where the app keeps it on the device, and sent with their
// export, held while either works, as the app's picker is. From PLAN's S33f the sheet opens on the format the
// collection last exported as in this browser (`CollectionExportFormatMemory`, L35), which an Export that saves its
// file keeps, and opens from the Collections list's rows as from the editor.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { useId, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import {
  drawsWordCloud,
  excerptCheckQuery,
  exportCollection,
  exportSentencesQuery,
  paperSizes,
  printsOnPaper,
  type CollectionDetail,
  type ExportFormat,
  type PaperSize,
} from '../api/collections';
import { sendCollectionToZotero, zoteroCollectionPath } from '../api/nara';
import { secretsQuery } from '../api/secrets';
import { offersPdf, pdfServiceQuery } from '../api/pdf';
import { holdsZoteroKey, useZoteroKey, useZoteroSend, ZoteroSendRow } from '../cite/ZoteroSend';
import { collectionResult, stoppedCaption } from '../cite/zoteroRules';
import { copy } from '../copy';
import { Modal } from '../shell/Modal';
import { saveFile } from '../shell/saveFile';
import { whose } from '../shell/space';
import { Switch } from './CollectionSettings';
import { gridFormats, paperCaption, rememberedFormat, rememberFormat, storedPaperSize, storePaperSize } from './exportRules';

const words = copy.collectionExport;
/** The words a team's page has in the place of those that call its notes the reader's own (S39a). */
const teams = copy.spaces.teams;

export function CollectionExportSheet({ detail, onClose }: { detail: CollectionDetail; onClose: () => void }) {
  const client = useQueryClient();
  const id = useId();
  const check = useQuery(excerptCheckQuery(detail.id));
  const sentences = useQuery(exportSentencesQuery(detail.id));
  const smart = !detail.takesHandAddedEntries;
  // The grid waits for the server to say whether it makes PDFs, so that it opens as it will stay.
  const pdf = useQuery(pdfServiceQuery);
  const known = !pdf.isPending;
  const formats = gridFormats(smart, offersPdf(pdf.data));
  const [chosen, setFormat] = useState<ExportFormat | null>(null);
  // The app's sheet opens on the format the collection last exported as here, else PDF, the grid's first; without it,
  // on HTML, the first then. A format chosen that the grid no longer offers, as the native file once the collection is
  // linked, gives way the same way: to the format remembered, if the grid offers it, else the first.
  const format = chosen !== null && formats.includes(chosen) ? chosen : rememberedFormat(detail.id, formats);
  // Once shown, the choice holds: an answer that comes later, the sheet's own ask after the editor's has
  // gone stale, changes the cards but not the format chosen, unless it takes that card away.
  if (known && chosen === null) setFormat(format);
  const [includeNotes, setIncludeNotes] = useState(false);
  // The paper this browser keeps, read as the sheet opens, as the app's reads the device's.
  const [paper, setPaper] = useState<PaperSize | null>(storedPaperSize);
  const [exporting, setExporting] = useState(false);
  // The Zotero row's send, or the RIS file it saves, under way: Export waits for it, as the row waits for Export.
  const [zoteroWorking, setZoteroWorking] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const [saved, setSaved] = useState<string | null>(null);
  const zoteroKey = useZoteroKey();
  // The row's send, followed while its job waits or runs (S35b): Export waits for it too, as the app's one flag holds both.
  const zotero = useZoteroSend(zoteroCollectionPath(detail.id), zoteroKey === true, true);
  const zoteroBusy = zoteroWorking || zotero.job !== undefined;
  // The app's Export is disabled for a collection with nothing in it that is not smart.
  const unavailable = detail.entries.length === 0 && !smart;
  const label = words.grid[format]!.label;

  /** `exportZoteroRIS()`: the collection as the file Zotero imports, saved; the row's way without a key, and after a failed send. */
  async function saveZoteroFile() {
    const file = await exportCollection(client, detail.id, 'zoteroJSON');
    saveFile(file.blob, file.name);
    setSaved(file.name);
  }

  /** The row's work, holding Export until it ends, however it ends. */
  async function holdingExport<T>(work: () => Promise<T>): Promise<T> {
    setZoteroWorking(true);
    try {
      return await work();
    } finally {
      setZoteroWorking(false);
    }
  }

  async function run() {
    if (unavailable || exporting || zoteroBusy || !known) return;
    setExporting(true);
    setFailure(null);
    setSaved(null);
    try {
      const file = await exportCollection(client, detail.id, format, { includeNotes, paperSize: paper });
      saveFile(file.blob, file.name);
      setSaved(file.name);
      // A file was made: the format the sheet opens on next for this collection in this browser.
      rememberFormat(detail.id, format);
    } catch (error) {
      setFailure(errorMessage(error));
      // A PDF service that has stopped answering is asked again, and the grid offers PDF no longer.
      if (error instanceof ApiError && error.code === 'PDF_SERVICE_UNAVAILABLE') void client.invalidateQueries({ queryKey: pdfServiceQuery.queryKey });
    } finally {
      setExporting(false);
    }
  }

  const summary = check.data?.summary;
  const prints = sentences.data?.formats.find((each) => each.format === format);
  return (
    <Modal className="export-sheet" labelledBy={`${id}-title`} onCancel={onClose} onClose={onClose}>
      <h2 id={`${id}-title`} tabIndex={-1}>
        {words.title}
      </h2>
      {/* `whatWillPrint`: what the export prints, or why it couldn't be counted, then what this server lacks for it. */}
      <div role="status" aria-busy={sentences.isPending || undefined}>
        <p className={sentences.isPending ? 'export-sentence counting' : 'export-sentence'}>
          {sentences.isPending ? words.counting : (prints?.sentence ?? (sentences.error ? errorMessage(sentences.error) : ''))}
        </p>
        {prints?.lacks && (
          <p className="export-lacks">
            <span aria-hidden="true">⚠︎ </span>
            {prints.lacks}
          </p>
        )}
      </div>
      {detail.includeWordCloud && drawsWordCloud(format) && <p className="note">{words.noWordCloud}</p>}
      <fieldset className="format-grid" aria-busy={!known || undefined}>
        <legend className="visually-hidden">{words.formats}</legend>
        {known &&
          formats.map((each) => (
            <label key={each} className={each === format ? 'format-card selected' : 'format-card'}>
              {/* Named as the app's card is, its title and its caption. */}
              <input
                type="radio"
                name={`${id}-format`}
                value={each}
                aria-label={`${words.grid[each]!.label}, ${words.grid[each]!.caption}`}
                checked={each === format}
                onChange={() => setFormat(each)}
              />
              <span className="format-label">{words.grid[each]!.label}</span>
              <span className="format-caption">{words.grid[each]!.caption}</span>
            </label>
          ))}
      </fieldset>
      {/* L48: the paper, under the PDF's and Word's cards. */}
      {known && printsOnPaper(format) && (
        <div className="field paper-options">
          <label htmlFor={`${id}-paper`}>{words.paperSize}</label>
          <select
            id={`${id}-paper`}
            value={paper ?? ''}
            disabled={exporting || zoteroBusy}
            aria-describedby={`${id}-paper-caption`}
            onChange={(event) => {
              const chosenPaper = paperSizes.find((size) => size === event.target.value) ?? null;
              setPaper(chosenPaper);
              storePaperSize(chosenPaper);
            }}
          >
            <option value="">{words.paperNotChosen}</option>
            {paperSizes.map((size) => (
              <option key={size} value={size}>
                {`${words.papers[size].name}, ${words.papers[size].dimensions}`}
              </option>
            ))}
          </select>
          <p id={`${id}-paper-caption`} className="note">
            {paperCaption(paper, format)}
          </p>
        </div>
      )}
      {format === 'fruscollection' && (
        <div className="native-options">
          <Switch
            label={whose(words.includeNotes, teams.includeNotes)}
            detail={whose(words.nativeHint, teams.nativeHint)}
            checked={includeNotes}
            onChange={setIncludeNotes}
          />
        </div>
      )}
      {/* The quotation check: a statement about the work, above the error about this attempt. */}
      <div role="status">
        {summary && (
          <p className={check.data?.hasFailures ? 'excerpt-check warning' : 'excerpt-check'}>
            <span aria-hidden="true">{check.data?.hasFailures ? '⚠︎ ' : 'ⓘ '}</span>
            {summary}
          </p>
        )}
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {/* `zoteroSendRow` under its header: the web API's send with a key, the RIS file without one (`sendToZotero()`). */}
      <h3 className="export-section">{copy.zotero.section}</h3>
      <ZoteroSendRow
        send={zotero}
        caption={
          zotero.stopped
            ? stoppedCaption(zotero.stopped)
            : zoteroKey
              ? whose(copy.zotero.collectionCaption, teams.zoteroCollection)
              : whose(copy.zotero.collectionCaptionNoAccount, teams.zoteroNoAccount)
        }
        disabled={unavailable || exporting}
        working={zoteroKey ? copy.zotero.sending : words.exporting}
        start={() =>
          holdingExport(async () => {
            setFailure(null);
            setSaved(null);
            // The key as it is now, the list read again: one added in another tab sends.
            const keys = await client.fetchQuery({ ...secretsQuery, staleTime: 0 });
            if (holdsZoteroKey(keys)) return await sendCollectionToZotero(client, detail.id);
            await saveZoteroFile();
            return null;
          })
        }
        recovery={() => holdingExport(saveZoteroFile)}
        message={collectionResult}
      />
      <p className="export-progress" role="status">
        {exporting ? words.exporting : saved ? `${words.complete}: ${saved}` : ''}
      </p>
      <div className="dialog-actions">
        <button type="button" onClick={onClose}>
          {words.close}
        </button>
        {/* aria-disabled, not disabled, so Export pressed by keyboard keeps its focus while the file is made. */}
        <button type="button" className="primary" aria-disabled={unavailable || exporting || zoteroBusy || !known} onClick={() => void run()}>
          {words.exportFormat(label)}
        </button>
      </div>
    </Modal>
  );
}
