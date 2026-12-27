// Settings' panes (SPEC, Settings and administration), listed beside each one: Tags, from S14c; from
// S17f Projects and Research Sessions, the app's, and Reading, the web's own pane for two of the app's
// synced settings; Word Cloud, from S24i, the app's; Data, from S15d, the web's own pane for the app's
// Markdown export; Keys, from S20c, the web's own pane for the app's Connections, the user's stored
// NARA and Zotero keys; and Account, from S38b, the web's own, the name a person shows, on a server
// where people sign in. They are grouped by the area each pane serves, under a line each and in the
// order they are listed (PLAN's S20a): a new pane goes beside its area's kin, never at the end. In a team's space they
// are two lists (S39a), what is the team's, under its name, and what is the reader's in whichever space they work: a new
// pane goes in one of the two there. The team's begins with its Members (S39c), which one's own space has none of.
import { useQuery } from '@tanstack/react-query';
import { Link } from '@tanstack/react-router';
import { useId } from 'react';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { useSpace } from '../shell/space';

export function SettingsPanes() {
  const me = useQuery(meQuery);
  const team = useSpace();
  const id = useId();
  const signsIn = me.data !== undefined && me.data.auth !== 'none';
  // ─── Research ────────────────────────────────────────────────────────────
  const research = (
    <>
      <li>
        <Link to="/settings/tags" activeProps={{ 'aria-current': 'page' }}>
          {copy.settings.tags}
        </Link>
      </li>
      <li>
        <Link to="/settings/projects" activeProps={{ 'aria-current': 'page' }}>
          {copy.projects.title}
        </Link>
      </li>
    </>
  );
  const reader = (
    <>
      <li>
        <Link to="/settings/sessions" activeProps={{ 'aria-current': 'page' }} activeOptions={{ exact: false }}>
          {copy.sessions.title}
        </Link>
      </li>
      {/* ─── The reader ──────────────────────────────────────────────── */}
      <li>
        <Link to="/settings/reading" activeProps={{ 'aria-current': 'page' }}>
          {copy.reading.title}
        </Link>
      </li>
      {/* ─── Tools ───────────────────────────────────────────────────── */}
      <li>
        <Link to="/settings/word-cloud" activeProps={{ 'aria-current': 'page' }}>
          {copy.wordCloudSettings.title}
        </Link>
      </li>
      {/* ─── Settings ────────────────────────────────────────────────── */}
      {signsIn && (
        <li>
          <Link to="/settings/account" activeProps={{ 'aria-current': 'page' }}>
            {copy.account.title}
          </Link>
        </li>
      )}
    </>
  );
  const data = (
    <li>
      <Link to="/settings/data" activeProps={{ 'aria-current': 'page' }}>
        {copy.dataSettings.title}
      </Link>
    </li>
  );
  const keys = (
    <li>
      <Link to="/settings/keys" activeProps={{ 'aria-current': 'page' }}>
        {copy.keys.title}
      </Link>
    </li>
  );
  return (
    <nav className="settings-panes" aria-label={copy.settings.panes}>
      {team ? (
        <>
          <p id={`${id}-team`}>{team.name}</p>
          <ul aria-labelledby={`${id}-team`}>
            <li>
              <Link to="/settings/members" activeProps={{ 'aria-current': 'page' }}>
                {copy.members.title}
              </Link>
            </li>
            {research}
            {data}
          </ul>
          <p id={`${id}-reader`}>{copy.spaces.ownSettings}</p>
          <ul aria-labelledby={`${id}-reader`}>
            {reader}
            {keys}
          </ul>
        </>
      ) : (
        <ul>
          {research}
          {reader}
          {data}
          {keys}
        </ul>
      )}
    </nav>
  );
}
