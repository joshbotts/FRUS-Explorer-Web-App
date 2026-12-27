// The user a request acts for, and the guard on what is theirs (PLAN's S14c): everything under
// /api/v1/me. A server with no sign-in can be reached by any page in the browser, so a write must
// come from the address FRUS_PUBLIC_URL names, to it, with the token GET /api/v1/me gives, as JSON
// of a capped size; and a read of a user's data must be sent to that address. Since S15d a note's
// writes may be larger than the rest, as a note carries its text twice and a Mac note can be long,
// and since S16c an import's larger still, as it carries a whole Mac JSON export. Since S14e the user
// may be the one a proxy that signs people in names in a header, on a request from that proxy alone,
// and since S20b the one a local account's session names (SignIn.swift).

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import NIOCore
import Synchronization

/// Who a request acts for.
public struct RequestUser: Sendable, Equatable {
    public enum Role: String, Codable, Sendable { case reader, curator, admin }

    public let id: String
    public let displayName: String
    public let roles: [Role]

    /// Refuses a request of a user who does not hold `role`: the check the server makes for an
    /// instance's data, whose corrections are a curator's (S16c) and whose backups an admin's (S14b).
    func require(_ role: Role) throws {
        guard roles.contains(role) else {
            throw APIProblem(.forbidden, code: "ROLE_REQUIRED", detail: "This needs the \(role.rawValue) role, which \(displayName) does not hold.")
        }
    }
}

/// Resolves the user a request acts for: the one step that S14e's sign-in through a proxy and phase
/// 3's local accounts change. Every route under /api/v1/me reads the user from its context.
protocol UserResolver: Sendable {
    func user(for request: Request, context: APIRequestContext) async throws -> RequestUser
    /// Lets go of what the resolver holds of `userID`, so that their next request reads the store again:
    /// the name they show changed (PLAN's S38b).
    func forget(_ userID: String)
}

extension UserResolver {
    func forget(_ userID: String) {}
}

/// Where people sign in, the user a request acts for, held to the person its page is read by (S39a's follow-up; SPEC, Local
/// accounts). A browser has one session, which each of its tabs sends, so someone can sign in, in one tab, while another
/// person's page is still open in the next, and that page's requests would then act for the newcomer: its lists read again
/// would show their records, and what was written on it would be saved as theirs. So the browser app says whose page a request
/// comes from, in `X-FRUS-Reader`, and one that names anyone but the person signed in is refused, `READER_CHANGED`, in the step
/// that resolves its user, before any route reads or writes. A request that names no one, as an API client's, acts for whoever
/// is signed in, as it always did.
struct PageReaderResolver: UserResolver {
    let resolver: any UserResolver

    /// The page's reader, by the id `GET /api/v1/me` gives, percent-encoded as `encodeURIComponent` writes it, since a header
    /// is ASCII and a name behind a proxy may be any UTF-8.
    static let header = HTTPFields.Element.Name("X-FRUS-Reader")!

    func user(for request: Request, context: APIRequestContext) async throws -> RequestUser {
        let user = try await resolver.user(for: request, context: context)
        try Self.hold(request, to: user)
        return user
    }

    /// Refuses `request` where it names anyone but `user`, the person signed in.
    static func hold(_ request: Request, to user: RequestUser) throws {
        guard let named = request.headers[header] else { return }
        // By its bytes, as the store tells ids apart: Swift holds an accented letter equal to the letter and its accent.
        guard let reader = named.removingPercentEncoding, reader.utf8.elementsEqual(user.id.utf8) else {
            throw APIProblem(.forbidden, code: "READER_CHANGED",
                             detail: "Someone else has signed in at this browser since the page this request comes from was opened: \(header) names its reader, who is not the person signed in now.")
        }
    }

    func forget(_ userID: String) { resolver.forget(userID) }
}

/// `FRUS_AUTH=none`: every request acts for the store's single user, who holds all three roles
/// (SPEC, Tenancy and roles).
struct SingleUserResolver: UserResolver {
    let store: any UserStore
    /// The user, once read: the store's single user, who does not change while the server runs. So a
    /// request asks the store only for what it reads, and one that reads nothing else, such as an
    /// import's status, need not wait while an import writes (S16c).
    private let known = KnownUser()

    init(store: any UserStore) {
        self.store = store
    }

    func user(for request: Request, context: APIRequestContext) async throws -> RequestUser {
        let (cached, epoch) = known.value.withLock { ($0.user, $0.epoch) }
        if let cached { return cached }
        let store = store
        let user = try await Blocking.run {
            let id = try store.singleUserID()
            return RequestUser(id: id, displayName: try store.user(id)?.displayName ?? id, roles: [.reader, .curator, .admin])
        }
        // Kept unless the name changed while it was read, as LocalAccounts keeps a session's read.
        known.value.withLock { if $0.epoch == epoch { $0.user = user } }
        return user
    }

    func forget(_ userID: String) {
        known.value.withLock { known in
            known.epoch += 1
            known.user = nil
        }
    }

