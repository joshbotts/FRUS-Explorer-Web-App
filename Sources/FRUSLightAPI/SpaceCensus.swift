// The census of every route the server registers (PLAN's S38c, SPEC's check 14): who may ask it, and what it reads. The
// guard before a space's routes reads the role a route needs from it, for the route the router matched, so that a route
// the census doesn't name answers nothing; and check 14 holds it to the routes the router registers, both ways, so that
// a route added without a line here fails the check. A new route takes a line beside its kin, in the table of the place it
// is registered: a space's research, under /api/v1/me and /api/v1/spaces/{spaceId} both; a team's own, under
// /api/v1/spaces/{spaceId} alone; a person's own, under /api/v1/me alone; or the server's, at its whole path.

import FRUSLightCore
import Hummingbird

enum SpaceCensus {
    /// Who may ask a route.
    enum Asker: Hashable, Sendable {
        /// Anyone who reaches the server, signed in or not.
        case anyone
        /// Anyone signed in, for themselves.
        case signedIn
        /// A member of the space the route acts in, with this role at least: anyone in their own space, who holds every role
        /// there, and in a team's, a viewer to read, an editor to add, change and delete, and a manager to run the team.
        case member(TeamRole)
        /// The server's curators, who correct the index everyone shares.
        case curator
        /// The server's admins.
        case admin
    }

    /// What a route reads, or writes.
    enum Reads: String, Hashable, Sendable {
        /// Nothing of the corpus or of anyone's: the server's health, the reader's scripts, whether one is signed in.
        case nothing
        /// The corpus, which everyone reads alike.
        case corpus
        /// The corpus with its reader's own words: the records of the space `X-FRUS-Space` names, which only its members may
        /// name, or else their own, and the person's settings and feedback (`SearchUsers`).
        case readersWords
        /// The space's records.
        case space
        /// The space's records, and what is the person's own beside them: their history, preferences, keys, sends to Zotero,
        /// and in a team's space the project they work in and their runs of its saved searches.
        case spaceAndPerson
        /// The space's records, a copy of which is written elsewhere: in another space the person may add to, which the body
        /// names, or in the inbox of someone in a team with them. The guard reads their role in the space alone, and the store
        /// both, inside the transaction that writes the copy (`CopyStore`, PLAN's S39b).
        case twoSpaces
        /// The person's own: their account, history, preferences, keys and feedback on a match.
        case person
        /// The records of each team the person is in, and of no other space: the one read of several at once, each record
        /// read by the person's own row among its team's members (PLAN's S40a).
        case teams
        /// The corrections of the index everyone shares.
        case index
        /// The server's: its library, jobs, users, teams, keys and backups.
        case server
    }

    struct Route: Hashable, Sendable {
        let method: HTTPRequest.Method
        /// The path as the router writes it, `{name}` for a parameter: under the table's root, or whole.
        let path: String
        let asker: Asker
        let reads: Reads

        /// Whether `access` may ask the route: refused as `ROLE_REQUIRED`, as a route's own check of the server's roles is.
        func check(_ access: SpaceAccess) throws {
            switch asker {
            case .anyone, .signedIn:
                return
            case .member(let role):
                guard access.holds(role) else { throw SpaceGuard.roleRequired(role, access) }
            case .curator:
                try access.person.require(.curator)
            case .admin:
                try access.person.require(.admin)
            }
        }
    }

    private static func get(_ path: String, _ asker: Asker, _ reads: Reads) -> Route { Route(method: .get, path: path, asker: asker, reads: reads) }
    private static func post(_ path: String, _ asker: Asker, _ reads: Reads) -> Route { Route(method: .post, path: path, asker: asker, reads: reads) }
    private static func put(_ path: String, _ asker: Asker, _ reads: Reads) -> Route { Route(method: .put, path: path, asker: asker, reads: reads) }
    private static func patch(_ path: String, _ asker: Asker, _ reads: Reads) -> Route { Route(method: .patch, path: path, asker: asker, reads: reads) }
    private static func delete(_ path: String, _ asker: Asker, _ reads: Reads) -> Route { Route(method: .delete, path: path, asker: asker, reads: reads) }

