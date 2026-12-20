// The PDF service `FRUS_PDF_URL` names (PLAN's S25a): Gotenberg 8, compose.yaml's `pdf` service under the
// profile of that name, whose Chromium prints a page of HTML. The server asks it two things: whether its
// Chromium is up, which `GET /api/v1/pdf` answers for the export sheet, so that PDF is offered only while
// the service answers; and the PDF of a page, the kit's self-contained HTML export of a collection, which
// Chromium prints with the page's own print CSS, on the app's page (`CollectionPage`, PLAN's S33e): the
// paper the browser chose, Letter until it chooses, with an inch's margin, as the app's
// `PDFCollectionExporter` draws it, backgrounds printed, as a highlight's is; tagged, with an outline of
// its headings; titled with the collection's name; and each page numbered at its foot, as the app numbers
// its pages.
//
// Each request is one HTTP/1.1 exchange on a connection of its own, through NIO, which the server already
// links for its PostgreSQL store: FoundationNetworking's URLSession would need libcurl, which the image
// does not carry.

import FRUSCoreKit
import Foundation
import NIOCore
import NIOPosix
import NIOSSL

/// Why the PDF service made no PDF, or did not answer its health check.
public enum PDFServiceError: Error, Equatable, Sendable, CustomStringConvertible {
    /// It could not be reached, or did not answer in time: no name, no connection, a reset, a timeout.
    case unavailable(String)
    /// It answered with an error: its status and the start of its words.
    case refused(status: Int, detail: String)
    /// It answered with something that is no PDF, or no HTTP.
    case badAnswer(String)
    /// Its answer was larger than the server takes, in bytes.
    case tooLarge(Int)

    public var description: String {
        switch self {
        case .unavailable(let reason): "it did not answer: \(reason)"
        case .refused(let status, let detail): "it answered \(status)\(detail.isEmpty ? "" : ": \(detail)")"
        case .badAnswer(let reason): reason
        case .tooLarge(let limit): "its answer was larger than \(limit / 1_048_576) MiB"
        }
    }
}

