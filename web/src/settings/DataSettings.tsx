// Settings ▸ Data (PLAN's S15d), the web's own pane, laid out as the app's export sheet in Data &
// Recovery is: from S16d its Contents, Include AI-Generated Summaries and Export as JSON
// (ExportSection); then the app's Markdown export of every research note, one file each with a
// citation and a link back to its document, here as one ZIP that the browser saves, since a page
// cannot share loose files as the app does. Its count is the server's list of the user's notes, read
// as the pane opens, as Contents' counts are. From S16c it also imports a Mac JSON export and shows
// its report (ImportSection). From S17f, after the notes, the app's method appendix, Export Query Log as
// a Method Appendix, the kit's Markdown table and CSV of every search the trail holds, each its own
// link, since a browser saves one file at a time; or the app's line while no search is recorded. From S26d, after
// it, the app's Semantic Match Feedback, the verdicts on Related Documents' semantic matches (SemanticFeedbackSection).
// In a team's space (S39a) the pane is the team's: its notes, for every member, and the JSON export, the import and, from
// S39c, the erasure of all it keeps (EraseTeamSection), which its managers alone may do; the query log and the feedback are the
// reader's, and a link leads to them in their own space.
import { useQuery } from '@tanstack/react-query';
import { errorMessage } from '../api/client';
import { appendixPath } from '../api/research';
import { exportContentsQuery, meQuery, notesExportPath, notesQuery } from '../api/userData';
import { copy } from '../copy';
import { useHeadingReady } from '../shell/headingFocus';
import { useManagerClient } from '../shell/role';
import { addressIn, useSpace } from '../shell/space';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { EraseTeamSection } from './EraseTeamSection';
import { ExportSection } from './ExportSection';
import { ImportSection } from './ImportSection';
import { OwnFile } from './OwnFile';
import { SemanticFeedbackSection } from './SemanticFeedbackSection';
import { SettingsPanes } from './SettingsPanes';

export function DataSettingsScreen() {
  const me = useQuery(meQuery);
  const keepsUserData = me.data?.userData === true;
  const team = useSpace();
  // The export and the import are everyone's in their own space, and a manager's in a team's.
  const manager = useManagerClient();
  const contents = useQuery({ ...exportContentsQuery, enabled: keepsUserData && manager !== null });
  const notes = useQuery({ ...notesQuery, staleTime: 0, enabled: keepsUserData });
  useDocumentTitle(copy.dataSettings.title);
  useHeadingReady(!me.isPending);

  let body;
  if (me.isError) {
    body = (
      <p className="error" role="alert">
        {errorMessage(me.error)}
      </p>
    );
  } else if (me.data && !keepsUserData) {
    body = <p>{copy.settings.userDataOff}</p>;
  } else {
    const total = notes.data?.total;
    body = (
      <>
        {manager ? <ExportSection contents={contents} /> : <p>{copy.spaces.managersData}</p>}
        {notes.isError ? (
          <p className="error" role="alert">
            {errorMessage(notes.error)}
          </p>
        ) : total === undefined ? (
          <p role="status">{copy.dataSettings.preparing}</p>
        ) : total === 0 ? (
          <p>{copy.dataSettings.empty}</p>
        ) : (
          <p>
            {/* The server names the file, FRUSResearchNotes.zip, and the browser saves it. */}
            <OwnFile path={notesExportPath}>{copy.dataSettings.exportMarkdown(total)}</OwnFile>
          </p>
        )}
        <p className="note">{copy.dataSettings.footer}</p>
        {team ? (
          <p>
            {copy.spaces.ownData} <a href={addressIn(null, 'settings/data')}>{copy.spaces.toOwnData}</a>
          </p>
        ) : (
          <>
            <MethodAppendix searches={contents.data?.types.find((type) => type.type === 'SearchHistoryEntry')?.count} />
            {keepsUserData && <SemanticFeedbackSection />}
          </>
        )}
        {keepsUserData && manager && <ImportSection manager={manager} />}
        {manager && team && <EraseTeamSection manager={manager} team={team} />}
      </>
    );
  }

  return (
    <div className="settings">
      <SettingsPanes />
      <section className="settings-pane">
        <h1 tabIndex={-1} data-loading={me.isPending ? 'true' : undefined}>
          {copy.dataSettings.title}
        </h1>
        {body}
      </section>
    </div>
  );
}

/** The method appendix's two files, once the trail holds a search, as the app's row offers them. */
function MethodAppendix({ searches }: { searches: number | undefined }) {
  if (searches === undefined) return null;
  return (
    <section className="method-appendix" aria-label={copy.dataSettings.appendixAction}>
      {searches === 0 ? (
        <p>{copy.dataSettings.appendixEmpty}</p>
      ) : (
        <>
          <p>{copy.dataSettings.appendixAction}</p>
          <ul className="downloads">
            <li>
              <OwnFile path={appendixPath('markdown')} name="frus-query-log.md">
                {copy.dataSettings.appendixMarkdown}
              </OwnFile>
            </li>
            <li>
              <OwnFile path={appendixPath('csv')} name="frus-query-log.csv">
                {copy.dataSettings.appendixCSV}
              </OwnFile>
            </li>
          </ul>
        </>
      )}
      <p className="note">{copy.dataSettings.appendixFooter}</p>
    </section>
  );
}