    private static let viewer = Asker.member(.viewer)
    private static let editor = Asker.member(.editor)
    private static let manager = Asker.member(.manager)

    /// A space's research, under /api/v1/me, the person's own, and /api/v1/spaces/{spaceId}, a team's. A viewer reads, and
    /// asks what reads by a change's method: a collection's export, a send to their own Zotero, what combining corpora
    /// would give, their own history and their own runs of a saved search. Suggested Next's refresh is an editor's, since
    /// it replaces the space's leads, ranked by the asker's tuning where the project has none.
    static let space: [Route] = [
        get("/active-project", viewer, .spaceAndPerson),
        put("/active-project", viewer, .spaceAndPerson),
        post("/add-documents/citations", viewer, .corpus),
        get("/add-documents/tags", viewer, .space),
        get("/add-documents/tags/{tagId}", viewer, .space),
        get("/archival-collection/documents", viewer, .space),
        get("/collection-templates", viewer, .space),
        post("/collection-templates", editor, .space),
        delete("/collection-templates/{templateId}", editor, .space),
        post("/collection-templates/{templateId}/rename", editor, .space),
        post("/collection-templates/{templateId}/restore", editor, .space),
        get("/collections", viewer, .space),
        // A new collection takes its citation style from the person's preferences.
        post("/collections", editor, .spaceAndPerson),
        post("/collections/import", editor, .space),
        delete("/collections/{collectionId}", editor, .space),
        get("/collections/{collectionId}", viewer, .space),
        patch("/collections/{collectionId}", editor, .space),
        post("/collections/{collectionId}/apparatus", editor, .space),
        post("/collections/{collectionId}/apparatus/undo", editor, .space),
        post("/collections/{collectionId}/blocks", editor, .space),
        post("/collections/{collectionId}/document", editor, .space),
        post("/collections/{collectionId}/documents", editor, .space),
        post("/collections/{collectionId}/duplicate", editor, .space),
        post("/collections/{collectionId}/entries-from-before-link/remove", editor, .space),
        delete("/collections/{collectionId}/entries/{entryId}", editor, .space),
        patch("/collections/{collectionId}/entries/{entryId}", editor, .space),
        post("/collections/{collectionId}/entries/{entryId}/delete-section", editor, .space),
        put("/collections/{collectionId}/entries/{entryId}/headnote", editor, .space),
        post("/collections/{collectionId}/entries/{entryId}/indent", editor, .space),
        get("/collections/{collectionId}/entries/{entryId}/inspector", viewer, .space),
        post("/collections/{collectionId}/entries/{entryId}/outdent", editor, .space),
        get("/collections/{collectionId}/entries/{entryId}/same-settings", viewer, .space),
        post("/collections/{collectionId}/entries/{entryId}/same-settings", editor, .space),
        get("/collections/{collectionId}/excerpt-check", viewer, .space),
        post("/collections/{collectionId}/excerpts", editor, .space),
        // An export is recorded in the person's own history.
        post("/collections/{collectionId}/export", viewer, .spaceAndPerson),
        get("/collections/{collectionId}/export-sentences", viewer, .space),
        post("/collections/{collectionId}/move", editor, .space),
        post("/collections/{collectionId}/own-settings/clear", editor, .space),
        get("/collections/{collectionId}/passages", viewer, .space),
        post("/collections/{collectionId}/preset", editor, .space),
        post("/collections/{collectionId}/preset/undo", editor, .space),
        get("/collections/{collectionId}/preview", viewer, .space),
        post("/collections/{collectionId}/rename", editor, .space),
        get("/collections/{collectionId}/results", viewer, .space),
        post("/collections/{collectionId}/same-settings/undo", editor, .space),
        post("/collections/{collectionId}/snapshot", editor, .space),
        post("/collections/{collectionId}/sort", editor, .space),
        get("/collections/{collectionId}/visit-documents", viewer, .space),
        get("/collections/{collectionId}/zotero", viewer, .spaceAndPerson),
        post("/collections/{collectionId}/zotero", viewer, .spaceAndPerson),
        // A viewer copies what they read into a space where they may add, or sends it to a teammate.
        post("/copies", viewer, .twoSpaces),
        get("/export", manager, .space),
        get("/export/contents", manager, .space),
        get("/focus-subjects", viewer, .space),
        get("/highlights", viewer, .space),
        delete("/highlights/{highlightId}", editor, .space),
        get("/highlights/{highlightId}", viewer, .space),
        patch("/highlights/{highlightId}", editor, .space),
        post("/highlights/{highlightId}/confirm", editor, .space),
        post("/highlights/{highlightId}/move", editor, .space),
        // A visit and a search are recorded in the person's own history, naming nothing of a team's.
        post("/history/documents", viewer, .spaceAndPerson),
        post("/history/searches", viewer, .spaceAndPerson),
        post("/import", manager, .space),
        get("/import/{importId}", manager, .space),
        get("/notes", viewer, .space),
        get("/notes/export", viewer, .space),
        delete("/notes/{noteId}", editor, .space),
        get("/notes/{noteId}", viewer, .space),
        put("/notes/{noteId}", editor, .space),
        get("/projects", viewer, .space),
        post("/projects", editor, .space),
        delete("/projects/{projectId}", editor, .space),
        get("/projects/{projectId}", viewer, .space),
        patch("/projects/{projectId}", editor, .space),
        get("/projects/{projectId}/home", viewer, .spaceAndPerson),
        post("/projects/{projectId}/leads/refresh", editor, .space),
        post("/projects/{projectId}/leads/{leadId}/dismiss", editor, .space),
        post("/projects/{projectId}/merge", editor, .space),
        get("/projects/{projectId}/reach", viewer, .space),
        get("/projects/{projectId}/visit", viewer, .space),
        post("/projects/{projectId}/visit", editor, .space),
        get("/research", viewer, .space),
        get("/research/documents", viewer, .space),
        get("/saved-searches", viewer, .spaceAndPerson),
        post("/saved-searches", editor, .space),
        delete("/saved-searches/{searchId}", editor, .space),
        get("/saved-searches/{searchId}", viewer, .spaceAndPerson),
        patch("/saved-searches/{searchId}", editor, .space),
        post("/saved-searches/{searchId}/freshness", viewer, .spaceAndPerson),
        post("/saved-searches/{searchId}/run", viewer, .spaceAndPerson),
        get("/search/tags", viewer, .space),
        post("/sent-copies", viewer, .twoSpaces),
        delete("/summaries/{summaryId}", editor, .space),
        get("/summaries/{summaryId}", viewer, .space),
        put("/summaries/{summaryId}", editor, .space),
        get("/tags", viewer, .space),
        post("/tags", editor, .space),
        delete("/tags/{tagId}", editor, .space),
        get("/tags/{tagId}", viewer, .space),
        patch("/tags/{tagId}", editor, .space),
        post("/tags/{tagId}/merge", editor, .space),
        get("/visits", viewer, .space),
        post("/visits", editor, .space),
        delete("/visits/{planId}", editor, .space),
        get("/visits/{planId}", viewer, .space),
        patch("/visits/{planId}", editor, .space),
        delete("/visits/{planId}/documents", editor, .space),
        patch("/visits/{planId}/documents", editor, .space),
        post("/visits/{planId}/documents", editor, .space),
        post("/visits/{planId}/duplicate", editor, .space),
        get("/visits/{planId}/packet", viewer, .space),
        get("/visits/{planId}/packet/file", viewer, .space),
        post("/visits/{planId}/reseed", editor, .space),
        delete("/visits/{planId}/targets", editor, .space),
        get("/visits/{planId}/targets", viewer, .space),
        patch("/visits/{planId}/targets", editor, .space),
        post("/visits/{planId}/tiers", editor, .space),
        delete("/visits/{planId}/tiers/{tierId}", editor, .space),
        patch("/visits/{planId}/tiers/{tierId}", editor, .space),
        post("/visits/{planId}/tiers/{tierId}/move", editor, .space),
        get("/volume-scopes", viewer, .space),
        post("/volume-scopes", editor, .space),
        delete("/volume-scopes/{scopeId}", editor, .space),
        get("/volume-scopes/{scopeId}", viewer, .space),
        patch("/volume-scopes/{scopeId}", editor, .space),
        get("/volumes/{volumeId}/documents/{documentId}/change", viewer, .space),
        get("/volumes/{volumeId}/documents/{documentId}/collections", viewer, .space),
        get("/volumes/{volumeId}/documents/{documentId}/graph/visit-documents", viewer, .space),
        get("/volumes/{volumeId}/documents/{documentId}/graph/working-corpus", viewer, .space),
        post("/volumes/{volumeId}/documents/{documentId}/graph/working-corpus", editor, .space),
        get("/volumes/{volumeId}/documents/{documentId}/highlights", viewer, .space),
        post("/volumes/{volumeId}/documents/{documentId}/highlights", editor, .space),
        get("/volumes/{volumeId}/documents/{documentId}/notes", viewer, .space),
        post("/volumes/{volumeId}/documents/{documentId}/notes", editor, .space),
        // Mark Reviewed, recorded in the space the reader acts in: a team's review is its own, made by an editor.
        get("/volumes/{volumeId}/documents/{documentId}/review", viewer, .space),
        post("/volumes/{volumeId}/documents/{documentId}/review", editor, .space),
        get("/volumes/{volumeId}/documents/{documentId}/summaries", viewer, .space),
        post("/volumes/{volumeId}/documents/{documentId}/summaries", editor, .space),
        get("/volumes/{volumeId}/documents/{documentId}/tags", viewer, .space),
        put("/volumes/{volumeId}/documents/{documentId}/tags", editor, .space),
        delete("/volumes/{volumeId}/documents/{documentId}/tags/{tagId}", editor, .space),
        get("/volumes/{volumeId}/documents/{documentId}/zotero", viewer, .spaceAndPerson),
        post("/volumes/{volumeId}/documents/{documentId}/zotero", viewer, .spaceAndPerson),
        get("/working-corpora", viewer, .space),
        post("/working-corpora", editor, .space),
        post("/working-corpora/capture", editor, .space),
        get("/working-corpora/chronology", viewer, .space),
        post("/working-corpora/chronology", editor, .space),
        post("/working-corpora/cluster", editor, .space),
        post("/working-corpora/derivation", viewer, .space),
        post("/working-corpora/derived", editor, .space),
        post("/working-corpora/lasso", editor, .space),
        post("/working-corpora/region", editor, .space),
        delete("/working-corpora/{corpusId}", editor, .space),
        get("/working-corpora/{corpusId}", viewer, .space),
        patch("/working-corpora/{corpusId}", editor, .space),
        get("/zotero/sends/{jobId}", viewer, .spaceAndPerson),
    ]

