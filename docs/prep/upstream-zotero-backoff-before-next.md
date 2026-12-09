# Upstream: the Zotero client waits a Backoff before the next request (FRUS-Explorer#1924)

FRUS-Explorer#2032, merged as `4fa33ba3`. Where the deadline lives: per process. `ZoteroBackoffDeadlines.shared`, an actor beside the client in `FRUSCoreKit/Zotero/ZoteroAPIClient.swift`, holds each account's deadline, keyed by the Zotero user ID that every write names in its path, and every client made by `ZoteroAPIClient(session:)` holds to it, so a deadline outlives the client that read it.

What changed in the kit:
- A 2xx's `Backoff`, at most 60 s as #1916 left it, no longer holds the send that received it. It sets the account's deadline, and each attempt of each write first waits what is left of it, in that send or in the user's next one. So a send returns as soon as its last write succeeds, and a wait still owed falls inside the next send's request, at its first write.
- `resolveAccount(key:)`, which names no user ID, does not wait.
- One user's `Backoff` holds that user's writes alone. A passed deadline is dropped when its account next writes; one for an account that never writes again stays until the process ends, a user ID and an instant. No API key is kept.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `4fa33ba3`.
2. **The client:** if the deadline lives in a client instance, `Sources/FRUSLightAPI/ZoteroSend.swift` keeps one client per user's key, so that the deadline holds across that user's sends. If it is per process, nothing changes.
   - It is per process, so nothing changes: `ZoteroRoutes.send` makes a `ZoteroAPIClient(session:)` for each send, and each holds to the process's deadlines.
3. **Tests:** S22e's Zotero stand-in answers a `Backoff`. The send returns at once, and the next send waits.
   - The kit reads a fractional `Backoff` (`0.5` waits half a second), which keeps a test of real waits short.
4. **Records:** a DEVLOG follow-up entry above Session 22e's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 4: nothing in the server changes, as step 2 found. Step 3's test is not written: S22e's stand-in answers no `Backoff`, and PLAN's S35b, which runs the send as a job, is where its stand-in grows one.

By PLAN's S35b (the log's entry, Session 35b), step 3: the stand-in answers a write with `Backoff: 30` (`ZoteroLibrary.Fault.pause`). `ZoteroSendTests.aBackoffHoldsTheNextSendWhoseLineSaysSo` holds that the send whose last write read it ends at once, and that the user's next send waits out what is left before its first write, its job's line reading "Zotero asked for a pause: continuing in 30 seconds…" until a cancel in Jobs ends it with nothing to finish.
