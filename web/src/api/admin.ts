// An admin's routes, under /api/v1/admin (PLAN's S20d): Status, the server's jobs and a cancel, the
// users and an admin's changes to their accounts, a user's research and its erasure, the teams, their
// names, first managers and deletion (S38b), the backups, the index's reset, and the instance's NARA key
// (S20c's `/api/v1/admin/secrets`). Every one needs the admin role, which the server checks; a change
// carries the user's token, as every change does.
import { queryOptions, type QueryClient } from '@tanstack/react-query';
import { getJSON } from './client';
import type { SecretList, SecretName, SecretStatus } from './secrets';
import { spacesQuery } from './spaces';
import type { Readiness } from './types';
import { change } from './userData';

/** One job, as the queue holds it. */
export interface AdminJob {
  id: string;
  /** `indexImport`, `researchImport` or `indexReset`, and from the library's rows theirs. */
  kind: string;
  /** What it works on, in the server's words, such as an export's file name. */
  subject?: string;
  state: 'queued' | 'running' | 'succeeded' | 'failed' | 'cancelled';
  /** A line of what it does now, or of what it did. */
  progress?: string;
  /** How far through it is, 0 to 1, where it can tell. */
  fraction?: number;
  /** The user who asked for it; absent for the server itself. */
  requestedBy?: string;
  queuedAt: string;
  startedAt?: string;
  finishedAt?: string;
  error?: string;
  cancellable: boolean;
  cancelRequestedBy?: string;
  cancelRequestedAt?: string;
}

export interface AdminJobList {
  jobs: AdminJob[];
}

/** What an index served holds, as `/api/v1/status` gives it. */
export interface IndexSummary {
  documents: number;
  volumes: number;
  indexVersion: number;
  ftsSchemaVersion: number;
  exportedAt?: string;
  appVersion?: string;
  appBuild?: string;
}

/** A backup or a copy the server keeps, as the backup archive's manifest lists it. */
export interface BackupVersion {
  name: string;
  kind: 'daily' | 'beforeMigration' | 'beforeRestore';
  takenAt: string;
  bytes: number;
  migration?: number;
  copied?: boolean;
  /** Whether the remote has taken it (S36a); absent where there is no remote, and for a copy before a migration or a restore. */
  sent?: boolean;
}

/** The remote each daily backup is also sent to (S36a), `FRUS_BACKUP_REMOTE`, and what it has taken. */
export interface BackupRemote {
  name: string;
  newest?: { name: string; bytes: number; sentAt: string };
  /** The newest send that failed, until a send succeeds. */
  failure?: { name: string; at: string; reason: string };
}

/** `GET /api/v1/admin/status`. */
export interface AdminStatus {
  version: string;
  mode: 'import' | 'standalone';
  auth: string;
  userData: boolean;
  startedAt: string;
  supportedIndexVersion: number;
  readiness: Readiness;
  index?: IndexSummary;
  catalogueVolumes: number;
  store: { kind: 'sqlite' | 'postgreSQL'; migration: number; latestMigration: number };
  /** Absent for a PostgreSQL store, whose backups are its database service's. */
  backups?: {
    daily: number;
    kept: number;
    newest?: BackupVersion;
    hour: string;
    timeZone: string;
    copiedToHost: boolean;
    /** Absent where no remote is named. */
    remote?: BackupRemote;
  };
  keys: { keyFileId: string; stored: number };
  jobs: { queued: number; running?: AdminJob };
}

/** `GET /api/v1/admin/backups`. */
export interface AdminBackups {
  backups: BackupVersion[];
  backedUp: boolean;
  copiedToHost: boolean;
  /** Absent where no remote is named. */
  remote?: BackupRemote;
}

export type Role = 'reader' | 'curator' | 'admin';

/** A user, as the Users list shows them. */
export interface AdminUser {
  id: string;
  displayName: string;
  role: Role;
  hasPassword: boolean;
  disabledAt?: string;
  lastSignInAt?: string;
  createdAt?: string;
}

/** `GET /api/v1/admin/users`: under `local` the accounts are this server's to change. */
export interface AdminUserList {
  auth: string;
  users: AdminUser[];
}

export type TeamRole = 'viewer' | 'editor' | 'manager';

/** A member of a team, as the Teams list shows them (S38b). */
export interface AdminTeamMember {
  id: string;
  displayName: string;
  role: TeamRole;
  /** Whether they can't sign in (S39c), their account disabled or with no password, and so aren't the manager a team always has; absent otherwise. */
  cannotSignIn?: boolean;
}