    private final class KnownUser: Sendable {
        /// The user once read, and how many times the name has changed since the server started, so that a read under
        /// way when it changed keeps nothing.
        let value = Mutex<(user: RequestUser?, epoch: Int)>((nil, 0))
    }
}

/// `FRUS_AUTH=header` (PLAN's S14e): the user is the value of `FRUS_AUTH_HEADER` on a request whose
/// peer is one of `FRUS_TRUSTED_PROXIES`, the proxy that signs people in and sets the header, in
/// place of any a client sent. A request from any other peer is refused, whatever it names, so that
/// no one names themselves. A user is made the first time the header names them, with their id as
/// their name; the users `FRUS_ADMIN_USERS` names hold the three roles, and everyone else is a
/// reader (SPEC, Tenancy and roles). A team's id, or a name of its form, is refused (S38b): no one
/// signs in as a team.
struct ProxyHeaderResolver: UserResolver {
    let store: any UserStore
    let header: HTTPFields.Element.Name
    let proxies: TrustedProxies
    let admins: Set<String>
    let now: @Sendable () -> Date
    /// Each user once read, so that a request asks the store only for what it reads, as the single
    /// user's does, and need not wait while an import writes.
    private let known = KnownUsers()

    init(store: any UserStore, header: HTTPFields.Element.Name, proxies: TrustedProxies, admins: Set<String>,
         now: @escaping @Sendable () -> Date) {
        self.store = store
        self.header = header
        self.proxies = proxies
        self.admins = admins
        self.now = now
    }

    /// The longest name the header may give, in UTF-8 bytes.
    static let longestName = 256

    func user(for request: Request, context: APIRequestContext) async throws -> RequestUser {
        try proxies.check(context)
        let id = try userID(request.headers[values: header])
        let (cached, epoch) = known.state.withLock { ($0.users[id], $0.epoch) }
        if let cached { return cached }
        let (store, time) = (store, now())
        let account: UserAccount
        do {
            account = try await Blocking.run { try store.signedInUser(id, at: time) }
        } catch AccountStoreError.notAPerson {
            throw refusal(Self.teamRefusal)
        }
        let user = RequestUser(id: account.id, displayName: account.displayName,
                               roles: admins.contains(account.id) ? [.reader, .curator, .admin] : [.reader])
        known.state.withLock { known in
            // Kept unless a name changed while it was read, as LocalAccounts keeps a session's read.
            guard known.epoch == epoch else { return }
            // A bound on what a proxy's names can make it hold; the store keeps every one.
            if known.users.count >= 10_000 { known.users.removeAll() }
            known.users[id] = user
        }
        return user
    }

    func forget(_ userID: String) {
        known.state.withLock { known in
            known.epoch += 1
            known.users[userID] = nil
        }
    }

    /// Why a request whose header names a team is refused.
    static let teamRefusal = "the name this request carried is a team's id, which no one signs in as"

    private func refusal(_ why: String) -> APIProblem {
        APIProblem(.forbidden, code: "NOT_SIGNED_IN",
                   detail: "This server takes its user from \(header), which the proxy in front of it sets once it has signed you in, and \(why).")
    }

    /// The user the header's values name: one value, which is a name of `longestName` bytes at most,
    /// with no control characters and nothing that was not UTF-8, and not of a team's id's form.
    func userID(_ values: [String]) throws -> String {
        func refused(_ why: String) -> APIProblem { refusal(why) }
        guard values.count <= 1 else { throw refused("this request carried it more than once") }
        guard let value = values.first?.trimmingCharacters(in: .whitespaces), !value.isEmpty else {
            throw refused("this request named no one")
        }
        guard value.utf8.count <= Self.longestName,
              !value.unicodeScalars.contains(where: { $0.properties.generalCategory == .control || $0 == "\u{FFFD}" }) else {
            throw refused("the name this request carried is not one: a user's name is at most \(Self.longestName) bytes of UTF-8, with no control characters")
        }
        guard !SpaceIDs.isSpace(value) else { throw refused(Self.teamRefusal) }
        return value
    }

    private final class KnownUsers: Sendable {
        /// The users once read, by id, and how many times a name has changed since the server started, so that a read
        /// under way when one changed keeps nothing.
        let state = Mutex<(users: [String: RequestUser], epoch: Int)>(([:], 0))
    }
}

/// `FRUS_TRUSTED_PROXIES` (PLAN's S14e): the peers a request may come from behind a proxy that signs
/// people in. The server's log names each peer it refuses the first time, so that the proxy's
/// address, as the server sees it, can be found and named.
final class TrustedProxies: Sendable {
    let ranges: [AddressRange]
    /// The peers refused and logged so far, up to `loggedPeers`.
    private let refused = Mutex<Set<String>>([])
    private static let loggedPeers = 64

    init(_ ranges: [AddressRange]) {
        self.ranges = ranges
    }

