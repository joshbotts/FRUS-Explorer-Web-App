# FRUS Explorer for Teams

The self-hosted web edition of FRUS Explorer. `docs/PLAN.md` is the plan, `docs/SPEC.md` the specification, `docs/DEVLOG.md` the log of sessions, `docs/COORDINATION.md` the arrangement with the app's repository, and `docs/prep/` holds notes for later sessions.

## Session rules

1. Start with `scripts/doctor`. Build and test only through `scripts/swift`, `scripts/npm` and `docker compose`.
2. One session, one pull request, on the branch the session is given. Push before the session ends, and never push to `main`.
3. A session ends with CI green on its pull request and an entry in `docs/DEVLOG.md` that records what it delivered and names the next task.
4. Shared behaviour is compiled from the submodule, never reimplemented. A fix to a shared file is a pull request on `FRUS-Explorer`, labelled for Mac verification; a session never merges it.
5. The submodule pin moves only to a merged `FRUS-Explorer` commit, in a pull request of its own.
6. Never commit Mac exports, TEI beyond `fixtures/`, EmbeddingGemma, credentials, `.build/` or `node_modules/`.
7. Sessions never publish images. CI publishes from `main`.
8. Sessions run beside each other under `docs/PLAN.md`'s arrangement (Phase 3, How sessions run beside each other): branch from `main` once, and merge `main` only when GitHub reports a conflict, once, when the pull request is otherwise ready; fill your row's stub in `docs/DEVLOG.md` and in `docs/PLAN.md` rather than inserting at the top; touch only the files your row names, a registration line beside its kin; run the suites locally and push when the row is done, so that a pull request costs one CI run.

`upstream/FRUS-Explorer/CLAUDE.md` is the Mac app's guide, and it governs only pull requests on that repository. Synchronization with the app is this repository's work, at its sessions' cost: `docs/COORDINATION.md` says what web sessions take on and the four rules app sessions follow.

## Building

- `scripts/swift build`, `scripts/swift test`, `scripts/swift run FRUSLightServer`: SwiftPM in `swift:6.4-noble`, with output in `.build/linux`.
- `scripts/swift test list | cut -d. -f1 | sort | uniq -c` counts tests per target, as CI prints them.
- `scripts/swift test` runs at most twice the CPUs' test cases of a target at once, as CI's Test step does, through Swift Testing's `SWT_EXPERIMENTAL_MAXIMUM_PARALLELIZATION_WIDTH`; unbounded, a target's hundreds of tests start together and its live tests' requests outwait their client's 20 s. A caller's own value is kept, 0 for no bound.
- `scripts/swift --postgres test` runs the user store's conformance suite on the PostgreSQL store too, as CI's swift job does: it starts PostgreSQL in a container, `frus-light-postgres`, with CI's 200 connections, and names it in `FRUS_TEST_POSTGRES_URL`. Without it the suite runs on `app.db` alone and the PostgreSQL store's own tests are skipped. A store method a row adds is written once on `RelationalUserStore`, in SQL both stores read, and its tests take `UserStoreKind.available`.
- `scripts/swift --exec <command>` runs anything else in the same container.
- An incremental build can keep a stale object when a struct in one module gains or loses stored properties: a test in another module then crashes in a value witness such as `initializeWithCopy`. `rm -rf .build/linux/out/Intermediates.noindex/FRUSLight.build` rebuilds this package's own targets clean, keeping the dependencies; CI does so after restoring its cache.
- `scripts/npm ci`, `scripts/npm run typecheck`, `scripts/npm run lint`, `scripts/npm test`, `scripts/npm run build`: npm for the browser app in `web/`, as CI's web job runs it. It runs natively on Linux with Node at `web/.node-version`'s major, and otherwise in `node:22-bookworm-slim`, with `web/node_modules` in a Docker volume on a Mac. `scripts/swift run FRUSLightServer` serves `web/dist` when it is built, and `scripts/npm run dev` serves the app on 127.0.0.1:5173, sending the API to `FRUS_API_ORIGIN`.
- `scripts/compose-smoke` builds the image and runs the Compose smoke test, as CI does; with `FRUS_IMAGE=<image>` it tests that image instead, and with `--e2e` it also runs `web/e2e`, Playwright on Chromium, in `$(scripts/npm --playwright-image)`. CI runs those browser steps in two parts, on two runners at once: `--e2e root`, the browser suite at the root, and `--e2e others`, every other browser step, each with every step that has no browser. A new browser step stands in an `if` that asks for its part, `$e2e_others` as its kin's do, and `scripts/ci-paths selftest` refuses one that is in neither. `scripts/synthetic-export <file>` writes a small valid export.
- `scripts/load-test --index <export> --tei <folder>` runs check 12's load, twenty readers at once, on an install it makes and removes (SPEC, Check 12 at full scale): about an hour over the full corpus, with the machine to itself. Over the fixtures, `--runs 1 --minutes 0.5 --warm-up 20` tries a change to the harness in a few minutes, with the index `scripts/swift run -c release frus-parity index --out <file>` writes and `fixtures/tei`.
- `docs/INSTALL.md` is the user's guide: keep it true when the server, `compose.yaml` or the image change.
- `scripts/swift run frus-parity check-golden` validates `fixtures/golden`; `frus-parity summarize <db>` writes check 2's summary of an index.
- `scripts/swift run -c release frus-parity index [--tei <dir>] --metrics` indexes the fixtures, or a folder of volumes such as `fixtures/sample`'s, with FRUSCoreKit, and times it with its peak memory.
- `tools/mac-golden` runs the Mac app's own code to make golden files. It builds only natively on a Mac with Xcode 27, never in CI: `scripts/make-golden` builds and runs it, and refreshes the golden files after a pin move.
- `tools/rtf-code-pages/make` writes the rich-text codec's code page tables again, on a Mac with Docker, from the Mac's Foundation and the image's; `scripts/make-golden` then holds them to AppKit's reading.