    /// A team's own, under /api/v1/spaces/{spaceId} alone: who is in it, which a manager changes and any member may leave,
    /// and what it holds, which a manager erases (PLAN's S39c).
    static let team: [Route] = [
        get("", viewer, .space),
        get("/holdings", manager, .space),
        post("/holdings/erase", manager, .space),
        post("/leave", viewer, .space),
        post("/members", manager, .space),
        delete("/members/{memberId}", manager, .space),
    ]

    /// A person's own, under /api/v1/me alone, whichever space they read in.
    static let person: [Route] = [
        get("", .signedIn, .person),
        patch("", .signedIn, .person),
        get("/spaces", .signedIn, .person),
        // What teammates sent the person, which they keep as their own or dismiss, and whom they may send a copy to
        // (PLAN's S39b).
        get("/inbox", .signedIn, .person),
        delete("/inbox/{itemId}", .signedIn, .person),
        post("/inbox/{itemId}/keep", .signedIn, .person),
        get("/teammates", .signedIn, .person),
        get("/history", .signedIn, .person),
        delete("/history", .signedIn, .person),
        get("/history/appendix", .signedIn, .person),
        delete("/history/documents/{entryId}", .signedIn, .person),
        delete("/history/exports/{entryId}", .signedIn, .person),
        delete("/history/searches/{entryId}", .signedIn, .person),
        get("/history/sessions", .signedIn, .person),
        get("/preferences", .signedIn, .person),
        patch("/preferences", .signedIn, .person),
        delete("/preferences/hidden-words", .signedIn, .person),
        post("/preferences/hidden-words", .signedIn, .person),
        get("/preferences/word-cloud-sample", .signedIn, .person),
        get("/secrets", .signedIn, .person),
        delete("/secrets/{name}", .signedIn, .person),
        put("/secrets/{name}", .signedIn, .person),
        delete("/semantic-feedback", .signedIn, .person),
        get("/semantic-feedback", .signedIn, .person),
        post("/semantic-feedback", .signedIn, .person),
        get("/semantic-feedback/file", .signedIn, .person),
        // What the person's teams have on a document, for the reader's rail in their own space (PLAN's S40a).
        get("/volumes/{volumeId}/documents/{documentId}/team-notes", .signedIn, .teams),
        // The corrections of the index everyone shares, a curator's (PLAN's S21g).
        get("/volumes/{volumeId}/documents/{documentId}/classification", .signedIn, .index),
        put("/volumes/{volumeId}/documents/{documentId}/classification", .curator, .index),
        delete("/volumes/{volumeId}/documents/{documentId}/classification", .curator, .index),
        get("/people/corrections", .curator, .index),
        delete("/people/corrections/{correctionId}", .curator, .index),
        post("/people/merges", .curator, .index),
        post("/people/separations", .curator, .index),
    ]

