// The user's Archives Visit plans (PLAN's S30c), /api/v1/me/visits: the list, a plan's editor state, and every write
// the editor makes, each answering the plan as it then stands, which the editor shows at once. From PLAN's S30d the
// ways in, an add of documents to a plan or a plan made with them, Project Home's Plan a Visit, a collection's reading
// list and a collection authority's record's citing documents; and the packet's sheet, its writes and its files. A target's
// two lists come with the plan by their first eight, and whole in a read of their own (PLAN's S38a).
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { getFile, getJSON } from './client';
import { fromVersion, inTurnOf, putAnswer, versionToSend } from './recordVersions';
import type { EditorClient } from './roles';
import type { RecordStamp } from './types';
import { change, recordChanged } from './userData';

const segment = encodeURIComponent;

export interface VisitPlanItem {
  id: string;
  /** As stored; empty for an untitled plan. */
  name: string;
  displayName: string;
  lastModified?: string | null;
  documentCount: number;
  indexedDocumentCount: number;
  /** "6 targets · 3 repositories", the kit's, for a plan with documents over a served index. */
  summary?: string | null;
  /** Its version, which a change of it names (S38d), and who made it and changed it last; absent only in a test's stand-in. */
  version?: RecordStamp;
}

export interface VisitPlanList {
  total: number;
  items: VisitPlanItem[];
}

export interface VisitTier {
  id: string;
  label?: string | null;
  displayName: string;
  order: number;
  members: number;
}

export interface VisitLink {
  label: string;
  url: string;
}

export interface VisitDrawnFrom {
  volumeId: string;
  documentId: string;
  /** The citation, its series' title in Markdown's italics. */
  citation: string;
  sourceNote: string;
  /** Whether NARA has digitized or filmed the file its note names. */
  digitized: boolean;
}

export interface VisitPointedAt {
  volumeId: string;
  documentId: string;
  /** The citation and the footnote the volume printed, in Markdown's italics. */
  line: string;
  rawText: string;
  inherited: boolean;
}

export interface VisitLot {
  title: string;
  recordsLine?: string | null;
  accessLines: string[];
}

export interface VisitTarget {
  key: string;
  label: string;
  form: string;
  recordsLine?: string | null;
  /** The documents published from it, the first eight, and how many in all. */
  drawnFrom: VisitDrawnFrom[];
  drawnFromCount: number;
  /** The citations of it in footnotes, the first eight, how many in all, and how many footnotes they are in. */
  pointedAt: VisitPointedAt[];
  pointedAtCount: number;
  footnoteCount: number;
  substitute: boolean;
  accessLines: string[];
  lots: VisitLot[];
  tierId?: string | null;
  excluded: boolean;
  note?: string | null;
}

export interface VisitSection {
  heading: string;
  unplaced: boolean;
  /** What the records still at the Department of State say once, under their heading. */
  note?: string | null;
  links: VisitLink[];
  targets: VisitTarget[];
}

export interface VisitStoredTarget {
  key: string;
  label: string;
  kind: 'orphan' | 'superseded';
  tierId?: string | null;
  note?: string | null;
  partOf?: string | null;
  excludedWhenOwn: boolean;
}

export interface VisitSeed {
  key: string;
  volumeId?: string | null;
  documentId?: string | null;
  header?: string | null;
  /** What it is called where the index holds no head for it: "Document 114". */
  label: string;
  volumeTitle?: string | null;
  /** Whether the served index holds its volume; none while no index is served. */
  indexed?: boolean | null;
  hasSourceNote?: boolean | null;
  referenceCount?: number | null;
  includeSource: boolean;
  includeExternalRefs: boolean;
}

export interface VisitPlan {
  id: string;
  name: string;
  displayName: string;
  inquiryText?: string | null;
  projectIds: string[];
  /** The project Re-seed from Project reads, while the user holds it. */
  project?: { id: string; name: string } | null;
  createdAt?: string | null;
  lastModified?: string | null;
  deliverables: { includeLinks: boolean; includeTargets: boolean; includeInquiry: boolean; includeCitationCrib: boolean };
  tiers: VisitTier[];
  documentCount: number;
  indexedDocumentCount: number;
  served: boolean;
  summary?: string | null;
  sections: VisitSection[];
  storedTargets: VisitStoredTarget[];
  documents: VisitSeed[];
  sparsity?: { withReferences: number; indexed: number } | null;
  /** Its version, which each of the editor's changes names (S38d): its seeds and targets are its parts. */
  version?: RecordStamp;
}

