// The PDF service's client (PLAN's S25a), apart from the network, which FRUSLightServerTests'
// PDFExportTests reach through a stand-in: the address `FRUS_PDF_URL` gives, the request each exchange
// sends, the form Chromium's route reads, a collection's page in its fields (PLAN's S33e), an answer read
// as its bytes arrive, whichever way its length is told, and what Gotenberg's health check says of its
// Chromium.

import FRUSCoreKit
import Foundation
import Testing

@testable import FRUSLightCore

@Suite struct PDFServiceTests {
    typealias Endpoint = PDFService.Endpoint

    @Test func theAddressIsTheURLsWithGotenbergsPath() throws {
        let sidecar = try #require(Endpoint("http://pdf:3000"))
        #expect(sidecar.host == "pdf" && sidecar.port == 3000 && !sidecar.tls && sidecar.basePath == "/")
        #expect(sidecar.authority == "pdf:3000" && sidecar.serverName == "pdf")
        let behind = try #require(Endpoint("https://Print.example.org/gotenberg?x=1"))
        #expect(behind.host == "print.example.org" && behind.port == 443 && behind.tls && behind.basePath == "/gotenberg/")
        #expect(behind.authority == "print.example.org" && behind.serverName == "print.example.org")
        let v6 = try #require(Endpoint("http://[::1]:3000/root/"))
        #expect(v6.host == "::1" && v6.authority == "[::1]:3000" && v6.basePath == "/root/" && v6.serverName == nil)
        let v4 = try #require(Endpoint("http://10.0.0.5"))
        #expect(v4.port == 80 && v4.authority == "10.0.0.5" && v4.serverName == nil)
        for url in ["ftp://pdf:3000", "pdf:3000", "http://user@pdf:3000", "http://"] {
            #expect(Endpoint(url) == nil, "\(url)")
            #expect(PDFService(url: url) == nil, "\(url)")
        }
    }