    /// Refuses a request whose peer the ranges do not hold, or that has none known, as a request in
    /// the router's tests has.
    func check(_ context: APIRequestContext) throws {
        let peer = context.peerAddress
        if let peer, ranges.contains(where: { $0.contains(peer) }) { return }
        let name = peer ?? "an unknown peer"
        if refused.withLock({ $0.count < Self.loggedPeers && $0.insert(name).inserted }) {
            context.logger.warning("Refused a request from \(name): FRUS_TRUSTED_PROXIES (\(ranges.map(\.description).joined(separator: ", "))) does not name it. Name the proxy's address there if this was the proxy.")
        }
        throw APIProblem(.forbidden, code: "PROXY_NOT_TRUSTED",
                         detail: "This server is reached through the proxy that signs people in, and this request came from elsewhere.")
    }
}

/// `FRUS_AUTH=header`'s guard on every route but /healthz and /readyz (PLAN's S14e): the request
/// comes from a proxy that `FRUS_TRUSTED_PROXIES` names, so that the server is reached only through
/// the proxy that signs people in. The corpus, the reader and the browser app need no user, so the
/// proxy may forward what a page asks for that carries no sign-in, as the reader's sandboxed frame
/// asks for its scripts and figures; under /api/v1/me the user is the one its header names.
struct TrustedProxyGuard: RouterMiddleware {
    typealias Context = APIRequestContext
    let proxies: TrustedProxies

    func handle(_ request: Request, context: Context, next: (Request, Context) async throws -> Response) async throws -> Response {
        try proxies.check(context)
        return try await next(request, context)
    }
}

/// Each user's token for requests that change state, made when it is first asked for and kept
/// while the process runs: a restart makes new ones, and the browser app asks again when a write
/// is refused for its token. A page of another origin cannot read `GET /api/v1/me`, so it cannot
/// learn one.
final class CSRFTokens: Sendable {
    private let tokens = Mutex<[String: String]>([:])

    /// The header a request that changes state carries it in. (`HTTPField.Name`, which Hummingbird
    /// does not re-export.)
    static let header = HTTPFields.Element.Name("X-CSRF-Token")!

    func token(for user: String) -> String {
        tokens.withLock { tokens in
            if let token = tokens[user] { return token }
            var generator = SystemRandomNumberGenerator()
            let token = (0..<4).map { _ in String(format: "%016llx", generator.next() as UInt64) }.joined()
            tokens[user] = token
            return token
        }
    }

    /// Whether `given` is the user's token, compared in a time that does not depend on where it differs.
    func accepts(_ given: String?, for user: String) -> Bool {
        guard let given, let token = tokens.withLock({ $0[user] }) else { return false }
        let (a, b) = (Array(given.utf8), Array(token.utf8))
        guard a.count == b.count else { return false }
        return zip(a, b).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }
}

/// What the user store keeps for the routes under /api/v1/me.
typealias UserDataStore = UserStore & TagStore & HighlightStore & NoteStore & SummaryStore & ProjectStore & ProjectLeadStore & ResearchImportStore
    & SemanticFeedbackStore & ZoteroSendStore
    & AnnotationReviewStore
    & CorrectionStore & CorrectionLogStore
    & ResearchExportStore & UserSearchStore & SearchSetStore & ResearchRowStore & TrailStore & PreferenceStore & CollectionStore
    & AccountStore & SessionStore & ResearchErasureStore & SecretStore
    & VisitPlanStore & RecordVersionStore
    & TeamStore & CopyStore

/// What the routes under /api/v1/me need.
struct UserDataServices: Sendable {
    let store: any UserDataStore
    let resolver: any UserResolver
    /// Under `FRUS_AUTH=header`, the proxies every request but /healthz and /readyz must come from.
    let proxies: TrustedProxies?
    /// Under `FRUS_AUTH=local` (PLAN's S20b), the accounts' sign-in and their sessions.
    let accounts: LocalAccounts?
    /// The stored API keys (PLAN's S20c), a user's and the instance's: what a route sets, clears and
    /// reads one through.
    let secrets: SecretVault
    /// The NARA Catalog and Zotero, which the server asks with those keys (PLAN's S22e): the services the
    /// configuration names, or a test's stubs.
    var outside: OutsideServices
    let tokens: CSRFTokens
    /// `FRUS_PUBLIC_URL`'s address.
    let address: PublicAddress
    /// `FRUS_USER_DATA`: off, every resource under /api/v1/me is refused, and only /me answers.
    let enabled: Bool
    let auth: ServerConfiguration.Auth
    /// Under `FRUS_AUTH=header`, `FRUS_ADMIN_USERS`: the users the admin's Users list names admins (S20d).
    let adminUsers: Set<String>
    let now: @Sendable () -> Date
    /// Where an import runs (S16c): the server's queue, beside an index's import.
    let jobs: any JobQueue
    /// Each import's status and report.
    let imports: ResearchImports
    /// The largest export an import may send: `importBodyLimit`, or a test's smaller one.
    let importLimit: Int
    /// Where the store's backups are kept, and the folder each is copied to (S14b), for the admin's
    /// `/api/v1/admin/backup`: none for a PostgreSQL store, whose backups are its database service's.
    let backupsDirectory: URL?
    let backupCopyDirectory: URL?
    /// The remote each backup is also sent to (PLAN's S36a), `FRUS_BACKUP_REMOTE`, and the record beside the store
    /// of what it has taken, for the admin's Status and Backups.
    let backupRemote: String?
    let backupRemoteRecord: URL

