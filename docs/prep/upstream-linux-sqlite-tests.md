# Upstream: two kit tests that need a newer SQLite than Linux's (found at S38a's pin)

Not filed. At `1.1.1-release` (`4313ab3a`), 4,309 of FRUSCoreKitTests' 4,311 tests pass in `swift:6.4-noble`, and two fail, in code that is right. Both ask something of SQLite that the image's version, Ubuntu 24.04's 3.45.1, answers otherwise than the Mac's does.

| Test | What it asks | What 3.45.1 does |
| --- | --- | --- |
| `ChronologyQueryTests.theDatesAreReadInTheirOwnOrder()` ([FRUS-Explorer#2292](https://github.com/joshbotts/FRUS-Explorer/pull/2292)) | That the query plan says `USE TEMP B-TREE FOR LAST` … `TERMS OF ORDER BY` | It says `USE TEMP B-TREE FOR RIGHT PART OF ORDER BY` of the same plan. The plan reads the dates by `idx_doc_dates` and has no `USE TEMP B-TREE FOR ORDER BY`, as the test's other two expectations say |
| `DamagedIndexTests.theWipeMendsTheIndex(ruined:)` ([FRUS-Explorer#2332](https://github.com/joshbotts/FRUS-Explorer/pull/2332)), for `frus_documents_data` alone | That `PRAGMA quick_check(1)` over the damaged copy answers something other than "ok" | It refuses to prepare the statement, with `vtable constructor failed: frus_documents`, so `DamagedIndexFile.rows` throws before the wipe runs. The other nine tables pass |

## What the web does meanwhile

`scripts/kit-tests-left-out` names the two, with the reason for each. `scripts/swift test` and CI's Test step leave them out, and CI then runs them alone. It fails if either passes, so that the name comes out when it can, and if either records an issue other than the one above, so that the rest of what each asks is still held here. The daily watch of `v2` leaves them out too. Tests of our own hold the part that can't be asked: `ChronologyPlanTests` holds the six plans in either version's words, and `IndexDamageTests` ruins all ten tables and mends each through the server's reset, which keeps what the wipe keeps, the changes an update made with the reviews of them, and the names of the tags.

## What each would need upstream

1. **The plan:** take either wording, as `ChronologyPlanTests` does: `plan.contains("USE TEMP B-TREE FOR LAST") || plan.contains("USE TEMP B-TREE FOR RIGHT PART OF ORDER BY")`.
2. **The damaged copy:** count a check that can't be prepared as one that found damage, in the test's own setup line. The wipe itself needs nothing.

Neither changes what the test holds on Apple's platforms. A pin move past them takes both names out of `scripts/kit-tests-left-out`, which CI asks for by failing.
