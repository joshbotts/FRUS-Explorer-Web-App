# FRUS Explorer for Teams

FRUS Explorer for Teams is a self-hosted web edition of [FRUS Explorer](https://github.com/joshbotts/FRUS-Explorer), the iOS, iPadOS and macOS app for researching the *Foreign Relations of the United States* series. One container serves the corpus, its full-text index, and each researcher's notes and highlights to any modern browser. It isn't an app for Microsoft Teams.

## Status

Phases 0 to 5 are done:

| Phase | Done |
| --- | --- |
| 0. The Linux spike | 5 October 2026 |
| 1. A reader over a Mac export | 13 October |
| 2. The research layer | 29 October |
| 3. The library and the archives | 23 November |
| 4. Semantic and language | 26 November, check 9 passing at full scale |
| 5. The app's 1.1 and hardening | 16 December |

Phase 5 brought the web edition to the app's 1.1, and hardened it: remote backup, an accessibility audit, a load test of twenty readers, and an upgrade of both of the owner's installs to index version 78 with every record kept.

Phase 6, teams, began on 19 December, with the product's new name.

**The image** is `ghcr.io/joshbotts/frus-explorer-for-teams:edge`, for amd64 and arm64. It holds every semantic vector and the search model. Its first release under this name comes at phase 6's end. The two before were published under the image's earlier name, `ghcr.io/joshbotts/frus-explorer-light`: `1.0-1861.1` on 22 November, for FRUS Explorer 1.0, and `1.1-1865.1` on 16 December, from the build that ended phase 5.

**The server compiles the Mac app's own Swift code** from a pinned submodule: the app's tag `1.1-release`, `a07411b7`, since 13 December, FRUS Explorer 1.1 (1865) at index version 78, on the App Store since the same day. So `edge` and the release `:1.1-1865` serve the exports of 1.1 (1865), and the release `:1.0-1861` those of FRUS Explorer 1.0 (1861), the App Store's build before it.

**Where to read more:**
- [`docs/INSTALL.md`](docs/INSTALL.md), the install guide;
- [`docs/SPEC.md`](docs/SPEC.md), what the edition does;
- [`docs/PLAN.md`](docs/PLAN.md), the plan;
- [`docs/DEVLOG.md`](docs/DEVLOG.md), the record of each session.

## What it does

Every feature below runs on the app's own code, held to the app by parity tests.

- **Two ways to get the corpus:**
  - Import mode serves a Mac export read-only.
  - Standalone mode keeps a library of its own: it downloads and indexes the 553 volumes itself, side-loads a TEI file, applies the Office of the Historian's corrections, and reviews with each researcher what a correction changed.
- **Search:**
  - the app's query language, with its facets, the Query Inspector, and the timeline, concordance and collocates readings;
  - search by meaning, with EmbeddingGemma 2, run by llama.cpp in the container;
  - Search Within These Results, which layers the two;
  - Semantic matches under a keyword search that finds nothing.
- **Reading:**
  - Browse, with axes for the editors' annotations, People and the semantic map's clusters;
  - the reader, with the app's own rendering, highlights and notes;
  - Cite, with BibTeX and RIS;
  - Citation Lookup.
- **Context for a document:**
  - Related Documents, ranked by provenance, cross-references, date, subjects, meaning and wording, with Beyond your library and feedback on a match;
  - the cross-reference graph;
  - Source Explorer, with the National Archives Catalog and Look Up in NARA;
  - Send to Zotero Library, where a send that stops is finished from where it stopped.
- **Analytics and language:**
  - Corpus, Person, Cross-Reference and Archival Analytics, Chronology and About the Series;
  - the Word Cloud, with Distinctive and Collocates, and its People, Places and Organizations, counted by a tagger of the web's own, since Linux has no NaturalLanguage;
  - the semantic map, with its lasso, its two-pole axis and its export.
- **Each researcher's own research:**
  - tags, highlights, notes and summaries;
  - saved searches, working corpora and volume scopes;
  - projects, with Project Home and the research trail;
  - collections, with their HTML, Word, BibTeX, RIS and PDF exports;
  - Archives Visits and their packet;
  - the Mac's JSON export, both ways.
- **Running it:**
  - local accounts, or sign-in through a trusted proxy;
  - serving at a host's root or under a path;
  - user data in SQLite or PostgreSQL, with a daily backup and `frus-teams restore`;
  - Administration: status, jobs, users, backups, keys, the library and the semantic data;
  - PDF through the optional Gotenberg profile;
  - releases cut by hand.
- **Parity, checked in CI** on three fixture volumes: the same index rows, search results, document HTML, citation lookups and Source Explorer records as the Mac, and the same embeddings and nearest neighbours. The sign-offs of phases 3, 4 and 5 also checked them on the full corpus, the last at index version 78 ([`docs/SPEC.md`](docs/SPEC.md#verification), checks 2 to 9).

## Known gaps

SPEC gives the detail of each.

- **Pieces of the app the web leaves out:**
  - Browse's own list of a volume's persons;
  - Summarize Again, which is Apple Intelligence;
  - a few parts of search by meaning, the analytics, the Word Cloud, the semantic map and Archives Visits.
- **The Word Cloud's People, Places and Organizations are the web's tagger's names,** taught by a hand-annotated American English corpus and WordNet's names, not NaturalLanguage's: they agree with the app's in part, by type as [`docs/DEVLOG.md`](docs/DEVLOG.md)'s Session 34f measures it, and each is counted from the served index for every scope, as the app counts them, so a lens over the corpus or a subseries is a job.
- **Some sentences are the kit's, written for a device:** "you have not downloaded" in Related Documents' Beyond your library; and in the files the web exports as the app writes them, "Downloaded" in the semantic map's export, "this device has indexed" on the analytics figures' short plates, "on this device" in the map's export, an Archives Visit packet's coverage report, the analytics' corpus caveats, About the Series' and the archival scope lines, the Word Cloud's and a collection's counts as printed and the method appendix, and a collection preview's "Volume not downloaded". On screen, the sentences of Search, the reader and Collections that the app's 1.1 built in its kit say a server where the kit says a device, each listed for the app in [`docs/prep/upstream-copy-6m-strings.md`](docs/prep/upstream-copy-6m-strings.md). The web asked the app for a server's wording after 1.1 ([FRUS-Explorer#2197](https://github.com/joshbotts/FRUS-Explorer/issues/2197)).
- **The cross-reference graph** has no control for its timeline's range. A graph of more than 40 nodes labels only its central document, its clusters and the selection's neighbours.
- **NARA and Zotero have been tested only against stand-ins.**
- **A collection's preview** shows its first 20 documents until Render All, and starts at its top each time it is built again. The app's preview also raises that cap to a document chosen past it, brings the document into view, and keeps your place when it is built again (L36).
- **The Collections editor is FRUS Explorer 1.1's** since phase 5's S33a to S33g: step 1's templates, your own among them, step 2's blocks, a document's and a section's settings, Selected passages, the page, Same Settings for Others…, Export… from the Collections list, and links in the preview that lead where the app's do. The export sheet's sentence is still 1.0's, from the collection's defaults, and the sheet doesn't say what the server lacks for an export, a summary at Summary only, until Export is pressed. The app writes both from a count of what the export prints, which the kit doesn't yet let a host make ([FRUS-Explorer#2273](https://github.com/joshbotts/FRUS-Explorer/issues/2273)).
- **A collection printed *Run on*** can leave a heading or a short text alone on a page, in its PDF as in its web page printed from Chrome. Chromium, which prints both, moves a short document whole to the next page, where the app's own PDF begins it under the heading ([FRUS-Explorer#2219](https://github.com/joshbotts/FRUS-Explorer/issues/2219) has the printed web page's).
- **Two of the app's own pages fall short of WCAG AA,** here as in the app, until a pin move brings their fixes. A collection's preview draws *Untitled section* too faintly, at 3.5 to 1 ([FRUS-Explorer#2274](https://github.com/joshbotts/FRUS-Explorer/issues/2274)). The classification under a document's source note is small, a screen reader may skip its label, and it doesn't wrap, so 373 documents scroll sideways in a window 320 pixels wide ([FRUS-Explorer#2275](https://github.com/joshbotts/FRUS-Explorer/issues/2275)).
- **No one has gone through the app with a screen reader yet.** The accessibility audit read what each screen gives one. [`docs/DEVLOG.md`](docs/DEVLOG.md)'s Session 36c has a list of eleven things to listen for.
- **The performance targets were held on the owner's Mac,** by twenty readers at once on a container of 4 CPUs and 8 GB. No Linux host of 4 vCPUs has been measured.
- **On an Import server,** a curator's corrections wait for its next export.
- **A Standalone server seeded from an export** keeps a volume it holds no file for at the version it was indexed at, until that volume is downloaded again.
- **An Import server on `edge` or the release `:1.1-1865`** serves an export from FRUS Explorer 1.1 (1865), which indexes at version 78, and refuses an earlier build's: 1.0 (1861) indexes at 75, and TestFlight's 1.1 (1864) at 77. An install that serves an export from 1.0 (1861) stays on the release `:1.0-1861`. Both releases are under the image's earlier name ([`docs/INSTALL.md`](docs/INSTALL.md#releases)).
- **The JSON export is format 8,** FRUS Explorer 1.1's, which 1.0 (1861) refuses: research goes back to the app at 1.1 or later. A collection's 1.1 settings and saved templates come and go with the file, and the web's editor sets each of them since S33a to S33f.
- **The earlier name's `:1.0-1776` tag** names a build from 23 October, before the research layer. Follow `edge` instead, or that name's `:1.1-1865`.
- **The app still calls this edition FRUS Explorer Light,** in three sentences of its Import from JSON and in its manuals. Its change waits for the first release under the new name, at phase 6's end ([FRUS-Explorer#2271](https://github.com/joshbotts/FRUS-Explorer/issues/2271)).
- **Later phases:**
  - a space that a team shares (phase 6);
  - an analytics figure as PDF;
  - AWS (phase 7).

## Next

1. **Phase 6, teams:** a space that a group shares on one server, beside each person's own. Its 16 rows were planned on 16 December ([`docs/PLAN.md`](docs/PLAN.md#phase-6)). S38g, the app's side, and S38e, the new name, are done. S38b, teams in the store, is under way, and S38c and S38f follow it.
2. **A search field in the scope menus** of the analytics, the Word Cloud and About the Series, the owner's wish from phase 5's look, is phase 6's S38f ([`docs/prep/scope-search.md`](docs/prep/scope-search.md)).
3. **The pin's next move,** phase 6's S38a, waits for the app to tag its 1.1.1. It takes the app's fixes to the issues that its row in the plan names, each with the web's own steps ([`docs/COORDINATION.md`](docs/COORDINATION.md) §5).
4. **Phase 7, a managed deployment on AWS,** is optional, and is planned in a session of its own. A trial of teams with real people follows it, on no fixed date.

## Development plan

The edition is built in phases 0 to 7, the last optional. Each is a visible slice with its own exit test, from the verification table in [`docs/SPEC.md`](docs/SPEC.md#verification).

Within a phase, work comes in sessions of one pull request each:
- **Shared code:** what the server needs from the app moves into the app's shared kits through pull requests on [`FRUS-Explorer`](https://github.com/joshbotts/FRUS-Explorer). The owner checks each on a Mac and merges it, and a pin move brings it into this build.
- **The server and the browser app:** this work runs without the Mac.

[`docs/PLAN.md`](docs/PLAN.md) lists every session with its done-when, and the owner's checkpoints.

| Phase | What it brings | Exit | Status |
| --- | --- | --- | --- |
| 0. Linux spike | The app's shared Swift kits on Linux; the indexer, search, the TEI renderer and citations in `FRUSCoreKit`; the parity harness | Checks 1–4 on three fixture volumes | Done 5 October 2026 |
| 1. Reader over an export | Import mode in Docker Compose; Browse; search; the reader; Cite | Checks 3–5 on a real export | Signed off 13 October |
| 2. Research layer | Notes, highlights, tags, projects, saved searches, collections and their exports; Citation Lookup; the Mac's JSON export both ways; backups; proxy sign-in, path serving, PostgreSQL and releases | Check 6 and a lossless JSON import | Signed off 29 October |
| 3. Library and archives | Standalone mode and corrections; Source Explorer, NARA and Zotero; the cross-reference graph and analytics; PDF; local accounts | Checks 2, 7 and 8 on the full corpus | Signed off 23 November |
| 4. Semantic and language | Search by meaning and Search Within These Results; Related's semantic axis; the map and Browse's clusters; the web's tagger, live word clouds, Distinctive and Collocates; Archives Visits | Check 9 | Signed off 26 November |
| 5. The app's 1.1 and hardening | The app's 1.1: the Collections overhaul, working corpora combined and divided, the map's own sets, Series Maps and page links at index 78; the names lenses; remote backup, the upgrade path, an accessibility audit and a 20-user load test | Checks 11 and 12 | Signed off 16 December |
| 6. Teams | A space that a team's members share by role, beside each person's own; stale changes refused; copies, teams' notes beside your own, comments, activity with a trash, and a shared shelf; the name FRUS Explorer for Teams | Checks 14 and 15, and 11 and 12 again with teams | Planned 16 December |
| 7. Managed variant, optional | One ECS task on Fargate behind a signing-in load balancer, the index from an S3 snapshot, user data replicated to S3 | SPEC's managed-variant checks | Later |

## Goals

- **Keep the research tools.** Browse, full-text search and search by meaning, the reader with highlights and notes, collections, citation tools, Source Explorer and the analytics all stay.
- **Match the Mac app's results.** On the same inputs, the web edition produces the same index rows, the same search results in the same order, and the same document HTML.
- **Serve a researcher or a small group.** One person on a laptop or a home server, or a class or team sharing one instance. It is not designed as a public, high-traffic site.
- **Deploy simply.** Docker Compose on a Mac or a Linux host first; a managed deployment on AWS may follow in phase 7.

The web edition leaves out what depends on Apple-only frameworks:
- summary generation and iCloud sync;
- widgets and Live Activities;
- Spotlight, Handoff and TipKit tips;
- Audio Graphs, which data tables replace;
- native multi-window scenes, which browser tabs replace.

Summaries imported from the app are shown with their authorship labels, and people can write their own.

## Architecture

A Swift 6 server owns two SQLite files: `frus.db`, the corpus index, and `app.db`, the users and their data, which a shared deployment may keep in PostgreSQL instead. The browser runs a TypeScript single-page app and shows document HTML that the server renders.

```mermaid
flowchart LR
  B[Browser] -->|localhost:8080| S
  subgraph C[Docker Compose on a Mac or a Linux host]
    S[frus-teams server<br/>Swift 6, Hummingbird] --- I[(frus.db<br/>corpus index)]
    S --- U[(app.db<br/>users and their data)]
    S --- E[llama-server<br/>EmbeddingGemma 2]
    S -.-> P[Gotenberg<br/>optional PDF]
  end
  T[/TEI volumes folder<br/>mounted read-only/] --> S
  S -.-> X[GitHub, NARA, Zotero]
```

| Part | Technology | Role |
| --- | --- | --- |
| Server | Swift 6 on Linux, Hummingbird 2 | REST API, sessions, jobs, and the single-page app's static files |
| Shared core | The Mac app's own Swift files, compiled from a pinned `FRUS-Explorer` submodule | Indexing, search and its query language, TEI parsing and HTML, citations, Source Explorer, semantic retrieval, word clouds and Archives Visits |
| Language | `FRUSLanguage`, the web's own tagger | Words, lexical classes and lemmas, since Linux has no NaturalLanguage |
| Corpus index | SQLite FTS5 with the `porter unicode61` tokenizer | The Mac index's schema, at the pinned index version |
| User store | SQLite, with FTS5 over each user's notes and summaries, or PostgreSQL | Notes, highlights, tags, collections, projects, users and sessions |
| Web client | TypeScript, React and Vite | Every screen. The reader reuses the app's own HTML, CSS and JavaScript in a sandboxed iframe |
| In the image | llama.cpp's `llama-server` with EmbeddingGemma 2; every semantic vector | Search by meaning, Related Documents' semantic axis and the map |
| Optional | Gotenberg | PDF export |

### Design decisions

| Decision | Reason |
| --- | --- |
| The index lives on the server, and the browser is a thin client | A container has real disk and CPU, so SQLite FTS5 runs natively, and one copy of user data needs no sync engine |
| The server compiles the Mac app's own Swift files | Query parsing, source-note parsing, citation matching and TEI rendering are large and heavily tested, and a second implementation would drift |
| The index comes from a Mac export, or the server builds it from TEI | The Mac's export is version-stamped and verifiable; Standalone mode indexes on Linux with the app's own indexer |
| User data lives apart from the corpus index | The Mac index copies notes, summaries and tags into corpus rows, which a shared server cannot do |
| Summaries are shown and hand-written, never generated | Apple's on-device FoundationModels framework has no Linux equivalent |
| The reader reuses the app's rendering assets | Highlight offsets depend on that exact document structure |

## Deployment

- **Docker Compose:** one image and one Compose file on a Mac or a Linux host, listening on 127.0.0.1.
  - Everything the server keeps lives in a named volume at `/data`. SQLite's write-ahead log needs a local filesystem, and on a Mac a folder shared from macOS into Docker's virtual machine is not one.
  - A folder of TEI volumes is mounted read-only, and a Mac export is imported with `docker compose cp`.
  - CI publishes the image to GitHub Container Registry for amd64 and arm64.
- **AWS, an optional phase 7:** one ECS task on Fargate, in private subnets behind an Application Load Balancer that handles sign-in.
  - The index comes from a read-only S3 snapshot.
  - User data stays in SQLite, replicated to S3 by Litestream.
  - The estimate is about $155–170 a month.

## Documents

- [`docs/INSTALL.md`](docs/INSTALL.md): installing and running the server with Docker Compose on a Mac or a Linux host, in Import or Standalone mode.
- [`docs/SPEC.md`](docs/SPEC.md): the specification. It covers what the web edition keeps, its architecture, data and operating modes, the HTTP API, deployment, verification and the delivery plan.
- [`docs/PLAN.md`](docs/PLAN.md): the development plan. It covers the owner's setup, the rules every session follows, each phase's sessions with what they delivered, owner checkpoints and risks.
- [`docs/DEVLOG.md`](docs/DEVLOG.md): the log of every session, newest first.
- [`docs/COORDINATION.md`](docs/COORDINATION.md): how the web edition and the Mac app's repository work together, and what a pin move takes.
- [`docs/prep/`](docs/prep/README.md): the readiness notes each phase was planned from.
- The specification and the plan have living copies in shared documents, the [specification](https://claude.ai/code/artifact/b4714a33-dd0c-4205-a78f-6839a718afca) and the [plan](https://claude.ai/code/artifact/14a2723a-7662-496d-b7c4-1aa33678233e); ask the owner for access.
- The FRUS volumes come from the Office of the Historian's public [HistoryAtState/frus](https://github.com/HistoryAtState/frus) repository.

## License

Apache License 2.0; see [`LICENSE`](LICENSE). The FRUS text itself is in the public domain. The image carries EmbeddingGemma 2, under Apache 2.0, with its licence and notice.
