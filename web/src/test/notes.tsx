// What the notes' and summaries' tests share: the user, a note and a summary with the fields the
// server writes, what a change sent, and a component rendered with a query client of its own; and
// Settings ▸ Data's, what an export carries of each type.
import { QueryClient, QueryClientProvider, useQueryClient } from '@tanstack/react-query';
import { render } from '@testing-library/react';
import type { ComponentType, ReactNode } from 'react';
import type { EditorClient } from '../api/roles';
import type { ExportContents, Me, Note, NoteSummary, ResearchType, Summary, UserTag } from '../api/types';

export const me: Me = { userId: 'owner', displayName: 'Owner', auth: 'none', roles: ['reader', 'curator', 'admin'], userData: true, csrfToken: 'token-1' };

export const berlin: UserTag = { id: 'B0000000-0000-4000-8000-000000000000', name: 'Berlin' };
export const revisit: UserTag = { id: 'C0000000-0000-4000-8000-000000000000', name: 'Revisit' };

export const documentPaths = {
  notes: '/api/v1/me/volumes/frus1961-63v06/documents/d1/notes',
  summaries: '/api/v1/me/volumes/frus1961-63v06/documents/d1/summaries',
};

/** The 24 model types, in the user store's order, as the server lists them. */
export const storeOrder: ResearchType[] = [
  'ResearchNote',
  'DocumentHighlight',
  'UserTag',
  'DocumentTagAssignment',
  'Collection',
  'CollectionEntry',
  'CollectionTemplate',
  'Project',
  'ProjectLeadEntry',
  'SavedSearch',
  'WorkingCorpus',
  'CustomVolumeScope',
  'ReadingHistoryEntry',
  'SearchHistoryEntry',
  'ExportHistoryEntry',
  'ArchiveVisitPlan',
  'ArchiveVisitDocument',
  'ArchiveVisitTarget',
  'GeneratedSummary',
  'SummarizationPrompt',
  'AnnotationReview',
  'SyncedPreferences',
  'PersonClusterOverride',
  'DocumentClassificationOverride',
];

/** What GET /api/v1/me/export/contents answers: `counts` of each type, none of the rest. */
export function exportContents(counts: Partial<Record<ResearchType, number>> = {}): ExportContents {
  return { formatVersion: 8, types: storeOrder.map((type) => ({ type, count: counts[type] ?? 0 })) };
}

export function noteSummary(fields: Partial<NoteSummary> & Pick<NoteSummary, 'id'>): NoteSummary {
  return {
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    bodyText: 'A note.',
    projectIds: [],
    userTagIds: [],
    selectedSummaryIds: [],
    linkedHighlightIds: [],
    createdAt: '2026-10-24T09:00:00.000Z',
    lastModified: '2026-10-24T09:00:00.000Z',
    fromResearchDatabase: false,
    ...fields,
  };
}

export function note(fields: Partial<Note> & Pick<Note, 'id'>): Note {
  return { runs: null, formattingKept: false, ...noteSummary(fields), ...fields };
}

export function summary(fields: Partial<Summary> & Pick<Summary, 'id'>): Summary {
  // One the reader may not change they may not delete either, unless the test says so.
  const editable = fields.editable ?? true;
  // A plain summary reads as its text, unless the test gives a structured one's reading.
  const responseText = fields.responseText ?? 'A summary.';
  return {
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    promptId: '0EB00000-0000-4000-8000-000000000001',
    promptName: null,
    responseText,
    responseFormat: 'general',
    reading: { fields: null, text: responseText, line: responseText },
    wasChunked: false,
    authorship: 'userWritten',
    isHeadnoteDraft: false,
    projectId: null,
    createdAt: '2026-10-24T09:00:00.000Z',
    lastModified: '2026-10-24T09:00:00.000Z',
    editable,
    deletable: editable,
    fromResearchDatabase: false,
    ...fields,
  };
}

/** What a change sent: its body as JSON, and its token. */
export function sent(init?: RequestInit) {
  const headers = (init?.headers ?? {}) as Record<string, string>;
  return {
    body: init?.body ? JSON.parse(String(init.body)) : undefined,
    token: headers['X-CSRF-Token'],
    // The version of the record the change was made from, which it names (S38d).
    version: headers['X-FRUS-Record-Version'],
  };
}

/**
 * Whether a request is the reader's record of a document it arrived at, which it sends beside whatever a
 * test writes, its preferences read or not (S17f; `ReaderTrail.test.tsx` holds it).
 */
export function isVisitRecord(url: unknown): boolean {
  return String(url).endsWith('/api/v1/me/history/documents');
}

/** `Component` with the client of a reader who may change the space's research, as the screen that opens it hands it one (S39c). */
export function asEditor<Props extends { editor: EditorClient }>(Component: ComponentType<Props>) {
  return function Edited(props: Omit<Props, 'editor'>) {
    const editor = useQueryClient() as EditorClient;
    return <Component {...({ ...props, editor } as Props)} />;
  };
}

/** `ui` rendered with a query client of its own, which a test may read. */
export function renderWithClient(ui: ReactNode) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return { ...render(<QueryClientProvider client={client}>{ui}</QueryClientProvider>), client };
}