/** A team, as the Teams list shows it: its id, `team-` and a UUID, its name and its members, by name. */
export interface AdminTeam {
  id: string;
  name: string;
  createdAt?: string;
  members: AdminTeamMember[];
}

/** `GET /api/v1/admin/teams`: a server with no sign-in, `none`, has no teams. */
export interface AdminTeamList {
  auth: string;
  teams: AdminTeam[];
}

/** One table's rows of a user's that an erasure removes. */
export interface ResearchHolding {
  /** The app's model type, such as `ResearchNote`, or `StoredKey`. */
  type: string;
  table: string;
  count: number;
}

/** What a user holds, or what an erasure removed. */
export interface ResearchHoldings {
  userId: string;
  holdings: ResearchHolding[];
  total: number;
}

/** A user's name as a path's segment. */
export const userSegment = (name: string) => encodeURIComponent(name);

/**
 * How often a pane reads again: every two seconds while `busy` says work goes on, else every thirty,
 * and not at all once a reading has failed, until the pane is opened again, as when the server is gone or
 * the user is no longer an admin.
 */
function every(busy: boolean, failed: boolean): number | false {
  if (failed) return false;
  return busy ? 2_000 : 30_000;
}

/** The jobs, read again every two seconds while one waits or runs. */
export const jobsQuery = queryOptions({
  queryKey: ['admin', 'jobs'],
  queryFn: ({ signal }) => getJSON<AdminJobList>('/api/v1/admin/jobs', undefined, signal),
  staleTime: 0,
  retry: false,
  refetchInterval: (query) =>
    every(query.state.data?.jobs.some((job) => job.state === 'queued' || job.state === 'running') ?? false, query.state.status === 'error'),
});

export const statusQuery = queryOptions({
  queryKey: ['admin', 'status'],
  queryFn: ({ signal }) => getJSON<AdminStatus>('/api/v1/admin/status', undefined, signal),
  staleTime: 0,
  retry: false,
  refetchInterval: (query) =>
    every(!!query.state.data && (!!query.state.data.jobs.running || query.state.data.jobs.queued > 0), query.state.status === 'error'),
});

export const usersQuery = queryOptions({
  queryKey: ['admin', 'users'],
  queryFn: ({ signal }) => getJSON<AdminUserList>('/api/v1/admin/users', undefined, signal),
  staleTime: 0,
  retry: false,
});

export const teamsQuery = queryOptions({
  queryKey: ['admin', 'teams'],
  queryFn: ({ signal }) => getJSON<AdminTeamList>('/api/v1/admin/teams', undefined, signal),
  staleTime: 0,
  retry: false,
});

export const backupsQuery = queryOptions({
  queryKey: ['admin', 'backups'],
  queryFn: ({ signal }) => getJSON<AdminBackups>('/api/v1/admin/backups', undefined, signal),
  staleTime: 0,
  retry: false,
});

export const instanceSecretsQuery = queryOptions({
  queryKey: ['admin', 'secrets'],
  queryFn: ({ signal }) => getJSON<SecretList>('/api/v1/admin/secrets', undefined, signal),
  staleTime: 0,
  retry: false,
});

/** What `name` holds, read when an erasure is asked for, never kept. */
export function researchHoldings(name: string, signal?: AbortSignal): Promise<ResearchHoldings> {
  return getJSON<ResearchHoldings>(`/api/v1/admin/users/${userSegment(name)}/research`, undefined, signal);
}

/** What the team `id` holds, read when its deletion is asked for, never kept. */
export function teamHoldings(id: string, signal?: AbortSignal): Promise<ResearchHoldings> {
  return getJSON<ResearchHoldings>(`/api/v1/admin/teams/${userSegment(id)}/research`, undefined, signal);
}

/** Every admin list is read again after a change. */
function changed(client: QueryClient) {
  void client.invalidateQueries({ queryKey: ['admin'] });
}

/** Cancels the job, and returns once the list of jobs has been read again, so that it shows what the cancel did. */
export async function cancelJob(client: QueryClient, id: string): Promise<AdminJob | null> {
  const job = await change<AdminJob>(client, 'POST', `/api/v1/admin/jobs/${encodeURIComponent(id)}/cancel`);
  await client.refetchQueries({ queryKey: ['admin', 'jobs'] });
  changed(client);
  return job;
}