    /// `passwords` hashes and verifies local accounts' passwords: Argon2id at the standard costs, or a
    /// test's cheapest.
    init(store: any UserDataStore, configuration: ServerConfiguration, secrets: SecretVault, tokens: CSRFTokens = CSRFTokens(),
         jobs: any JobQueue = InProcessJobQueue(), importLimit: Int = UserDataServices.importBodyLimit,
         resolver: (any UserResolver)? = nil, passwords: PasswordHasher = PasswordHasher(),
         now: @escaping @Sendable () -> Date = Date.init) {
        self.store = store
        self.secrets = secrets
        outside = OutsideServices(configuration: configuration)
        switch configuration.auth {
        case .header:
            let proxies = TrustedProxies(configuration.trustedProxies)
            self.proxies = proxies
            accounts = nil
            self.resolver = PageReaderResolver(resolver: resolver ?? ProxyHeaderResolver(
                store: store, header: HTTPFields.Element.Name(configuration.authHeader) ?? HTTPFields.Element.Name("X-Forwarded-User")!,
                proxies: proxies, admins: configuration.adminUsers, now: now))
        case .local:
            proxies = nil
            let accounts = LocalAccounts(store: store, configuration: configuration, hasher: passwords, now: now)
            self.accounts = accounts
            self.resolver = PageReaderResolver(resolver: resolver ?? LocalSessionResolver(accounts: accounts))
        case .none:
            proxies = nil
            accounts = nil
            // One reader, whom no one takes the place of.
            self.resolver = resolver ?? SingleUserResolver(store: store)
        }
        backupsDirectory = configuration.userStore == .sqlite
            ? DataDirectory(root: configuration.dataDirectory).backupsDirectory : nil
        backupCopyDirectory = configuration.backupCopyDirectory
        backupRemote = configuration.userStore == .sqlite ? configuration.backupRemote : nil
        backupRemoteRecord = DataDirectory(root: configuration.dataDirectory).backupRemoteRecord
        self.tokens = tokens
        address = configuration.publicAddress
        enabled = configuration.userData
        auth = configuration.auth
        adminUsers = configuration.adminUsers
        self.now = now
        self.jobs = jobs
        imports = ResearchImports()
        self.importLimit = importLimit
    }

    /// The largest body a request under /api/v1/me may carry.
    static let bodyLimit = 64 * 1_024
    /// The largest body a new note or a note's save may carry, the web's own: four times
    /// `noteTextLimit`, room for the longest text twice, as `bodyText` and in its runs, and 2 MiB
    /// more for the escapes JSON gives it and each run's own fields, some 57 bytes a run beside its
    /// text, so about 36,000 runs. It bounds what one request makes the server read, and does not
    /// promise that every text `noteTextLimit` allows can be sent formatted: one near that length
    /// whose formatting changes every few words, or that is full of what JSON escapes (quotation
    /// marks, backslashes and line breaks, two bytes each, sent twice), is refused as
    /// CONTENT_TOO_LARGE with its runs, as is a plain one mostly of control characters, which JSON
    /// writes in six bytes each.
    static let noteBodyLimit = 4 * 1_024 * 1_024
    /// The longest text, in UTF-8, a new note or a save's body may be given: a quarter of
    /// `noteBodyLimit`, so that a text of that length can be sent again formatted, as the browser
    /// sends a GET's runs, while its runs and escapes fit in what is left. The app sets no limit; a
    /// Mac note an import leaves longer keeps its body until a shorter one is saved.
    static let noteTextLimit = noteBodyLimit / 4
    /// The largest Mac JSON export an import may send (S16c), the web's own: a summary takes a few
    /// kilobytes, so tens of thousands of them fit, and the job's decoding, which holds the file and
    /// its records at once, stays within a small server's memory.
    static let importBodyLimit = 128 * 1_024 * 1_024
}