/** A target's two lists whole (`GET …/targets?key=`). */
export interface VisitTargetSeedings {
  key: string;
  drawnFrom: VisitDrawnFrom[];
  pointedAt: VisitPointedAt[];
}

export interface VisitReseed {
  topic: 'unchanged' | 'filled' | 'needsConfirmation';
  question?: string | null;
  current?: string | null;
  added: number;
  plan: VisitPlan;
}

export const visitsQuery = queryOptions({
  queryKey: ['visits'],
  queryFn: ({ signal }) => getJSON<VisitPlanList>('/api/v1/me/visits', undefined, signal),
  staleTime: 30_000,
  retry: false,
});

/** One of the user's plans, by its id in any letter case, as its editor reads it. */
export function visitQuery(id: string) {
  return queryOptions({
    queryKey: ['visit', id.toUpperCase()],
    queryFn: ({ signal }) => getJSON<VisitPlan>(`/api/v1/me/visits/${segment(id)}`, undefined, signal),
    staleTime: 30_000,
    retry: false,
  });
}

/** A target's documents and citations whole, which its row's Show all buttons ask for. */
export function targetSeedingsQuery(id: string, key: string) {
  return queryOptions({
    queryKey: ['visitTarget', id.toUpperCase(), key],
    queryFn: ({ signal }) => getJSON<VisitTargetSeedings>(path(id, '/targets'), new URLSearchParams({ key }), signal),
    staleTime: 30_000,
    retry: false,
  });
}

/** What of a plan its targets' lists follow: its documents, and which of each one's annotations it reads. */
const seedsOf = (plan: VisitPlan) => plan.documents.map((seed) => `${seed.key} ${seed.includeSource} ${seed.includeExternalRefs}`).join('\n');

/**
 * Each write answers the plan as it then stands: its editor shows it at once, and the list is read again, as is its
 * packet, which reads its seeds, stored state, topic and deliverables (S30d). A target's lists held whole are read again
 * once the plan's documents or their switches change, and not for a tier or a note.
 */
function changed(client: QueryClient, plan: VisitPlan): VisitPlan {
  const { queryKey } = visitQuery(plan.id);
  const held = client.getQueryData(queryKey);
  putAnswer(client, queryKey, plan);
  // A change made in the moment that the server put another index in the place of its last is answered without what comes from one, and
  // so may be each made until then.
  if (!plan.served) void client.invalidateQueries({ queryKey, exact: true });
  void client.invalidateQueries({ queryKey: ['visits'] });
  void client.invalidateQueries({ queryKey: ['visitPacket', plan.id.toUpperCase()] });
  if (!held || seedsOf(held) !== seedsOf(plan)) void client.invalidateQueries({ queryKey: ['visitTarget', plan.id.toUpperCase()] });
  return plan;
}

/** A write that changes the seeds a document's review lists the plans of. */
function seedsChanged(client: QueryClient) {
  void client.invalidateQueries({ queryKey: ['documentReview'] });
}

const path = (id: string, tail = '') => `/api/v1/me/visits/${segment(id)}${tail}`;

/**
 * A change of a plan (S38d), sent in the plan's turn, naming the version its editor showed when the change was made, or
 * `read` where the caller holds it (a list's row), or none (`null`, an add from a screen that shows no plan); carried
 * past the page's own changes answered since. One refused because the plan changed since reads it again, so the editor
 * shows it as it stands.
 */
function planChange<T>(
  client: EditorClient,
  id: string,
  method: 'POST' | 'PATCH' | 'DELETE',
  tail: string,
  body: unknown,
  planOf: (answer: T) => VisitPlan,
  read?: number | null,
): Promise<T> {
  const shown = read === null ? undefined : (read ?? client.getQueryData<VisitPlan>(visitQuery(id).queryKey)?.version?.number);
  return inTurnOf('visitPlan', id, async () => {
    try {
      const answer = await fromVersion(
        'visitPlan',
        id,
        shown,
        async (version) => (await change<T>(client, method, path(id, tail), body, version))!,
        (made) => planOf(made).version?.number,
      );
      changed(client, planOf(answer));
      return answer;
    } catch (error) {
      if (recordChanged(error)) {
        void client.invalidateQueries({ queryKey: visitQuery(id).queryKey });
        void client.invalidateQueries({ queryKey: ['visits'] });
      }
      throw error;
    }
  });
}

/** A change whose answer is the plan as it then stands. */
const planWrite = (client: EditorClient, id: string, method: 'POST' | 'PATCH' | 'DELETE', tail: string, body?: unknown) =>
  planChange<VisitPlan>(client, id, method, tail, body, (plan) => plan);