    @Test func eachRequestIsOneExchangeTheServiceThenCloses() async throws {
        let service = try #require(PDFService(url: "http://pdf:3000/"))
        #expect(String(decoding: service.request("GET", "health"), as: UTF8.self) == """
            GET /health HTTP/1.1\r
            Host: pdf:3000\r
            User-Agent: FRUS-Explorer-for-Teams/\(FRUSLightVersion.string)\r
            Connection: close\r
            \r

            """)
        let post = String(decoding: service.request("POST", "forms/chromium/convert/html", headers: [("Accept", "application/pdf")],
                                                    body: Array("body".utf8)), as: UTF8.self)
        #expect(post.hasPrefix("POST /forms/chromium/convert/html HTTP/1.1\r\nHost: pdf:3000\r\n"))
        #expect(post.hasSuffix("Content-Length: 4\r\nAccept: application/pdf\r\n\r\nbody"))
    }

    /// The page as `files`, named `index.html`, then the other files, each under its name, then the fields, each a
    /// part; and a boundary none of the files holds.
    @Test func theFormIsThePageThenItsFilesThenTheFields() {
        let html = Data("<!DOCTYPE html><title>Berlin</title>".utf8)
        let footer = Data("<p><span class=\"pageNumber\"></span></p>".utf8)
        let boundary = PDFService.boundary(avoiding: [html, footer])
        #expect(boundary.hasPrefix("frus-teams-") && boundary.count == 43)
        let fields = [(name: "paperWidth", value: "612pt"), (name: "printBackground", value: "true")]
        let form = String(decoding: PDFService.form(html: html, files: [(name: "footer.html", data: footer)], boundary: boundary,
                                                    fields: fields), as: UTF8.self)
        var expected = "--\(boundary)\r\nContent-Disposition: form-data; name=\"files\"; filename=\"index.html\"\r\n"
        expected += "Content-Type: text/html; charset=utf-8\r\n\r\n<!DOCTYPE html><title>Berlin</title>\r\n"
        expected += "--\(boundary)\r\nContent-Disposition: form-data; name=\"files\"; filename=\"footer.html\"\r\n"
        expected += "Content-Type: text/html; charset=utf-8\r\n\r\n<p><span class=\"pageNumber\"></span></p>\r\n"
        for field in fields {
            expected += "--\(boundary)\r\nContent-Disposition: form-data; name=\"\(field.name)\"\r\n\r\n\(field.value)\r\n"
        }
        expected += "--\(boundary)--\r\n"
        #expect(form == expected)
        // The page alone, as an Archives Visit's packet sends it.
        let alone = String(decoding: PDFService.form(html: html, boundary: boundary, fields: []), as: UTF8.self)
        #expect(alone == "--\(boundary)\r\nContent-Disposition: form-data; name=\"files\"; filename=\"index.html\"\r\n"
            + "Content-Type: text/html; charset=utf-8\r\n\r\n<!DOCTYPE html><title>Berlin</title>\r\n--\(boundary)--\r\n")
    }

    /// A collection's page (PLAN's S33e): the paper chosen, else Letter, in the kit's points, an inch's margin, its
    /// backgrounds, its tags and outline, and the app's title, which Gotenberg writes where the page's own would give
    /// the PDF another, as for a collection with no name; and the footer that numbers each page in the app's box.
    @Test func aCollectionsPageIsTheAppsInGotenbergsFields() throws {
        func fields(_ page: PDFService.CollectionPage) -> [String] { page.fields.map { "\($0.name)=\($0.value)" } }
        let common = ["marginTop=72pt", "marginBottom=72pt", "marginLeft=72pt", "marginRight=72pt", "printBackground=true",
                      "generateTaggedPdf=true", "generateDocumentOutline=true"]
        #expect(fields(PDFService.CollectionPage(paper: nil, savedName: "Berlin")) == ["paperWidth=612pt", "paperHeight=792pt"] + common)
        #expect(fields(PDFService.CollectionPage(paper: .letter, savedName: "Berlin")) == ["paperWidth=612pt", "paperHeight=792pt"] + common)
        #expect(fields(PDFService.CollectionPage(paper: .a4, savedName: "Berlin")) == ["paperWidth=595.28pt", "paperHeight=841.89pt"] + common)
        // The page's own title, the name as HTML reads it, titles the PDF where it is the app's title, emoji and all,
        // and a name of spaces around it too; a collection with no name has the app's written.
        for name in ["Café / Berlin — 東京 😀", "  Berlin\n"] {
            #expect(PDFService.CollectionPage(paper: nil, savedName: name).writtenTitle == nil, "\(name)")
        }
        for name in ["", "  \n "] {
            let page = PDFService.CollectionPage(paper: .a4, savedName: name)
            #expect(page.writtenTitle == "Untitled Collection")
            #expect(fields(page).last == #"metadata={"Title":"Untitled Collection"}"#)
        }
        // Chromium makes each run of spaces and controls within a title one space, but the line tabulation, where the
        // app keeps them, and trims nearly what the app trims, a no-break space, an ideographic one and a line
        // separator among it, but not a zero-width space, as measured on Gotenberg 8.40.0; within, a no-break space
        // it keeps.
        let pageTitle = PDFService.CollectionPage.pageTitle(of:)
        #expect(pageTitle(" \t Berlin  \r\n1961\u{0C} ") == "Berlin 1961")
        #expect(pageTitle("Berlin\u{01}\u{1F}\u{7F}1961") == "Berlin 1961" && pageTitle("Berlin\u{0B}1961") == "Berlin\u{0B}1961")
        #expect(pageTitle("\u{00A0}\u{0B}\u{85}\u{2028}Berlin\u{205F}\u{3000}") == "Berlin")
        #expect(pageTitle("Berlin\u{00A0}\u{00A0}1961\u{200B}") == "Berlin\u{00A0}\u{00A0}1961\u{200B}")
        // The app's title is written where Chromium's would be another and ExifTool writes it as it is; it is left as
        // Chromium gives it for a line break, another control, or a character beyond the first 65,536.
        for (name, written, field) in [
            ("Berlin  1961", "Berlin  1961", #"metadata={"Title":"Berlin  1961"}"#),
            ("\u{00A0}Berlin\t/ 東京 ", "Berlin\t/ 東京", #"metadata={"Title":"Berlin\t/ 東京"}"#),
            ("\u{200B}Berlin", "Berlin", #"metadata={"Title":"Berlin"}"#),
        ] {
            let page = PDFService.CollectionPage(paper: nil, savedName: name)
            #expect(page.writtenTitle == written, "\(name)")
            #expect(fields(page).last == field, "\(name)")
        }
        for name in ["\u{00A0}Berlin / 東京\u{3000}", "Berlin\u{0B}1961", "Berlin\n1961", "Berlin\r1961", "Berlin\u{01}1961",
                     "Berlin  😀"] {
            #expect(PDFService.CollectionPage(paper: nil, savedName: name).writtenTitle == nil, "\(name)")
        }
        let files = PDFService.CollectionPage(paper: nil, savedName: "Berlin").files
        #expect(files.map(\.name) == ["footer.html"] && files.first?.data == Data(PDFService.CollectionPage.footer.utf8))
        let footer = PDFService.CollectionPage.footer
        #expect(footer.contains("<span class=\"pageNumber\"></span>"))
        // `drawPageNumber`'s box, `CGRect(x: W / 2 - 20, y: M / 2 - 8, width: 40, height: 14)`, in its type.
        for rule in ["left: calc(50% - 20pt);", "bottom: 28pt;", "width: 40pt;", "height: 14pt;", "font: 10pt/10pt Helvetica",
                     "color: rgb(50%, 50%, 50%);", "-webkit-print-color-adjust: exact;"] {
            #expect(footer.contains(rule), "\(rule)")
        }
    }

    @Test func anAnswerIsWholeOnceItsLengthHasCome() throws {
        let head = "HTTP/1.1 200 OK\r\nContent-Type: application/pdf\r\ncontent-length: 8\r\nX-A: 1\r\nx-a: 2\r\n\r\n"
        var reader = HTTPAnswer.Reader(limit: 1_024)
        try reader.append(Array(head.utf8.prefix(20)))
        #expect(try reader.answer(ended: false) == nil)
        try reader.append(Array(head.utf8.dropFirst(20)) + Array("%PDF".utf8))
        #expect(try reader.answer(ended: false) == nil)
        try reader.append(Array("-1.4 and more".utf8))
        let answer = try #require(try reader.answer(ended: false))
        #expect(answer.status == 200 && answer.body == Data("%PDF-1.4".utf8))
        #expect(answer.headers["content-type"] == "application/pdf" && answer.headers["x-a"] == "1, 2")
    }

    @Test func aChunkedAnswerOrOneWithNoLengthIsWholeOnceTheConnectionCloses() throws {
        var chunked = HTTPAnswer.Reader(limit: 1_024)
        try chunked.append(Array("HTTP/1.1 503 Service Unavailable\r\nTransfer-Encoding: chunked\r\n\r\n4;ext=1\r\nTime\r\n4\r\nout.\r\n0\r\nX: y\r\n\r\n".utf8))
        #expect(try chunked.answer(ended: false) == nil)
        let answer = try #require(try chunked.answer(ended: true))
        #expect(answer.status == 503 && answer.body == Data("Timeout.".utf8))
        var open = HTTPAnswer.Reader(limit: 1_024)
        try open.append(Array("HTTP/1.0 200 OK\r\n\r\n{\"status\":\"up\"}".utf8))
        #expect(try open.answer(ended: false) == nil)
        #expect(try open.answer(ended: true)?.body == Data("{\"status\":\"up\"}".utf8))
    }

    @Test func anAnswerCutShortTooLargeOrNoHTTPIsRefused() throws {
        func refusal(_ text: String, limit: Int = 1_024) -> PDFServiceError? {
            var reader = HTTPAnswer.Reader(limit: limit)
            do {
                try reader.append(Array(text.utf8))
                _ = try reader.answer(ended: true)
                return nil
            } catch {
                return error as? PDFServiceError
            }
        }
        #expect(refusal("") == .badAnswer("it answered nothing"))
        #expect(refusal("HTTP/1.1 200 OK\r\nContent-Length: 5") == .badAnswer("its answer ended in its headers"))
        #expect(refusal("HTTP/1.1 200 OK\r\nContent-Length: 5\r\n\r\n%PDF") == .badAnswer("its answer ended after 4 of 5 bytes"))
        #expect(refusal("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n10\r\nshort") == .badAnswer("its chunked answer ended early"))
        #expect(refusal("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\nzz\r\n") == .badAnswer("its chunked answer was malformed"))
        // Lengths that would trap: a negative one, and a chunk's size at `Int.max`.
        #expect(refusal("HTTP/1.1 200 OK\r\nContent-Length: -1\r\n\r\n%PDF") == .badAnswer("its answer's length was -1"))
        #expect(refusal("HTTP/1.1 200 OK\r\nContent-Length: 4096\r\n\r\n%PDF") == .tooLarge(1_024))
        #expect(refusal("HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\n\r\n7FFFFFFFFFFFFFFF\r\nx") == .badAnswer("its chunked answer ended early"))
        #expect(refusal("SSH-2.0-OpenSSH_9.6\r\n\r\n") == .badAnswer("its answer was no HTTP: SSH-2.0-OpenSSH_9.6"))
        #expect(refusal("HTTP/1.1 200 OK\r\n\r\n" + String(repeating: "x", count: 2_000), limit: 1_024) == .tooLarge(1_024))
        var reader = HTTPAnswer.Reader(limit: 1_024)
        #expect(throws: PDFServiceError.tooLarge(1_024)) { try reader.append([UInt8](repeating: 0, count: 1_024 + 65_537)) }
    }

    /// Chromium's own status decides, whatever another module's; an answer that names none, its status.
    @Test func theHealthCheckIsChromiums() {
        func health(_ status: Int, _ body: String) -> (Bool, String) {
            let checked = PDFService.health(of: HTTPAnswer(status: status, headers: [:], body: Data(body.utf8)))
            return (checked.available, checked.reason)
        }
        #expect(health(200, #"{"status":"up","details":{"chromium":{"status":"up"},"libreoffice":{"status":"up"}}}"#) == (true, "its Chromium is up"))
        #expect(health(503, #"{"status":"down","details":{"chromium":{"status":"up"},"libreoffice":{"status":"down"}}}"#)
            == (true, "its Chromium is up"))
        #expect(health(503, #"{"status":"down","details":{"chromium":{"status":"down"}}}"#) == (false, "its Chromium is down"))
        #expect(health(200, "OK") == (true, "its health check answered 200"))
        #expect(health(404, "Not Found") == (false, "its health check answered 404"))
    }

    @Test func anErrorsWordsAreItsFirstLine() {
        #expect(PDFService.words(Data("  Invalid form data: 'paperWidth'\nmore\n".utf8)) == "Invalid form data: 'paperWidth'")
        #expect(PDFService.words(Data()) == "")
        #expect(PDFService.words(Data(String(repeating: "é", count: 400).utf8)) == String(repeating: "é", count: 300) + "…")
        #expect(PDFServiceError.refused(status: 400, detail: "Bad Request").description == "it answered 400: Bad Request")
        #expect(PDFServiceError.refused(status: 500, detail: "").description == "it answered 500")
        #expect(PDFServiceError.tooLarge(512 * 1_048_576).description == "its answer was larger than 512 MiB")
    }
}