/// The guard on every route under /api/v1/me, and from S14b under /api/v1/admin, whose backups hold
/// every user's data, in its group, before the route runs:
/// 1. the request's `Host` names `FRUS_PUBLIC_URL`'s address, for a read as for a write, since a
///    page under a name pointed at this server could otherwise read a user's data;
/// 2. the user it acts for is resolved, into its context;
/// 3. with `FRUS_USER_DATA=off`, nothing but /api/v1/me itself and a group that `answersWithoutUserData`
///    answers, the NARA Catalog's;
/// 4. a request that changes state, any but GET, HEAD and OPTIONS, comes from that address (its
///    `Origin`), carries the user's token in `X-CSRF-Token`, and declares a body it has as
///    `application/json`, of `bodyLimit` at most: `UserDataServices.bodyLimit`, or for the group of
///    a note's routes `noteBodyLimit`, and of an import's `importLimit`; a side-loaded volume's group
///    (PLAN's S21e) takes XML, `mediaTypes`, of `VolumeLibrary.sideloadLimit`.
///
/// Since PLAN's S38c, before step 4, a group whose routes keep a space's records finds the space, `space`: under
/// /api/v1/me the person's own, and under /api/v1/spaces/{spaceId} a team they are a member of, someone outside it
/// answered as for a team that doesn't exist; and the role the census gives the route the router matched, which a
/// member must hold, a route the census doesn't name answering nothing (`SpaceCensus`). A change with a body has both read
/// again once all of the body is there (PLAN's S39c), since its sender may take as long over it as they like, and an
/// import's is long: someone taken out of the team meanwhile changes nothing of it with a request they had open.
struct UserDataGuard: RouterMiddleware {
    typealias Context = APIRequestContext
    let services: UserDataServices
    var bodyLimit = UserDataServices.bodyLimit
    /// The media types a change's body may be declared as: JSON, but for a side-loaded volume's XML.
    var mediaTypes = UserDataGuard.json
    /// Whether the group answers with `FRUS_USER_DATA=off` too: the NARA Catalog's (PLAN's S22e), which keeps
    /// nothing of the user's and serves the instance's key.
    var answersWithoutUserData = false
    /// Where the group's routes find the space they act in (PLAN's S38c): none for Administration's and the NARA
    /// Catalog's.
    var space = SpaceSource.none

    static let json: Set<String> = ["application/json"]
    /// A side-loaded volume's file (PLAN's S21e).
    static let xml: Set<String> = ["application/xml", "text/xml"]

    func handle(_ request: Request, context: Context, next: (Request, Context) async throws -> Response) async throws -> Response {
        try Self.checkHost(request, services.address)
        var context = context
        let user = try await services.resolver.user(for: request, context: context)
        context.user = user
        if !services.enabled, !answersWithoutUserData, request.uri.path != "/api/v1/me" {
            throw APIProblem(.forbidden, code: "USER_DATA_OFF",
                             detail: "This server keeps no tags, notes or other user data: FRUS_USER_DATA is off.")
        }
        // The route's place in the census before anything is read of the space, so that a route it doesn't name answers
        // nothing; then the space, someone outside a team answered as for one that doesn't exist.
        let route = space == .none ? nil : try SpaceCensus.route(request.method, context.endpointPath, under: space)
        let access = try await SpaceGuard.access(user, source: space, context: context, store: services.store)
        context.access = access
        if ![.get, .head, .options].contains(request.method) {
            try Self.checkOrigin(request, services.address)
            guard services.tokens.accepts(request.headers[CSRFTokens.header], for: user.id) else {
                throw APIProblem(.forbidden, code: "CSRF_TOKEN_INVALID",
                                 detail: "A change must carry the token GET /api/v1/me gives, in X-CSRF-Token; this request's is missing or no longer current.")
            }
            try Self.checkBody(request, limit: bodyLimit, mediaTypes: mediaTypes)
        }
        if let access, let route { try route.check(access) }
        guard let access, !access.isOwn else { return try await next(request, context) }
        var request = request
        if let route, Self.hasBody(request) {
            try await JSONBody.collect(&request, limit: bodyLimit)
            let now = try await SpaceGuard.team(access.space.id, for: user, store: services.store)
            try route.check(now)
            context.access = now
        }
        do {
            return try await next(request, context)
        } catch {
            // A write into a team deleted meanwhile fails on the store's key, or finds nothing: either way, a request
            // that a deletion, or the person's removal, overtook is answered as for a team that doesn't exist.
            if await !SpaceGuard.stillMember(access, store: services.store) { throw SpaceGuard.notFound(access.space.id) }
            throw error
        }
    }

    /// Step 1: the request's `Host` names `address`. Sign-in's guard (S20b) takes it too.
    static func checkHost(_ request: Request, _ address: PublicAddress) throws {
        guard let host = request.head.authority, address.allows(host: host) else {
            throw APIProblem(.forbidden, code: "HOST_NOT_ALLOWED",
                             detail: "This server answers for \(address), the address FRUS_PUBLIC_URL names, and this request was sent to \(request.head.authority ?? "no host").")
        }
    }

    /// Step 4's origin: a change comes from a page of `address`.
    static func checkOrigin(_ request: Request, _ address: PublicAddress) throws {
        guard let origin = request.headers[.origin], address.allows(origin: origin) else {
            throw APIProblem(.forbidden, code: "ORIGIN_NOT_ALLOWED",
                             detail: "A change must come from a page of \(address), the address FRUS_PUBLIC_URL names, and this one came from \(request.headers[.origin] ?? "no origin").")
        }
    }

