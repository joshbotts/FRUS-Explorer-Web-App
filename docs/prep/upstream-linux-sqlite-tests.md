# Upstream: two kit tests that need a newer SQLite than Linux's (FRUS-Explorer#2433)

Found by S38a at `1.1.1-release` (`4313ab3a`), and filed on 26 December 2026. The same day a web session opened [FRUS-Explorer#2434](https://github.com/joshbotts/FRUS-Explorer/pull/2434) for it, together with #2432 (`upstream-public-members.md`), cut from `v2` at `1f224be9`. It merged that day, at 20:53 UTC, as `c43039b7`, and the pin moved there the same evening (Taken, below).

At the pin before, 4,309 of FRUSCoreKitTests' 4,311 tests passed in `swift:6.4-noble`, and two failed, in code that is right. Both ask something of SQLite that the image's version, Ubuntu 24.04's 3.45.1, answers otherwise than the Mac's does.

| Test | What it asks | What 3.45.1 does |
| --- | --- | --- |
| `ChronologyQueryTests.theDatesAreReadInTheirOwnOrder()` ([FRUS-Explorer#2339](https://github.com/joshbotts/FRUS-Explorer/pull/2339)) | That the query plan says `USE TEMP B-TREE FOR LAST` … `TERMS OF ORDER BY` | It says `USE TEMP B-TREE FOR RIGHT PART OF ORDER BY` of the same plan. The plan reads the dates by `idx_doc_dates` and has no `USE TEMP B-TREE FOR ORDER BY`, as the test's other two expectations say |
| `DamagedIndexTests.theWipeMendsTheIndex(ruined:)` ([FRUS-Explorer#2332](https://github.com/joshbotts/FRUS-Explorer/pull/2332)), for `frus_documents_data` alone | That `PRAGMA quick_check(1)` over the damaged copy answers something other than "ok" | It refuses to prepare the statement, with `vtable constructor failed: frus_documents`, so `DamagedIndexFile.rows` throws before the wipe runs. The other nine tables pass |

## What the web did meanwhile

`scripts/kit-tests-left-out` named the two, with the reason for each. `scripts/swift test` and CI's Test step left them out, and CI then ran them alone. It failed if either passed, so that the name would come out when it could, and if either recorded an issue other than the one above, so that the rest of what each asks was still held here. The daily watch of `v2` left them out too. Tests of our own held the part that couldn't be asked: `ChronologyPlanTests` held the six plans in either version's words, and `IndexDamageTests` ruins all ten tables and mends each through the server's reset, which keeps what the wipe keeps, the changes an update made with the reviews of them, and the names of the tags.

## What the pull request changes

1. **The plan:** the test takes either wording, as `ChronologyPlanTests` does: `plan.contains("USE TEMP B-TREE FOR LAST") || plan.contains("USE TEMP B-TREE FOR RIGHT PART OF ORDER BY")`.
2. **The damaged copy:** a new helper answers no when SQLite won't prepare the check, and the test's setup line asks it, `try #require(try !DamagedIndexFile.isSound(damaged), "the page isn't ruined")`:

   ```swift
   static func isSound(_ url: URL) throws -> Bool {
       var db: OpaquePointer?, statement: OpaquePointer?
       defer { sqlite3_finalize(statement); sqlite3_close(db) }
       try #require(sqlite3_open(url.path, &db) == SQLITE_OK)
       guard sqlite3_prepare_v2(db, "PRAGMA quick_check(1)", -1, &statement, nil) == SQLITE_OK,
             sqlite3_step(statement) == SQLITE_ROW else { return false }
       return sqlite3_column_text(statement, 0).map { String(cString: $0) } == "ok"
   }
   ```

   Until 26 December this file gave another change, in the test's own line: to count an error from `DamagedIndexFile.rows` as damage. That doesn't work. `rows` asks `try #require` that the statement prepares, which records the failure as an issue before a `try?` around the call can catch the error, so the test fails all the same.

Neither changes what the test holds on Apple's platforms. On Linux, in `swift:6.4-noble`, the pull request's kit ran whole on 26 December with nothing left out: 4,311 tests, none failed or skipped.

## The web's steps

At the pin move past the merge, whose other steps are in `upstream-public-members.md`:
1. **Take both names out of `scripts/kit-tests-left-out`,** each with the reason above it (:8–10 and :12–15). CI fails until they are out, since each passes. The list is then empty, which its readers take as it is: CI's step prints "none" and stops, and `scripts/swift` and `scripts/upstream-watch` leave nothing out. CI's two `reasons` (`ci.yml`, about :271) are for these two tests, and the step stops before it reads them.
2. **`ChronologyPlanTests` can go,** since the kit's own test then asks the same six plans here. While it stays, its head should cite #2339 for the plan, not #2292 (:2), and no longer say that the kit's test can't hold here (:4–6). **`IndexDamageTests` stays,** since it goes through the server's reset. Its head (:4–6) should no longer say that the kit's test can't pass here, or that `scripts/kit-tests-left-out` names it.
3. **COORDINATION §5's bullet** on the two tests goes (:509), and this file gains its Taken section.

## Taken

By the pin's move to `c43039b7` on 26 December (the log's entry, Session 38g, second follow-up), all three steps:
- **Step 1:** `scripts/kit-tests-left-out` holds only its comments, which say what a new name must bring. FRUSCoreKitTests runs whole on Linux, and both tests pass there: 4,311 tests in 517 suites.
- **Step 2:** `ChronologyPlanTests` is gone. The kit's own test asks about the same three ranges of dates, in both directions, and expects the same three things of each plan. `IndexDamageTests` stays, and its head says why.
- **Step 3:** COORDINATION §5 says both.