/** New Archives Visit: under the active project, its research question the topic. */
export async function createVisit(client: EditorClient, name?: string): Promise<VisitPlan> {
  return changed(client, (await change<VisitPlan>(client, 'POST', '/api/v1/me/visits', name === undefined ? {} : { name }))!);
}

/** The packet's four deliverables, any of which a write names. */
export type VisitDeliverables = VisitPlan['deliverables'];

export async function editVisit(
  client: EditorClient,
  id: string,
  fields: { name?: string; inquiryText?: string; deliverables?: Partial<VisitDeliverables> },
  version?: number,
): Promise<VisitPlan> {
  return planChange<VisitPlan>(client, id, 'PATCH', '', fields, (plan) => plan, version);
}

/** A document one of the ways in adds. */
export interface SeedDocument {
  volumeId: string;
  documentId: string;
}

/** What the plan picker adds: its documents, and the halves its way in presets (`PlanPickerRequest`). */
export interface SeedRequest {
  documents: SeedDocument[];
  includeSource: boolean;
  includeExternalRefs: boolean;
}

/** The picker's row: the documents added to a plan by the kit's one add, a seed's halves turned on and never off. */
export async function addSeeds(client: EditorClient, id: string, request: SeedRequest): Promise<VisitPlan> {
  // An add from a screen that names the plan alone, in its picker, names no version of it (S38d).
  const plan = await planChange<VisitPlan>(client, id, 'POST', '/documents', request, (made) => made, null);
  seedsChanged(client);
  return plan;
}

/** The picker's New row: a plan made under the active project, named as its way in suggests, then seeded with them. */
export async function createVisitWith(client: EditorClient, request: SeedRequest, name: string): Promise<VisitPlan> {
  const plan = changed(client, (await change<VisitPlan>(client, 'POST', '/api/v1/me/visits', { name, ...request }))!);
  seedsChanged(client);
  return plan;
}

/** Project Home's Plan a Visit, before it is pressed: the project's plan, and how many documents it engages. */
export interface ProjectVisit {
  planId?: string | null;
  engagedDocuments: number;
}

export function projectVisitQuery(projectId: string) {
  return queryOptions({
    queryKey: ['projectVisit', projectId.toUpperCase()],
    queryFn: ({ signal }) => getJSON<ProjectVisit>(`/api/v1/me/projects/${segment(projectId)}/visit`, undefined, signal),
    staleTime: 0,
    retry: false,
  });
}

/** Plan a Visit: the project's plan opened, or made from its engaged documents. */
export async function planVisit(client: EditorClient, projectId: string): Promise<{ created: boolean; plan: VisitPlan }> {
  const answer = (await change<{ created: boolean; plan: VisitPlan }>(client, 'POST', `/api/v1/me/projects/${segment(projectId)}/visit`))!;
  changed(client, answer.plan);
  void client.invalidateQueries({ queryKey: ['projectVisit', projectId.toUpperCase()] });
  seedsChanged(client);
  return answer;
}

/** A collection's reading list, as Add to Archives Visit… seeds a plan from it, with the names its picker reads. */
export interface CollectionSeeds {
  documents: SeedDocument[];
  listName: string;
  suggestedName: string;
}

export async function collectionSeeds(collectionId: string): Promise<CollectionSeeds> {
  return getJSON<CollectionSeeds>(`/api/v1/me/collections/${segment(collectionId)}/visit-documents`);
}

/** A collection authority's record's citing documents in this server's index, every one below the fetch's ceiling. */
export interface RecordSeeds {
  name: string;
  totalCount: number;
  documents: SeedDocument[];
}

export async function recordSeeds(recordId: string): Promise<RecordSeeds> {
  return getJSON<RecordSeeds>('/api/v1/me/archival-collection/documents', new URLSearchParams({ id: recordId }));
}

/** The packet's sheet over a plan (`GET …/packet`). */
export interface VisitPacket {
  /** Why there is no packet: no index served, or no documents seeded. */
  unavailable?: 'indexUnavailable' | 'noDocuments' | null;
  /** The kit's exporter's text, the whole plan's or a repository's slice. */
  text?: string | null;
  /** The day its header's stamp prints, `yyyy-MM-dd` in UTC. */
  day: string;
  /** The repository it is scoped to; none for the whole plan. */
  repository?: string | null;
  /** The repositories it covers, which it may be scoped to and each with its draft. */
  repositories: string[];
  drafts: { repository: string; text: string }[];
  /** The plan's topic as stored. */
  topic?: string | null;
  topicPlaceholder: string;
  /** The research question of the plan's project, which the topic's caption compares the field to. */
  researchQuestion?: string | null;
  deliverables: VisitDeliverables;
  title: string;
  fileName: string;
  textFileName: string;
}