    /// The server's, at their whole path: the corpus, which anyone reads, the routes that read their reader's own words,
    /// signing in, the NARA Catalog's and Administration's.
    static let server: [Route] = [
        get("/healthz", .anyone, .nothing),
        get("/readyz", .anyone, .nothing),
        get("/reader/frus-highlights.js", .anyone, .nothing),
        get("/reader/frus-offset-engine.js", .anyone, .nothing),
        get("/reader/frus-selection.js", .anyone, .nothing),
        get("/reader/host.js", .anyone, .nothing),
        get("/api/v1/status", .anyone, .corpus),
        get("/api/v1/auth/session", .anyone, .nothing),
        post("/api/v1/auth/sign-in", .anyone, .server),
        post("/api/v1/auth/sign-out", .anyone, .server),
        // The catalogue, the reader and the corpus's tools.
        get("/api/v1/volumes", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/annotations", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/connections", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/citation", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/citation.bib", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/citation.ris", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/graph", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/html", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/link", .anyone, .corpus),
        post("/api/v1/volumes/{volumeId}/documents/{documentId}/lookup", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/related", .anyone, .readersWords),
        get("/api/v1/volumes/{volumeId}/documents/{documentId}/sources", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/figures/{file}", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/sections/{sectionId}", .anyone, .corpus),
        get("/api/v1/volumes/{volumeId}/sources", .anyone, .corpus),
        get("/api/v1/annotations", .anyone, .corpus),
        get("/api/v1/annotations/{layer}", .anyone, .corpus),
        get("/api/v1/annotations/{layer}/drills/{drill}", .anyone, .corpus),
        get("/api/v1/annotations/{layer}/eras/{era}", .anyone, .corpus),
        get("/api/v1/people", .anyone, .corpus),
        get("/api/v1/people/filter", .anyone, .corpus),
        get("/api/v1/people/matches", .anyone, .corpus),
        get("/api/v1/people/{rollupId}", .anyone, .corpus),
        get("/api/v1/subjects/{ref}/volumes", .anyone, .corpus),
        get("/api/v1/citation-lookup", .anyone, .corpus),
        post("/api/v1/citation-lookup", .anyone, .corpus),
        post("/api/v1/citation-lookup/batch", .anyone, .corpus),
        get("/api/v1/citation-lookup/fields", .anyone, .corpus),
        post("/api/v1/citation-lookup/fields", .anyone, .corpus),
        get("/api/v1/pdf", .anyone, .corpus),
        get("/api/v1/archival-collection", .anyone, .corpus),
        get("/api/v1/archival-neighbors", .anyone, .corpus),
        // Search and its readings, which read the reader's notes, summaries, tags and corpora (PLAN's S17d).
        get("/api/v1/search", .anyone, .readersWords),
        post("/api/v1/search", .anyone, .readersWords),
        get("/api/v1/search/inspect", .anyone, .readersWords),
        post("/api/v1/search/inspect", .anyone, .readersWords),
        get("/api/v1/search/meaning", .anyone, .readersWords),
        post("/api/v1/search/meaning", .anyone, .readersWords),
        get("/api/v1/search/within", .anyone, .readersWords),
        post("/api/v1/search/within", .anyone, .readersWords),
        get("/api/v1/search/held", .anyone, .readersWords),
        post("/api/v1/search/held", .anyone, .readersWords),
        get("/api/v1/search/fallback", .anyone, .corpus),
        get("/api/v1/search/facets", .anyone, .readersWords),
        get("/api/v1/search/facets/selection", .anyone, .readersWords),
        get("/api/v1/search/timeline", .anyone, .readersWords),
        post("/api/v1/search/timeline", .anyone, .readersWords),
        get("/api/v1/search/concordance", .anyone, .readersWords),
        post("/api/v1/search/concordance", .anyone, .readersWords),
        get("/api/v1/search/collocates", .anyone, .readersWords),
        post("/api/v1/search/collocates", .anyone, .readersWords),
        // The Word Cloud, with the reader's settings and their space's scopes (PLAN's S24i, S29e).
        get("/api/v1/cloud", .anyone, .readersWords),
        get("/api/v1/cloud/context", .anyone, .corpus),
        get("/api/v1/cloud/jobs/{jobId}", .anyone, .readersWords),
        // Chronology, with the reader's summaries (FRUS-Explorer#1927).
        get("/api/v1/chronology", .anyone, .readersWords),
        get("/api/v1/chronology/export", .anyone, .corpus),
        get("/api/v1/chronology/plate", .anyone, .corpus),
        get("/api/v1/clusters", .anyone, .corpus),
        get("/api/v1/clusters/{cluster}", .anyone, .corpus),
        // The semantic map and Series Maps, whose scopes are the reader's sets (PLAN's S34b).
        get("/api/v1/semantic/map", .anyone, .corpus),
        get("/api/v1/semantic/map/export", .anyone, .readersWords),
        get("/api/v1/semantic/map/frame", .anyone, .readersWords),
        get("/api/v1/semantic/map/labels", .anyone, .readersWords),
        post("/api/v1/semantic/map/lasso", .anyone, .readersWords),
        get("/api/v1/semantic/map/lens", .anyone, .corpus),
        get("/api/v1/semantic/map/nearest", .anyone, .corpus),
        get("/api/v1/semantic/map/pick", .anyone, .readersWords),
        get("/api/v1/semantic/map/plate", .anyone, .readersWords),
        get("/api/v1/semantic/map/reading", .anyone, .corpus),
        get("/api/v1/semantic/map/regions", .anyone, .corpus),
        get("/api/v1/semantic/map/regions/{region}", .anyone, .readersWords),
        get("/api/v1/semantic/map/request", .anyone, .readersWords),
        get("/api/v1/semantic/map/scope", .anyone, .readersWords),
        get("/api/v1/semantic/map/scope/flags", .anyone, .readersWords),
        get("/api/v1/semantic/map/sets", .anyone, .readersWords),
        get("/api/v1/semantic/map/slice", .anyone, .corpus),
        get("/api/v1/semantic/map/slice/pick", .anyone, .readersWords),
        get("/api/v1/semantic/map/slice/points", .anyone, .corpus),
        get("/api/v1/semantic/series", .anyone, .corpus),
        get("/api/v1/semantic/series/graph", .anyone, .readersWords),
        get("/api/v1/semantic/series/graph/card", .anyone, .corpus),
        get("/api/v1/semantic/series/graph/export", .anyone, .readersWords),
        get("/api/v1/semantic/series/graph/frame", .anyone, .readersWords),
        get("/api/v1/semantic/series/graph/labels", .anyone, .readersWords),
        get("/api/v1/semantic/series/graph/links", .anyone, .corpus),
        get("/api/v1/semantic/series/graph/pick", .anyone, .readersWords),
        get("/api/v1/semantic/series/graph/plate", .anyone, .readersWords),
        get("/api/v1/semantic/series/graph/points", .anyone, .corpus),
        get("/api/v1/semantic/series/graph/scope", .anyone, .readersWords),
        get("/api/v1/semantic/series/timeline", .anyone, .readersWords),
        get("/api/v1/semantic/series/timeline/counts", .anyone, .readersWords),
        get("/api/v1/semantic/series/timeline/day", .anyone, .readersWords),
        get("/api/v1/semantic/series/timeline/export", .anyone, .readersWords),
        get("/api/v1/semantic/series/timeline/plate", .anyone, .readersWords),
        // The analytics, over the corpus.
        get("/api/v1/about/administrations", .anyone, .corpus),
        get("/api/v1/about/context", .anyone, .corpus),
        get("/api/v1/about/export", .anyone, .corpus),
        get("/api/v1/about/geography", .anyone, .corpus),
        get("/api/v1/about/plate", .anyone, .corpus),
        get("/api/v1/about/production", .anyone, .corpus),
        get("/api/v1/about/sourcing", .anyone, .corpus),
        get("/api/v1/analytics/archives", .anyone, .corpus),
        get("/api/v1/analytics/archives/context", .anyone, .corpus),
        get("/api/v1/analytics/archives/export", .anyone, .corpus),
        get("/api/v1/analytics/archives/flows", .anyone, .corpus),
        get("/api/v1/analytics/archives/flows/candidates", .anyone, .corpus),
        get("/api/v1/analytics/archives/library", .anyone, .corpus),
        get("/api/v1/analytics/archives/network", .anyone, .corpus),
        get("/api/v1/analytics/archives/network/candidates", .anyone, .corpus),
        get("/api/v1/analytics/archives/plate", .anyone, .corpus),
        get("/api/v1/analytics/archives/units", .anyone, .corpus),
        get("/api/v1/analytics/context", .anyone, .corpus),
        get("/api/v1/analytics/corpus", .anyone, .corpus),
        get("/api/v1/analytics/corpus/documents", .anyone, .corpus),
        get("/api/v1/analytics/corpus/export", .anyone, .corpus),
        get("/api/v1/analytics/corpus/plate", .anyone, .corpus),
        get("/api/v1/analytics/cross-references", .anyone, .corpus),
        get("/api/v1/analytics/cross-references/export", .anyone, .corpus),
        get("/api/v1/analytics/cross-references/plate", .anyone, .corpus),
        get("/api/v1/analytics/people", .anyone, .corpus),
        get("/api/v1/analytics/people/export", .anyone, .corpus),
        get("/api/v1/analytics/people/network", .anyone, .corpus),
        get("/api/v1/analytics/people/plate", .anyone, .corpus),
        get("/api/v1/analytics/people/search", .anyone, .corpus),
        // The NARA Catalog, through the instance's key, for anyone signed in (PLAN's S22e).
        get("/api/v1/nara", .signedIn, .server),
        post("/api/v1/nara/search", .signedIn, .server),
        // Administration (PLAN's S20d).
        get("/api/v1/admin/backup", .admin, .server),
        get("/api/v1/admin/backups", .admin, .server),
        get("/api/v1/admin/corrections", .admin, .index),
        get("/api/v1/admin/index", .admin, .server),
        post("/api/v1/admin/index/check", .admin, .server),
        post("/api/v1/admin/index/compact", .admin, .server),
        post("/api/v1/admin/index/reset", .admin, .server),
        get("/api/v1/admin/jobs", .admin, .server),
        get("/api/v1/admin/jobs/{jobId}", .admin, .server),
        post("/api/v1/admin/jobs/{jobId}/cancel", .admin, .server),
        get("/api/v1/admin/library", .admin, .server),
        post("/api/v1/admin/library/corrections", .admin, .server),
        post("/api/v1/admin/library/downloads", .admin, .server),
        post("/api/v1/admin/library/index", .admin, .server),
        post("/api/v1/admin/library/sideload", .admin, .server),
        get("/api/v1/admin/library/updates", .admin, .server),
        delete("/api/v1/admin/library/volumes/{volumeId}", .admin, .server),
        get("/api/v1/admin/secrets", .admin, .server),
        delete("/api/v1/admin/secrets/{name}", .admin, .server),
        put("/api/v1/admin/secrets/{name}", .admin, .server),
        get("/api/v1/admin/semantic", .admin, .server),
        get("/api/v1/admin/semantic/embedding", .admin, .server),
        get("/api/v1/admin/status", .admin, .server),
        // A team's name and members; its records only as a member, under /api/v1/spaces (PLAN's S38b).
        get("/api/v1/admin/teams", .admin, .server),
        post("/api/v1/admin/teams", .admin, .server),
        delete("/api/v1/admin/teams/{teamId}", .admin, .server),
        patch("/api/v1/admin/teams/{teamId}", .admin, .server),
        post("/api/v1/admin/teams/{teamId}/managers", .admin, .server),
        get("/api/v1/admin/teams/{teamId}/research", .admin, .server),
        get("/api/v1/admin/users", .admin, .server),
        post("/api/v1/admin/users", .admin, .server),
        patch("/api/v1/admin/users/{userName}", .admin, .server),
        put("/api/v1/admin/users/{userName}/password", .admin, .server),
        get("/api/v1/admin/users/{userName}/research", .admin, .server),
        post("/api/v1/admin/users/{userName}/research/erase", .admin, .server),
    ]

    /// The root of the person's own space, and of a team's, as the router writes them.
    static let ownRoot = "/api/v1/me"
    static let teamRoot = "/api/v1/spaces/{spaceId}"

    /// Every route of the census at its whole path, as `Router.routes` lists them.
    static var everyRoute: [Route] {
        func rooted(_ routes: [Route], _ root: String) -> [Route] {
            routes.map { Route(method: $0.method, path: root + $0.path, asker: $0.asker, reads: $0.reads) }
        }
        return rooted(space, ownRoot) + rooted(space, teamRoot) + rooted(team, teamRoot) + rooted(person, ownRoot) + server
    }

    private struct Key: Hashable {
        let method: HTTPRequest.Method
        let path: String
    }

    private static let own: [Key: Route] = index(space + person)
    private static let teams: [Key: Route] = index(space + team)
    private static let servers: [Key: Route] = index(server)

    /// The server's route the router matched, `endpoint` as it writes it, or nil for one the census doesn't name.
    static func serverRoute(_ method: HTTPRequest.Method, _ endpoint: String) -> Route? {
        servers[Key(method: method == .head ? .get : method, path: endpoint)]
    }

    /// Whether the route the router matched, `endpoint` as it writes it, answers with anyone's records: every one under a
    /// space's roots, the person's own and a team's, and the public ones that read their reader's own words.
    static func answersRecords(_ method: HTTPRequest.Method, _ endpoint: String) -> Bool {
        if [ownRoot, teamRoot].contains(where: { endpoint == $0 || endpoint.hasPrefix($0 + "/") }) { return true }
        return serverRoute(method, endpoint)?.reads == .readersWords
    }

    private static func index(_ routes: [Route]) -> [Key: Route] {
        Dictionary(routes.map { (Key(method: $0.method, path: $0.path), $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// The route the router matched, `endpoint` as it writes it, under the guard of a space's routes, whose source is
    /// `source`: refused, with nothing read, if the census doesn't name it.
    static func route(_ method: HTTPRequest.Method, _ endpoint: String?, under source: SpaceSource) throws -> Route {
        // A HEAD is answered as its GET is (`autoGenerateHeadEndpoints`).
        let key = method == .head ? HTTPRequest.Method.get : method
        let found: Route?
        switch (source, endpoint) {
        case (.own, let endpoint?) where endpoint == ownRoot || endpoint.hasPrefix(ownRoot + "/"):
            found = own[Key(method: key, path: String(endpoint.dropFirst(ownRoot.count)))]
        case (.path, let endpoint?) where endpoint == teamRoot || endpoint.hasPrefix(teamRoot + "/"):
            found = teams[Key(method: key, path: String(endpoint.dropFirst(teamRoot.count)))]
        default:
            found = nil
        }
        guard let found else {
            throw APIProblem(.internalServerError, code: "ROUTE_NOT_IN_CENSUS",
                             detail: "\(method.rawValue) \(endpoint ?? "this path") is not in the server's census of routes, so it answers nothing.")
        }
        return found
    }
}
