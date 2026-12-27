// PLAN's S18e done-when: each export byte for byte the kit's for the same collection. Over the kit's
// own index of the three fixture volumes, imported as an export, with their TEI mounted and a figure
// image beside one, collections made through the API with every kind of entry and every part of a
// composition are exported in each format and previewed, capped and whole, and each answer is held to
// the kit's: the file its exporter writes, `HTMLCollectionExporter`, `DocxCollectionExporter`,
// `BibTeXCollectionExporter` and `ZoteroCollectionExporter`, and the page its renderer builds for the
// preview, of the items its assembly resolves for the same collection over a data source the test
// makes as the app's resolver reads SwiftData: the user's research as their JSON export carries it,
// the index, each document parsed as the app parses one, and the figures' folder. The app code the
// routes mirror is held to its source by the second test.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import FRUSRichText
import FTS5Store
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionExportParityTests {
    static let kennedy = "frus1961-63v06"
    static let sahara = "frus1969-76ve09p1"
    static let nicaragua = "frus1894Nicaragua"

    /// A one-pixel PNG, as a figure image's file.
    static let png = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01,
                           0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
                           0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00, 0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00, 0x00, 0x00, 0x00, 0x49,
                           0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82])

    /// The browser app's requests: its origin, its token and JSON.
    struct Session {
        let client: any TestClientProtocol
        let token: String

        static func open(_ client: any TestClientProtocol) async throws -> Session {
            Session(client: client, token: try ServedFixture.decode(Me.self, try await client.execute(uri: "/api/v1/me", method: .get)).csrfToken)
        }

        func send(_ method: HTTPRequest.Method, _ path: String, _ body: String? = nil) async throws -> TestResponse {
            var headers: HTTPFields = [.origin: "http://localhost:8080", CSRFTokens.header: token]
            if body != nil { headers[.contentType] = "application/json" }
            let response = try await client.execute(uri: path, method: method, headers: headers, body: body.map { ByteBuffer(string: $0) })
            guard (200..<300).contains(response.status.code) else {
                throw APIParityError("\(method) \(path): \(response.status.code) \(String(buffer: response.body))")
            }
            return response
        }

        func json<T: Decodable>(_ type: T.Type, _ method: HTTPRequest.Method, _ path: String, _ body: [String: Any?]? = nil) async throws -> T {
            try ServedFixture.decode(type, try await send(method, path, try body.map(CollectionExportParityTests.json)))
        }

        func get(_ path: String) async throws -> TestResponse {
            let response = try await client.execute(uri: path, method: .get)
            guard response.status == .ok else { throw APIParityError("GET \(path): \(response.status.code) \(String(buffer: response.body))") }
            return response
        }

        /// The rendering version the reader's page names, which an excerpt or a highlight of it sends.
        func version(_ volume: String, _ document: String) async throws -> String {
            let page = try await get("/api/v1/volumes/\(volume)/documents/\(document)/html")
            return try #require(page.headers[ReaderRoutes.renderingVersionHeader])
        }
    }

    static func json(_ object: [String: Any?]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object.mapValues { $0 ?? NSNull() }), as: UTF8.self)
    }

    static func documents(_ volume: String, _ ids: [String]) -> [String: Any?] {
        ["documents": ids.map { ["volumeId": volume, "documentId": $0] }]
    }

    static func run(_ text: String, bold: Bool = false, italic: Bool = false, link: String? = nil) -> [String: Any?] {
        ["text": text, "bold": bold, "italic": italic, "underline": false, "colorHex": nil, "linkURL": link]
    }

    @Test func eachExportAndThePreviewAreTheKitsByteForByte() async throws {
        try await ServedFixture.run { client, files in
            let session = try await Session.open(client)
            // A figure image of Sahara's d87, as FRUS Explorer keeps one beside its volume.
            let figures = files.volumesDirectory.appendingPathComponent("\(Self.sahara).figures", isDirectory: true)
            try FileManager.default.createDirectory(at: figures, withIntermediateDirectories: true)
            try Self.png.write(to: figures.appendingPathComponent("genassemblybldg.png"))

            // The research the collections draw on: a project worked in, a search run under it, a tag on
            // a document and on a note, a highlight and a summary of the reader's own.
            let project = try await session.json(Project.self, .post, "/api/v1/me/projects",
                                                 ["name": "Kennedy and Khrushchev", "researchQuestion": "How did the letters begin?"])
            _ = try await session.send(.post, "/api/v1/me/history/searches", #"{"search": "keywords=Khrushchev", "anchor": null}"#)
            let tag = try await session.json(UserTag.self, .post, "/api/v1/me/tags", ["name": "Letters"])
            _ = try await session.send(.put, "/api/v1/me/volumes/\(Self.kennedy)/documents/d1/tags", try Self.json(["tagIds": [tag.id]]))
            _ = try await session.send(.post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d2/notes", try Self.json([
                "bodyText": "Read beside the first letter.", "runs": nil, "userTagIds": [tag.id], "projectIds": [], "selectedSummaryIds": [],
            ]))
            let v1 = try await session.version(Self.kennedy, "d1")
            _ = try await session.send(.post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d1/highlights", try Self.json([
                "startOffset": 12, "endOffset": 60, "colorTag": "green", "renderingVersion": v1,
            ]))
            _ = try await session.send(.post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d3/summaries",
                                       try Self.json(["responseText": "An older summary of the answer."]))
            // A second apart at least, since the JSON export the reference reads writes its times to the second.
            try await Task.sleep(for: .milliseconds(1_100))
            _ = try await session.send(.post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d3/summaries",
                                       try Self.json(["responseText": "Khrushchev answers the President."]))

            // Every part of a composition: the title page, the introduction, the colophon, the project and
            // the method appendix; sections two deep; documents of three volumes, one at the index's depth,
            // two with their See also lines, one with a headnote, one with its figure; a note block; an
            // excerpt; and the nine apparatus blocks.
            let base = "/api/v1/me/collections"
            let rich = try await session.json(CollectionDetail.self, .post, base, ["name": "Letters, every part"])
            let path = "\(base)/\(rich.id)"
            _ = try await session.send(.patch, path, try Self.json([
                "subtitle": "A reader", "authorLine": "A. Historian", "includeColophon": true, "includeProjectProvenance": true,
                "includeMethodAppendix": true, "applyHighlights": true, "includeSourceNote": true, "tocStyle": "headerAndDateline",
                "introductionText": "An introduction, in part bold.", "introductionRuns": [Self.run("An introduction, "), Self.run("in part bold.", bold: true)],
            ]))
            let heading = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["kind": "heading"])
            _ = try await session.send(.patch, "\(path)/entries/\(heading.entryIds[0])", try Self.json(["text": "The first letters"]))
            let letters = try await session.json(CollectionEdit.self, .post, "\(path)/documents", Self.documents(Self.kennedy, ["d1", "d2", "d3", "d4"]))
            let prose = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["kind": "prose"])
            _ = try await session.send(.patch, "\(path)/entries/\(prose.entryIds[0])", try Self.json([
                "text": "Read these together. See the volume online.",
                "runs": [Self.run("Read these "), Self.run("together", italic: true), Self.run(". See the "),
                         Self.run("volume online", link: "https://history.state.gov/historicaldocuments/frus1961-63v06"), Self.run(".")],
            ]))
            let v2 = try await session.version(Self.kennedy, "d2")
            let excerpt = try await session.json(CollectionEdit.self, .post, "\(path)/excerpts", [
                "volumeId": Self.kennedy, "documentId": "d2", "startOffset": 200, "endOffset": 340, "renderingVersion": v2,
            ])
            let frozen = excerpt.collection.entries.last?.text ?? ""
            let later = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["kind": "heading"])
            _ = try await session.send(.patch, "\(path)/entries/\(later.entryIds[0])", try Self.json(["text": "Elsewhere"]))
            _ = try await session.send(.post, "\(path)/entries/\(later.entryIds[0])/indent")
            let elsewhere = try await session.json(CollectionEdit.self, .post, "\(path)/documents",
                                                   ["documents": [["volumeId": Self.sahara, "documentId": "d87"], ["volumeId": Self.nicaragua, "documentId": "d1"]]])
            // The nine blocks the Add menu offers since S33b, each at its usual place.
            for type in CollectionGeneratedBlockType.allCases {
                _ = try await session.json(CollectionEdit.self, .post, "\(path)/blocks", ["generatedBlockType": type.rawValue])
            }
            for (entry, change) in [(letters.entryIds[1], ["includeRelatedDocuments": true]), (letters.entryIds[3], ["includeRelatedDocuments": true]),
                                    (letters.entryIds[2], ["includeHeadnote": true]), (elsewhere.entryIds[1], ["bodyDepthOverride": "index"])] {
                _ = try await session.send(.patch, "\(path)/entries/\(entry)", try Self.json(change))
            }

            // A collection as it is made, two letters and nothing else; one past the preview's cap, with a
            // bibliography; and one of a volume the folder lacks.
            let plain = try await session.json(CollectionDetail.self, .post, base, ["name": "Two letters"])
            _ = try await session.send(.post, "\(base)/\(plain.id)/documents", try Self.json(Self.documents(Self.kennedy, ["d1", "d2"])))
            // Two letters with the page's two choices (L48, PLAN's S33e): a new page for each, and Word's page numbers.
            let paged = try await session.json(CollectionDetail.self, .post, base, ["name": "Two letters, paged"])
            _ = try await session.send(.post, "\(base)/\(paged.id)/documents", try Self.json(Self.documents(Self.kennedy, ["d1", "d2"])))
            _ = try await session.send(.patch, "\(base)/\(paged.id)", try Self.json(["documentBreak": "newPage", "pageNumbersInWord": true]))
            let many = try await session.json(CollectionDetail.self, .post, base, ["name": "Twenty-two letters"])
            _ = try await session.send(.post, "\(base)/\(many.id)/documents", try Self.json(Self.documents(Self.kennedy, (1...22).map { "d\($0)" })))
            _ = try await session.send(.post, "\(base)/\(many.id)/blocks", try Self.json(["generatedBlockType": "bibliography"]))
            let away = try await session.json(CollectionDetail.self, .post, base, ["name": "A volume away"])
            let awayDetail = try await session.json(CollectionEdit.self, .post, "\(base)/\(away.id)/documents",
                                                    ["documents": [["volumeId": "frus1961-63v05", "documentId": "d1"], ["volumeId": Self.kennedy, "documentId": "d5"]]])
            #expect(awayDetail.collection.volumesNotHeld == ["frus1961-63v05"])

            // A collection of passages (L46, L70, L113), Highlights in body on: the first letter's chosen highlight of its two,
            // cut with the sign where its text is left out; the second letter, with no highlight, its heading and dateline
            // alone; the third's two highlights, none chosen, so both; a section at the full text; and the Note on the Text,
            // which says what the collection gives. And its file as received with a passage of words the third letter does
            // not hold, which is left out, and which the Note counts.
            let passages = try await session.json(CollectionDetail.self, .post, base, ["name": "Letters, in passages"])
            let passagesPath = "\(base)/\(passages.id)"
            _ = try await session.send(.patch, passagesPath, try Self.json(["defaultBodyDepth": "selectedPassages", "applyHighlights": true]))
            let chosen = try await session.json(CollectionEdit.self, .post, "\(passagesPath)/documents", Self.documents(Self.kennedy, ["d1", "d2", "d3"]))
            let blue = try await session.json(Highlight.self, .post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d1/highlights", [
                "startOffset": 300, "endOffset": 380, "colorTag": "blue", "renderingVersion": v1,
            ])
            _ = try await session.send(.patch, "\(passagesPath)/entries/\(chosen.entryIds[0])",
                                       try Self.json(["highlight": ["id": blue.id, "included": false]]))
            let v3 = try await session.version(Self.kennedy, "d3")
            for (start, end, colour) in [(200, 270, "pink"), (400, 470, "yellow")] {
                _ = try await session.send(.post, "/api/v1/me/volumes/\(Self.kennedy)/documents/d3/highlights", try Self.json([
                    "startOffset": start, "endOffset": end, "colorTag": colour, "renderingVersion": v3,
                ]))
            }
            let inFull = try await session.json(CollectionEdit.self, .post, "\(passagesPath)/blocks", ["kind": "heading"])
            _ = try await session.send(.patch, "\(passagesPath)/entries/\(inFull.entryIds[0])", try Self.json(["text": "In full", "bodyDepthOverride": "full"]))
            _ = try await session.send(.post, "\(passagesPath)/documents", try Self.json(Self.documents(Self.kennedy, ["d4"])))
            _ = try await session.send(.post, "\(passagesPath)/blocks", try Self.json(["generatedBlockType": "noteOnTheText"]))
            var sent = try NativeCollectionSerializer.decode(Data(buffer: try await session.send(.post, "\(passagesPath)/export",
                                                                                                    try Self.json(["format": "fruscollection"])).body))
            let third = try #require(sent.entries.firstIndex { $0.kind == "document" && $0.documentId == "d3" })
            #expect(sent.entries[third].passages?.map(\.colorTag) == ["pink", "yellow"])
            sent.entries[third].passages?.append(.init(text: "Words the third letter has never held, in any of its versions."))
            sent.name = "Letters, in passages, as received"
            let received = try ServedFixture.decode(CollectionDetail.self, try await session.send(
                .post, "\(base)/import", String(decoding: try NativeCollectionSerializer.encode(sent), as: UTF8.self)))

            // The quotation frozen from d2's page is found in the index's d2.
            let check = try ServedFixture.decode(ExcerptCheck.self, try await session.get("\(path)/excerpt-check"))
            #expect(check.summary == nil && check.verified == 1 && !check.hasFailures, "\(frozen): \(check)")

            let active = try ServedFixture.decode(ProjectList.self, try await session.get("/api/v1/me/projects")).activeProjectId
            #expect(active == project.id)
            let kit = try await KitReference(files: files, session: session, activeProject: active)
            for collection in [rich.id, plain.id, paged.id, many.id, away.id, passages.id, received.id] {
                // The native file is CollectionFileParityTests'; the PDF is Chromium's print of the HTML page
                // held here, which this server, with no PDF service, does not export (PDFExportTests).
                for format in CollectionExportFormat.allCases where format != .fruscollection && format != .pdf {
                    try await Self.sameDay { day in
                        let served = Data(buffer: try await session.send(.post, "\(base)/\(collection)/export",
                                                                         try Self.json(["format": format.rawValue, "timeZone": "UTC"])).body)
                        let theirs = try await kit.export(collection, format, on: day)
                        #expect(served == theirs, "\(collection) as \(format.rawValue): \(served.count) bytes, the kit's \(theirs.count)")
                        if format == .html, collection == rich.id {
                            let page = String(decoding: served, as: UTF8.self)
                            // Since S33b the four blocks 1.0 lacked, the Note on the Text among them, which has something
                            // to say of a document given at the index's depth and of d3's headnote; and the line of coverage
                            // under a block's title, since the volume of 1894 gives no block its people.
                            for part in ["See also", "data:image/png;base64,", "Compiled with FRUS Explorer", "Method appendix: the search log",
                                         "Kennedy and Khrushchev", "excerpt-block", "generated-thematicIndex", "<strong>in part bold.</strong>",
                                         "Khrushchev answers the President.", "<mark class=", "generated-documentsCited",
                                         "generated-abbreviations", "generated-archivalFilesCited", "generated-noteOnTheText",
                                         "The editors tagged people in "] {
                                #expect(page.contains(part), "the rich collection's page holds \(part)")
                            }
                        }
                        if format == .html, collection == passages.id || collection == received.id {
                            let page = String(decoding: served, as: UTF8.self)
                            // The sign where words are left out, the passages in their colours, and the Note's sentences: the
                            // first and third letters in passages, the second with its citation alone, and, as received, the
                            // passage left out.
                            let note = collection == passages.id
                                ? "Documents 1 and 3 are given in selected passages"
                                : "One passage chosen in document 3 is left out"
                            for part in ["Left out of this collection.", "<mark class=", "generated-noteOnTheText",
                                         "Document 2 has no passage to print", note] {
                                #expect(page.contains(part), "\(collection == passages.id ? "the collection of passages" : "as received")'s page holds \(part)")
                            }
                        }
                        if format == .docx, collection == rich.id {
                            #expect(served.range(of: Data("word/media/figure1.png".utf8)) != nil, "d87's figure, embedded")
                        }
                    }
                }
                // What the export sheet says each format prints (L35, PLAN's S38a): the kit's sentence over the app's count.
                let said = try ServedFixture.decode(CollectionExportRoutes.Sentences.self, try await session.get("\(base)/\(collection)/export-sentences"))
                let theirs = try await kit.sentences(collection)
                #expect(said.formats == theirs, "what \(collection)'s exports print: \(said.formats)")
                for renderAll in [false, true] {
                    try await Self.sameDay { day in
                        let served = String(buffer: try await session.get("\(base)/\(collection)/preview?renderAll=\(renderAll)&timeZone=UTC").body)
                        let theirs = try await kit.preview(collection, renderAll: renderAll, on: day)
                        // The server's one addition (PLAN's S33g), its links' script, taken out at its place.
                        #expect(Self.withoutTheLinksScript(served) == theirs, "\(collection)'s preview, renderAll \(renderAll)")
                    }
                }
            }
            // The Word file on the paper the request names, as the app's sheet hands the device's to Word's exporter (L48).
            for paper in CollectionPaperSize.allCases {
                try await Self.sameDay { day in
                    let served = Data(buffer: try await session.send(.post, "\(base)/\(paged.id)/export", try Self.json([
                        "format": "docx", "timeZone": "UTC", "paperSize": paper.rawValue,
                    ])).body)
                    let theirs = try await kit.export(paged.id, .docx, on: day, paperSize: paper)
                    #expect(served == theirs, "\(paged.id) as Word on \(paper.rawValue): \(served.count) bytes, the kit's \(theirs.count)")
                }
            }
            let capped = String(buffer: try await session.get("\(base)/\(many.id)/preview").body)
            #expect(capped.components(separatedBy: "<section id=\"doc-").count - 1 == 20)
            #expect(String(buffer: try await session.get("\(base)/\(away.id)/preview").body).contains("Volume not on this server — citation only"))
        }
    }

    /// The served preview with the server's one addition taken out (PLAN's S33g): the links' script, which stands at the
    /// end of the page's head, just before its `</head>`; nil, so that no page compares equal, where it does not stand
    /// there.
    static func withoutTheLinksScript(_ served: String) -> String? {
        let page = Array(served.utf8), script = Array(CollectionPreviewLinks.element.utf8), close = Array("</head>".utf8)
        guard page.count >= close.count, let end = (0...(page.count - close.count)).first(where: {
            page[$0..<($0 + close.count)].elementsEqual(close)
        }), end >= script.count, page[(end - script.count)..<end].elementsEqual(script) else { return nil }
        return String(decoding: page[..<(end - script.count)] + page[end...], as: UTF8.self)
    }

    /// The quotation check's summary names the volumes it couldn't look in as ones this server has not indexed, where the
    /// kit's are ones its reader has not downloaded: for one quotation, for several, and never the kit's words.
    @Test func theQuotationChecksSummaryIsInAServersWords() {
        func summaries(_ texts: [String]) -> (kit: String?, server: String?) {
            let kit = ExcerptVerificationReport(outcomes: Dictionary(uniqueKeysWithValues: texts.map {
                (ExcerptVerifier.Request(volumeId: "frus1861", documentId: "d1", text: $0), .documentNotIndexed)
            })).summary
            return (kit, kit.map(CollectionExportRoutes.inServersWords))
        }
        let one = summaries(["The Trent was stopped."])
        #expect(one.kit == "1 could not be checked — its volume is not downloaded.")
        #expect(one.server == "1 could not be checked — this server has not indexed its volume.")
        let two = summaries(["The Trent was stopped.", "The envoys were taken off."])
        #expect(two.kit == "2 could not be checked — their volumes are not downloaded.")
        #expect(two.server == "2 could not be checked — this server has not indexed their volumes.")
    }

    /// The preview's links (PLAN's S33g) lead where the app's preview leads them: the app's navigation policy, which the
    /// server's script mirrors, an http, https or mailto address opening outside and an anchor followed in place; and the
    /// preview's policy runs that script alone, by the SHA-256 of its text. The served page holds the script at its place,
    /// with these bytes, and the policy, by CollectionPreviewLinksTests; what it does in a browser is
    /// web/e2e/collection-preview-links.spec.ts'.
    @Test func thePreviewsLinksAreTheApps() throws {
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionPreviewView.swift"), holds: [
            // decidePolicyFor: an activated http, https or mailto link opens outside, cancelled in the view; the rest, an
            // anchor on the page among them, the view follows.
            #"if navigationAction.navigationType == .linkActivated, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" || scheme == "mailto" { Self.openExternally(url) return .cancel } return .allow"#,
            // createWebViewWith: a link for a window of its own opens outside, and no window is made.
            #"if let url = navigationAction.request.url, let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" { Self.openExternally(url) } return nil"#,
        ], file: "CollectionPreviewView.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionPreviewLinks.swift"), holds: [
            // An address written with http, https or mailto, read as the web reads a note's link (RichTextRuns.isFollowable);
            // one of any other kind, or of none, never followed.
            "try { address = /^(https?|mailto):/i.test(href) ? new URL(href) : null; } catch (_) { address = null; } if (!address) { event.preventDefault(); return; }",
            // The address outside, in a tab of its own; the anchor, in place.
            "if (address) { window.open(address.href, '_blank', 'noopener,noreferrer'); } else { window.location.replace(href); }",
        ], file: "CollectionPreviewLinks.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSRichText/RichTextRun.swift"), holds: [
            #"guard let colon = url.firstIndex(of: ":") else { return false } return ["http", "https", "mailto"].contains(url[..<colon].lowercased())"#,
        ], file: "RichTextRun.swift")

        // The policy runs the script alone, by the SHA-256 of its text, the whole of its element's content. This restates
        // `policySource` with another digest's code; that a browser runs the script under the policy is the Playwright
        // test's, where a refused script is a console error, which fails it.
        #expect(CollectionPreviewLinks.element == "<script>\(CollectionPreviewLinks.source)</script>\n")
        let hex = Array(ParityFormat.Digest.sha256(CollectionPreviewLinks.source))
        let digest = Data(stride(from: 0, to: hex.count, by: 2).map { UInt8(String(hex[$0...($0 + 1)]), radix: 16)! })
        let scripts = CollectionExportRoutes.previewPolicy.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { $0.hasPrefix("script-src") }
        #expect(scripts == ["script-src 'sha256-\(digest.base64EncodedString())'"])
    }

    /// The app's words the preview and the export sheet take, each where the app's source writes it
    /// under its key and in copy.ts's block; and each line of app code the routes and the browser app
    /// mirror, where the app's source writes it and where the web's does.
    @Test func theAppsPreviewAndExportSheetAreTheWebs() throws {
        let raw = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let blocks = try Dictionary(uniqueKeysWithValues: ["collectionEditor", "collectionPreview", "collectionExport"].map {
            ($0, try NoteViewParityTests.block($0, of: raw))
        })
        let preview = try CollectionParityTests.app("Collections/CollectionPreviewView.swift")
        let sheet = try CollectionParityTests.app("Collections/CollectionExportSheet.swift")
        let formats = try CollectionParityTests.app("Collections/CollectionExporter+App.swift")
        let editor = try CollectionParityTests.app("Collections/CollectionEditorView.swift")
        let kitExporter = try CollectionParityTests.kit("FRUSCoreKit/Collections/CollectionExporter.swift")
        let words: [(source: String, file: String, key: String, value: String, block: String, web: String)] = [
            (editor, "CollectionEditorView", "collection.editor.actions.export", "Export…", "collectionEditor", "export: 'Export…'"),
            (editor, "CollectionEditorView", "collection.editor.pane.picker", "View", "collectionEditor", "pane: 'View'"),
            (editor, "CollectionEditorView", "collection.editor.pane.outline", "Outline", "collectionEditor", "outline: 'Outline'"),
            (editor, "CollectionEditorView", "collection.editor.pane.preview", "Preview", "collectionEditor", "preview: 'Preview'"),
            (preview, "CollectionPreviewView", "collection.preview.loading", "Building preview…", "collectionPreview", "loading: 'Building preview…'"),
            (preview, "CollectionPreviewView", "collection.preview.error.title", "Preview Unavailable", "collectionPreview",
             "unavailable: 'Preview Unavailable'"),
            (preview, "CollectionPreviewView", "collection.preview.renderAll", "Render All", "collectionPreview", "renderAll: 'Render All'"),
            (preview, "CollectionPreviewView", "collection.preview.fidelityNote", "Preview of the HTML export — PDF and Word pagination will differ",
             "collectionPreview", "fidelityNote: 'Preview of the HTML export — PDF and Word pagination will differ'"),
            (sheet, "CollectionExportSheet", "export.nav.title", "Export collection", "collectionExport", "title: 'Export collection'"),
            (sheet, "CollectionExportSheet", "export.close", "Close", "collectionExport", "close: 'Close'"),
            (sheet, "CollectionExportSheet", "export.progress.label", "Exporting…", "collectionExport", "exporting: 'Exporting…'"),
            (sheet, "CollectionExportSheet", "export.mac.success.title", "Export Complete", "collectionExport", "complete: 'Export Complete'"),
            // The paper under the PDF's and Word's cards (L48, PLAN's S33e): `CollectionPaperSizeMemory`'s control and its
            // first choice, and the kit's names and dimensions for the two papers.
            (sheet, "CollectionExportSheet", "export.paper.label", "Paper size", "collectionExport", "paperSize: 'Paper size'"),
            (sheet, "CollectionExportSheet", "export.paper.notChosen", "Not chosen", "collectionExport", "paperNotChosen: 'Not chosen'"),
            (kitExporter, "CollectionPaperSize", "export.paper.letter", "Letter", "collectionExport", "letter: { name: 'Letter', dimensions: '8.5 × 11 in' }"),
            (kitExporter, "CollectionPaperSize", "export.paper.letter.dimensions", "8.5 × 11 in", "collectionExport",
             "letter: { name: 'Letter', dimensions: '8.5 × 11 in' }"),
            (kitExporter, "CollectionPaperSize", "export.paper.a4", "A4", "collectionExport", "a4: { name: 'A4', dimensions: '210 × 297 mm' }"),
            (kitExporter, "CollectionPaperSize", "export.paper.a4.dimensions", "210 × 297 mm", "collectionExport",
             "a4: { name: 'A4', dimensions: '210 × 297 mm' }"),
            (formats, "CollectionExporter+App", "export.grid.pdf.caption", "Formatted reader", "collectionExport",
             "pdf: { label: 'PDF', caption: 'Formatted reader' }"),
            (formats, "CollectionExporter+App", "export.grid.html.caption.v2", "Web page", "collectionExport", "html: { label: 'HTML', caption: 'Web page' }"),
            (formats, "CollectionExporter+App", "export.grid.docx.title", "Word", "collectionExport", "docx: { label: 'Word', caption: 'Editable .docx' }"),
            (formats, "CollectionExporter+App", "export.grid.docx.caption", "Editable .docx", "collectionExport",
             "docx: { label: 'Word', caption: 'Editable .docx' }"),
            (formats, "CollectionExporter+App", "export.grid.bibtex.caption", "Reference manager", "collectionExport",
             "bibtex: { label: 'BibTeX', caption: 'Reference manager' }"),
            (formats, "CollectionExporter+App", "export.grid.ris.title", "RIS", "collectionExport",
             "zoteroJSON: { label: 'RIS', caption: 'Zotero / EndNote' }"),
            (formats, "CollectionExporter+App", "export.grid.ris.caption", "Zotero / EndNote", "collectionExport",
             "zoteroJSON: { label: 'RIS', caption: 'Zotero / EndNote' }"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.source, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(blocks[word.block]?.contains(word.web) == true, "copy.ts's \(word.block) block holds \(word.web)")
        }
        // The line under the paper, the app's words, which say where the choice is kept: on the device in the app, in this
        // browser on the web (PLAN's rule 5).
        let captions: [(key: String, value: String, web: String)] = [
            ("export.paper.caption.notChosen.word",
             "Until you choose, the Word file names no paper size, so Word or Pages uses its own. Your choice is kept on this device, for every collection.",
             "paperCaptionNotChosenWord"),
            ("export.paper.caption.notChosen.pdf",
             "Until you choose, the PDF prints on Letter. Your choice is kept on this device, for every collection.", "paperCaptionNotChosenPdf"),
            ("export.paper.caption.chosen", "Kept on this device, for every collection’s PDF and Word file.", "paperCaptionChosen"),
        ]
        for caption in captions {
            #expect(NoteViewParityTests.writes(sheet, caption.key, caption.value), "CollectionExportSheet writes \(caption.key) as \(caption.value)")
            let browser = caption.value.replacingOccurrences(of: "kept on this device", with: "kept in this browser")
                .replacingOccurrences(of: "Kept on this device", with: "Kept in this browser")
            #expect(browser != caption.value && blocks["collectionExport"]?.contains("\(caption.web): '\(browser)'") == true,
                    "copy.ts's collectionExport block holds \(caption.web): '\(browser)'")
        }
        // The words with a count or a name in them, as the app formats them and copy.ts's functions say them.
        let counted: [(source: String, line: String, block: String, web: String)] = [
            // The preview's bar past its cap, which Copy-6m (FRUS-Explorer#2202) moved into the kit; the browser shows it
            // by its Render All, over a count a smart collection's search answers.
            (try SearchSetParityTests.kit("FRUSCoreKit/Collections/CollectionScreenCopy.swift"),
             #"String(format: String(localized: "collection.preview.capNotice %1$@ %2$@", defaultValue: "Showing the first %1$@ of %2$@ documents"), cap.formatted(.number.locale(locale)), total.formatted(.number.locale(locale)))"#,
             "collectionPreview",
             "capNotice: (shown: number, total: number) => `Showing the first ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} documents`"),
            (sheet, #"String(format: String(localized: "export.button.format %@", defaultValue: "Export %@"), selectedFormat.gridLabel)"#,
             "collectionExport", "exportFormat: (format: string) => `Export ${format}`"),
        ]
        for format in counted {
            #expect(format.source.contains(NoteViewParityTests.flattened(format.line)), "the app holds \(format.line)")
            #expect(blocks[format.block]?.contains(format.web) == true, "copy.ts's \(format.block) block holds \(format.web)")
        }
        // The bar over volumes the server cannot open is the kit's sentence, which the server sends in its words: a
        // server downloads no volume (PLAN's rule 5, listed for FRUS-Explorer#2197). The app's view shows it from the
        // kit, and its count and one/many are the kit's.
        NoteViewParityTests.expect(preview, holds: ["Label(CollectionScreenCopy.previewMissingVolumes(count), systemImage: \"arrow.down.circle\")",
                                                    "Text(CollectionScreenCopy.previewCapNotice(cap, of: totalDocumentCount))"],
                                   file: "CollectionPreviewView.swift")
        #expect(CollectionWords.missingVolumes(1) == "1 volume not on this server")
        #expect(CollectionWords.missingVolumes(1_204) == "1,204 volumes not on this server")
        #expect(blocks["collectionPreview"]?.contains("missingVolumes:") == false, "copy.ts no longer words the bar")
        // The grid's labels the app writes as they are, and its order, PDF first, which the web's grid offers
        // while the server's PDF service answers (S25a); the format the app's sheet opens on for a collection not
        // exported on the device, PDF, the grid's first, as the web's opens on its grid's first; and the PDF's
        // name, the collection's with `.pdf`, on Letter with one-inch margins where no paper is chosen.
        NoteViewParityTests.expect(formats, holds: [
            #"case .pdf: return "PDF""#, #"case .html: return "HTML""#, #"case .bibtex: return "BibTeX""#,
            "let ordered: [ExportFormat] = [.pdf, .html, .docx, .bibtex, .zoteroJSON, .fruscollection]",
        ], file: "CollectionExporter+App.swift")
        NoteViewParityTests.expect(sheet, holds: [
            "guard let format = stored.flatMap(ExportFormat.init(rawValue:)), offered.contains(format) else { return .pdf }",
        ], file: "CollectionExportSheet.swift")
        // The sheet opens on the format the collection last exported as on the device since L35 (FRUS-Explorer#2049), which
        // the web's opens on in this browser since S33f, under the app's key; a format not offered now opens on the grid's
        // first; and only a file the sheet's Export made is kept.
        NoteViewParityTests.expect(sheet, holds: [
            "_selectedFormat = State(initialValue: CollectionExportFormatMemory.format(for: collection.id, offered: ExportFormat.gridFormats(smartCollection: collection.savedSearchId != nil)))",
            #"static let defaultsKey = "frus.collections.exportFormatById""#,
            "let stored = (defaults.dictionary(forKey: defaultsKey) as? [String: String])?[collectionId.uuidString]",
            "formats[collectionId.uuidString] = format.rawValue",
            "if exportError == nil, exportedURL != nil { CollectionExportFormatMemory.remember(selectedFormat, for: collection.id) }",
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(sheet, gone: ["@State private var selectedFormat: ExportFormat = .pdf"], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/exportRules.ts"), holds: [
            "export const exportFormatKey = 'frus.collections.exportFormatById';",
            "const stored = storedFormats()[collectionId.toUpperCase()]; return offered.find((format) => format === stored) ?? offered[0]!;",
            // Under that key in one's own space, and a key of its own in each team's (S39a), which the app has none of.
            "const formatsKey = spaceKey(exportFormatKey);",
            "window.localStorage.setItem(formatsKey, JSON.stringify({ ...storedFormats(), [collectionId.toUpperCase()]: format }));",
        ], file: "exportRules.ts")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/CollectionExportSheet.tsx"), holds: [
            "const format = chosen !== null && formats.includes(chosen) ? chosen : rememberedFormat(detail.id, formats);",
            "const file = await exportCollection(client, detail.id, format, { includeNotes, paperSize: paper }); saveFile(file.blob, file.name); setSaved(file.name);",
            "rememberFormat(detail.id, format);",
        ], file: "CollectionExportSheet.tsx")
        // L35's sheet also says what the export prints, from what it counts as it opens, and what the device lacks before
        // Export. The web's says so since PLAN's S38a (FRUS-Explorer#2273): the server counts and says the kit's sentence for
        // each format, with what it lacks, in `theServersMirrorsAreTheApps`, and the sheet says the chosen format's, or why
        // it couldn't be counted, then what the server lacks. The app draws a spinner until it has counted, where the web
        // says that it's counting, for a reader who hears the page; and the app's sentence promises the word cloud its
        // export draws, where the web's has a note of its own under the formats that would draw one.
        NoteViewParityTests.expect(sheet, holds: [
            "if let tallyFailure { return tallyFailure } return tally.map { CollectionExportSentence.text(for: $0, format: selectedFormat, drawsWordCloud: selectedFormat.exportOptions(for: collection).includeWordCloud) }",
            "tally.flatMap { CollectionExportSentence.deviceLacks($0, format: selectedFormat, availability: .forExport) }",
            #"if let sentence { Text(sentence) .font(.callout) .fixedSize(horizontal: false, vertical: true) .accessibilityIdentifier("collection.export.sentence") } else { ProgressView()"#,
            "if let deviceLacks { Label { Text(deviceLacks) .font(.callout) .fixedSize(horizontal: false, vertical: true) } icon: {",
            #"Image(systemName: "exclamationmark.triangle.fill") .foregroundStyle(FRUSTheme.warningText)"#,
            ".task { await countWhatWillPrint() }",
            "} catch is CancellationError { return } catch { tallyFailure = error.localizedDescription }",
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/CollectionExportSheet.tsx"), holds: [
            "const sentences = useQuery(exportSentencesQuery(detail.id));",
            "const prints = sentences.data?.formats.find((each) => each.format === format);",
            "{sentences.isPending ? words.counting : (prints?.sentence ?? (sentences.error ? errorMessage(sentences.error) : ''))}",
            #"{prints?.lacks && (<p className="export-lacks"> <span aria-hidden="true">⚠︎ </span> {prints.lacks} </p>)}"#,
            #"{detail.includeWordCloud && drawsWordCloud(format) && <p className="note">{words.noWordCloud}</p>}"#,
        ], file: "collections/CollectionExportSheet.tsx")
        // Counted each time the sheet opens, as the app's counts in its `task`, and never kept from one opening to the next.
        NoteViewParityTests.expect(try CollectionParityTests.web("api/collections.ts"), holds: [
            "queryKey: ['collectionExportSentences', keyOf(id)], queryFn: async ({ signal }) => { await whenAnswered(id); return getJSON<ExportSentences>(`${base}/${segment(id)}/export-sentences`, undefined, signal); }, staleTime: 0, gcTime: 0, retry: false,",
            "export const drawsWordCloud = (format: ExportFormat): boolean => format === 'pdf' || format === 'html' || format === 'docx';",
        ], file: "api/collections.ts")
        #expect(try CollectionParityTests.server("web/src/styles/app.css").contains(".export-lacks > span { color: var(--warning); }"))
        let pdf = try CollectionParityTests.app("Collections/PDFCollectionExporter.swift")
        NoteViewParityTests.expect(pdf, holds: [
            #"let url = CollectionExportNaming.temporaryFileURL(savedName: metadata.name, suffix: ".pdf")"#,
            "let margin: CGFloat = 72", "page = PageGeometry(paper: options.paperSize ?? .letter)",
        ], file: "PDFCollectionExporter.swift")
        // The page is the device's paper, Letter or A4, since L48, which the web takes from the browser since S33e
        // (`PDFService.CollectionPage`); tagged and titled since L60, with an outline since #2108; and numbered at the foot
        // of each page, in the box `drawPageNumber` draws its number in, which the footer Gotenberg prints draws it in.
        NoteViewParityTests.expect(pdf, holds: [
            "init(paper: CollectionPaperSize) { width = CGFloat(paper.widthInPoints) height = CGFloat(paper.heightInPoints) }",
            "let info = [kCGPDFContextTitle: CollectionExportNaming.title(savedName: collection.name)] as CFDictionary",
            "private func drawPageNumber(ctx: CGContext, number: Int) { let W = page.width, M = page.margin",
            #"draw(NSAttributedString(string: "\(number)", attributes: makeAttrs(fontSize: 10, bold: false, gray: 0.5)), in: ctx, rect: CGRect(x: W / 2 - 20, y: M / 2 - 8, width: 40, height: 14))"#,
        ], file: "PDFCollectionExporter.swift")
        NoteViewParityTests.expect(pdf, gone: [
            "private static let pageWidth: CGFloat = 612 private static let pageHeight: CGFloat = 792 private static let margin: CGFloat = 72",
        ], file: "PDFCollectionExporter.swift")
        #expect(CollectionPaperSize.letter.widthInPoints == 612 && CollectionPaperSize.letter.heightInPoints == 792)
        #expect(CollectionPaperSize.a4.widthInPoints == 595.28 && CollectionPaperSize.a4.heightInPoints == 841.89)
        NoteViewParityTests.expect(try CollectionParityTests.web("api/collections.ts"), holds: [
            "export const exportFormats = ['pdf', 'html', 'docx', 'bibtex', 'zoteroJSON', 'fruscollection'] as const;",
            "export const previewDocumentCap = 20;",
        ], file: "api/collections.ts")
        // The paper (L48, PLAN's S33e): one choice for every collection, kept where the app keeps it on the device and the
        // web in the browser, under the same key; none kept until a choice is made, and Not chosen forgetting it; shown
        // under the PDF's and Word's cards alone, while no export runs; and passed to the format's options.
        NoteViewParityTests.expect(sheet, holds: [
            #"static let defaultsKey = "frus.collections.paperSize""#,
            "defaults.string(forKey: defaultsKey).flatMap(CollectionPaperSize.init(rawValue:))",
            "if let paperSize { defaults.set(paperSize.rawValue, forKey: defaultsKey) } else { defaults.removeObject(forKey: defaultsKey) }",
            "switch (paperSize, format) { case (nil, .docx):",
            "if selectedFormat.printsOnPaper { VStack(alignment: .leading, spacing: 6) { paperOptions } }",
            "let choice = Binding(get: { paperSize }, set: { paperSize = $0; CollectionPaperSizeMemory.remember($0) }) Picker(selection: choice) {",
            "Text(CollectionPaperSizeMemory.notChosenName).tag(CollectionPaperSize?.none) ForEach(CollectionPaperSize.allCases) { size in",
            ".pickerStyle(.menu) .disabled(isExporting) .accessibilityIdentifier(\"collection.export.paper\")",
            "Text(CollectionPaperSizeMemory.caption(for: paperSize, format: selectedFormat))",
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/exportRules.ts"), holds: [
            "export const paperSizeKey = 'frus.collections.paperSize';",
            "return paperSizes.find((size) => size === stored) ?? null;",
            "if (paper === null) window.localStorage.removeItem(paperSizeKey); else window.localStorage.setItem(paperSizeKey, paper);",
            "if (paper !== null) return words.paperCaptionChosen; return format === 'docx' ? words.paperCaptionNotChosenWord : words.paperCaptionNotChosenPdf;",
        ], file: "collections/exportRules.ts")
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/CollectionExportSheet.tsx"), holds: [
            "const [paper, setPaper] = useState<PaperSize | null>(storedPaperSize);",
            "{known && printsOnPaper(format) && (",
            "disabled={exporting || zoteroBusy}",
            "await exportCollection(client, detail.id, format, { includeNotes, paperSize: paper });",
        ], file: "collections/CollectionExportSheet.tsx")
        NoteViewParityTests.expect(try CollectionParityTests.web("api/collections.ts"), holds: [
            "export const paperSizes = ['letter', 'a4'] as const;",
            "export const printsOnPaper = (format: ExportFormat): boolean => format === 'pdf' || format === 'docx';",
            "...(printsOnPaper(format) && paperSize !== null ? { paperSize } : {}),",
        ], file: "api/collections.ts")
        #expect(CollectionExportFormat.pdf.suffix == ".pdf" && CollectionExportFormat.pdf.mediaType == "application/pdf")
        // The fields Gotenberg's Chromium reads: the paper in the kit's points, Letter where none is chosen; the margin,
        // `PageGeometry.margin`; tags and an outline; and the title the app writes, `CollectionExportNaming.title`, written
        // only where the kit's page's own `<title>`, the saved name, would not give it.
        func fields(_ paper: CollectionPaperSize?, _ name: String) -> [String] {
            PDFService.CollectionPage(paper: paper, savedName: name).fields.map { "\($0.name)=\($0.value)" }
        }
        let tagged = ["marginTop=72pt", "marginBottom=72pt", "marginLeft=72pt", "marginRight=72pt", "printBackground=true",
                      "generateTaggedPdf=true", "generateDocumentOutline=true"]
        #expect(fields(nil, "Berlin") == ["paperWidth=612pt", "paperHeight=792pt"] + tagged)
        #expect(fields(.letter, "Berlin") == ["paperWidth=612pt", "paperHeight=792pt"] + tagged)
        #expect(fields(.a4, "Berlin") == ["paperWidth=595.28pt", "paperHeight=841.89pt"] + tagged)
        #expect(fields(.a4, " ") == ["paperWidth=595.28pt", "paperHeight=841.89pt"] + tagged + [#"metadata={"Title":"Untitled Collection"}"#])
        #expect(PDFService.CollectionPage.margin == 72)
        let box = PDFService.CollectionPage.numberBox
        #expect(box.fromMiddle == 20 && box.width == 40 && box.height == 14 && box.aboveFoot == 72 / 2 - 8, "drawPageNumber's rect")
        // The page Chromium prints is titled with the saved name, which Chromium gives the PDF trimmed as the app trims
        // it, each run of spaces within made one (`CollectionPage.pageTitle(of:)`).
        NoteViewParityTests.expect(try CollectionParityTests.kit("FRUSCoreKit/Collections/CollectionItemHTMLRenderer.swift"), holds: [
            "let title = escaped(metadata.name)", #"<title>\(title)</title>"#,
        ], file: "CollectionItemHTMLRenderer.swift")
    }

    /// The server's mirrors of the app's preview and sheet, of its resolver and of what they read, each
    /// held by the lines the app's source writes them in and the server's own.
    @Test func theServersMirrorsAreTheApps() throws {
        let preview = try CollectionParityTests.app("Collections/CollectionPreviewView.swift")
        NoteViewParityTests.expect(preview, holds: [
            "static let initialDocumentCap = 20",
            // capEntries
            "var documentCount = 0 var out: [CollectionEntry] = [] for entry in entries.sorted(by: { $0.sortOrder < $1.sortOrder }) {",
            "if entry.entryKind == .document { documentCount += 1 } if documentCount > cap { if entry.entryKind == .generated { out.append(entry) } continue } out.append(entry) } return out",
            // previewOptions: the HTML export's, the word cloud off, since FRUS-Explorer#2050 (L36)
            "var options = ExportFormat.html.exportOptions(for: collection) options.includeWordCloud = false return options",
            // what the preview resolves and renders
            "entries.filter { $0.entryKind == .document && !$0.volumeId.isEmpty } .map(\\.volumeId))",
            "renderer.citationOnlyVolumeIds = missing renderer.showsSummaryPlaceholders = true",
            "let page = renderer.pageHTML(metadata: metadata, items: items)",
            "let resolved = try await resolver.resolve( collection: collection, entries: cappedEntries, allNotes: allNotes, purpose: .preview)",
            // the cap the page is rendered through, the cap bar and the debounce. The app raises the cap to a row chosen
            // past it, to bring that row's document into view (FRUS-Explorer#2050, L36); the web's editor brings no row's
            // document into view, so its cap is the initial one until Render All.
            "renderAll ? nil : max(Self.initialDocumentCap, place.revealedCap)",
            "let cappedEntries = cap.map { docCount <= $0 ? entries : Self.capEntries(entries, cap: $0) } ?? entries",
            "if let cap = documentCap, totalDocumentCount > cap {",
            "try? await Task.sleep(nanoseconds: 1_000_000_000)",
        ], file: "CollectionPreviewView.swift")
        let sheet = try CollectionParityTests.app("Collections/CollectionExportSheet.swift")
        NoteViewParityTests.expect(sheet, holds: [
            // runRenderedExport: BibTeX resolves the documents alone, as RIS does, since FRUS-Explorer#2049 (L35)
            "if selectedFormat == .bibtex { items = try await resolvedZoteroDocuments().map(CollectionExportItem.document) } else {",
            "items = try await makeResolver().resolve( collection: collection, entries: entries, allNotes: allNotes, purpose: .export, printsFigureImages: selectedFormat.printsFigureImages)",
            "let url = try await exporter.export( metadata: metadata, items: items,",
            "recordExport(format: selectedFormat.rawValue, documentCount: items.documents.count)",
            // exportZoteroRIS
            #"guard !docs.isEmpty else { exportError = String(localized: "export.zotero.empty", defaultValue: "This collection has no documents to send.") return }"#,
            "let metadata = CollectionExportMetadata(name: collection.name, note: collection.note)",
            "recordExport(format: ExportFormat.zoteroJSON.rawValue, documentCount: docs.count)",
            "try await makeResolver().resolveDocuments( collection: collection, entries: entries, allNotes: allNotes, purpose: .export)",
            // the button
            ".disabled(entries.isEmpty && collection.savedSearchId == nil)",
            // verifyExcerpts
            "guard entry.entryKind == .excerpt, let text = entry.text, !text.isEmpty, !entry.volumeId.isEmpty, !entry.documentId.isEmpty else { return nil }",
            "let bodies = (try? await pipeline?.documentBodyTextsByKey(forKeys: Array(keys))) ?? [:] let outcomes = ExcerptVerifier.verify(requests, bodyTexts: bodies)",
            #"changeKinds[key] = row?.changeKind ?? """#,
            "outcomes: ExcerptVerifier.upgradingVanished(outcomes, changeKinds: changeKinds))",
            ".foregroundStyle(verification?.hasFailures == true ? FRUSTheme.warningText : Color.secondary)",
            // forExport
            "let provenance = projectProvenance( enabled: collection.includeProjectProvenance, projectName: activeProject?.name, researchQuestion: activeProject?.researchQuestion)",
            "return CollectionExportMetadata( name: collection.name, note: collection.note, subtitle: collection.subtitle, authorLine: collection.authorLine, projectName: provenance.name, projectResearchQuestion: provenance.question, includeColophon: collection.includeColophon, methodAppendixLines: appendixLines)",
        ], file: "CollectionExportSheet.swift")
        // The export's options carry the device's paper since L48, which the web's request names since S33e.
        NoteViewParityTests.expect(sheet, holds: [
            "let url = try await exporter.export( metadata: metadata, items: items, options: selectedFormat.exportOptions(for: collection, paperSize: paperSize))",
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(sheet, gone: [
            "let url = try await exporter.export( metadata: metadata, items: items, options: selectedFormat.exportOptions(for: collection))",
        ], file: "CollectionExportSheet.swift")
        // What each export prints, counted as the sheet opens (L35), which the server counts and says since PLAN's S38a
        // (FRUS-Explorer#2273): the documents, with the headings whose section defaults reach them, or a smart collection's
        // results, resolved for the preview from the research alone, no document's text read; the kit's sentence for what
        // the format chosen prints; and, for a format that prints summaries, what the device lacks to write one. The app
        // reads its store without the manifest, where the server's assembly has it, so that a document with no summary
        // stored is named by its own title in what the server lacks, as in its export's refusal.
        let resolving = try CollectionParityTests.app("Collections/CollectionContentResolver.swift")
        NoteViewParityTests.expect(resolving, holds: [
            "let counted = collection.savedSearchId == nil ? entries.filter { $0.entryKind == .document || $0.entryKind == .heading } : []",
            "entries: counted.map { CollectionContentAssembly.Entry(CollectionEntryExport($0), proseParagraphs: nil) }, introduction: nil, purpose: .preview)",
            "var tally = CollectionExportTally(documents: items.documents, options: CollectionExportOptions(composing: values))",
            "func documentAST(volumeId: String, documentId: String) async -> FRUSDocumentAST? { nil }",
            "func smartDocumentRefs() async throws -> [SmartCollectionDocumentRef] { try await resolver.smartRefs(for: collection) }",
        ], file: "CollectionContentResolver.swift")
        NoteViewParityTests.expect(sheet, holds: [
            "tally = try await makeResolver().exportTally(collection: collection, entries: entries, allNotes: allNotes)",
            "text(for: tally, prints: format.sentencePrints, drawsWordCloud: drawsWordCloud)",
            "case .fruscollection: return .collectionFile case .bibtex, .zoteroJSON: return .citations case .pdf, .html, .docx: return .renderedText",
            "case .pdf, .html, .docx: return true case .zoteroJSON, .bibtex, .fruscollection: return false",
            // What the device lacks: a prompt it can't find first (L174), then Apple Intelligence, in the words the export
            // stops with. A server writes no summary, and its store holds only the prompts a research import brought, never
            // the app's own; so it never says that a prompt is gone, and says what its export would, naming the documents.
            "guard format.printsSummaries else { return nil } if let promptsNotFound = tally.missingPrompts.sentences { return promptsNotFound } guard tally.summariesToWrite > 0, !availability.isAvailable else { return nil } return CollectionSummaryExportError.summariesNeedAppleIntelligence(missing: tally.summariesToWrite, availability: availability).errorDescription",
        ], file: "CollectionExportSheet.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionExports.swift"), holds: [
            "counted.entries = smartRefs == nil ? collection.entries.filter { $0.entryKind == .document || $0.entryKind == .heading } : []",
            "let items = try await assembly.resolve(entries: entries, introduction: nil, purpose: .preview) let tally = CollectionExportTally(documents: items.documents, options: CollectionExportOptions(composing: counted))",
            "resources: resources, parses: parses, readsText: false)",
            "sentence: CollectionExportSentence.text(for: tally, prints: format.sentencePrints, drawsWordCloud: false, locale: locale), lacks: format.printsSummaries ? lacks : nil)",
            "case .fruscollection: .collectionFile case .bibtex, .zoteroJSON: .citations case .pdf, .html, .docx: .renderedText",
            "var printsSummaries: Bool { self == .pdf || self == .html || self == .docx }",
            "let lacks = tally.summariesToWrite == 0 ? nil : try await summariesLacked(for: items, by: assembly)",
            "_ = try await assembly.applySummaryPhase(to: items, purpose: .export)",
        ], file: "CollectionExports.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionContent.swift"), holds: [
            "guard readsText else { return nil } return await batch.document(volumeId: volumeId, documentId: documentId, from: parses)",
        ], file: "CollectionContent.swift")
        let formats = try CollectionParityTests.app("Collections/CollectionExporter+App.swift")
        NoteViewParityTests.expect(formats, holds: [
            "var options = CollectionExportOptions(composing: collection) options.includeWordCloud = options.includeWordCloud && drawsWordCloud",
            "var printsFigureImages: Bool { switch self { case .pdf, .html, .docx: return true",
            "var drawsWordCloud: Bool { switch self { case .pdf, .html, .docx: return true",
            "guard enabled, let appendix, !appendix.rows.isEmpty else { return [] } return appendix.plainTextLines",
            "if let ns = ProseRichText.decodedRTF(rtf) { return ns.length > 0 ? paragraphs(fromDecoded: ns) : [] }",
            "var paragraphs: [[ProseFormattedSpan]] = [[]]",
        ], file: "CollectionExporter+App.swift")
        NoteViewParityTests.expect(formats, holds: [
            "var printsOnPaper: Bool { switch self { case .pdf, .docx: return true case .html, .zoteroJSON, .bibtex, .fruscollection: return false",
            "func exportOptions(for collection: Collection, paperSize: CollectionPaperSize? = nil) -> CollectionExportOptions {",
            "var options = CollectionExportOptions(composing: collection) options.includeWordCloud = options.includeWordCloud && drawsWordCloud options.paperSize = printsOnPaper ? paperSize : nil return options",
        ], file: "CollectionExporter+App.swift")
        NoteViewParityTests.expect(formats, gone: [
            "var options = CollectionExportOptions(composing: collection) options.includeWordCloud = options.includeWordCloud && drawsWordCloud return options",
        ], file: "CollectionExporter+App.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionRichTextEditor.swift"), holds: [
            "if let stored = richText, let decoded = decodedRTF(stored), decoded.length > 0 { return stored } guard let plain = plainText, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil } return rtfData(from: NSAttributedString(string: plain))",
            #"if let stored = entry.richText, decodedRTF(stored) != nil { return stored } let ns = NSAttributedString(string: entry.text ?? "") return rtfData(from: ns) ?? Data()"#,
        ], file: "CollectionRichTextEditor.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Export/ResearchDataExporter.swift"), holds: [
            "let appendix = methodAppendix(modelContext: modelContext, activeProjectId: activeProject?.id) .scoped(toProject: activeProject?.id) return CollectionExportMetadata.methodAppendix(enabled: true, appendix: appendix)",
        ], file: "ResearchDataExporter.swift")
        let resolver = try CollectionParityTests.app("Collections/CollectionContentResolver.swift")
        NoteViewParityTests.expect(resolver, holds: [
            "ResearchNoteExport(id: note.id, documentId: note.documentId, volumeId: note.volumeId, bodyText: note.bodyText, projectIds: [], userTagIds: note.userTagIds, selectedSummaryIds: [], linkedHighlightIds: [])",
            "guard let ast = try? await FRUSDocumentParser().parseDocument( documentId: documentId, volumeURL: volumeURL) else { return nil }",
            "s.volumeId == vid && s.documentId == did && s.isHeadnoteDraft == false",
            "let edges = (try? await store.outboundEdges(forDocumentId: documentId, volumeId: volumeId)) ?? [] return edges.map { (volumeId: $0.targetVolumeId, documentId: $0.targetDocumentId) }",
            // resolveSummaries: each document once, its stored summary read first, and Apple Intelligence, the service
            // and the prompt asked for only where one must be written, since FRUS-Explorer#2049 (L35)
            "guard seen.insert(key).inserted else { continue }",
            "if let existing = storedSummary(volumeId: doc.volumeId, documentId: doc.documentId, promptId: promptId) { result[key] = existing } else { toWrite.append(doc) }",
            "guard !toWrite.isEmpty else { return result }",
        ], file: "CollectionContentResolver.swift")
        // What the apparatus reads since L50, L51 and L54 (PLAN's S33b): the documents' references from the cross-reference
        // store, `nil` only before it is open and none where it throws; the archival indexes with the four files Sources &
        // Archives reads besides, a collection's alone; the editors' annotations; the pages each document is printed on, by
        // volume; and the administrations. The server's mirrors, beside the app's.
        NoteViewParityTests.expect(resolver, holds: [
            "guard let store = resolver.appState.crossReferenceStore else { return nil } return (try? await store.citedReferences(forDocuments: documents)) ?? []",
            "var archivalIndexes: ArchivalIndexes { .bundledForCollections }",
            "var volumeAnnotations: VolumeAnnotationsIndex? { VolumeAnnotationsStore.shared }",
            #"guard let store = resolver.appState.pageRangeStore else { return [:] } var pages: [String: ClosedRange<Int>] = [:] for (volumeId, members) in Dictionary(grouping: documents, by: \.volumeId) { let found = await store.printedPages(forDocuments: members.map(\.documentId), inVolume: volumeId) for (documentId, range) in found { pages["\(volumeId)/\(documentId)"] = range } } return pages"#,
            "var administrationProfiles: AdministrationProfilesIndex? { resolver.appState.administrationProfilesStore.index }",
            // And, since L168, the days the presidency changed, each of whose documents its Chronology heads by the president in
            // office when it was written.
            "var presidentialHandovers: PresidentialHandovers? { PresidentialHandoversStore.shared }",
        ], file: "CollectionContentResolver.swift")
        #expect(!resolver.contains("var archivalIndexes: ArchivalIndexes { .bundled }"), "the resolver reads the collection's archival indexes")
        NoteViewParityTests.expect(try CollectionParityTests.app("SourceExplorer/ArchivalResolver+App.swift"), holds: [
            "var indexes = bundled indexes.decimalClassLabels = DecimalClassLabelStore.shared indexes.subjectNumericLabels = SubjectNumericLabelStore.shared indexes.digitizedRanges = DigitizedRangeIndexStore.shared indexes.rollScans = RollScansIndexStore.shared return indexes",
        ], file: "ArchivalResolver+App.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionContent.swift"), holds: [
            "guard let served else { return nil } return (try? await served.crossReferences.citedReferences(forDocuments: documents)) ?? []",
            "var archivalIndexes: ArchivalIndexes { resources.collectionArchivalIndexes }",
            "var volumeAnnotations: VolumeAnnotationsIndex? { resources.volumeAnnotations?.index }",
            #"guard let served else { return [:] } var pages: [String: ClosedRange<Int>] = [:] for (volumeId, members) in Dictionary(grouping: documents, by: \.volumeId) { let found = await served.pages.printedPages(forDocuments: members.map(\.documentId), inVolume: volumeId) for (documentId, range) in found { pages["\(volumeId)/\(documentId)"] = range } } return pages"#,
            "var administrationProfiles: AdministrationProfilesIndex? { resources.administrationProfiles }",
            "var presidentialHandovers: PresidentialHandovers? { resources.presidentialHandovers }",
            #"var indexes = archivalIndexes indexes.decimalClassLabels = bundledAnalytics.decimalLabels.value(in: directory) indexes.subjectNumericLabels = bundledAnalytics.subjectNumericLabels.value(in: directory) indexes.digitizedRanges = sourceExplorer(\.digitizedRanges) indexes.rollScans = sourceExplorer(\.rollScans) return indexes"#,
        ], file: "CollectionContent.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("SourceExplorer/ArchivalResolver+App.swift"), holds: [
            "ArchivalIndexes(centralFiles: CentralFilesIndexStore.shared, volumeSources: VolumeSourcesIndexStore.shared, claimants: LotClaimantsIndexStore.shared)",
        ], file: "ArchivalResolver+App.swift")
        for (file, type) in [("SourceExplorer/CentralFilesIndexStore", "CentralFilesIndex"), ("SourceExplorer/VolumeSourcesIndexStore", "VolumeSourcesIndex"),
                             ("SourceExplorer/LotClaimantsIndexStore", "LotClaimantsIndex"),
                             ("SourceExplorer/DigitizedRangeIndexStore", "DigitizedRangeIndex"), ("SourceExplorer/RollScansIndexStore", "RollScansIndex"),
                             ("Analytics/DecimalClassLabelStore", "DecimalClassLabelTable"), ("Analytics/SubjectNumericLabelStore", "SubjectNumericLabelTable"),
                             ("Browser/VolumeAnnotationsStore", "VolumeAnnotationsIndex"),
                             ("SeriesAnalytics/AdministrationProfilesStore", "AdministrationProfilesIndex")] {
            #expect(try CollectionParityTests.app("\(file).swift").contains("JSONDecoder().decode(\(type).self,"), "\(file) decodes with a plain JSONDecoder")
        }
        #expect(try CollectionParityTests.app("SeriesAnalytics/PresidentialHandoversStore.swift").contains("return try PresidentialHandovers(contentsOf: url)"),
                "PresidentialHandoversStore decodes with the kit's plain JSONDecoder")
        NoteViewParityTests.expect(try CollectionParityTests.app("Models/ExportHistoryEntry.swift"), holds: [
            "guard AppState.isResearchLoggingEnabled(in: defaults) else {",
            "let name = collectionName?.trimmingCharacters(in: .whitespacesAndNewlines) let record = ExportHistoryEntry( format: format, documentCount: documentCount, collectionName: (name?.isEmpty ?? true) ? nil : name, projectId: projectId )",
        ], file: "ExportHistoryEntry.swift")
        NoteViewParityTests.expect(try CollectionParityTests.app("Citation/ZoteroJSONExporter+App.swift"), holds: [
            "for assignment in assignments { if let name = tagNameById[assignment.tagId] { tagNames.insert(name) } }",
            "for note in notes { for tagId in note.userTagIds { if let name = tagNameById[tagId] { tagNames.insert(name) } } }",
            "return (tags: tagNames.sorted(), notes: noteBodies)",
        ], file: "ZoteroJSONExporter+App.swift")
        // Each exporter's file name, as the kit's exporters write theirs.
        for (exporter, suffix) in [("HTMLCollectionExporter", ".html"), ("DocxCollectionExporter", ".docx"),
                                   ("BibTeXCollectionExporter", ".bib"), ("ZoteroCollectionExporter", "-zotero.ris")] {
            #expect(try CollectionParityTests.kit("FRUSCoreKit/Collections/\(exporter).swift")
                .contains("CollectionExportNaming.temporaryFileURL(savedName: metadata.name, suffix: \"\(suffix)\")"), "\(exporter) names its file with \(suffix)")
        }
        // And the server's own lines for each.
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionExports.swift"), holds: [
            "static let initialDocumentCap = 20",
            "var documentCount = 0 var out: [CollectionEntryExport] = [] for entry in entries.sorted(by: { $0.sortOrder < $1.sortOrder }) {",
            "if entry.entryKind == .document { documentCount += 1 } if documentCount > cap { if entry.entryKind == .generated { out.append(entry) } continue } out.append(entry) } return out",
            "var options = CollectionExportFormat.html.exportOptions(for: collection) options.includeWordCloud = false return options",
            "let items: [CollectionExportItem] = format == .bibtex ? try await resolveDocuments(collection, smartRefs: refs, research: research, served: served, resources: resources, parses: parses).map(CollectionExportItem.document)",
            "var printsOnPaper: Bool { self == .pdf || self == .docx }",
            "func exportOptions(for collection: CollectionExport, paperSize: CollectionPaperSize? = nil) -> CollectionExportOptions {",
            "var options = CollectionExportOptions(composing: collection) options.includeWordCloud = options.includeWordCloud && drawsWordCloud options.paperSize = printsOnPaper ? paperSize : nil return options",
            "let options = format.exportOptions(for: collection, paperSize: paperSize)",
            #"case .html: ".html" case .docx: ".docx" case .bibtex: ".bib" case .zoteroJSON: "-zotero.ris""#,
            "guard entry.entryKind == .excerpt, let text = entry.text, !text.isEmpty, !entry.volumeId.isEmpty, !entry.documentId.isEmpty else { return nil }",
            #"changeKinds[key] = row?.changeKind ?? """#,
            "collectionName: name.isEmpty ? nil : name, projectId: project,",
            "guard try await PreferenceRoutes.isLogging(access.personID, in: store) else { return }",
            #"throw APIProblem(.conflict, code: "NOTHING_TO_EXPORT", detail: "This collection has no documents to send.")"#,
            "let metadata = CollectionExportMetadata(name: collection.name, note: collection.note)",
        ], file: "CollectionExports.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionExports.swift"), holds: [
            "if let stored, let reading = RTFReader.read([UInt8](stored)) { return paragraphs(reading.text, reading.runs) } let plain = text ?? \"\" return paragraphs(plain, [RichTextRun(text: plain)])",
            "if let stored = collection.introductionRichText, let reading = RTFReader.read([UInt8](stored)), !reading.text.isEmpty {",
            "guard let plain = collection.introductionText, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }",
            "guard !text.isEmpty else { return [] } var paragraphs: [[ProseFormattedSpan]] = [[]] for run in runs {",
        ], file: "CollectionExports.swift")
        NoteViewParityTests.expect(try CollectionParityTests.server("Sources/FRUSLightAPI/CollectionContent.swift"), holds: [
            // generateSummaries: each document once, its stored summary read first (FRUS-Explorer#2049, L35)
            "guard seen.insert(key).inserted else { continue }",
            "guard missing.isEmpty else { throw SummariesNotStored(documents: missing) }",
            // A document's "See also" line: the kit's store, asked as the app's resolver asks its own (above),
            // since S23c's pin move, where the server ran a copy of the store's query.
            "let edges = (try? await served.crossReferences.outboundEdges(forDocumentId: documentId, volumeId: volumeId)) ?? [] return edges.map { (volumeId: $0.targetVolumeId, documentId: $0.targetDocumentId) }",
            "ast = try? await FRUSDocumentParser().parseDocument(documentId: id, volumeURL: url)",
            "if let name = names[assignment.tagId] { tagNames.insert(name) }",
            "return tagNames.sorted()",
        ], file: "CollectionContent.swift")
    }

    /// The browser app's mirrors of the app's sheet and preview, each held by the lines the app's
    /// source writes them in and the web's own.
    @Test func theBrowsersMirrorsAreTheApps() throws {
        NoteViewParityTests.expect(try CollectionParityTests.web("collections/exportRules.ts"), holds: [
            "return !renderAll && documentCount > previewDocumentCap;",
            "export const previewSettleMilliseconds = 1_000;",
        ], file: "collections/exportRules.ts")
        // The editor's columns: Contents at most 460 points, as the iPad's, whose widest it names since L59.
        NoteViewParityTests.expect(try CollectionParityTests.app("Collections/CollectionEditorView.swift"), holds: [
            ".frame(maxWidth: CollectionSettingsColumnMetrics.outlineWidest)", "static let outlineWidest: CGFloat = 460",
        ], file: "CollectionEditorView.swift")
        #expect(try CollectionParityTests.server("web/src/styles/app.css").contains("grid-template-columns: minmax(0, 28.75rem) minmax(0, 1fr);"))
    }

    /// Runs `body` again when the day it dated its comparison by is gone before it ends.
    static func sameDay(_ body: (Date) async throws -> Void) async throws {
        for _ in 0..<2 {
            let day = Date()
            try await body(day)
            if Calendar.gregorianUTC.isDate(day, inSameDayAs: Date()) { return }
        }
    }
}