/**
 * The packet over the plan `id`, for a repository's slice or the whole plan, and the day the sheet opened on. Kept while
 * its sheet is open and no longer: a sheet opens on the packet as the plan now stands, never on one an earlier opening read,
 * which a write since, or one whose answer the sheet's closing cut off, would have left stale.
 */
export function packetQuery(id: string, repository: string | null, day: string | null) {
  return queryOptions({
    queryKey: ['visitPacket', id.toUpperCase(), repository, day],
    queryFn: ({ signal }) => {
      const params = new URLSearchParams();
      if (repository !== null) params.set('repository', repository);
      if (day !== null) params.set('day', day);
      return getJSON<VisitPacket>(path(id, '/packet'), params, signal);
    },
    staleTime: 30_000,
    gcTime: 0,
    retry: false,
  });
}

/** The packet saved, as text or as PDF, for the slice and the day the sheet shows: the file, with the name the server gives. */
export async function packetFile(id: string, format: 'text' | 'pdf', packet: VisitPacket): Promise<{ blob: Blob; name: string }> {
  const params = new URLSearchParams({ format, day: packet.day });
  if (packet.repository) params.set('repository', packet.repository);
  return getFile(`${path(id, '/packet/file')}?${params.toString()}`, format === 'pdf' ? packet.fileName : packet.textFileName);
}

export async function duplicateVisit(client: EditorClient, id: string): Promise<VisitPlan> {
  return changed(client, (await change<VisitPlan>(client, 'POST', path(id, '/duplicate')))!);
}

/** Deletes a plan, from `version`, its row's, or the version its editor shows. */
export async function deleteVisit(client: EditorClient, id: string, version?: number): Promise<void> {
  const read = version ?? client.getQueryData<VisitPlan>(visitQuery(id).queryKey)?.version?.number;
  try {
    await change(client, 'DELETE', path(id), undefined, versionToSend('visitPlan', id, read));
  } catch (error) {
    if (recordChanged(error)) {
      void client.invalidateQueries({ queryKey: visitQuery(id).queryKey });
      void client.invalidateQueries({ queryKey: ['visits'] });
    }
    throw error;
  }
  client.removeQueries({ queryKey: visitQuery(id).queryKey });
  void client.invalidateQueries({ queryKey: ['visits'] });
  seedsChanged(client);
}

export async function reseedVisit(client: EditorClient, id: string): Promise<VisitReseed> {
  return planChange<VisitReseed>(client, id, 'POST', '/reseed', undefined, (answer) => answer.plan);
}

/** A target's tier (null for Unprioritized), exclusion or note: one of the three. */
export async function writeTarget(
  client: EditorClient,
  id: string,
  key: string,
  write: { tierId: string | null } | { included: boolean } | { note: string },
): Promise<VisitPlan> {
  return planWrite(client, id, 'PATCH', '/targets', { key, ...write });
}

export async function removeStoredTarget(client: EditorClient, id: string, key: string): Promise<VisitPlan> {
  return planWrite(client, id, 'DELETE', `/targets?key=${segment(key)}`);
}

export async function writeSeed(
  client: EditorClient,
  id: string,
  key: string,
  write: { includeSource: boolean } | { includeExternalRefs: boolean },
): Promise<VisitPlan> {
  return planWrite(client, id, 'PATCH', '/documents', { key, ...write });
}

export async function removeSeed(client: EditorClient, id: string, key: string): Promise<VisitPlan> {
  const plan = await planWrite(client, id, 'DELETE', `/documents?key=${segment(key)}`);
  seedsChanged(client);
  return plan;
}

export async function addTier(client: EditorClient, id: string): Promise<VisitPlan> {
  return planWrite(client, id, 'POST', '/tiers');
}

export async function relabelTier(client: EditorClient, id: string, tierId: string, label: string): Promise<VisitPlan> {
  return planWrite(client, id, 'PATCH', `/tiers/${segment(tierId)}`, { label });
}

export async function moveTier(client: EditorClient, id: string, tierId: string, by: number): Promise<VisitPlan> {
  return planWrite(client, id, 'POST', `/tiers/${segment(tierId)}/move`, { by });
}

export async function deleteTier(client: EditorClient, id: string, tierId: string): Promise<VisitPlan> {
  return planWrite(client, id, 'DELETE', `/tiers/${segment(tierId)}`);
}
