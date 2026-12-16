// The strip Checklist Mode shows above the results while it is on (S17e), as the Mac's `ChecklistStrip`:
// how many results it hides, or that it hides none, then Undo and Mark Page Reviewed, always where they
// were, so that a reader working down a list presses Mark Page Reviewed again and again; Undo dimmed
// until there is a page mark to take back, when the focus goes on to Mark Page Reviewed. Both act on a
// page, so under the timeline, which has none, both are dimmed. What each did the screen announces, as the
// Mac tells VoiceOver. From S17f, while Log Research Sessions is off, the Mac's line under it saying that an
// opened result stays (`ChecklistLoggingNotice`).
import { copy } from '../copy';
import { HeldButton } from '../shell/HeldButton';

export function ChecklistStrip({
  hiddenCount,
  pageRowCount,
  canUndo,
  onMarkPage,
  onUndo,
  loggingNotice,
}: {
  /** Results hidden as reviewed. */
  hiddenCount: number;
  /** Rows on the page now, which Mark Page Reviewed would hide: none under a reading that has no page. */
  pageRowCount: number;
  canUndo: boolean;
  onMarkPage: () => void;
  onUndo: () => void;
  loggingNotice?: string;
}) {
  return (
    <div className="checklist-strip" role="group" aria-label={copy.checklist.toggleName}>
      <span className="status">
        <span aria-hidden="true">☑ </span>
        {hiddenCount > 0 ? copy.checklist.hidden(hiddenCount) : copy.checklist.nothingHidden}
      </span>
      <span className="checklist-actions">
        <HeldButton
          type="button"
          title={copy.checklist.undoHelp}
          off={!canUndo}
          onClick={(event) => {
            onUndo();
            // Undo is dimmed once it has nothing more to take back, so the focus goes on along the strip.
            event.currentTarget.parentElement?.querySelector<HTMLButtonElement>('button[data-mark-page]')?.focus();
          }}
        >
          {copy.checklist.undo}
        </HeldButton>
        <HeldButton type="button" data-mark-page title={copy.checklist.markPageHelp} off={pageRowCount === 0} onClick={onMarkPage}>
          {copy.checklist.markPage}
        </HeldButton>
      </span>
      {loggingNotice && (
        <p className="logging-notice">
          <span aria-hidden="true">ⓘ </span>
          {loggingNotice}
        </p>
      )}
    </div>
  );
}