extension Calendar {
    static var gregorianUTC: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
}

/// What the kit writes for a collection, from the user's JSON export, the index and the TEI, as the
/// app's export sheet and preview write it from SwiftData, its index and its volumes; a smart
/// collection's documents its saved search's results over the index (S18f).
struct KitReference: Sendable {
    let envelope: ResearchDataEnvelope
    let files: DataDirectory
    let resources: ServerResources
    let pipeline: IndexingPipeline
    let persons: PersonMentionStore
    /// The kit's cross-reference store (FRUS-Explorer#1891), which the app's resolver asks for a
    /// document's "See also" line, opened as a host opens it.
    let crossReferences: CrossReferenceStore
    /// The kit's search over the index with the user's store attached, the user's notes and summaries its
    /// half, as the server runs the user's saved search (S18f).
    let search: SearchService
    /// The reader's page store, which the app's resolver asks for the pages each document is printed on (L54).
    let pages: PageRangeStore
    /// The bundled files a collection's apparatus reads (L50, L54), each decoded once as the app's stores decode theirs:
    /// the archival indexes with the four Sources & Archives reads besides (`ArchivalIndexes.bundledForCollections`), the
    /// editors' annotations, the administrations and the presidential handovers.
    let archivalIndexes: ArchivalIndexes
    let volumeAnnotations: VolumeAnnotationsIndex?
    let administrationProfiles: AdministrationProfilesIndex?
    /// The days the presidency changed (L168), which a Chronology heads its documents by.
    let presidentialHandovers: PresidentialHandovers?

