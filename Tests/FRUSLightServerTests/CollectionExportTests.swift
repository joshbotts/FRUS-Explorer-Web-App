// A collection's live preview, its exports and the quotation check through the API (PLAN's S18e): the
// preview is the HTML export's page for the editor's sandboxed frame, the first 20 documents until
// Render All, a volume the server's folder lacks as its citation card; each export is the file the
// app's sheet writes, named as it names it, and kept in the history while Log Research Sessions is on;
// Summary only takes the summaries stored and refuses the rest, naming them (S18f); the check warns and
// never blocks; what each export prints is said in the kit's sentence, counted with no volume read, with what
// the server lacks for it (S38a); a smart collection needs an index to run its search (S18f's
// CollectionFileTests has the rest); and each user's collections are theirs alone. That each file is the
// kit's to the byte is FRUSParityTests' CollectionExportParityTests, over the kit's own index.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionExportTests {
    static let volume = CollectionTests.volume
    static let base = CollectionTests.base

    static func export(_ browser: Browser, _ id: String, _ format: String, timeZone: String? = nil,
                       paperSize: String? = nil) async throws -> TestResponse {
        var body: [String: Any?] = ["format": format, "timeZone": timeZone]
        if let paperSize { body["paperSize"] = paperSize }
        return try await browser.send(.post, "\(base)/\(id)/export", try CollectionTests.json(body))
    }

    /// The parts of a Word file by name, read from their local headers: the kit's writer stores each part whole.
    static func parts(ofWordFile docx: [UInt8]) -> [String: String] {
        var parts: [String: String] = [:]
        var at = 0
        while at + 30 <= docx.count, NotesExportTests.le32(docx, at) == 0x0403_4B50 {
            let size = Int(NotesExportTests.le32(docx, at + 18))
            let (nameLength, extraLength) = (NotesExportTests.le16(docx, at + 26), NotesExportTests.le16(docx, at + 28))
            let name = String(decoding: docx[(at + 30)..<(at + 30 + nameLength)], as: UTF8.self)
            let start = at + 30 + nameLength + extraLength
            parts[name] = String(decoding: docx[start..<(start + size)], as: UTF8.self)
            at = start + size
        }
        return parts
    }

    /// What each export of a collection prints, as the export sheet asks it.
    static func sentences(_ browser: Browser, _ id: String,
                          sourceLocation: SourceLocation = #_sourceLocation) async throws -> CollectionExportRoutes.Sentences {
        let response = try await browser.get("\(base)/\(id)/export-sentences")
        #expect(response.status == .ok, "\(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try decode(CollectionExportRoutes.Sentences.self, response)
    }

    /// The answer for a collection whose PDF, web page and Word file print `rendered`, where the server lacks `lacks`; whose
    /// BibTeX and RIS cite `cited`; and whose file is `copied`.
    static func said(_ rendered: String, cited: String, copied: String, lacks: String? = nil) -> CollectionExportRoutes.Sentences {
        .init(formats: ["pdf", "html", "docx"].map { .init(format: $0, sentence: rendered, lacks: lacks) }
            + ["bibtex", "zoteroJSON"].map { .init(format: $0, sentence: cited, lacks: nil) }
            + [.init(format: "fruscollection", sentence: copied, lacks: nil)])
    }

    static func count(_ needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }

    /// The preview is the HTML export's page for the frame: the kit's page, each document a section, one
    /// of a volume the folder lacks its citation card, under a policy that lets it load nothing, run
    /// nothing and be framed only by the app; the detail names that volume for the editor's bar. It
    /// shows the first 20 documents and every apparatus block until Render All; and what goes wrong is
    /// a page too, in the app's words.
    @Test func thePreviewIsTheHTMLExportsPageForTheEditorsFrame() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            let added = try await CollectionTests.edit(owner, "\(path)/documents",
                                                       try CollectionTests.documents(["d1"], volume: "frus1894Nicaragua"))
            #expect(added.collection.volumesNotHeld == ["frus1894Nicaragua"], "the folder holds frus1961-63v06 alone")
            #expect(added.collection.volumesNotHeldLine == "1 volume not on this server", "the kit's bar, in the server's words")

            let preview = try await owner.get("\(path)/preview?timeZone=America/New_York")
            #expect(preview.status == .ok && preview.headers[.contentType] == "text/html; charset=utf-8")
            #expect(preview.headers[.contentSecurityPolicy] == CollectionExportRoutes.previewPolicy)
            #expect(preview.headers[.cacheControl] == "no-store" && preview.headers[.xContentTypeOptions] == "nosniff")
            let page = String(buffer: preview.body)
            #expect(page.hasPrefix("<!DOCTYPE html>") && page.contains("<title>Berlin</title>"))
            #expect(Self.count("<section id=\"doc-", in: page) == 3)
            #expect(Self.count("Volume not on this server — citation only", in: page) == 1, "Nicaragua's d1, whose TEI is not mounted")
            #expect(page.contains("id=\"doc-frus1961-63v06-d1\"") && page.contains("Allow me to congratulate you"), "d1 parsed from the folder")

            // The first 20 documents and every apparatus block, until Render All.
            let many = try await CollectionTests.made(owner, "Many")
            _ = try await CollectionTests.edit(owner, "\(Self.base)/\(many.id)/documents",
                                               try CollectionTests.documents((1...22).map { "d\($0)" }))
            _ = try await CollectionTests.edit(owner, "\(Self.base)/\(many.id)/blocks", #"{"generatedBlockType": "bibliography"}"#)
            let capped = String(buffer: try await owner.get("\(Self.base)/\(many.id)/preview").body)
            #expect(Self.count("<section id=\"doc-", in: capped) == 20 && capped.contains("generated-block generated-bibliography"))
            #expect(capped.contains("id=\"doc-frus1961-63v06-d20\"") && !capped.contains("id=\"doc-frus1961-63v06-d21\""))
            let all = String(buffer: try await owner.get("\(Self.base)/\(many.id)/preview?renderAll=true").body)
            #expect(Self.count("<section id=\"doc-", in: all) == 22 && all.contains("generated-bibliography"))
            // The bibliography lists the whole collection, capped or not.
            #expect(capped.contains("Document 22"), "d22's section is past the cap, so its words are the bibliography's")

            // What goes wrong, in the frame: the app's Preview Unavailable over the problem's words.
            for (address, status, words) in [
                ("\(Self.base)/\(CollectionTests.stranger)/preview", HTTPResponse.Status.notFound, "You have no collection"),
                ("\(path)/preview?zoom=2", .badRequest, "zoom"),
                ("\(path)/preview?timeZone=Mars/Olympus", .badRequest, "not a time zone"),
            ] {
                let refused = try await owner.get(address)
                let text = String(buffer: refused.body)
                #expect(refused.status == status && refused.headers[.contentType] == "text/html; charset=utf-8", "\(address)")
                #expect(text.contains("<h1>Preview Unavailable</h1>") && text.contains(words), "\(address): \(text)")
            }
            try fixture.rows.run("UPDATE collections SET saved_search_id = '\(CollectionTests.stranger)' WHERE upper(id) = '\(berlin.id)'")
            // A smart collection's search needs an index, which this fixture does not serve (S18f).
            let smart = try await owner.get("\(path)/preview")
            #expect(smart.status == .serviceUnavailable && String(buffer: smart.body).contains("Search is not ready yet. Try again in a moment."))
        }
    }

    /// Each format is the file the app's sheet writes, under the name its exporter gives it, in ASCII
    /// and whole; a format this server does not export, an empty collection, a smart one and a zone it
    /// does not know are refused; and RIS of no documents is the sheet's refusal, as BibTeX of none is
    /// an empty file.
    @Test func eachExportIsTheSheetsFileNamedAsItsExporterNamesIt() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.live) { client in
            let owner = Browser(client: client)
            let cafe = try await CollectionTests.made(owner, "Café / Berlin")
            _ = try await CollectionTests.edit(owner, "\(Self.base)/\(cafe.id)/documents", try CollectionTests.documents(["d1", "d2"]))
            for (format, type, suffix) in [("html", "text/html; charset=utf-8", ".html"),
                                           ("docx", "application/vnd.openxmlformats-officedocument.wordprocessingml.document", ".docx"),
                                           ("bibtex", "application/x-bibtex; charset=utf-8", ".bib"),
                                           ("zoteroJSON", "application/x-research-info-systems; charset=utf-8", "-zotero.ris")] {
                let response = try await Self.export(owner, cafe.id, format, timeZone: "Europe/London")
                #expect(response.status == .ok && response.headers[.contentType] == type, "\(format)")
                #expect(response.headers[.contentDisposition]
                    == "attachment; filename=\"Caf_ - Berlin\(suffix)\"; filename*=UTF-8''Caf%C3%A9%20-%20Berlin\(suffix)", "\(format)")
                #expect(response.headers[.cacheControl] == "no-store", "\(format)")
                let bytes = Data(buffer: response.body)
                switch format {
                case "html":
                    let page = String(decoding: bytes, as: UTF8.self)
                    #expect(page.hasPrefix("<!DOCTYPE html>") && page.contains("<title>Café / Berlin</title>"))
                    #expect(Self.count("<section id=\"doc-", in: page) == 2 && !page.contains("citation-card"), "no preview card in an export")
                case "docx":
                    #expect(bytes.starts(with: [0x50, 0x4B, 0x03, 0x04]), "a ZIP package")
                case "bibtex":
                    let text = String(decoding: bytes, as: UTF8.self)
                    #expect(text.hasPrefix("@incollection{frus1961-63v06_d1,") && text.contains("@incollection{frus1961-63v06_d2,"))
                default:
                    let text = String(decoding: bytes, as: UTF8.self)
                    #expect(Self.count("TY  - CHAP", in: text) == 2)
                }
            }

            for format in ["pdf", "HTML"] {
                let refused = try await Self.export(owner, cafe.id, format)
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(format)")
            }
            let zone = try await Self.export(owner, cafe.id, "html", timeZone: "Mars/Olympus")
            #expect(zone.status == .badRequest && problemCode(zone) == "INVALID_FIELD")
            let unknown = try await owner.send(.post, "\(Self.base)/\(cafe.id)/export", #"{"format": "html", "pages": 2}"#)
            #expect(unknown.status == .badRequest && problemCode(unknown) == "UNKNOWN_FIELD")
            let gone = try await Self.export(owner, CollectionTests.stranger, "html")
            #expect(gone.status == .notFound && problemCode(gone) == "COLLECTION_NOT_FOUND")

            let empty = try await CollectionTests.made(owner, "Empty")
            let nothing = try await Self.export(owner, empty.id, "html")
            #expect(nothing.status == .conflict && problemCode(nothing) == "COLLECTION_EMPTY")
            _ = try await CollectionTests.edit(owner, "\(Self.base)/\(empty.id)/blocks", #"{"kind": "heading"}"#)
            let ris = try await Self.export(owner, empty.id, "zoteroJSON")
            #expect(ris.status == .conflict && problemCode(ris) == "NOTHING_TO_EXPORT")
            #expect(try decode(APIProblem.Body.self, ris).detail == "This collection has no documents to send.")
            let bib = try await Self.export(owner, empty.id, "bibtex")
            #expect(bib.status == .ok && bib.body.readableBytes == 0 && bib.headers[.contentDisposition]?.contains("Empty.bib") == true)

            try fixture.rows.run("UPDATE collections SET saved_search_id = '\(CollectionTests.stranger)' WHERE upper(id) = '\(cafe.id)'")
            let smart = try await Self.export(owner, cafe.id, "html")
            #expect(smart.status == .serviceUnavailable && problemCode(smart) == "SEARCH_NOT_READY", "no index serves its search")
        }
    }

    /// The page (L48, PLAN's S33e): the paper a request names lays out the Word file, at the kit's size, and the web page
    /// names none, as the app's sheet sets it aside there; the collection's break between documents and its page
    /// numbers in Word print as the kit writes them; and a paper this server does not print on is refused.
    @Test func thePagePrintsOnThePaperChosenWithTheCollectionsBreakAndNumbers() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            func word(_ paperSize: String? = nil) async throws -> [String: String] {
                let response = try await Self.export(owner, berlin.id, "docx", paperSize: paperSize)
                #expect(response.status == .ok, "\(String(buffer: response.body))")
                return Self.parts(ofWordFile: Array(Data(buffer: response.body)))
            }
            func breaks(_ parts: [String: String]) -> Int { Self.count("<w:pageBreakBefore/>", in: parts["word/document.xml"] ?? "") }

            // Before anything is chosen, each format's own: the Word file names no paper, numbers no page and runs on.
            let plain = try await word()
            #expect(plain["word/document.xml"]?.contains("<w:sectPr/>") == true, "1.0's section, which leaves the page to Word")
            #expect(plain["word/footer1.xml"] == nil && breaks(plain) == 0)

            // The paper the request names, at the kit's size, and its margins.
            let a4 = try await word("a4")
            #expect(a4["word/document.xml"]?.contains(#"<w:pgSz w:w="11906" w:h="16838"/>"#) == true)
            #expect(a4["word/document.xml"]?.contains(#"<w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" "#) == true)
            let letter = try await word("letter")
            #expect(letter["word/document.xml"]?.contains(#"<w:pgSz w:w="12240" w:h="15840"/>"#) == true)

            // The collection's two choices.
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"documentBreak": "newPage", "pageNumbersInWord": true}"#)
            let paged = try await word("a4")
            #expect(paged["word/footer1.xml"]?.contains(#"<w:instrText xml:space="preserve"> PAGE </w:instrText>"#) == true)
            #expect(paged["word/document.xml"]?.contains(#"<w:sectPr><w:footerReference w:type="default" r:id="rIdFooter1"/><w:pgSz w:w="11906""#) == true)
            #expect(breaks(paged) == 1, "d2 begins a page; the body's first item follows the break above")
            let html = String(buffer: try await Self.export(owner, berlin.id, "html", paperSize: "a4").body)
            #expect(html.contains(#"section[id^="doc-"], section[id^="doc-"] + * { break-before: page; }"#), "the printed page's break")
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"documentBreak": "runOn", "pageNumbersInWord": false}"#)
            let runOn = try await word()
            #expect(breaks(runOn) == 0 && runOn["word/footer1.xml"] == nil)
            let ranOn = String(buffer: try await Self.export(owner, berlin.id, "html").body)
            #expect(ranOn.contains(#"section[id^="doc-"] + * { page-break-before: auto; break-before: auto; }"#))

            // The web page names no paper, whatever the request says, as the app's sheet sets it aside there; a paper
            // this server does not print on is refused for every format.
            #expect(try await Self.export(owner, berlin.id, "html", paperSize: "a4").body == Self.export(owner, berlin.id, "html").body)
            for format in ["html", "docx", "bibtex"] {
                let refused = try await Self.export(owner, berlin.id, format, paperSize: "legal")
                #expect(refused.status == .badRequest && problemCode(refused) == "INVALID_FIELD", "\(format)")
                #expect(try decode(APIProblem.Body.self, refused).detail
                    == "paperSize: legal is not a paper size this server prints on: letter, a4.", "\(format)")
            }
            let none = try await owner.send(.post, "\(path)/export", #"{"format": "docx", "paperSize": null}"#)
            #expect(none.status == .ok && Self.parts(ofWordFile: Array(Data(buffer: none.body)))["word/document.xml"]?.contains("<w:sectPr/>") == true,
                    "null, as not chosen")
        }
    }

    /// A document's date line (L43) prints under the title the author gave it, in the preview and the HTML export, and
    /// nowhere while the document has no title of the author's; a section's headnote default (L43) prints the headnote
    /// of each document in the section that sets none of its own, before the collection's default, and a document's
    /// own choice before both.
    @Test func aDateLineAndASectionsHeadnoteDefaultPrint() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", responseText: "The model's takeaway.")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let berlin = try await CollectionTests.made(owner, "Berlin")
            let path = "\(Self.base)/\(berlin.id)"
            let heading = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds[0]
            let documents = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"])).entryIds
            func preview() async throws -> String { String(buffer: try await owner.get("\(path)/preview").body) }

            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(documents[0])", #"{"dateLine": "Moscow, November 9, 1960"}"#)
            #expect(try await !preview().contains("Moscow, November 9, 1960"), "a date line prints only under a title of the author's")
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(documents[0])", #"{"titleOverride": "The first telegram"}"#)
            let titled = try await preview()
            let title = try #require(titled.range(of: "The first telegram"))
            let dateLine = try #require(titled.range(of: "Moscow, November 9, 1960"))
            #expect(title.upperBound <= dateLine.lowerBound, "under the title")
            let exported = String(buffer: try await Self.export(owner, berlin.id, "html").body)
            #expect(exported.contains("The first telegram") && exported.contains("Moscow, November 9, 1960"))

            #expect(try await !preview().contains("The model's takeaway."), "no headnote while the collection's default is off")
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"headnoteDefault": true}"#)
            #expect(try await preview().contains("The model's takeaway."), "d1's headnote, by its section's default")
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(documents[0])", #"{"includeHeadnote": false}"#)
            #expect(try await !preview().contains("The model's takeaway."), "the document's own choice before its section's")
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(documents[0])", #"{"includeHeadnote": null}"#)
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(heading)", #"{"headnoteDefault": false}"#)
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultIncludeHeadnote": true}"#)
            #expect(try await !preview().contains("The model's takeaway."), "the section's default before the collection's")
        }
    }

    /// Each export is kept in the history as `ExportHistoryRecorder` keeps it: the format's raw value,
    /// the documents that went out, the name trimmed or none, the project the user works in; RIS as
    /// the app's Zotero file; and none while Log Research Sessions is off, nor for a refused export.
    @Test func eachExportIsKeptInTheHistoryAsTheAppKeepsIt() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let project = try decode(Project.self, try await owner.send(.post, "/api/v1/me/projects", #"{"name": "Berlin crisis"}"#))
            let briefing = try await CollectionTests.made(owner, "Briefing")
            let path = "\(Self.base)/\(briefing.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#)
            #expect(try await Self.export(owner, briefing.id, "docx").status == .ok)
            #expect(try await Self.export(owner, briefing.id, "zoteroJSON").status == .ok)
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"name": ""}"#)
            #expect(try await Self.export(owner, briefing.id, "html").status == .ok)

            let history = try decode(HistoryPage.self, try await owner.get("/api/v1/me/history"))
            #expect(history.exports.map(\.format) == ["html", "zoteroJSON", "docx"])
            #expect(history.exports.map(\.formatName) == ["HTML", "Zotero RIS (desktop)", "DOCX"])
            #expect(history.exports.map(\.documentCount) == [2, 2, 2])
            #expect(history.exports.map(\.collectionName) == [nil, "Briefing", "Briefing"], "an unnamed collection's export names none")
            #expect(history.exports.allSatisfy { $0.projectId == project.id && $0.exportedAt == UserStoreDate.text(UserDataFixture.now) })

            let refused = try await Self.export(owner, briefing.id, "pdf")
            #expect(refused.status == .badRequest)
            #expect(try decode(HistoryPage.self, try await owner.get("/api/v1/me/history")).totalExports == 3, "a refusal is kept nowhere")
            _ = try await owner.send(.patch, "/api/v1/me/preferences", #"{"researchLoggingEnabled": false}"#)
            #expect(try await Self.export(owner, briefing.id, "bibtex").status == .ok)
            _ = try await owner.send(.patch, "/api/v1/me/preferences", #"{"researchLoggingEnabled": true}"#)
            #expect(try decode(HistoryPage.self, try await owner.get("/api/v1/me/history")).totalExports == 3)
        }
    }

    /// Summary only takes each document's stored summary under the collection's prompt, with the kit's
    /// attribution; a document with none fails the export, named, with the app's reason (S18f), and shows
    /// the kit's placeholder in the preview; with no prompt it is the kit's refusal; and the summaries stored
    /// print once the prompt is gone, as the app's do since FRUS-Explorer#2049 (L35).
    @Test func summaryOnlyTakesTheSummariesStoredAndRefusesTheRest() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let prompt = "AA000000-0000-4000-8000-000000000001"
        try fixture.rows.addPrompt(prompt, name: "Brief")
        try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", promptId: prompt, responseText: "Kennedy writes to Khrushchev.")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let brief = try await CollectionTests.made(owner, "Brief")
            let path = "\(Self.base)/\(brief.id)"
            let both = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultBodyDepth": "summaryOnly"}"#)
            let missing = try await Self.export(owner, brief.id, "html")
            #expect(missing.status == .conflict && problemCode(missing) == "SUMMARY_PROMPT_MISSING")
            #expect(try decode(APIProblem.Body.self, missing).detail
                == "Choose a summary prompt in the collection’s settings, under Documents, to export summaries.")

            _ = try await CollectionTests.detail(owner, .patch, path, #"{"summaryPromptId": "\#(prompt)"}"#)
            let unwritten = try await Self.export(owner, brief.id, "docx")
            #expect(unwritten.status == .conflict && problemCode(unwritten) == "SUMMARY_NOT_STORED")
            let named = try decode(APIProblem.Body.self, unwritten).detail
            #expect(named.hasPrefix("“") && named.hasSuffix("” has no summary stored for this prompt. \(SummariesNotStored.appsReason)"),
                    "d2 alone has none: \(named)")
            let preview = String(buffer: try await owner.get("\(path)/preview").body)
            #expect(preview.contains("Kennedy writes to Khrushchev.") && preview.contains("Summary will be generated at export"))

            _ = try await owner.send(.delete, "\(path)/entries/\(both.entryIds[1])")
            let page = String(buffer: try await Self.export(owner, brief.id, "html").body)
            #expect(page.contains("Kennedy writes to Khrushchev.") && page.contains("AI-generated"))
            #expect(!page.contains("Summary will be generated at export"))
            #expect(try decode(HistoryPage.self, try await owner.get("/api/v1/me/history")).exports.map(\.format) == ["html"],
                    "only the export that was made")

            // What is stored is read first, and the prompt's record is asked for only where a summary must be
            // written (FRUS-Explorer#2049, L35): one the user no longer has leaves the stored summary printing.
            try fixture.rows.run("DELETE FROM prompts")
            let gone = try await Self.export(owner, brief.id, "html")
            #expect(gone.status == .ok && String(buffer: gone.body).contains("Kennedy writes to Khrushchev."))
        }
    }

    /// What each export prints, which the export sheet says for the format chosen (L35, FRUS-Explorer#2273): the kit's
    /// sentence over the documents as the collection composes them, a section's setting reaching its own: how each
    /// prints, and the headnotes, notes and highlights that print with it. BibTeX and RIS cite each, and the
    /// collection file is a copy of the whole. No word cloud is promised, since this server draws none; and no volume is
    /// read to say it.
    @Test func eachExportsSentenceSaysWhatItPrints() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let letters = try await CollectionTests.made(owner, "Letters")
            let path = "\(Self.base)/\(letters.id)"
            let none = "This collection has no documents."
            #expect(try await Self.sentences(owner, letters.id) == Self.said(none, cited: none, copied: none))

            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"includeNotes": true, "includeWordCloud": true}"#)
            let copied = "An editable copy of this collection and its 2 documents."
            #expect(try await Self.sentences(owner, letters.id)
                == Self.said("The full text of 2 documents.", cited: "A citation for each of 2 documents.", copied: copied),
                    "nothing the documents have none of, and no word cloud")

            // What the reader's research adds: a note, a stored summary for a headnote, a highlight.
            try fixture.rows.addNote("6E000000-0000-4000-8000-000000000001")
            let cited = "A citation for each of 2 documents, with your notes."
            #expect(try await Self.sentences(owner, letters.id)
                == Self.said("The full text of 2 documents, with your notes.", cited: cited, copied: copied))
            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", responseText: "The model's takeaway.")
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultIncludeHeadnote": true}"#)
            #expect(try await Self.sentences(owner, letters.id)
                == Self.said("The full text of 2 documents, with headnotes for 1 of 2 and your notes.", cited: cited, copied: copied))
            try fixture.rows.addHighlight("6B000000-0000-4000-8000-000000000001")
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"applyHighlights": true}"#)
            #expect(try await Self.sentences(owner, letters.id)
                == Self.said("The full text of 2 documents, with headnotes for 1 of 2, your notes, and your highlights.", cited: cited, copied: copied))

            // A section that lists its documents: the heading's setting reaches the one under it.
            let section = try await CollectionTests.edit(owner, "\(path)/blocks", #"{"kind": "heading"}"#).entryIds[0]
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d3"]))
            _ = try await CollectionTests.detail(owner, .patch, "\(path)/entries/\(section)", #"{"bodyDepthOverride": "index"}"#)
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultIncludeHeadnote": false, "applyHighlights": false}"#)
            let sectioned = Self.said("3 documents: 2 in full and 1 as a citation, with your notes.",
                                      cited: "A citation for each of 3 documents, with your notes.",
                                      copied: "An editable copy of this collection and its 3 documents.")
            #expect(try await Self.sentences(owner, letters.id) == sectioned)

            // Counted from the collection and the research alone: no volume is asked for.
            let own = SpaceAccess(own: RequestUser(id: "owner", displayName: "Owner", roles: []))
            let parses = CollectionDocumentParses(reader: fixture.server.reader, resources: fixture.server.resources)
            let counted = try await CollectionExportRoutes.sentences(
                for: try await CollectionRoutes.collection(letters.id, of: own.space, in: fixture.store),
                research: try await CollectionResearch.read(for: own, in: fixture.store), resources: fixture.server.resources, parses: parses)
            #expect(counted == sectioned)
            let (read, alone) = (await parses.volumeCount, await parses.parseCount)
            #expect(read == 0 && alone == 0, "no volume is read to say it")

            let unknown = try await owner.get("\(path)/export-sentences?format=html")
            #expect(unknown.status == .badRequest && problemCode(unknown) == "UNKNOWN_PARAMETER")
            let gone = try await owner.get("\(Self.base)/\(CollectionTests.stranger)/export-sentences")
            #expect(gone.status == .notFound && problemCode(gone) == "COLLECTION_NOT_FOUND")
        }
    }

    /// What this server lacks for an export that prints summaries is said with its sentence, before Export, in the words
    /// the export stops with (L35, FRUS-Explorer#2273): that no prompt is chosen, or which documents have no summary
    /// stored under it; nothing once each has one; and nothing for a format that prints none.
    @Test func whatTheServerLacksForAnExportIsSaidInTheWordsItStopsWith() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(fixture) {} }
        let prompt = "AA000000-0000-4000-8000-000000000001"
        try fixture.rows.addPrompt(prompt, name: "Brief")
        try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000001", promptId: prompt, responseText: "Kennedy writes to Khrushchev.")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let brief = try await CollectionTests.made(owner, "Brief")
            let path = "\(Self.base)/\(brief.id)"
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1", "d2"]))
            _ = try await CollectionTests.detail(owner, .patch, path, #"{"defaultBodyDepth": "summaryOnly"}"#)
            func said(lacking lacks: String?) -> CollectionExportRoutes.Sentences {
                Self.said("A summary of each of 2 documents.", cited: "A citation for each of 2 documents.",
                          copied: "An editable copy of this collection and its 2 documents.", lacks: lacks)
            }
            /// What the web page's export is refused with.
            func refusal() async throws -> String {
                let refused = try await Self.export(owner, brief.id, "html")
                #expect(refused.status == .conflict, "\(String(buffer: refused.body))")
                return try decode(APIProblem.Body.self, refused).detail
            }

            let unchosen = "Choose a summary prompt in the collection’s settings, under Documents, to export summaries."
            #expect(try await Self.sentences(owner, brief.id) == said(lacking: unchosen))
            #expect(try await refusal() == unchosen)

            _ = try await CollectionTests.detail(owner, .patch, path, #"{"summaryPromptId": "\#(prompt)"}"#)
            let unwritten = try await refusal()
            #expect(unwritten.hasSuffix("” has no summary stored for this prompt. \(SummariesNotStored.appsReason)"), "d2 alone: \(unwritten)")
            #expect(try await Self.sentences(owner, brief.id) == said(lacking: unwritten))
            #expect(try await Self.export(owner, brief.id, "bibtex").status == .ok, "a format that prints no summary lacks nothing")

            try fixture.rows.addSummary("5A000000-0000-4000-8000-000000000002", documentId: "d2", promptId: prompt, responseText: "He answers.")
            #expect(try await Self.sentences(owner, brief.id) == said(lacking: nil))
            #expect(try await Self.export(owner, brief.id, "html").status == .ok)
        }
    }

    /// The check of every quotation as the export sheet opens: each excerpt against its document's text
    /// as the served index holds it, found, not found, too short or not indexed, in the report's
    /// sentence; nothing to say for a collection with no excerpt; every one uncheckable while no index
    /// is served; and the export goes ahead whatever it says.
    @Test func theQuotationCheckWarnsAndNeverBlocks() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let (_, flat) = try await HighlightTests.page(fixture)
        let phrase = "Allow me to congratulate you on the occasion of your election"
        let (start, end) = try HighlightTests.offsets(of: phrase, in: flat)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let quotes = try await CollectionTests.made(owner, "Quotations")
            let path = "\(Self.base)/\(quotes.id)"
            #expect(try decode(ExcerptCheck.self, try await owner.get("\(path)/excerpt-check")).summary == nil, "no excerpt")
            // From the TEI's page of d1, which the synthetic index stores with other words: not found.
            let version = try await HighlightTests.pageVersion(owner)
            _ = try await CollectionTests.edit(owner, "\(path)/excerpts", try CollectionTests.json([
                "volumeId": Self.volume, "documentId": "d1", "startOffset": start, "endOffset": end, "renderingVersion": version,
            ]))
            // Three more, their texts set as an import could leave them: d2's own words, too few words,
            // and a document the index does not hold.
            for (document, text) in [("d2", "Negotiating began in May… the treaties came."), ("d2", "in May"),
                                     ("d40", "A cable the index never stored.")] {
                let version = try await HighlightTests.pageVersion(owner, Self.volume, document)
                let added = try await CollectionTests.edit(owner, "\(path)/excerpts", try CollectionTests.json([
                    "volumeId": Self.volume, "documentId": document, "startOffset": 0, "endOffset": 12, "renderingVersion": version,
                ]))
                try fixture.rows.run("UPDATE collection_entries SET text = ? WHERE upper(id) = ?", [.text(text), .text(added.entryIds[0])])
            }
            let check = try decode(ExcerptCheck.self, try await owner.get("\(path)/excerpt-check"))
            #expect(check.summary == "One quotation was not found in the document it cites. 1 could not be checked — this server has not indexed its volume. 1 was too short to check.")
            #expect(check.hasFailures && check.verified == 1)
            #expect(check.notFound.map(\.documentId) == ["d1"] && check.notFound.first?.text == phrase)
            #expect(check.notIndexed.map(\.documentId) == ["d40"] && check.inconclusive.map(\.text) == ["in May"])
            _ = try await CollectionTests.edit(owner, "\(path)/documents", try CollectionTests.documents(["d1"]))
            #expect(try await Self.export(owner, quotes.id, "html").status == .ok, "the check never blocks")
        }
        // With no index served, nothing can be checked.
        let unserved = try await UserDataFixture(volumes: [Self.volume])
        defer { withExtendedLifetime(unserved) {} }
        try await unserved.app.test(.router) { client in
            let owner = Browser(client: client)
            let quotes = try await CollectionTests.made(owner, "Quotations")
            let version = try await HighlightTests.pageVersion(owner)
            _ = try await CollectionTests.edit(owner, "\(Self.base)/\(quotes.id)/excerpts", try CollectionTests.json([
                "volumeId": Self.volume, "documentId": "d1", "startOffset": start, "endOffset": end, "renderingVersion": version,
            ]))
            let check = try decode(ExcerptCheck.self, try await owner.get("\(Self.base)/\(quotes.id)/excerpt-check"))
            #expect(check.summary == "1 could not be checked — this server has not indexed its volume." && !check.hasFailures)
        }
    }

    /// Another user's collection has no preview, export, sentence or check for anyone else, live behind the proxy.
    @Test func eachUsersCollectionsAreTheirsAlone() async throws {
        let fixture = try await UserDataFixture(volumes: [Self.volume], auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.live) { client in
            let alice = Browser(client: client, user: "alice")
            let bob = Browser(client: client, user: "bob")
            let mine = try await CollectionTests.made(alice, "Mine")
            _ = try await CollectionTests.edit(alice, "\(Self.base)/\(mine.id)/documents", try CollectionTests.documents(["d1"]))
            #expect(try await Self.export(alice, mine.id, "html").status == .ok)
            let preview = try await bob.get("\(Self.base)/\(mine.id)/preview")
            #expect(preview.status == .notFound && String(buffer: preview.body).contains("Preview Unavailable"))
            let export = try await Self.export(bob, mine.id, "html")
            #expect(export.status == .notFound && problemCode(export) == "COLLECTION_NOT_FOUND")
            for route in ["excerpt-check", "export-sentences"] {
                let asked = try await bob.get("\(Self.base)/\(mine.id)/\(route)")
                #expect(asked.status == .notFound && problemCode(asked) == "COLLECTION_NOT_FOUND", "\(route)")
            }
            #expect(try decode(HistoryPage.self, try await bob.get("/api/v1/me/history")).totalExports == 0)
            #expect(try decode(HistoryPage.self, try await alice.get("/api/v1/me/history")).totalExports == 1)
        }
    }

    /// A volume is read once for the documents a resolve asks of it, the reader's own pass, each built as
    /// the parser builds one asked for alone; a division that is no document, as the preface is, is parsed
    /// alone, as the app parses one; each is kept, a cache of two keeping the last two, until its volume's
    /// file changes; and a volume outside the manifest or the folder is never opened.
    @Test func aVolumeIsReadOnceForTheDocumentsAResolveAsksOfIt() async throws {
        let fixture = try await ServerFixture(volumes: [Self.volume])
        let parses = CollectionDocumentParses(reader: fixture.reader, resources: fixture.resources, capacity: 2)
        let file = fixture.files.volumesDirectory.appendingPathComponent("\(Self.volume).xml")
        let found = await parses.documents(volumeId: Self.volume, documentIds: ["d1", "d2"])
        let (read, alone) = (await parses.volumeCount, await parses.parseCount)
        #expect(Set(found.keys) == ["d1", "d2"] && read == 1 && alone == 0)
        // Each as the app's parse of it alone renders it.
        let wide = CollectionDocumentParses(reader: fixture.reader, resources: fixture.resources)
        let spread = ["d1", "d2", "d40", "d80", "d120"]
        let passed = await wide.documents(volumeId: Self.volume, documentIds: Set(spread))
        for id in spread {
            let alone = try #require(try await FRUSDocumentParser().parseDocument(documentId: id, volumeURL: file), "\(id)")
            var converter = ASTToRenderNodeConverter(volumeId: Self.volume)
            var other = ASTToRenderNodeConverter(volumeId: Self.volume)
            let html = { (model: FRUSDocumentRenderModel) in FRUSRenderNodeHTMLSerializer().serialize(model) }
            #expect(html(converter.convert(try #require(passed[id], "\(id)"))) == html(other.convert(alone)), "\(id)")
        }

        // Kept: asked again, nothing is read.
        _ = await parses.documents(volumeId: Self.volume, documentIds: ["d1", "d2"])
        #expect(await parses.volumeCount == 1)
        // A division that is no document, the preface, or an id the volume lacks, is parsed alone.
        let preface = await parses.documents(volumeId: Self.volume, documentIds: ["preface", "d999"])
        #expect(await parses.parseCount == 2 && preface["preface"] != nil && preface["d999"] == nil)
        #expect(await parses.documents(volumeId: "frus1894Nicaragua", documentIds: ["d1"]).isEmpty, "not mounted")
        #expect(await parses.documents(volumeId: "../\(Self.volume)", documentIds: ["d1"]).isEmpty, "no manifest id")
        // The cache keeps two: d1 went for the preface and d999, and is read again; so is a changed file.
        _ = await parses.documents(volumeId: Self.volume, documentIds: ["d1"])
        #expect(await parses.volumeCount == 3)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_000_000)], ofItemAtPath: file.path)
        _ = await parses.documents(volumeId: Self.volume, documentIds: ["d1"])
        #expect(await parses.volumeCount == 4)
    }
}