    /// Step 4's body: one it has is declared JSON, or one of the group's `mediaTypes`, of `limit` bytes at
    /// most by its length.
    static func checkBody(_ request: Request, limit: Int, mediaTypes: Set<String> = UserDataGuard.json) throws {
        if hasBody(request) {
            guard JSONBody.isType(request.headers[.contentType], among: mediaTypes) else {
                throw APIProblem(.unsupportedMediaType, code: "UNSUPPORTED_MEDIA_TYPE",
                                 detail: mediaTypes == UserDataGuard.json ? "A change's body must be JSON, sent as application/json."
                                     : "The body must be sent as \(mediaTypes.sorted().joined(separator: " or ")).")
            }
            if let length = length(request), length > limit { throw JSONBody.tooLarge(limit) }
        }
    }

    private static func length(_ request: Request) -> Int? { request.headers[.contentLength].flatMap { Int($0) } }

    /// Whether `request` has a body, by the headers that must say so.
    static func hasBody(_ request: Request) -> Bool {
        (length(request) ?? 0) > 0 || request.headers[.transferEncoding] != nil
    }
}

/// A request's JSON body.
enum JSONBody {
    static func isJSON(_ contentType: String?) -> Bool {
        isType(contentType, among: UserDataGuard.json)
    }

    /// Whether `contentType`, its parameters aside, is one of `types`.
    static func isType(_ contentType: String?, among types: Set<String>) -> Bool {
        guard let type = contentType?.split(separator: ";").first else { return false }
        return types.contains(type.trimmingCharacters(in: .whitespaces).lowercased())
    }

    static func tooLarge(_ limit: Int) -> APIProblem {
        let size = limit % (1_024 * 1_024) == 0 ? "\(limit / (1_024 * 1_024)) MiB" : "\(limit / 1_024) KiB"
        return APIProblem(.contentTooLarge, code: "CONTENT_TOO_LARGE", detail: "A change's body here may be at most \(size).")
    }

    /// The whole of `request`'s body, of `limit` bytes at most, which it then holds for whoever reads it next.
    @discardableResult
    static func collect(_ request: inout Request, limit: Int) async throws -> ByteBuffer {
        do {
            return try await request.collectBody(upTo: limit)
        } catch is NIOTooManyBytesError {
            // A body sent in chunks, whose length no header gave.
            throw tooLarge(limit)
        } catch let error as HTTPError where error.status == .contentTooLarge {
            throw tooLarge(limit)
        }
    }

    /// The body as `T`: a JSON object holding only `fields`, as a query string may hold only the
    /// parameters a route takes, of `limit` bytes at most, the route's group's. Any other is refused,
    /// as is a body that is not such an object.
    static func decode<T: Decodable>(_ type: T.Type, from request: Request, fields: Set<String>,
                                     limit: Int = UserDataServices.bodyLimit) async throws -> T {
        var request = request
        let data = Data(buffer: try await collect(&request, limit: limit))
        guard let object = try? JSONDecoder().decode([String: Ignored].self, from: data) else {
            throw APIProblem(.badRequest, code: "INVALID_BODY", detail: "The body must be a JSON object.")
        }
        if let unknown = object.keys.sorted().first(where: { !fields.contains($0) }) {
            throw APIProblem(.badRequest, code: "UNKNOWN_FIELD",
                             detail: "\(unknown): this endpoint takes \(fields.sorted().joined(separator: ", ")).")
        }
        do {
            return try JSONDecoder().decode(T.self, from: data)
        } catch DecodingError.keyNotFound(let key, _) {
            throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "\(key.stringValue): required.")
        } catch DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context),
                DecodingError.dataCorrupted(let context) {
            // dataCorrupted: a number that is no Int, such as 5.5 or 1e30.
            let name = context.codingPath.first?.stringValue ?? "body"
            throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "\(name): \(context.debugDescription)")
        }
    }

    /// Any JSON value, read and set aside.
    private struct Ignored: Decodable {
        init(from decoder: any Decoder) throws {}
    }
}

/// `GET /api/v1/me`: who the server takes the browser to be, what they may do, and the token their
/// changes carry. Never cached, since the token is the user's.
public struct Me: Codable, Equatable, Sendable, ResponseEncodable {
    public var userId: String
    public var displayName: String
    /// `FRUS_AUTH`: `none` for a server with no sign-in, `header` behind a proxy that signs people in,
    /// `local` for one with accounts of its own (PLAN's S20b).
    public var auth: String
    public var roles: [RequestUser.Role]
    /// `FRUS_USER_DATA`: false when the server keeps none, and every resource under /me is refused.
    public var userData: Bool
    /// What `X-CSRF-Token` carries on a request that changes state.
    public var csrfToken: String
}

/// `PATCH /api/v1/me`: the name the person shows (PLAN's S38b).
struct MeChange: Decodable {
    let displayName: String
}