    /// The project the user works in, as the app's `AppState.activeProjectId` names it.
    let activeProject: ProjectExport?

    init(files: DataDirectory, session: CollectionExportParityTests.Session, activeProject: String?) async throws {
        let file = try await session.get("/api/v1/me/export?includeGeneratedSummaries=true")
        let envelope = try ResearchDataEnvelope.makeDecoder().decode(ResearchDataEnvelope.self, from: Data(buffer: file.body))
        self.envelope = envelope
        self.activeProject = activeProject.flatMap { id in envelope.projects.first { $0.id.uuidString == id } }
        self.files = files
        resources = try ServerResources.load(from: ServedFixture.resources)
        let fts5 = try FTS5Store(readingDatabaseAt: files.liveIndex)
        pipeline = try IndexingPipeline(readingIndexAt: files.liveIndex, fts5Store: fts5,
                                        resources: resources.indexing, volumesDirectory: files.volumesDirectory)
        let user = try ServedFixture.decode(Me.self, try await session.get("/api/v1/me")).userId
        let searching = try IndexingPipeline(readingIndexAt: files.liveIndex, fts5Store: fts5, resources: resources.indexing,
                                             volumesDirectory: files.volumesDirectory, userStore: files.userStore)
        search = SearchService(fts5Store: fts5, pipeline: searching, userSource: .attachedStore(userId: user))
        persons = try PersonMentionStore(readingDatabaseAt: files.liveIndex)
        crossReferences = try CrossReferenceStore(readingDatabaseAt: files.liveIndex, volumes: resources.manifest,
                                                  resolvedEdgeIndex: nil, citedPageMap: resources.citedPages)
        pages = try PageRangeStore(readingDatabaseAt: files.liveIndex)
        var indexes = ArchivalIndexes(centralFiles: Self.decode(CentralFilesIndex.self, "central-files-index.json"),
                                      volumeSources: Self.decode(VolumeSourcesIndex.self, "volume-sources-index.json"),
                                      claimants: Self.decode(LotClaimantsIndex.self, "lot-claimants-index.json"))
        indexes.decimalClassLabels = Self.decode(DecimalClassLabelTable.self, "decimal-class-labels.json")
        indexes.subjectNumericLabels = Self.decode(SubjectNumericLabelTable.self, "subject-numeric-labels.json")
        indexes.digitizedRanges = Self.decode(DigitizedRangeIndex.self, "digitized-ranges-index.json")
        indexes.rollScans = Self.decode(RollScansIndex.self, "roll-scans-index.json")
        archivalIndexes = indexes
        volumeAnnotations = Self.decode(VolumeAnnotationsIndex.self, "volume-annotations-index.json")
        administrationProfiles = Self.decode(AdministrationProfilesIndex.self, "administration-profiles-index.json")
        presidentialHandovers = Self.decode(PresidentialHandovers.self, "presidential-handovers.json")
    }