/// Gotenberg's Chromium, at the address `FRUS_PDF_URL` gives.
public actor PDFService {
    /// How long an answer to the health check is kept, so that an export sheet opened again and again
    /// asks the service at most this often.
    public static let checkInterval: Duration = .seconds(10)
    /// The longest the server waits for the health check's answer.
    public static let checkTimeout: Duration = .seconds(3)
    /// The longest it waits for a PDF. compose.yaml gives Gotenberg 300 seconds a request, for a long
    /// collection's print, and its own 30 by default answers 503 before this.
    static let printTimeout: Duration = .seconds(320)
    /// The largest PDF the server takes, as it holds the file to send it.
    static let largestPDF = 512 * 1_048_576

    /// The address, as the configuration gives it.
    public nonisolated let url: String
    nonisolated let endpoint: Endpoint
    /// The longest this service waits for its health check's answer: the server's `checkTimeout`, or
    /// longer for a test's stand-in, which answers beside the test target's other work.
    nonisolated let checkWithin: Duration
    private nonisolated let tls: Result<NIOSSLContext, PDFServiceError>?
    private let log: @Sendable (String) -> Void
    /// The last answer to the health check, and when it came.
    private var checked: (at: ContinuousClock.Instant, available: Bool)?
    /// The check under way, which a second asker waits for.
    private var checking: Task<Health, Never>?
    /// What the log last said of the service, so that it says each change once.
    private var said: Bool?

    /// The service at `url`, an http or https URL, which may end in the path Gotenberg's
    /// `--api-root-path` gives it; nil for another. Its health check waits `checkWithin` for an answer.
    public init?(url: String, checkWithin: Duration = PDFService.checkTimeout,
                 log: @escaping @Sendable (String) -> Void = { _ in }) {
        guard let endpoint = Endpoint(url) else { return nil }
        self.url = url
        self.endpoint = endpoint
        self.checkWithin = checkWithin
        if endpoint.tls {
            do {
                tls = .success(try NIOSSLContext(configuration: .makeClientConfiguration()))
            } catch {
                tls = .failure(.unavailable("TLS could not be set up: \(error)"))
            }
        } else {
            tls = nil
        }
        self.log = log
    }

    // MARK: - The health check

    /// Whether the service's Chromium answers now, asked at most every `checkInterval`. The log says
    /// when the answer changes, the first answer included, with what went wrong.
    public func isAvailable() async -> Bool {
        if let checked, ContinuousClock.now - checked.at < Self.checkInterval { return checked.available }
        if let checking { return await checking.value.available }
        let task = Task { await self.check() }
        checking = task
        let health = await task.value
        checking = nil
        checked = (ContinuousClock.now, health.available)
        if said != health.available {
            said = health.available
            log(health.available
                ? "The PDF service at \(url) answers: collections export as PDF"
                : "The PDF service at \(url) does not answer, so no PDF is offered until it does: \(health.reason)")
        }
        return health.available
    }

    struct Health: Sendable {
        var available: Bool
        var reason: String
    }

    /// After a print that found the service not answering: the next health check is asked at once, so
    /// that the sheet stops offering PDF without waiting out the last answer's ten seconds.
    func forgetAnswer() {
        checked = nil
    }

    /// Gotenberg's `GET /health`, once.
    nonisolated func check() async -> Health {
        do {
            let answer = try await exchange(request("GET", "health"), limit: 64 * 1_024, timeout: checkWithin)
            return Self.health(of: answer)
        } catch PDFServiceError.unavailable(let reason) {
            return Health(available: false, reason: reason)
        } catch {
            return Health(available: false, reason: "\(error)")
        }
    }

    /// What Gotenberg's health check says of its Chromium: `{"status", "details": {"chromium":
    /// {"status"}, …}}`, 503 when any module is down. Chromium's own status decides, whatever another
    /// module's, LibreOffice's in the image that has it; an answer that names no Chromium, its status.
    static func health(of answer: HTTPAnswer) -> Health {
        struct Body: Decodable {
            struct Module: Decodable { let status: String }
            let details: [String: Module]?
        }
        if let chromium = (try? JSONDecoder().decode(Body.self, from: answer.body))?.details?["chromium"] {
            return Health(available: chromium.status == "up", reason: "its Chromium is \(chromium.status)")
        }
        return Health(available: answer.status == 200, reason: "its health check answered \(answer.status)")
    }

    // MARK: - Printing

    /// The PDF Chromium prints of `html`, a page that loads nothing from elsewhere, through Gotenberg's
    /// `POST /forms/chromium/convert/html`, the page as its `index.html`, on the page `fields` sets, with the
    /// route's other `files` beside it, as a collection's footer (`CollectionPage`, PLAN's S33e); an Archives
    /// Visit's packet names its own page (PLAN's S30d).
    public nonisolated func pdf(fromHTML html: Data, fields: [(name: String, value: String)],
                                files: [(name: String, data: Data)] = []) async throws -> Data {
        let boundary = Self.boundary(avoiding: [html] + files.map(\.data))
        let body = Self.form(html: html, files: files, boundary: boundary, fields: fields)
        let answer: HTTPAnswer
        do {
            answer = try await exchange(
                request("POST", "forms/chromium/convert/html",
                        headers: [("Content-Type", "multipart/form-data; boundary=\(boundary)"), ("Accept", "application/pdf")], body: body),
                limit: Self.largestPDF, timeout: Self.printTimeout)
        } catch PDFServiceError.unavailable(let reason) {
            await forgetAnswer()
            throw PDFServiceError.unavailable(reason)
        }
        guard answer.status == 200 else {
            throw PDFServiceError.refused(status: answer.status, detail: Self.words(answer.body))
        }
        guard answer.body.starts(with: Array("%PDF-".utf8)) else {
            throw PDFServiceError.badAnswer("its answer was no PDF but \(answer.headers["content-type"] ?? "no type") of \(answer.body.count) bytes")
        }
        return answer.body
    }

    /// A boundary none of the files holds, as `multipart/form-data` needs.
    static func boundary(avoiding files: [Data]) -> String {
        while true {
            let boundary = "frus-teams-" + UUID().uuidString.replacingOccurrences(of: "-", with: "").lowercased()
            if files.allSatisfy({ $0.range(of: Data(boundary.utf8)) == nil }) { return boundary }
        }
    }

    /// The form Gotenberg's Chromium route reads: the page as `files`, named `index.html`, which the route
    /// requires, then the other files, each under its name, as `footer.html` is the route's footer, then the
    /// print fields.
    static func form(html: Data, files: [(name: String, data: Data)] = [], boundary: String,
                     fields printFields: [(name: String, value: String)]) -> [UInt8] {
        var form: [UInt8] = []
        func line(_ text: String) { form += Array(text.utf8) + [13, 10] }
        for file in [(name: "index.html", data: html)] + files {
            line("--\(boundary)")
            line("Content-Disposition: form-data; name=\"files\"; filename=\"\(file.name)\"")
            line("Content-Type: text/html; charset=utf-8")
            line("")
            form += file.data
            line("")
        }
        for field in printFields {
            line("--\(boundary)")
            line("Content-Disposition: form-data; name=\"\(field.name)\"")
            line("")
            line(field.value)
        }
        line("--\(boundary)--")
        return form
    }

    /// The start of an error's words, as Gotenberg writes them, plain text.
    static func words(_ body: Data) -> String {
        let text = String(decoding: body.prefix(2_048), as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        return line.count > 300 ? String(line.prefix(300)) + "…" : line
    }

    // MARK: - HTTP

    /// A request to `path`, under the service's own path: one exchange, after which the service closes
    /// the connection.
    nonisolated func request(_ method: String, _ path: String, headers: [(String, String)] = [], body: [UInt8] = []) -> [UInt8] {
        var head = "\(method) \(endpoint.basePath)\(path) HTTP/1.1\r\n"
        head += "Host: \(endpoint.authority)\r\n"
        head += "User-Agent: FRUS-Explorer-for-Teams/\(FRUSLightVersion.string)\r\n"
        head += "Connection: close\r\n"
        if method != "GET" || !body.isEmpty { head += "Content-Length: \(body.count)\r\n" }
        for (name, value) in headers { head += "\(name): \(value)\r\n" }
        head += "\r\n"
        return Array(head.utf8) + body
    }

    /// One exchange, which `timeout` bounds from the first connection to the last byte; a task that is
    /// cancelled, as when the browser that asked has gone, closes the connection.
    nonisolated func exchange(_ request: [UInt8], limit: Int, timeout: Duration) async throws -> HTTPAnswer {
        try await withThrowingTaskGroup(of: HTTPAnswer.self) { group in
            group.addTask { try await self.send(request, limit: limit, connectWithin: timeout) }
            group.addTask {
                try await Task.sleep(for: timeout)
                throw PDFServiceError.unavailable("no answer within \(Self.spoken(timeout))")
            }
            defer { group.cancelAll() }
            guard let answer = try await group.next() else { throw CancellationError() }
            return answer
        }
    }

    /// The connection is bounded by `connectWithin` as well, at most five seconds: NIO's connect does not
    /// stop when its task is cancelled, so the exchange's own timeout could not end it sooner.
    private nonisolated func send(_ request: [UInt8], limit: Int, connectWithin timeout: Duration) async throws -> HTTPAnswer {
        let endpoint = endpoint
        let context: NIOSSLContext?
        switch tls {
        case .success(let made): context = made
        case .failure(let error): throw error
        case nil: context = nil
        }
        let channel: NIOAsyncChannel<ByteBuffer, ByteBuffer>
        do {
            channel = try await ClientBootstrap(group: MultiThreadedEventLoopGroup.singleton)
                .connectTimeout(.milliseconds(min(5_000, Self.milliseconds(timeout))))
                .connect(host: endpoint.host, port: endpoint.port) { channel in
                    channel.eventLoop.makeCompletedFuture {
                        if let context {
                            try channel.pipeline.syncOperations.addHandler(
                                try NIOSSLClientHandler(context: context, serverHostname: endpoint.serverName))
                        }
                        return try NIOAsyncChannel<ByteBuffer, ByteBuffer>(wrappingChannelSynchronously: channel)
                    }
                }
        } catch {
            try Task.checkCancellation()
            throw PDFServiceError.unavailable("no connection to \(endpoint.authority): \(Self.brief(error))")
        }
        let underlying = channel.channel
        return try await withTaskCancellationHandler {
            try await channel.executeThenClose { inbound, outbound in
                var reader = HTTPAnswer.Reader(limit: limit)
                do {
                    try await outbound.write(ByteBuffer(bytes: request))
                    for try await buffer in inbound {
                        try reader.append(buffer.readableBytesView)
                        if let answer = try reader.answer(ended: false) { return answer }
                    }
                } catch let error as PDFServiceError {
                    throw error
                } catch {
                    try Task.checkCancellation()
                    // A connection closed without TLS's farewell may still have brought the whole answer.
                    if let answer = try? reader.answer(ended: true) { return answer }
                    throw PDFServiceError.unavailable("the connection to \(endpoint.authority) failed: \(Self.brief(error))")
                }
                try Task.checkCancellation()
                guard let answer = try reader.answer(ended: true) else {
                    throw PDFServiceError.badAnswer("its answer ended early")
                }
                return answer
            }
        } onCancel: {
            underlying.close(promise: nil)
        }
    }

    /// A bound in whole milliseconds, a fraction of a second kept, as a bound below a second needs.
    static func milliseconds(_ duration: Duration) -> Int64 {
        duration.components.seconds * 1_000 + duration.components.attoseconds / 1_000_000_000_000_000
    }

    /// A bound as the log says it: whole seconds in seconds, any other in milliseconds.
    static func spoken(_ duration: Duration) -> String {
        duration.components.attoseconds == 0 ? "\(duration.components.seconds) seconds" : "\(milliseconds(duration)) ms"
    }

    /// An error in a line, for the log.
    static func brief(_ error: any Error) -> String {
        let text = String(describing: error)
        return text.count > 200 ? String(text.prefix(200)) + "…" : text
    }

    // MARK: - The address

    /// Where the service listens: the scheme, host and port of `FRUS_PDF_URL`, and the path under which
    /// Gotenberg answers, its root unless `--api-root-path` moves it.
    struct Endpoint: Sendable, Equatable {
        let host: String
        let port: Int
        let tls: Bool
        /// The path, ending in a slash.
        let basePath: String

        init?(_ url: String) {
            guard let address = PublicAddress(url), let separator = url.range(of: "://") else { return nil }
            host = address.host
            port = address.port
            tls = address.scheme == "https"
            let rest = url[separator.upperBound...]
            let path = rest.drop { $0 != "/" && $0 != "?" && $0 != "#" }.prefix { $0 != "?" && $0 != "#" }
            basePath = path.hasSuffix("/") ? String(path) : String(path) + "/"
        }

        /// `Host`'s value: the host, an IPv6 address in brackets, and the port unless it is the scheme's.
        var authority: String {
            let name = host.contains(":") ? "[\(host)]" : host
            return port == (tls ? 443 : 80) ? name : "\(name):\(port)"
        }

        /// The name TLS checks the certificate against, none for an address, which SNI cannot carry.
        var serverName: String? {
            (try? SocketAddress(ipAddress: host, port: 0)) == nil ? host : nil
        }
    }
}

extension PDFService {
    /// The page a collection's PDF is printed on (PLAN's S33e), as the app's `PDFCollectionExporter` draws its own
    /// (L48, L60), in the fields and the footer Gotenberg's Chromium route reads. They are Gotenberg 8's, as
    /// `compose.yaml`'s `gotenberg/gotenberg:8-chromium` names them, measured on 8.40.0, its last release; a move to
    /// another major version checks each again, as the smoke test's collections PDF steps read them:
    /// - the paper, the browser's choice, else Letter, as the app's PDF prints until a device chooses
    ///   (`PageGeometry(paper: options.paperSize ?? .letter)`), in the kit's points, which Chromium rounds to its own
    ///   device units: Letter is 612 by 792 points to the point, A4 595.92 by 841.92, Chromium's A4, where the kit's
    ///   is 595.28 by 841.89;
    /// - the margin on every side, the app's inch (`PageGeometry.margin`), as points;
    /// - backgrounds printed, as a highlight's and a card's are; Chromium prints the page as its print media, its own
    ///   `@media print` rules, which is Gotenberg's default;
    /// - tagged, as the app's is from macOS 27, with an outline Chromium builds from the page's headings, which leads
    ///   to the collection's title, the contents, each section and document, and each document's notes; and each
    ///   contents row a link to its place, a named destination of Chromium's, from the page's own anchors;
    /// - titled as the app titles its PDF (`kCGPDFContextTitle`): the collection's name trimmed, or Untitled
    ///   Collection. Chromium titles the PDF with the page's own title, the kit's `<title>`, which holds the name,
    ///   as it reads one (`pageTitle(of:)`): with each run of spaces and controls within made one space, and trimmed
    ///   nearly as the app trims it. Where that differs from the app's title, as it does for a name with two spaces
    ///   together or a tab, and for a collection with no name, whose page's title is empty and which Chromium would
    ///   title with the file's name, Gotenberg writes the app's, through its ExifTool, as `metadata`, if ExifTool
    ///   writes it as it is (`writable(_:)`). ExifTool refuses a line break in a title, and writes a character
    ///   beyond Unicode's first 65,536 as another, an emoji among them, which a name may hold and the page's title
    ///   keeps; a title it might not write is left as Chromium gives it;
    /// - each page's number at its foot, from 1, the cover's included, as the app's `drawPageNumber` draws it: in
    ///   Helvetica at 10 points, the gray of 0.5, in a box 40 points wide whose left edge is 20 points before the
    ///   page's middle, from `M / 2 - 8` points above the page's foot, 14 points high. Gotenberg prints `footer.html`
    ///   on each page, over the whole page, with the page's number in its `pageNumber`; Chromium draws it with no
    ///   element of the tags, as the app draws its number as an artifact.
    public struct CollectionPage: Sendable, Equatable {
        /// The paper the page is printed on.
        public var paper: CollectionPaperSize
        /// The title Gotenberg writes, the app's, where the page's own title would give the PDF another and ExifTool
        /// writes it as it is; nil where the page's title, the name as Chromium reads it, is the app's.
        public var writtenTitle: String?

        /// The page for a collection saved under `savedName`, on `paper`, the browser's choice, or Letter for none.
        public init(paper: CollectionPaperSize?, savedName: String) {
            self.paper = paper ?? .letter
            let title = CollectionExportNaming.title(savedName: savedName)
            writtenTitle = title == Self.pageTitle(of: savedName) || !Self.writable(title) ? nil : title
        }

        /// The title Chromium gives a PDF from a page titled `name`, as it was measured to on Gotenberg 8.40.0: Blink
        /// reads a `<title>` with each run of spaces and controls, every character to U+0020 but the line tabulation,
        /// and the delete, made one space, and none at either end; and the PDF's title is that trimmed of Chromium's
        /// white space (`isChromiumWhiteSpace(_:)`).
        static func pageTitle(of name: String) -> String {
            var title: [Unicode.Scalar] = []
            var spaced = false
            for scalar in name.unicodeScalars {
                if scalar.value <= 0x20 && scalar != "\u{0B}" || scalar == "\u{7F}" {
                    if !title.isEmpty { spaced = true }
                } else {
                    if spaced { title.append(" ") }
                    spaced = false
                    title.append(scalar)
                }
            }
            while let first = title.first, isChromiumWhiteSpace(first) { title.removeFirst() }
            while let last = title.last, isChromiumWhiteSpace(last) { title.removeLast() }
            return String(String.UnicodeScalarView(title))
        }

        /// The white space Chromium trims a PDF's title of, `base`'s `kWhitespaceUTF16`, each character as measured:
        /// the controls from the tab to the carriage return, the space, the next line, the no-break space, the Ogham
        /// space mark, the spaces from U+2000 to U+200A, the line and paragraph separators, the narrow no-break space,
        /// the medium mathematical space and the ideographic space. Foundation's `.whitespacesAndNewlines`, which the
        /// app's title is trimmed of, holds these and the zero-width space, which Chromium keeps.
        static func isChromiumWhiteSpace(_ scalar: Unicode.Scalar) -> Bool {
            switch scalar.value {
            case 0x09...0x0D, 0x20, 0x85, 0xA0, 0x1680, 0x2000...0x200A, 0x2028, 0x2029, 0x202F, 0x205F, 0x3000: true
            default: false
            }
        }

        /// Whether ExifTool, which writes Gotenberg's `metadata`, writes `title` as it is: a title of tabs and
        /// characters from U+0020 to U+FFFF. Measured on Gotenberg 8.40.0, a carriage return or a line feed has
        /// Gotenberg answer with an error, and a character beyond Unicode's first 65,536 is written as its last 16
        /// bits; no other control is sent, since one might be refused.
        static func writable(_ title: String) -> Bool {
            title.unicodeScalars.allSatisfy { $0 == "\t" || (0x20...0xFFFF).contains($0.value) }
        }

        /// The app's margin on every side, one inch (`PageGeometry.margin`).
        public static let margin: Double = 72

        /// The fields Gotenberg's route reads, in order.
        public var fields: [(name: String, value: String)] {
            let margin = Self.points(Self.margin)
            var fields = [
                (name: "paperWidth", value: Self.points(paper.widthInPoints)),
                (name: "paperHeight", value: Self.points(paper.heightInPoints)),
                (name: "marginTop", value: margin), (name: "marginBottom", value: margin),
                (name: "marginLeft", value: margin), (name: "marginRight", value: margin),
                (name: "printBackground", value: "true"),
                (name: "generateTaggedPdf", value: "true"), (name: "generateDocumentOutline", value: "true"),
            ]
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            if let writtenTitle, let metadata = try? encoder.encode(["Title": writtenTitle]) {
                fields.append((name: "metadata", value: String(decoding: metadata, as: UTF8.self)))
            }
            return fields
        }

        /// The files beside the page: its footer.
        public var files: [(name: String, data: Data)] {
            [(name: "footer.html", data: Data(Self.footer.utf8))]
        }

        /// A length in points as Gotenberg reads it, a whole number without its point: `612pt`, `595.28pt`.
        static func points(_ value: Double) -> String {
            (value.rounded() == value ? String(Int(value)) : String(value)) + "pt"
        }

        /// `drawPageNumber`'s box: 20 points before the page's middle, 40 wide, 14 high, `M / 2 - 8` above the foot.
        public static let numberBox = (fromMiddle: 20.0, width: 40.0, height: 14.0, aboveFoot: margin / 2 - 8)

        /// The footer Gotenberg prints on each page, which Chromium fills with the page's number: the app's number, in
        /// its box, in Helvetica, which the image's fonts print as Liberation Sans, its metrics', at 10 points on lines
        /// of 10, left to right from the box's left edge as Core Text sets it, in the gray of 0.5, printed as it is,
        /// since Chromium prints a footer's colour only when told to.
        public static let footer = """
            <!DOCTYPE html>
            <html lang="en">
            <head>
            <meta charset="utf-8">
            <style>
              html, body { margin: 0; padding: 0; }
              p { position: absolute; left: calc(50% - \(points(numberBox.fromMiddle))); bottom: \(points(numberBox.aboveFoot));
                  width: \(points(numberBox.width)); height: \(points(numberBox.height)); margin: 0;
                  font: 10pt/10pt Helvetica, Arial, sans-serif; color: rgb(50%, 50%, 50%); text-align: left; white-space: nowrap;
                  -webkit-print-color-adjust: exact; print-color-adjust: exact; }
            </style>
            </head>
            <body><p><span class="pageNumber"></span></p></body>
            </html>

            """
    }
}

/// One HTTP/1.1 answer, read whole: its status, its headers by lowercase name, and its body, copied once
/// from the bytes read, as a PDF may be large.
struct HTTPAnswer: Sendable, Equatable {
    var status: Int
    var headers: [String: String]
    var body: Data

    /// Reads an answer as its bytes arrive: whole once its `Content-Length` has come, or, for a chunked
    /// answer or one with no length, once the connection has closed, as `Connection: close` asks.
    struct Reader {
        let limit: Int
        private var bytes: [UInt8] = []
        private var head: (status: Int, headers: [String: String], bodyStart: Int)?

        init(limit: Int) {
            self.limit = limit
        }

        mutating func append(_ more: some Collection<UInt8>) throws {
            bytes.append(contentsOf: more)
            if bytes.count - (head?.bodyStart ?? 0) > limit + 65_536 { throw PDFServiceError.tooLarge(limit) }
        }

        /// The answer once it is whole, nil while more is to come; `ended` once the connection has closed.
        mutating func answer(ended: Bool) throws -> HTTPAnswer? {
            if head == nil {
                guard let end = bytes.firstRange(of: [13, 10, 13, 10]) else {
                    if ended { throw PDFServiceError.badAnswer(bytes.isEmpty ? "it answered nothing" : "its answer ended in its headers") }
                    return nil
                }
                head = try Self.head(String(decoding: bytes[..<end.lowerBound], as: UTF8.self), bodyStart: end.upperBound)
            }
            guard let head else { return nil }
            let body = bytes[head.bodyStart...]
            guard body.count <= limit else { throw PDFServiceError.tooLarge(limit) }
            if head.headers["transfer-encoding"]?.lowercased().contains("chunked") == true {
                return ended ? HTTPAnswer(status: head.status, headers: head.headers, body: Data(try Self.dechunked(body))) : nil
            }
            if let length = head.headers["content-length"].flatMap({ Int($0) }) {
                guard length >= 0 else { throw PDFServiceError.badAnswer("its answer's length was \(length)") }
                guard length <= limit else { throw PDFServiceError.tooLarge(limit) }
                if body.count >= length { return HTTPAnswer(status: head.status, headers: head.headers, body: Data(body.prefix(length))) }
                if ended { throw PDFServiceError.badAnswer("its answer ended after \(body.count) of \(length) bytes") }
                return nil
            }
            return ended ? HTTPAnswer(status: head.status, headers: head.headers, body: Data(body)) : nil
        }

        /// The status line and the headers.
        static func head(_ text: String, bodyStart: Int) throws -> (status: Int, headers: [String: String], bodyStart: Int) {
            var lines = text.components(separatedBy: "\r\n")
            let statusLine = lines.removeFirst()
            let parts = statusLine.split(separator: " ", maxSplits: 2)
            guard parts.count >= 2, parts[0].hasPrefix("HTTP/1."), parts[1].count == 3, let status = Int(parts[1]) else {
                throw PDFServiceError.badAnswer("its answer was no HTTP: \(statusLine.prefix(80))")
            }
            var headers: [String: String] = [:]
            for line in lines {
                guard let colon = line.firstIndex(of: ":") else { continue }
                let name = line[..<colon].trimmingCharacters(in: .whitespaces).lowercased()
                let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
                headers[name] = headers[name].map { "\($0), \(value)" } ?? value
            }
            return (status, headers, bodyStart)
        }

        /// A chunked body's data, its chunks joined, its extensions and trailers set aside.
        static func dechunked(_ body: ArraySlice<UInt8>) throws -> [UInt8] {
            var data: [UInt8] = []
            var index = body.startIndex
            while true {
                guard let lineEnd = body[index...].firstRange(of: [13, 10]) else {
                    throw PDFServiceError.badAnswer("its chunked answer ended early")
                }
                let sizeText = String(decoding: body[index..<lineEnd.lowerBound], as: UTF8.self)
                    .split(separator: ";").first?.trimmingCharacters(in: .whitespaces) ?? ""
                guard let size = Int(sizeText, radix: 16), size >= 0 else {
                    throw PDFServiceError.badAnswer("its chunked answer was malformed")
                }
                // Before `size + 2` below, which a size near `Int.max` would overflow.
                guard size <= body.count else { throw PDFServiceError.badAnswer("its chunked answer ended early") }
                index = lineEnd.upperBound
                if size == 0 { return data }
                guard body.distance(from: index, to: body.endIndex) >= size + 2 else {
                    throw PDFServiceError.badAnswer("its chunked answer ended early")
                }
                let end = body.index(index, offsetBy: size)
                data += body[index..<end]
                index = body.index(end, offsetBy: 2)
            }
        }
    }
}