/** `GET /api/v1/admin/index` (PLAN's S21e): a Standalone server's index, its room, and an upgrade under way. */
export interface AdminIndex {
  mode: 'import' | 'standalone';
  /** Whether this server compacts and checks its index: a Standalone server's, while it serves one. */
  upkeep: boolean;
  storage?: {
    fileBytes: number;
    liveBytes: number;
    reclaimableBytes: number;
    availableBytes?: number;
    requiredBytes: number;
    /** The app's rule: whether compacting is worth it, and fits. */
    compaction: 'notWorthwhile' | 'insufficientSpace' | 'available';
  };
  upgrade?: { from: number; to: number; volumes: string[] };
}

export const indexQuery = queryOptions({
  queryKey: ['admin', 'index'],
  queryFn: ({ signal }) => getJSON<AdminIndex>('/api/v1/admin/index', undefined, signal),
  staleTime: 0,
  retry: false,
});

/** Queues the index's compaction (PLAN's S21e), which Jobs follows. */
export async function compactIndex(client: QueryClient): Promise<AdminJob | null> {
  const job = await change<AdminJob>(client, 'POST', '/api/v1/admin/index/compact');
  changed(client);
  void client.invalidateQueries({ queryKey: ['readyz'] });
  return job;
}

/** Queues the index's check (PLAN's S21e), which Jobs follows. */
export async function checkIndex(client: QueryClient): Promise<AdminJob | null> {
  const job = await change<AdminJob>(client, 'POST', '/api/v1/admin/index/check');
  changed(client);
  return job;
}

export async function resetIndex(client: QueryClient): Promise<AdminJob | null> {
  const job = await change<AdminJob>(client, 'POST', '/api/v1/admin/index/reset');
  changed(client);
  void client.invalidateQueries({ queryKey: ['readyz'] });
  return job;
}

export async function addAccount(
  client: QueryClient,
  account: { name: string; displayName?: string; role: Role; password: string },
): Promise<AdminUser | null> {
  const made = await change<AdminUser>(client, 'POST', '/api/v1/admin/users', account);
  changed(client);
  return made;
}

export async function changeAccount(client: QueryClient, name: string, fields: { role?: Role; disabled?: boolean }): Promise<AdminUser | null> {
  const account = await change<AdminUser>(client, 'PATCH', `/api/v1/admin/users/${userSegment(name)}`, fields);
  changed(client);
  // An admin who changes their own account changes what the app may show them.
  void client.invalidateQueries({ queryKey: ['me'] });
  return account;
}

export async function setPassword(client: QueryClient, name: string, password: string): Promise<void> {
  await change(client, 'PUT', `/api/v1/admin/users/${userSegment(name)}/password`, { password });
  changed(client);
}

/** Erases `name`'s research if they still hold what `counted` says; the answer is what was erased. */
export async function eraseResearch(client: QueryClient, counted: ResearchHoldings): Promise<ResearchHoldings | null> {
  const expected = Object.fromEntries(counted.holdings.map((holding) => [holding.table, holding.count]));
  const erased = await change<ResearchHoldings>(client, 'POST', `/api/v1/admin/users/${userSegment(counted.userId)}/research/erase`, {
    expected,
  });
  changed(client);
  return erased;
}

/**
 * After a change of a team's, or of who is in it (S39c), the switcher's list too, since whoever made it may be in the team (S39a),
 * and the team's own page with its members. An answer on its way, asked for before the change, gives way to the one asked for now.
 */
export function teamsChanged(client: QueryClient) {
  changed(client);
  for (const queryKey of [spacesQuery.queryKey, ['team']]) void client.invalidateQueries({ queryKey });
}

/** Makes a team named `name`, with `manager` its first manager (S38b). */
export async function makeTeam(client: QueryClient, team: { name: string; manager: string }): Promise<AdminTeam | null> {
  const made = await change<AdminTeam>(client, 'POST', '/api/v1/admin/teams', team);
  teamsChanged(client);
  return made;
}

export async function renameTeam(client: QueryClient, id: string, name: string): Promise<AdminTeam | null> {
  const renamed = await change<AdminTeam>(client, 'PATCH', `/api/v1/admin/teams/${userSegment(id)}`, { name });
  teamsChanged(client);
  return renamed;
}

