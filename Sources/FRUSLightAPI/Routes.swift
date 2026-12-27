// The routes: health, readiness and status, the API under /api/v1 (docs/SPEC.md, HTTP API), sign-in
// under /api/v1/auth, the user's own under /api/v1/me and an admin's under /api/v1/admin, the reader's
// host script, and the browser app, at the root or under the server's base path.

import FRUSLightCore
import Foundation
import Hummingbird
import Logging

/// The routes, written at the root. `base` is the path the server answers under, for the addresses
/// the reader's page names; `ServedRouter` puts the routes under it.
func buildRouter(state: ServerState, resources: ServerResources, reader: ReaderService,
                 provider: ServedIndexProvider? = nil, webClient: WebClient? = nil, userData: UserDataServices? = nil,
                 leads: ProjectLeadsQueue? = nil,
                 library: VolumeLibrary? = nil, indexer: LibraryIndexer? = nil, teiCheck: TEIChangeCheck? = nil,
                 encoder: QueryEncoder = .none, vectors: SemanticVectors? = nil, base: BasePath = .root,
                 searchCeiling: Int = SearchRequest.retainedLimit,
                 logger: Logger = Logger(label: "frus-teams")) -> Router<APIRequestContext> {
    // With user data on, each stack attaches the user store's search database, for each user's half of
    // a search (S17d).
    let provider = provider ?? ServedIndexProvider(state: state, resources: resources, volumesDirectory: reader.volumesDirectory,
                                                   userStore: userData.flatMap { $0.enabled ? $0.store.searchDatabase : nil })
    let users = SearchUsers(services: userData)
    // The semantic vectors (PLAN's S26c): the bundled tier, read on its first use, and the image's shards; the map
    // takes its vectors' index from the same read.
    let vectors = vectors ?? SemanticVectors(resources: resources.directory, shards: state.configuration.semanticShards)
    let map = SemanticMapFiles(vectors: vectors)
    // Search by meaning's engine (PLAN's S27d): the encoder and the vectors, which the trail and a capture run it with too.
    let meaning = MeaningSearchRoutes.MeaningEngine(encoder: encoder, vectors: vectors, ceiling: searchCeiling)
    // Every GET route answers HEAD too, so HEAD /readyz says what GET says rather than falling to
    // the browser app's fallback.
    let router = Router(context: APIRequestContext.self, options: .autoGenerateHeadEndpoints)
    // First, so it covers every route: no browser keeps an answer that holds anyone's records, a refusal's either (S39a).
    router.add(middleware: RecordAnswers())
    // Then, so it covers every route too, and the paths no route matches.
    router.add(middleware: ProblemMiddleware(logger: logger))
    // The process is up. It says nothing about the index; /readyz does.
    router.get("/healthz") { _, _ in Health(status: "ok") }
    // 200 once an index is open and searchable; until then 503, naming the current step.
    router.get("/readyz") { _, _ in
        let readiness = await state.readiness()
        return EditedResponse(status: readiness.ready ? .ok : .serviceUnavailable, response: readiness)
    }
    // Behind a proxy that signs people in (S14e), everything after the health endpoints, the paths no
    // route answers and the browser app included, comes through the proxy.
    if let proxies = userData?.proxies { router.add(middleware: TrustedProxyGuard(proxies: proxies)) }
    // A team's records through the public routes that read their reader's own words, for its members alone (PLAN's S38c).
    router.add(middleware: SpaceHeaderGuard(services: userData))
    router.get("/api/v1/status") { request, _ in
        try FormQuery(request.uri.query).refuseUnknown([])
        var status = await state.status()
        // Which of the semantic features the server serves (PLAN's S26c), from what it has read, hashing nothing.
        var mapServed = false
        if case .success = await map.map() { mapServed = true }
        var features = await vectors.features(map: mapServed, encoder: encoder.settings.canStart)
        // Related Documents' semantic axis (PLAN's S26d), which ranks wherever the vectors are served.
        features.relatedDocuments = features.vectors
        // Search by meaning (PLAN's S27d), wherever the vectors are served and the encoder can start.
        features.searchByMeaning = features.vectors && features.encoder
        status.semantic = features
        return status
    }
    CatalogRoutes.add(to: router, state: state, provider: provider, resources: resources, reader: reader)
    AnnotationRoutes.add(to: router, resources: resources)
    PeopleRoutes.add(to: router, provider: provider, resources: resources, indexer: indexer)
    SearchRoutes.add(to: router, provider: provider, resources: resources, users: users)
    // Search by meaning (PLAN's S27d), the kit's Meaning engine over the served index, the vectors and the encoder.
    MeaningSearchRoutes.add(to: router, provider: provider, resources: resources, users: users, engine: meaning)
    // Search Within These Results and the fallback (PLAN's S27e), the kit's held list and composer over the same engine.
    SearchWithinRoutes.add(to: router, provider: provider, resources: resources, users: users, engine: meaning)
    FacetRoutes.add(to: router, provider: provider, resources: resources, users: users)
    ReadingRoutes.add(to: router, provider: provider, resources: resources, users: users)
    ReaderRoutes.add(to: router, reader: reader, provider: provider, resources: resources, base: base)
    CitationRoutes.add(to: router, reader: reader, provider: provider, resources: resources, library: library)
    SourceExplorerRoutes.add(to: router, provider: provider, resources: resources, reader: reader)
    // Look Up's readings of a selection (PLAN's S22e), which need no key.
    LookUpRoutes.add(to: router, provider: provider, resources: resources, reader: reader)
    ArchivalNeighborsRoutes.add(to: router, provider: provider, resources: resources)
    ArchivalCollectionRoutes.add(to: router, provider: provider, resources: resources)
    VolumeSourcesRoutes.add(to: router, provider: provider, resources: resources)
    RelatedDocumentsRoutes.add(to: router, provider: provider, resources: resources, users: users, vectors: vectors)
    // The graph, and since S34c its saves as a working corpus and as an Archives Visit's seeds where the server keeps user
    // data.
    CrossReferenceGraphRoutes.add(to: router, provider: provider, resources: resources, userData: userData)
    // A volume's own graph, the volumes it cites and those that cite it (PLAN's S42d).
    VolumeConnectionRoutes.add(to: router, provider: provider, resources: resources)
    // The Word Cloud (PLAN's S24i), from the family's clouds and, since S29e, counted live over the served index, with the
    // reader's own settings where a request acts for one; the vectors' bundled index lists the series' documents, which
    // Distinctive ranks (S38a).
    WordCloudRoutes.add(to: router, provider: provider, resources: resources, users: users, vectors: vectors)
    // The semantic map's points and regions (PLAN's S28b), from the bundled map, read on first use, and its reading (S28c),
    // with the reader's own sets as its scopes (S34b).
    let mapReading = SemanticMapRoutes.add(to: router, map: map, provider: provider, resources: resources, users: users)
    // Series Maps' Timeline (PLAN's S34d), from the bundled series maps, read beside the map, under its lens and scope.
    SeriesMapsRoutes.add(to: router, reading: mapReading, users: users)
    // Browse's clusters (PLAN's S28d), over the map's reading, saved as a working corpus where the server keeps user data.
    ClustersRoutes.add(to: router, reading: mapReading, provider: provider, resources: resources, userData: userData)
    // The map's tools (PLAN's S28e): the lasso, the two-pole axis, Nearest in meaning and the export, the saves where
    // the server keeps user data.
    SemanticMapToolsRoutes.add(to: router, reading: mapReading, vectors: vectors, provider: provider, resources: resources,
                               userData: userData, users: users)
    // Archival Analytics and About the Series (PLAN's S24h).
    ArchivalAnalyticsRoutes.add(to: router, provider: provider, resources: resources)
    AboutSeriesRoutes.add(to: router, provider: provider, resources: resources)
    // Person and Cross-Reference Analytics (PLAN's S24g).
    PersonAnalyticsRoutes.add(to: router, provider: provider, resources: resources, indexer: indexer)
    CrossReferenceAnalyticsRoutes.add(to: router, provider: provider, resources: resources)
    // Corpus Analytics and Chronology (PLAN's S24f), with, since S34c, a range saved as a working corpus where the server
    // keeps user data.
    CorpusAnalyticsRoutes.add(to: router, provider: provider, resources: resources)
    ChronologyRoutes.add(to: router, provider: provider, resources: resources, users: users, userData: userData)
    CitationLookupRoutes.add(to: router, provider: provider, resources: resources)
    PDFRoutes.add(to: router, service: state.pdf)
    ReaderLinkRoutes.add(to: router, state: state, provider: provider, reader: reader, resources: resources)
    if let userData {
        AuthRoutes.add(to: router, services: userData)
        UserDataRoutes.add(to: router, services: userData, resources: resources, reader: reader, provider: provider, leads: leads,
                           reviews: UpdateReviewSources(indexer: indexer, teiCheck: teiCheck), vectors: vectors, meaning: meaning)
        // The NARA Catalog proxy (PLAN's S22e), under the guard, with or without user data.
        NARARoutes.add(to: router, services: userData)
        AdminRoutes.add(to: router, services: userData, state: state, resources: resources, library: library, indexer: indexer,
                        provider: provider, teiCheck: teiCheck, encoder: encoder, vectors: vectors)
    }
    // Last, so it wraps only the requests no route answers.
    if let webClient { router.add(middleware: WebClientMiddleware(webClient, logger: logger)) }
    return router
}

