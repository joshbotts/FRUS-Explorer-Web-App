# Upstream: a Zotero send that stops partway says how far it got (FRUS-Explorer#1923)

FRUS-Explorer#2056, merged as `9e87830f`. The owner chose option A of L41's proposal (the plan of
record's decision 236). The API, as merged, in `FRUSCoreKit/Zotero/`:

- **`ZoteroSendStopped`** (`ZoteroSendProgress.swift`), an `Error` and `LocalizedError`: `cause`, the
  `ZoteroAPIError` or `CancellationError` that stopped the send, and `progress`. Its `errorDescription` is
  the cause's. The send throws it when it stops once Zotero may have taken part of it. A stop before that
  (the first write refused, say) throws the cause alone, as before.
- **`ZoteroSendProgress`**, `Codable`, `Sendable`, `Equatable`: `userID`, `collectionKey`, `updatedAt`,
  `writtenItemCount`, `writtenNoteCount`, `writeInFlight` (`.collection`, `.items`, `.notes` or nil),
  `isEmpty`, `expiresAt` (12 hours after the write in flight was first sent, or after `updatedAt`), and
  `canFinish(for:at:)`. It holds the collection's key, each item Zotero took by its URL (or its title where
  it has none) and its place among the send's items of that URL, the SHA-256 of each note written under
  it, and the write in flight with its `Zotero-Write-Token`.
- **`ZoteroAPIClient.send(items:collectionName:apiKey:userID:username:resuming:status:progress:)`**:
  `resuming` a stopped send's progress makes no second collection and writes nothing Zotero took. It sends
  the write in flight again under its own token, first; a 412 there means Zotero took it, and the client
  reads what it made (the collection's items by URL, or the library's 100 newest for a send with no
  collection, or the account's collections by name for the collection's own write). Then it writes the
  items not taken and the notes not written. `progress` is called on the client's actor before each write
  leaves, after each answer is read, and at the stop.
- **`ZoteroSendResult.itemsLeftInLibrary`**: the items a stopped send wrote that its finish was not given.
  A finish's `addedItems` and `addedNotes` count what the finish wrote or found written, not what the
  stopped send's progress counts already.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `9e87830f`, by COORDINATION §5's checklist.
2. **The catch:** `ZoteroRoutes.send` in `Sources/FRUSLightAPI/ZoteroSend.swift` catches `ZoteroAPIError`,
   then `CancellationError`, then maps anything else to `problem(.network(""))`. A stop after a write now
   arrives as `ZoteroSendStopped`, so without a change it reads as "unreachable". Catch it first, map its
   `cause` as the two catches do now, and keep its `progress`.
3. **The send:** keep the progress per user and per collection (or per document for Cite's send) until
   `expiresAt`, and pass it back as `resuming:` when the user finishes. Record the stopped send in the
   collection's history at once, `zotero-api` with `progress.writtenItemCount` (`recordKept`, about :84), and
   on the finish the count the history has yet to count. The app's rule is `StoppedZoteroSend.afterStop` and
   `historyCount(finishing:with:)` in `FRUSExplorer/Zotero/ZoteroSendProgressStore.swift`, for the web's
   mirror. The browser's send sheet says what was sent and why it stopped, and offers Finish Sending.
4. **Tests:** S22e's Zotero stand-in fails a later batch (a 503), or answers it and loses the answer. The
   answer records the partial send, and a resume sends only the rest. The kit's own stand-in, which honours
   write tokens as Zotero documents them, is in `FRUSExplorerTests/FRUSCoreKit/ZoteroSendResumeTests.swift`.
5. **Records:** a DEVLOG follow-up entry above Session 22e's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 2:
- `ZoteroRoutes.send` catches `ZoteroSendStopped` before the generic catch and says the stop as its cause: a `ZoteroAPIError` as the route's own catch says one, a cancellation as a cancellation, and anything else as unreachable, as before.

By PLAN's S35b (the log's entry, Session 35b), steps 3 and 4, with migration 11:
- Every send runs as a job of the server's queue, `zoteroSend`, and its progress is kept in the user store's `zotero_sends`, one row for each user, subject (a collection, or a document for Cite's send) and Zotero account, as the app's `ZoteroSendProgressStore` keeps one file a device for each. The row is the app's `StoppedZoteroSend`, mirrored in `Sources/FRUSLightCore/UserZoteroSends.swift` with its two rules, `afterStop` and `historyCount`, which `ZoteroSendParityTests` holds to the app's source.
- The send reads the stopped send of its subject to the key's account first and gives its progress back as `resuming:`. It keeps the progress before each write leaves and after each answer, drops it when the send finishes, and keeps it with the stop's sentence when it stops. A row can be finished until the progress's `expiresAt`, 12 hours after its write in flight was first sent, or else after its last change. It's dropped when it's read after that, and every send drops every user's rows past their time.
- The history records a collection's stopped send at once, `zotero-api` with the documents that reached Zotero, and a finish the rest, by the app's rules. A document's send records none, as the app's Share menu records none.
- The browser's row says how far a stopped send got and why it stopped, in the app's words, and offers Finish Sending to Zotero Library. After a stop it offers no RIS file, as the app's sheet offers none.
- `ZoteroSendTests` holds the done-when on both stores: S22e's stand-in, now the kit's (`ZoteroSendResumeTests.Library`), refuses a later batch with a 503, then takes the finish's batch and loses its answer. The second finish ends with one Zotero collection and each document once, having sent only the rest.