/** Makes `manager` a manager of the team `id`, beside those it has, someone in it already or new to it (S39c). */
export async function nameManager(client: QueryClient, id: string, manager: string): Promise<AdminTeam | null> {
  const team = await change<AdminTeam>(client, 'POST', `/api/v1/admin/teams/${userSegment(id)}/managers`, { manager });
  teamsChanged(client);
  return team;
}

/** Deletes the team if it still holds what `counted` says; the answer is what it held. */
export async function deleteTeam(client: QueryClient, counted: ResearchHoldings): Promise<ResearchHoldings | null> {
  const expected = Object.fromEntries(counted.holdings.map((holding) => [holding.table, holding.count]));
  const deleted = await change<ResearchHoldings>(client, 'DELETE', `/api/v1/admin/teams/${userSegment(counted.userId)}`, { expected });
  teamsChanged(client);
  return deleted;
}

/** Keeps `value` as the instance's key `name`; the answer names it as set. */
export async function setInstanceSecret(client: QueryClient, name: SecretName, value: string): Promise<SecretStatus | null> {
  const status = await change<SecretStatus>(client, 'PUT', `/api/v1/admin/secrets/${name}`, { value });
  await client.invalidateQueries({ queryKey: ['admin', 'secrets'] });
  void client.invalidateQueries({ queryKey: ['secrets'] });
  return status;
}

export async function removeInstanceSecret(client: QueryClient, name: SecretName): Promise<void> {
  await change(client, 'DELETE', `/api/v1/admin/secrets/${name}`);
  await client.invalidateQueries({ queryKey: ['admin', 'secrets'] });
  void client.invalidateQueries({ queryKey: ['secrets'] });
}

/**
 * `GET /api/v1/admin/semantic` (PLAN's S27b): Administration ▸ Semantic's Search Model. The model in the image,
 * its size and its SHA-256 held to the bundled index's, the engine that runs it, and the encoder's setting and
 * state, with nothing to download or remove; the server reads the model's digest the first time it is asked.
 */
export interface SearchModelReport {
  /** `FRUS_ENCODER`. */
  setting: 'on' | 'off';
  state: 'off' | 'unavailable' | 'idle' | 'starting' | 'loaded' | 'stopping';
  model: {
    name?: string;
    file: string;
    path: string;
    present: boolean;
    bytes?: number;
    publishedBytes: number;
    sha256?: string;
    bundledSHA256?: string;
    verified?: boolean;
    licence: string;
  };
  engine: { path: string; present: boolean; version?: string; commit?: string };
  idleSeconds: number;
  loadedAt?: string;
  pid?: number;
  residentBytes?: number;
  lastQueryAt?: string;
  stopsAt?: string;
  queries: number;
  starts: number;
  maxTokens: number;
  problem?: string;
}

/**
 * Administration ▸ Semantic's Match Files (PLAN's S26c): the bundled generation, its model and its count, and the
 * volumes' files in the image of those the bundled manifest publishes, each checked by the server before it answers,
 * with any refused and why; `unavailable`, with the reason, when the bundled pair is refused.
 */
export interface VectorsReport {
  state: 'available' | 'unavailable';
  problem?: string;
  generation?: {
    digest: string;
    /** The digest's first eight hex digits, as the vectors' host names the generation's folder. */
    name: string;
    /** The day the bundled tier was made, `yyyy-MM-dd`. */
    generated: string;
    model: string;
    nativeDimensions: number;
    dimensions: number;
    documents: number;
    volumes: number;
    rerankPool: number;
    measuredRecallAt10: number;
  };
  shards?: {
    folder: string;
    held: number;
    heldBytes: number;
    published: number;
    publishedBytes: number;
    checked: number;
    verified: number;
    /** Each file refused, its sentence the app's in a server's words, and what the server found. */
    refused: { volumeId: string; reason: string; detail: string }[];
    /** Published shards the image does not hold. */
    missing: string[];
  };
}

/** `GET /api/v1/admin/semantic`: Search Model's report, and since S26c the vectors'. */
export interface SemanticReport extends SearchModelReport {
  vectors?: VectorsReport;
}

/** Search Model, read again every ten seconds while the encoder is loaded or starting, which ends by itself. */
export const semanticQuery = queryOptions({
  queryKey: ['admin', 'semantic'],
  queryFn: ({ signal }) => getJSON<SemanticReport>('/api/v1/admin/semantic', undefined, signal),
  staleTime: 0,
  retry: false,
  refetchInterval: (query) => (query.state.data?.state === 'loaded' || query.state.data?.state === 'starting' ? 10_000 : false),
});
