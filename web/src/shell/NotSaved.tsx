// What a field that saves itself (useSaver.ts) says under it: why what was typed isn't saved, and, where that is that its
// record had changed after the page read it, what the record holds now (S38d), by `id`, which the field names.
import { copy } from '../copy';

export function NotSaved({ id, failure, nowReads }: { id: string; failure: string | null; nowReads: string | null }) {
  return (
    <>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      {nowReads !== null && (
        <p id={id} className="note">
          {copy.recordChanged.nowReads(nowReads)}
        </p>
      )}
    </>
  );
}