    /// A bundled file, decoded as the app's store decodes it, with a plain `JSONDecoder`; none where it does not decode.
    static func decode<T: Decodable>(_ type: T.Type, _ name: String) -> T? {
        (try? Data(contentsOf: ServedFixture.resources.appendingPathComponent(name))).flatMap { try? JSONDecoder().decode(type, from: $0) }
    }

    func collection(_ id: String) throws -> CollectionExport {
        try #require(envelope.collections.first { $0.id.uuidString == id })
    }

    /// The export sheet's file for `format`: the exporter's own, written to its temporary file, on `paperSize`, the
    /// device's paper, which `ExportFormat.exportOptions(for:paperSize:)` hands the PDF and Word alone (L48).
    @MainActor
    func export(_ id: String, _ format: CollectionExportFormat, on day: Date, paperSize: CollectionPaperSize? = nil) async throws -> Data {
        let collection = try collection(id)
        var options = CollectionExportOptions(composing: collection)
        options.includeWordCloud = options.includeWordCloud && (format == .html || format == .docx)
        options.paperSize = format == .pdf || format == .docx ? paperSize : nil
        let url: URL
        switch format {
        case .zoteroJSON:
            let documents = try await assembly(collection).resolveDocuments(entries: entries(collection), purpose: .export)
            url = try await ZoteroCollectionExporter().export(metadata: CollectionExportMetadata(name: collection.name, note: collection.note),
                                                              documents: documents, options: options)
        case .bibtex:
            // `runRenderedExport()`: the documents alone, as RIS resolves them, since FRUS-Explorer#2049 (L35).
            let documents = try await assembly(collection).resolveDocuments(entries: entries(collection), purpose: .export)
            url = try await BibTeXCollectionExporter().export(metadata: try metadata(collection, on: day),
                                                              items: documents.map(CollectionExportItem.document), options: options)
        default:
            let items = try await assembly(collection).resolve(entries: entries(collection), introduction: Self.introduction(of: collection),
                                                               purpose: .export, printsFigureImages: true)
            let exporter: any CollectionExporter = switch format {
            case .docx: DocxCollectionExporter(figureImages: figures)
            default: HTMLCollectionExporter(figureImages: figures)
            }
            url = try await exporter.export(metadata: try metadata(collection, on: day), items: items, options: options)
        }
        defer { try? FileManager.default.removeItem(at: url) }
        return try Data(contentsOf: url)
    }

