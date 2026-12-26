// What a page says while the server has no index for it to read. The app says *Preparing your index…* over a page that waits
// for its start to finish, and never over an index that is not coming, since "not yet" and "not working" are not the same
// (`BootPlaceholderView`). A server has a third case, one that waits for an export, so its problem says which it is.
import { ApiError } from './api/client';
import { copy } from './copy';

/** Whether the index a request found missing is on its way: being imported, opened, or written as a server's first. */
export function isPreparingIndex(error: unknown): boolean {
  return error instanceof ApiError && error.code === 'INDEX_NOT_READY' && error.problem?.preparing === true;
}

/**
 * The heading over the server's own sentence where there is no index to read: `preparing`, the app's for the page, while
 * one is on its way, and otherwise the app's for an index that is not ready. None for any other error.
 */
export function noIndexTitle(error: unknown, preparing: string): string | undefined {
  if (!(error instanceof ApiError) || error.code !== 'INDEX_NOT_READY') return undefined;
  return isPreparingIndex(error) ? preparing : copy.app.indexNotReady;
}
