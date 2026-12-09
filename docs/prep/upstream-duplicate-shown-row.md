# Upstream: a duplicated Archives Visit shows the row its original shows (FRUS-Explorer#1989)

FRUS-Explorer#2028, merged as `24616a57`. `ArchiveVisitPlanWrites.duplicate(of:id:now:)` gives each copied stored target its source's `createdAt`, or `now` where the source has none, and keeps `lastModified` at `now`; the plan and its seeds are still created `now`. A target several rows answer for, none under its own key, shows the earliest of them (`DuplicateRecordOrder.isKept`), so the copy now shows the row the original shows. Two rows with one `createdAt` still fall to their ids, which the copy derives anew. The signature is unchanged.

## The web's steps

1. **The pin move:** to a `v2` commit at or past `24616a57`, by COORDINATION §5's checklist. The golden files' source digest covers `FRUSCoreKit/` and `FRUSExplorer/`, so the move stales them; which export remakes them is the owner's choice, as at every pin move.
2. **The route:** nothing changes. S30c's Duplicate (`Sources/FRUSLightAPI/ArchiveVisits.swift`, about :496) stores the kit's copy through `added(_:for:in:)` and `MacImport.target` (`MacImport.swift`, about :637), which writes a target's `createdAt` and `lastModified` into `created_at` and `last_modified`.
3. **Tests:**
   - `aDuplicateIsTheKitsCopyUnderItsOwnDerivedIds` (`Tests/FRUSLightServerTests/ArchiveVisitTests.swift`, about :145) compares the stored copy with the kit's, row for row, so it holds across the move. Its doc comment's "made now" then covers the plan and its seeds alone.
   - A new test: a plan with two rows answering one target, neither under its own key and with different `created_at`, duplicated, shows the original's row. It fails before the pin move.
4. **Records:** `ArchiveVisits.swift`'s opening comment (about :17) and SPEC's Archives Visits (`docs/SPEC.md`, about :515) say a duplicated plan's targets are created anew, as the app's are (FRUS-Explorer#1989). Both then say each keeps its source's creation date. A DEVLOG follow-up entry goes above Session 30c's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 to 4:
- The route is unchanged, as step 2 found.
- `aDuplicateIsTheKitsCopyUnderItsOwnDerivedIds` holds across the move, its comment saying the plan and its seeds are made now and each target keeps its creation date.
- `aDuplicateShowsTheRowItsOriginalShows` duplicates a plan whose target two rows answer for, neither under its own key, the later created first: the copy shows the original's row, and keeps both creation dates.
- `ArchiveVisits.swift`'s opening comment and SPEC's Archives Visits say a duplicated plan's targets keep their creation dates.