    /// The preview's page, as `CollectionPreviewView.refresh()` builds it.
    @MainActor
    func preview(_ id: String, renderAll: Bool, on day: Date) async throws -> String {
        let collection = try collection(id)
        if collection.savedSearchId != nil {
            // The smart path: the results, capped before any is resolved, the whole set their membership, no
            // volume named as missing.
            let refs = try await KitSource(reference: self, savedSearchId: collection.savedSearchId).smartDocumentRefs()
            let capped = renderAll || refs.count <= 20 ? refs : Array(refs.prefix(20))
            let items = try await assembly(collection).resolve(smartRefs: capped, introduction: Self.introduction(of: collection),
                                                               purpose: .preview, fullRefs: refs)
            var renderer = CollectionItemHTMLRenderer(options: Self.previewOptions(collection))
            renderer.figureImages = figures
            renderer.citationOnlyVolumeIds = []
            renderer.showsSummaryPlaceholders = true
            renderer.place = .server
            return renderer.pageHTML(metadata: try metadata(collection, on: day), items: items)
        }
        let all = collection.entries.sorted { $0.sortOrder < $1.sortOrder }
        // `capEntries(_:cap:)`, at `initialDocumentCap`, 20.
        var documentCount = 0
        var shown: [CollectionEntryExport] = []
        for entry in all {
            if entry.entryKind == .document { documentCount += 1 }
            if !renderAll, documentCount > 20 {
                if entry.entryKind == .generated { shown.append(entry) }
                continue
            }
            shown.append(entry)
        }
        let items = try await assembly(collection).resolve(entries: shown.map(Self.entry), introduction: Self.introduction(of: collection),
                                                           purpose: .preview)
        let needed = Set(all.filter { $0.entryKind == .document && !$0.volumeId.isEmpty }.map(\.volumeId))
        var renderer = CollectionItemHTMLRenderer(options: Self.previewOptions(collection))
        renderer.figureImages = figures
        renderer.citationOnlyVolumeIds = needed.filter {
            !FileManager.default.fileExists(atPath: files.volumesDirectory.appendingPathComponent("\($0).xml").path)
        }
        renderer.showsSummaryPlaceholders = true
        // A volume the page has only citations of is one this server doesn't have (upstream #2197), where the app's page
        // says it isn't downloaded.
        renderer.place = .server
        return renderer.pageHTML(metadata: try metadata(collection, on: day), items: items)
    }

