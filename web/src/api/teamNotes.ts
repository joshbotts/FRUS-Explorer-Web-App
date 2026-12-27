// The notes the reader's teams have on a document (PLAN's S40a; SPEC, Teams), which the Research rail shows beside the reader's
// own: one answer for all their teams, the one read of several spaces at once, and theirs, so that it is asked for at
// /api/v1/me. It is only read. A note is changed in its team's space, where the role and the version are checked.
import { queryOptions } from '@tanstack/react-query';
import { getJSON } from './client';
import type { RecordStamp } from './types';

/** A team's note, as a member reads it beside their own: its plain text, its times, and who made it and changed it last (S38d). */
export interface TeamNote {
  id: string;
  bodyText: string;
  createdAt: string | null;
  lastModified: string | null;
  fromResearchDatabase: boolean;
  version: RecordStamp;
}

/** What one team has on the document, in the order of the team's own rail. */
export interface NotesOfTeam {
  id: string;
  name: string;
  notes: TeamNote[];
}

/** The teams by name, each with one note on the document at least. */
export interface DocumentTeamNotes {
  volumeId: string;
  documentId: string;
  teams: NotesOfTeam[];
}

/**
 * Never kept, since the reader may have been removed from a team meanwhile: asked for each time the rail is drawn, with nothing
 * of the last answer shown until this one comes, and each time the window is come back to, where what it has shown all along
 * stays until then; and a page the browser kept whole waits for it before it is drawn, or is drawn without it (leaving.ts). An
 * answer that fails is not asked for again by itself, which would keep what came before it in the rail for as long as that went
 * on. And it is asked for whatever the browser says of the network, which a server on the reader's own machine doesn't need.
 */
export function documentTeamNotesQuery(volumeId: string, documentId: string) {
  const path = `/api/v1/me/volumes/${encodeURIComponent(volumeId)}/documents/${encodeURIComponent(documentId)}/team-notes`;
  return queryOptions({
    queryKey: ['teamNotes', volumeId, documentId],
    queryFn: ({ signal }) => getJSON<DocumentTeamNotes>(path, undefined, signal),
    staleTime: 0,
    gcTime: 0,
    retry: false,
    networkMode: 'offlineFirst',
    meta: { ofTeams: true },
  });
}