enum UserDataRoutes {
    static func add(to router: Router<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    reader: ReaderService, provider: ServedIndexProvider, leads: ProjectLeadsQueue? = nil,
                    reviews: UpdateReviewSources? = nil, vectors: SemanticVectors,
                    meaning: MeaningSearchRoutes.MeaningEngine? = nil) {
        // Search by meaning's engine (PLAN's S27d), which a meaning search's record in the trail and its capture run with:
        // the server's, or one over these routes' vectors with no encoder, which refuses every search by meaning.
        let meaning = meaning ?? MeaningSearchRoutes.MeaningEngine(encoder: .none, vectors: vectors)
        // Suggested Next's computations (PLAN's S23d): the server's, or one over these routes' stores.
        let leads = leads ?? ProjectLeadsQueue(store: services.store, jobs: services.jobs, provider: provider, resources: resources,
                                               vectors: vectors, now: services.now)
        // The person's own, under /api/v1/me alone: who they are, their account, the teams they are a member of, their
        // history, preferences, keys and feedback on a match, and a curator's corrections of the index everyone shares.
        let me = SpaceGroups.group(.own, router: router, services: services)
        me.get { request, context -> EditedResponse<Me> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let user = try context.requireUser()
            let body = Me(userId: user.id, displayName: user.displayName, auth: services.auth.rawValue, roles: user.roles,
                          userData: services.enabled, csrfToken: services.tokens.token(for: user.id))
            return EditedResponse(headers: [.cacheControl: "no-store"], response: body)
        }
        // A name of one's own to show (PLAN's S38b): behind a proxy, a person's id until they give one.
        me.patch { request, context -> EditedResponse<Me> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let user = try context.requireUser()
            guard services.enabled else {
                throw APIProblem(.forbidden, code: "USER_DATA_OFF",
                                 detail: "This server keeps no tags, notes or other user data: FRUS_USER_DATA is off.")
            }
            let change = try await JSONBody.decode(MeChange.self, from: request, fields: ["displayName"])
            let name: String
            switch AccountNames.checked(change.displayName) {
            case .success(let checked): name = checked
            case .failure(let problem): throw APIProblem(.badRequest, code: "INVALID_FIELD", detail: "displayName: \(problem)")
            }
            let store = services.store
            let account = try await Blocking.run { try store.setDisplayName(name, of: user.id) }
            // Each request of theirs reads it from now on, behind a proxy as with accounts.
            services.resolver.forget(user.id)
            let body = Me(userId: user.id, displayName: account.displayName, auth: services.auth.rawValue, roles: user.roles,
                          userData: services.enabled, csrfToken: services.tokens.token(for: user.id))
            return EditedResponse(headers: [.cacheControl: "no-store"], response: body)
        }
        SpaceRoutes.addList(to: me, services: services)
        // The person's teams' notes on a document, beside their own (PLAN's S40a).
        TeamNoteRoutes.add(to: me, services: services, resources: resources)
        // The copies teammates sent them, and whom they may send one to (PLAN's S39b).
        CopyRoutes.addInbox(to: me, services: services, resources: resources, provider: provider)
        // A curator's corrections of the index everyone shares, a classification and the people (PLAN's S21g).
        CorrectionRoutes.add(to: me, services: services, resources: resources, reader: reader, provider: provider, indexer: reviews?.indexer)
        // The verdicts on Related Documents' semantic matches (PLAN's S26d).
        SemanticFeedbackRoutes.add(to: me, services: services, resources: resources, provider: provider, vectors: vectors)
        HistoryRoutes.add(to: me, services: services, resources: resources)
        PreferenceRoutes.add(to: me, services: services)
        // The word cloud's hidden words and its settings bench (PLAN's S24i).
        WordCloudSettingsRoutes.add(to: me, services: services, resources: resources)
        SecretRoutes.add(to: me, services: services)
        // A team's own, under /api/v1/spaces/{spaceId} alone (PLAN's S38c).
        SpaceRoutes.addTeam(to: SpaceGroups.group(.path, router: router, services: services), services: services)
        // A space's research, the person's own under /api/v1/me and a team's under /api/v1/spaces/{spaceId}, registered
        // under both by the same code, each route with its role in the census (`SpaceCensus.space`).
        // One memory of the sends to Zotero for both, so that a send is one whichever space's address follows it.
        let sends = ZoteroSendJobs()
        for space in SpaceGroups.both(router, services: services) {
            add(space, services: services, resources: resources, reader: reader, provider: provider, leads: leads, reviews: reviews,
                vectors: vectors, meaning: meaning, sends: sends)
        }
    }