    /// What the app's export sheet says each format prints, in the grid's order, with nothing lacking: the kit's sentence
    /// over the documents, with the headings their settings come from, resolved for the preview over the research alone
    /// (`CollectionContentResolver.exportTally`), and no word cloud promised, since a server draws none. A smart collection
    /// exports to no `.fruscollection`.
    @MainActor
    func sentences(_ id: String) async throws -> [CollectionExportRoutes.Sentence] {
        let collection = try collection(id)
        let counted = collection.savedSearchId == nil
            ? collection.entries.filter { $0.entryKind == .document || $0.entryKind == .heading }.sorted { $0.sortOrder < $1.sortOrder } : []
        let items = try await assembly(collection, readsText: false).resolve(entries: counted.map(Self.entry), introduction: nil, purpose: .preview)
        let tally = CollectionExportTally(documents: items.documents, options: CollectionExportOptions(composing: collection))
        var formats: [(name: String, prints: CollectionExportSentence.Prints)] = [
            ("pdf", .renderedText), ("html", .renderedText), ("docx", .renderedText), ("bibtex", .citations), ("zoteroJSON", .citations),
        ]
        if collection.savedSearchId == nil { formats.append((name: "fruscollection", prints: .collectionFile)) }
        return formats.map { format in
            CollectionExportRoutes.Sentence(
                format: format.name,
                sentence: CollectionExportSentence.text(for: tally, prints: format.prints, drawsWordCloud: false, locale: Locale(identifier: "en_US")),
                lacks: nil)
        }
    }

