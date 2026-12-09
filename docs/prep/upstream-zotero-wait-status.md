# Upstream: a Zotero send reports its waits through `status` (FRUS-Explorer#1925)

FRUS-Explorer#2032, merged as `4fa33ba3`. The messages, as merged, each chosen one or many through `CountCopy.phrase`, the seconds whole and rounded up (`ZoteroAPIClient.wholeSeconds`, at most 60):
- before a 429's retry, `zotero.status.retry.one` and `zotero.status.retry.many`: "Zotero is busy: trying again in %@ second…" and "Zotero is busy: trying again in %@ seconds…";
- before the account's `Backoff`, `zotero.status.backoff.one` and `zotero.status.backoff.many`: "Zotero asked for a pause: continuing in %@ second…" and "Zotero asked for a pause: continuing in %@ seconds…".

After a wait the step's own message is said again (`zotero.status.collection`, *Creating collection…*; `zotero.status.items %lld %lld`, *Uploading items 1–50…*; `zotero.status.notes`, *Uploading notes…*), and a wait of 0 s says nothing. They arrive through `ZoteroAPIClient.send(…, status:)`'s closure, which `ZoteroRoutes.send` does not pass today.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `4fa33ba3`.
2. **The send:** `Sources/FRUSLightAPI/ZoteroSend.swift` runs a send inside one HTTP request, so the browser sees no status, and a long wait can outlast a proxy's 60-second read timeout. That was noted at FRUS-Explorer#1916.
   - Run the send as a job of the server's queue (S20d), whose lines carry the `status` messages.
   - The send sheet follows the job.
3. **Tests:** S22e's Zotero stand-in answers a 429 with `Retry-After`. The job's lines show the wait, and the send completes.
4. **Records:** a DEVLOG follow-up entry above Session 22e's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), step 1 alone.

By PLAN's S35b (the log's entry, Session 35b), steps 2 and 3:
- Every send is a job of the server's queue, `zoteroSend`. The POST answers 202 with the job at once, and `GET /api/v1/me/zotero/sends/{job}` follows it. The job's line is what the kit's send last said through `status`, each step and each wait with its seconds, in the kit's words. No request waits on Zotero, so no proxy's read timeout is met.
- Cite's row and the collection's export sheet follow the job each second until it ends, and say its line in their status region. The sheet's Export waits for the send's whole job, as the app's one `isExporting` holds both.
- `ZoteroSendTests.aSendsWaitIsItsLineAndItsProgressOutlivesItsJob`: the stand-in answers a 429 with `Retry-After: 30`, and the job's line reads "Zotero is busy: trying again in 30 seconds…" until a cancel in Jobs ends it.