    /// A space's research, under one root.
    private static func add(_ space: SpaceGroups, services: UserDataServices, resources: ServerResources, reader: ReaderService,
                            provider: ServedIndexProvider, leads: ProjectLeadsQueue, reviews: UpdateReviewSources?,
                            vectors: SemanticVectors, meaning: MeaningSearchRoutes.MeaningEngine, sends: ZoteroSendJobs) {
        let me = space.me
        TagRoutes.add(to: me, services: services, resources: resources)
        HighlightRoutes.add(to: me, services: services, resources: resources, reader: reader, provider: provider)
        // The review of what an update changed in a document (PLAN's S21f): the banner, the sheet, Mark Reviewed.
        ReviewRoutes.add(to: me, services: services, resources: resources, reader: reader, provider: provider,
                         reviews: reviews ?? UpdateReviewSources(indexer: nil, teiCheck: nil))
        SummaryRoutes.add(to: me, services: services, resources: resources)
        ProjectRoutes.add(to: me, services: services, resources: resources, provider: provider, leads: leads)
        // A visit and a search, recorded in the person's own history (PLAN's S38c).
        HistoryRoutes.addRecording(to: me, services: services, provider: provider, resources: resources, reader: reader,
                                   meaning: meaning)
        ResearchRoutes.add(to: me, services: services, resources: resources, provider: provider,
                           reviews: reviews ?? UpdateReviewSources(indexer: nil, teiCheck: nil))
        ExportRoutes.add(to: me, services: services)
        // A record's copy in another space, or in a teammate's inbox (PLAN's S39b).
        CopyRoutes.add(to: me, services: services)
        SearchTagRoutes.add(to: me, services: services, provider: provider, resources: resources, meaning: meaning)
        SavedSearchRoutes.add(to: me, services: services, provider: provider)
        VolumeScopeRoutes.add(to: me, services: services, provider: provider, resources: resources)
        // The Archives Visits, their list and their editor (PLAN's S30c), with the ways in's adds of documents in a group of
        // their own, whose limit takes 20,000 documents' ids, and the packet (S30d).
        ArchiveVisitRoutes.add(to: me, seeds: space.visitSeeds, services: services, resources: resources, provider: provider)
        ArchivePacketRoutes.add(to: me, services: services, resources: resources, provider: provider)
        // A working corpus's capture carries the results Checklist Mode hides, so its two routes have
        // a group of their own, with its larger limit (S17e).
        WorkingCorpusRoutes.add(to: me, captures: space.captures, services: services, provider: provider, resources: resources,
                                meaning: meaning)
        // The same guard with a note's larger limit, over a group of its own, so that the limit is
        // the route's.
        NoteRoutes.add(to: space.notes, services: services, resources: resources, provider: provider)
        // Collections take a note block's text and an introduction, as long as a note's (S18d).
        let collections = space.collections
        CollectionRoutes.add(to: collections, services: services, resources: resources, provider: provider)
        // The templates a user saves of step 1's seven, listed for every collection (PLAN's S33f).
        CollectionTemplateRoutes.add(to: collections, services: services, resources: resources, provider: provider)
        CollectionEntryRoutes.add(to: collections, services: services, resources: resources, reader: reader, provider: provider)
        // Same Settings for Others…, a document's eight given to others of its collection (PLAN's S33f).
        CollectionSameSettingsRoutes.add(to: collections, services: services, resources: resources, provider: provider)
        AddDocumentsRoutes.add(to: collections, services: services, resources: resources, provider: provider)
        CollectionExportRoutes.add(to: collections, services: services, resources: resources, reader: reader, provider: provider)
        // Send to Zotero Library, a collection's and Cite's document's (PLAN's S22e).
        ZoteroRoutes.add(to: collections, services: services, resources: resources, reader: reader, provider: provider, sends: sends)
        // A `.fruscollection` file's import takes the file whole, with its notes, in a group of its own (S18f).
        CollectionFileRoutes.add(to: collections, imports: space.collectionFiles, services: services, resources: resources,
                                 provider: provider)
        // And an import's, the export itself.
        ImportRoutes.add(to: space.imports, services: services, leads: leads, indexer: reviews?.indexer)
    }

    /// The document a route names. Its volume must be in the catalogue; the document is named and
    /// not looked up, since the Mac's tags, highlights, notes and summaries can name a document this
    /// server does not hold.
    static func document(_ context: APIRequestContext, resources: ServerResources) throws -> DocumentKey {
        let volumeId = try context.parameters.require("volumeId")
        let documentId = try context.parameters.require("documentId")
        guard resources.volume(volumeId) != nil else { throw APIProblem.volumeNotFound(volumeId) }
        guard documentId.utf8.count <= 256, FRUSURLScheme.isSafeComponent(documentId) else {
            throw APIProblem.invalidParameter("documentId", "\(documentId) is not a document's id.")
        }
        return DocumentKey(volumeId: volumeId, documentId: documentId)
    }
}

extension APIRequestContext {
    /// The user the request acts for, which `UserDataGuard` resolves before any route under
    /// /api/v1/me runs.
    func requireUser() throws -> RequestUser {
        guard let user else {
            throw APIProblem(.internalServerError, code: "INTERNAL_ERROR", detail: "No user was resolved for this request.")
        }
        return user
    }
}