    /// `previewOptions()`: the HTML export's, `ExportFormat.html.exportOptions(for:)`, which are the composition's, with no
    /// word cloud, as the app's preview takes them since FRUS-Explorer#2050 (L36).
    static func previewOptions(_ collection: CollectionExport) -> CollectionExportOptions {
        var options = CollectionExportOptions(composing: collection)
        options.includeWordCloud = false
        return options
    }

    @MainActor
    private func assembly(_ collection: CollectionExport, readsText: Bool = true) -> CollectionContentAssembly {
        // The editor's notes, newest first, as `@Query(sort: \ResearchNote.lastModified, order: .reverse)`.
        let notes = envelope.notes.sorted {
            ($0.lastModified ?? .distantPast, $1.id.uuidString) > ($1.lastModified ?? .distantPast, $0.id.uuidString)
        }.map {
            ResearchNoteExport(id: $0.id, documentId: $0.documentId, volumeId: $0.volumeId, bodyText: $0.bodyText, projectIds: [],
                               userTagIds: $0.userTagIds, selectedSummaryIds: [], linkedHighlightIds: [])
        }
        return CollectionContentAssembly(collection: collection, notes: notes,
                                         source: KitSource(reference: self, savedSearchId: collection.savedSearchId, readsText: readsText),
                                         locale: Locale(identifier: "en_US"))
    }