/// The routes under the server's base path (`ServerConfiguration.basePath`, PLAN's S14f). At the
/// root they are the router alone. Under a path such as `/frus-explorer/`, a request under it
/// reaches the routes at the path they are written for, `/frus-explorer/api/v1/status` as
/// `/api/v1/status`, with the base in its context. `/healthz` and `/readyz` answer at the root as
/// well, for the container's health check and a proxy's. A GET of the base without its last slash,
/// or of the root, is redirected to the base, and any other path is a 404.
struct ServedRouter: HTTPResponderBuilder {
    let base: BasePath
    let router: Router<APIRequestContext>

    func buildResponder() -> Responder { Responder(base: base, routes: router.buildResponder()) }

    struct Responder: HTTPResponder {
        let base: BasePath
        let routes: RouterResponder<APIRequestContext>

        func respond(to request: Request, context: APIRequestContext) async throws -> Response {
            let path = request.uri.path
            if base.isRoot || path == "/healthz" || path == "/readyz" {
                return try await routes.respond(to: request, context: context)
            }
            if let inside = base.stripping(request.head.path ?? path) {
                var head = request.head
                head.path = inside
                var context = context
                context.basePath = base
                return try await routes.respond(to: Request(head: head, body: request.body), context: context)
            }
            if request.method == .get || request.method == .head, path == "/" || path + "/" == base.path {
                let query = request.uri.query.map { "?\($0)" } ?? ""
                // The base's own redirect is permanent; the root's is not, as the base may move.
                return Response(status: path == "/" ? .found : .permanentRedirect, headers: [.location: base.path + query])
            }
            return try APIProblem(.notFound, code: "NOT_FOUND", detail: "This server answers under \(base.path), and \(path) is outside it.")
                .response(from: request, context: context)
        }
    }
}

struct Health: ResponseEncodable {
    let status: String
}

extension Readiness: ResponseEncodable {}
extension ServerStatus: ResponseEncodable {}