    private func entries(_ collection: CollectionExport) -> [CollectionContentAssembly.Entry] {
        collection.entries.sorted { $0.sortOrder < $1.sortOrder }.map(Self.entry)
    }

    static func entry(_ entry: CollectionEntryExport) -> CollectionContentAssembly.Entry {
        guard entry.entryKind == .prose else { return .init(entry, proseParagraphs: nil) }
        // `exportRTF(from:)`: the stored RTF when it reads, else the text as plain RTF, one plain run.
        if let stored = entry.richText, let reading = RTFReader.read([UInt8](stored)) {
            return .init(entry, proseParagraphs: paragraphs(reading.text, reading.runs.map(Self.span)))
        }
        return .init(entry, proseParagraphs: paragraphs(entry.text ?? "", [(entry.text ?? "", false, false, false, nil, nil)]))
    }

    /// `exportRTF(richText:plainText:)`: the stored RTF when it reads as some text, else the plain text
    /// when it holds more than spaces, else none.
    static func introduction(of collection: CollectionExport) -> [[ProseFormattedSpan]]? {
        if let stored = collection.introductionRichText, let reading = RTFReader.read([UInt8](stored)), reading.text.utf16.count > 0 {
            return paragraphs(reading.text, reading.runs.map(Self.span))
        }
        guard let plain = collection.introductionText, !plain.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        return paragraphs(plain, [(plain, false, false, false, nil, nil)])
    }

    typealias Span = (text: String, bold: Bool, italic: Bool, underline: Bool, colorHex: String?, linkURL: String?)

    static func span(_ run: RichTextRun) -> Span {
        (run.text, run.bold, run.italic, run.underline, run.colorHex, run.linkURL)
    }

    /// `paragraphs(fromRTF:)`: none for no text, else each run appended by the kit's rule.
    static func paragraphs(_ text: String, _ runs: [Span]) -> [[ProseFormattedSpan]] {
        guard text.utf16.count > 0 else { return [] }
        var paragraphs: [[ProseFormattedSpan]] = [[]]
        for run in runs {
            CollectionProse.append(text: run.text, bold: run.bold, italic: run.italic, underline: run.underline,
                                   colorHex: run.colorHex, linkURL: run.linkURL, to: &paragraphs)
        }
        return paragraphs
    }

    /// `CollectionExportMetadata.forExport`: the project the export was made under, the method appendix
    /// of the searches run under it, dated in the app's `en_US`, in UTC.
    private func metadata(_ collection: CollectionExport, on day: Date) throws -> CollectionExportMetadata {
        let project = activeProject
        let provenance = CollectionExportMetadata.projectProvenance(enabled: collection.includeProjectProvenance ?? false,
                                                                    projectName: project?.name,
                                                                    researchQuestion: project?.researchQuestion)
        var lines: [String] = []
        if collection.includeMethodAppendix ?? false {
            let appendix = QueryMethodAppendix.make(recordedSearches: envelope.searchHistory.map(HistoryRoutes.recorded), corpusNames: [:],
                                                    projectName: project?.name, researchQuestion: project?.researchQuestion,
                                                    generatedAt: day, corpusCoverage: [])
                .scoped(toProject: project?.id)
            if !appendix.rows.isEmpty {
                lines = appendix.plainTextLines(for: HistoryRoutes.appendixHost(resources: resources, timeZone: TimeZone(identifier: "UTC")!))
            }
        }
        return CollectionExportMetadata(name: collection.name, note: collection.note, subtitle: collection.subtitle,
                                        authorLine: collection.authorLine, projectName: provenance.name,
                                        projectResearchQuestion: provenance.question, includeColophon: collection.includeColophon ?? false,
                                        methodAppendixLines: lines,
                                        exportDate: CollectionExportDate(date: day, locale: Locale(identifier: "en_US"),
                                                                         timeZone: TimeZone(identifier: "UTC")!))
    }

    /// The figures' folder, as the app's `FigureImageStore` reads its own.
    var figures: any FigureImageSource { FolderFigures(volumes: files.volumesDirectory) }

    struct FolderFigures: FigureImageSource {
        let volumes: URL
        func data(for image: FigureImageName) -> Data? {
            guard let volume = image.volumeId, let file = image.fileName else { return nil }
            return try? Data(contentsOf: volumes.appendingPathComponent("\(volume).figures").appendingPathComponent(file))
        }
    }
}

/// The app's `CollectionContentResolver` data source, over the user's JSON export, the index and the
/// TEI: each read the fetch it makes, a document parsed as its cache's miss parses one.
@MainActor
struct KitSource: CollectionContentDataSource {
    let reference: KitReference
    /// The collection's saved search, for a smart one.
    var savedSearchId: UUID?
    /// Whether a document's text is read, which the sheet's count reads none of (`TallySource`).
    var readsText = true

    var manifestEntries: [VolumeManifestEntry] { reference.resources.manifest }
    var indexingPipeline: IndexingPipeline? { reference.pipeline }

    func documentAST(volumeId: String, documentId: String) async -> FRUSDocumentAST? {
        guard readsText else { return nil }
        let url = reference.files.volumesDirectory.appendingPathComponent("\(volumeId).xml")
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try? await FRUSDocumentParser().parseDocument(documentId: documentId, volumeURL: url)
    }

    func crossReferenceTargets(volumeId: String, documentId: String) async -> [(volumeId: String, documentId: String)]? {
        let edges = (try? await reference.crossReferences.outboundEdges(forDocumentId: documentId, volumeId: volumeId)) ?? []
        return edges.map { (volumeId: $0.targetVolumeId, documentId: $0.targetDocumentId) }
    }

    /// The documents' references as the index resolved them (L51), from the cross-reference store.
    func citedReferences(for documents: [(volumeId: String, documentId: String)]) async -> [CitedReference]? {
        (try? await reference.crossReferences.citedReferences(forDocuments: documents)) ?? []
    }

    var personMentionStore: PersonMentionStore? { reference.persons }

    /// `ArchivalIndexes.bundledForCollections` (L54).
    var archivalIndexes: ArchivalIndexes { reference.archivalIndexes }

    /// `VolumeAnnotationsStore.shared` (L50).
    var volumeAnnotations: VolumeAnnotationsIndex? { reference.volumeAnnotations }

    /// The pages each document is printed on (L54), from the reader's page store, by volume.
    func printedPages(for documents: [(volumeId: String, documentId: String)]) async -> [String: ClosedRange<Int>] {
        var pages: [String: ClosedRange<Int>] = [:]
        for (volumeId, members) in Dictionary(grouping: documents, by: \.volumeId) {
            let found = await reference.pages.printedPages(forDocuments: members.map(\.documentId), inVolume: volumeId)
            for (documentId, range) in found { pages["\(volumeId)/\(documentId)"] = range }
        }
        return pages
    }

    /// The administrations (L54), as `AdministrationProfilesStore`'s index.
    var administrationProfiles: AdministrationProfilesIndex? { reference.administrationProfiles }

    /// The days the presidency changed (L168), as `PresidentialHandoversStore.shared`.
    var presidentialHandovers: PresidentialHandovers? { reference.presidentialHandovers }

    func highlights(volumeId: String, documentId: String) -> [DocumentHighlightExport] {
        reference.envelope.highlights.filter { $0.volumeId == volumeId && $0.documentId == documentId }
    }

    func summary(id: UUID) -> GeneratedSummaryExport? { reference.envelope.summaries.first { $0.id == id } }

    /// A document's summaries newest first, the web's order where the app's fetch sets none.
    private func summaries(_ volumeId: String, _ documentId: String) -> [GeneratedSummaryExport] {
        reference.envelope.summaries.filter { $0.volumeId == volumeId && $0.documentId == documentId }.sorted { a, b in
            let (ca, cb) = (a.createdAt ?? .distantPast, b.createdAt ?? .distantPast)
            if ca != cb { return ca > cb }
            let (la, lb) = (a.lastModified ?? .distantPast, b.lastModified ?? .distantPast)
            return la != lb ? la > lb : a.id.uuidString < b.id.uuidString
        }
    }

    func headnoteSummaries(volumeId: String, documentId: String) -> [GeneratedSummaryExport] {
        summaries(volumeId, documentId).filter { $0.isHeadnoteDraft != true }
    }

    func summary(volumeId: String, documentId: String, promptId: UUID) -> GeneratedSummaryExport? {
        summaries(volumeId, documentId).first { $0.promptId == promptId }
    }

    /// `ZoteroJSONExporter.fetchTagsAndNotes`'s tags.
    func zoteroTags(volumeId: String, documentId: String) -> [String] {
        let names = Dictionary(reference.envelope.tags.map { ($0.id, $0.name) }, uniquingKeysWith: { first, _ in first })
        var tags = Set(reference.envelope.tagAssignments.filter { $0.volumeId == volumeId && $0.documentId == documentId }.compactMap { names[$0.tagId] })
        for note in reference.envelope.notes where note.volumeId == volumeId && note.documentId == documentId {
            tags.formUnion(note.userTagIds.compactMap { names[$0] })
        }
        return tags.sorted()
    }

    func userTags() -> [UserTagExport] { reference.envelope.tags }
    func tagAssignments() -> [DocumentTagAssignmentExport] { reference.envelope.tagAssignments }
    /// `CollectionContentResolver.smartRefs(for:)`: the saved search the export holds, run as it is stored,
    /// at the kit's `SmartCollectionSnapshot.resultLimit`, 1,000.
    func smartDocumentRefs() async throws -> [SmartCollectionDocumentRef] {
        guard let savedSearchId else { return [] }
        guard let saved = reference.envelope.savedSearches.first(where: { $0.id == savedSearchId }) else {
            throw CollectionResolveError.savedSearchMissing
        }
        return try await SmartCollectionSnapshot.documentRefs(parameters: saved.parameters, searchService: reference.search, limit: 1_000)
    }
    func prepareVolumesForExport(_ volumeIds: Set<String>) async {}
    func fetchAbsentFigureImages(_ images: [FigureImageName]) async {}

    func generateSummaries(for documents: [CollectionExportDocument], promptId: UUID,
                           bodyTexts: [String: String]) async throws -> [String: GeneratedSummaryExport] {
        guard reference.envelope.prompts.contains(where: { $0.id == promptId }) else { throw ExportError.renderingFailed }
        var result: [String: GeneratedSummaryExport] = [:]
        for document in documents {
            guard let stored = summary(volumeId: document.volumeId, documentId: document.documentId, promptId: promptId) else {
                throw ExportError.renderingFailed
            }
            result["\(document.volumeId)/\(document.documentId)"] = stored
        }
        return result
    }
}
