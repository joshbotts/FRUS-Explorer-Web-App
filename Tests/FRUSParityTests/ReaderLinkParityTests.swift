// The reader's page links and person counts through the API, on the real Import path, against the
// app's own stores over the writable fixture index: what the server answers from its immutable
// opens is what the app's opens answer. Since PLAN's S35a every page link the three fixture volumes
// print, in arabic numerals, in Roman numerals or by a break's id, goes where the kit's `PageLink`
// sends it from where the app's readers ask it, a line of a volume's Contents among them, and the
// volume's page in Browse says why a link brought the reader there, in the app's words.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import HummingbirdTesting
import ParityFormat
import Testing

@testable import FRUSLightAPI

@Suite struct ReaderLinkParityTests {
    /// The link route's address for a link in `document` of `volume`.
    static func uri(_ href: String, volume: String, document: String = "d1") -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "*-._")
        return "/api/v1/volumes/\(volume)/documents/\(document)/link?href=\(href.addingPercentEncoding(withAllowedCharacters: allowed)!)"
    }

    /// The volumes the app's catalogue publishes, its bundled `manifest.json`, which the server reads too.
    static func catalogue() throws -> Set<String> {
        Set(try FixedVolumeCatalogue(contentsOf: ServedFixture.resources.appendingPathComponent("manifest.json")).citableEntries.map(\.volumeId))
    }

    /// The page on history.state.gov that the volume's page in Browse offers when `link` opens it, as the app's readers
    /// ask the kit for it (`FollowedPageLink.printedPageSource`): whether the catalogue publishes the volume, none of
    /// these side-loaded, and the device's copy of it, here the fixture's TEI, which the served fixture mounts.
    static func printed(_ link: PageLink, catalogue: Set<String>) async -> URL? {
        let volume: String
        switch link {
        case .document:
            return nil
        case .volume(let id, _), .unopenedPage(let id, _):
            volume = id
        }
        let file = Repository.layout.tei.appendingPathComponent("\(volume).xml")
        return await link.printedPage(inCatalogue: catalogue.contains(volume),
                                      volumeFile: FileManager.default.fileExists(atPath: file.path) ? file : nil)
    }

    /// Holds the route's answer for a page link to where the app's readers' `follow(_:printedPage:)` goes for `link`:
    /// a document or a division opens as a cross-reference to it does; the volume opens as a link to the whole volume
    /// does (`WholeVolumeLink`), and in Browse its page says why and which page, as `FollowedPageLink` keeps them, with
    /// `printed`, the printed page it offers, under the line.
    static func checkAnswer(_ answer: ReaderLinkTarget, goesTo link: PageLink, printed: URL?, catalogue: Set<String>,
                            _ comment: String, sourceLocation: SourceLocation = #_sourceLocation) {
        let opened: String
        let followed: ReaderLinkTarget.FollowedPage?
        switch link {
        case .document(let volume, let document):
            #expect(answer.destination?.volumeId == volume && answer.destination?.documentId == document
                    && answer.destination?.footnoteAnchor == nil, "\(comment)", sourceLocation: sourceLocation)
            #expect(answer.volumeId == nil && answer.wholeVolumeLink == nil && answer.followedPage == nil,
                    "\(comment)", sourceLocation: sourceLocation)
            return
        case .volume(let volume, let page):
            opened = volume
            followed = page.map { .init(reason: "notIndexed", page: String($0), printedPage: printed?.absoluteString) }
        case .unopenedPage(let volume, let page):
            opened = volume
            followed = .init(reason: "unopened", page: page, printedPage: printed?.absoluteString)
        }
        #expect(answer.destination == nil && answer.volumeId == opened, "\(comment)", sourceLocation: sourceLocation)
        switch WholeVolumeLink.destination(for: opened, inCatalogue: catalogue.contains(opened)) {
        case .browse?:
            #expect(answer.wholeVolumeLink == "browse" && answer.followedPage == followed,
                    "\(comment): \(String(describing: answer.followedPage))", sourceLocation: sourceLocation)
        case .web(let url)?:
            #expect(answer.wholeVolumeLink == "web" && answer.url == url.absoluteString && answer.followedPage == nil,
                    "\(comment)", sourceLocation: sourceLocation)
        case nil:
            #expect(answer.wholeVolumeLink == nil && answer.followedPage == nil, "\(comment)", sourceLocation: sourceLocation)
        }
    }

    /// Every arabic page of every fixture volume, one past the last and page 0, lands where the kit's
    /// `PageLink` sends a link to it with the app's `PageRangeStore` as the device's page index: on
    /// the document the store places there, and so do page links whose footnotes name a number or a
    /// day, which choose among the documents that begin on one page. Since the kit's L39 and L72
    /// (FRUS-Explorer#2112) a page no document holds opens the division that begins on it, else the one
    /// that prints it, and a page that nothing opens, the kit's `.unopenedPage`, opens the volume's page
    /// in Browse, which says so and offers the page on history.state.gov where the server's copy of the
    /// volume prints it (#2075, #2107). So does a break named by its id alone that the index holds none
    /// of: no fixture volume names a break so. Every page is sent from the volume's Contents too where a
    /// line there opens something else, what begins on the page before what the page is printed in
    /// (`fromContents:`, #2074, L72). The index holds the three volumes, so no page of theirs opens the
    /// volume as a volume off the device does.
    @Test func everyPageLinkLandsWhereTheAppsStorePlacesIt() async throws {
        let built = try await FixtureIndex.value()
        let store = try PageRangeStore(databaseURL: built.index.database)
        let map = try JSONDecoder().decode(CitedPageMap.self,
                                           from: Data(contentsOf: ServedFixture.resources.appendingPathComponent("cited-page-map.json")))
        let catalogue = try Self.catalogue()
        /// Where the app's readers send a link to `page` of `volume`, a volume on the device, outside its Contents.
        func landing(_ page: Int, in volume: String, citing: PageCitationHint?) async -> PageLink {
            let link = await PageLink.destination(page: page, volumeId: volume, citing: citing, onDevice: true,
                                                  store: store, map: { map })
            switch link {
            case .document(let landed, _):
                #expect(landed == volume)
            case .volume:
                Issue.record("page \(page) of \(volume), on the device, opens the volume")
            case .unopenedPage(let landed, let named):
                #expect(landed == volume && named == String(page))
            }
            return link
        }
        let index = try SQLiteConnection(built.copy.path, readOnly: true)
        defer { index.close() }
        // Each link is sent from `document` of `from`, and names `page`, or a break, of `volume`.
        var cases: [(from: String, document: String, volume: String, href: String, page: Int?, expected: PageLink)] = []
        var contentsMoved = 0
        for volume in ParityFixtures.volumes {
            let last = Int(try index.scalar(
                "SELECT MAX(page_number_int) FROM page_ranges WHERE volume_id = ? AND page_number_type = 'arabic'", [.text(volume)])?.integer ?? 0)
            // The volume's Contents, whose lines the readers ask the kit about with `fromContents:`.
            let structure = try await built.index.pipeline.cachedVolumeStructure(forVolumeId: volume)
            #expect(structure?.isContents(sectionId: "toc") == true && structure?.isContents(sectionId: "d1") == false,
                    "\(volume)'s Contents is its toc")
            for page in 0...(last + 1) {
                let href = "frusexplorer://doc/%23pg_\(page)"
                let outside = await landing(page, in: volume, citing: nil)
                cases.append((volume, "d1", volume, href, page, outside))
                let contents = await PageLink.destination(page: page, volumeId: volume, citing: nil, onDevice: true,
                                                          store: store, map: { map }, fromContents: true)
                if contents != outside {
                    contentsMoved += 1
                    cases.append((volume, "toc", volume, href, page, contents))
                }
            }
            // A break named by its id alone, as frus1943CairoTehran names its charts', which the volume does not hold.
            let chart = await PageLink.destination(pageAnchor: "pg-seq-1-chart-1", volumeId: volume, onDevice: true, store: store)
            #expect(chart == .unopenedPage(volumeId: volume, page: nil))
            cases.append((volume, "d1", volume, "frusexplorer://doc/%23pg-seq-1-chart-1", nil, chart))
        }
        // Footnote hints, in the serializer's form, where several documents begin on the page.
        let hinted: [(volume: String, page: Int, query: String, named: String)] = [
            ("frus1961-63v06", 2, "day=1-20", "d3"), ("frus1961-63v06", 2, "no=3", "d3"),
            ("frus1961-63v06", 2, "day=1-20-1962", "d2"), ("frus1961-63v06", 2, "no=3&day=11-10", "d3"),
            ("frus1894Nicaragua", 15, "day=3-6", "d8"), ("frus1894Nicaragua", 15, "no=10&day=3-6", "d10"),
        ]
        for hint in hinted {
            let items = URLComponents(string: "x:?\(hint.query)")?.queryItems ?? []
            let expected = await landing(hint.page, in: hint.volume, citing: PageCitationHint(queryItems: items))
            #expect(expected == .document(volumeId: hint.volume, documentId: hint.named),
                    "the app's store, \(hint.volume) page \(hint.page) with \(hint.query)")
            cases.append((hint.volume, "d1", hint.volume, "frusexplorer://doc/%23pg_\(hint.page)?\(hint.query)", hint.page, expected))
        }
        // A page of another indexed volume, named as the serializer names it, from frus1961-63v06,
        // whose own pages 9 and 15 hold other documents: the lookup is in the volume the link names.
        for (page, query) in [(9, ""), (15, "?no=10&day=3-6")] {
            let items = URLComponents(string: "x:\(query)")?.queryItems ?? []
            let expected = await landing(page, in: "frus1894Nicaragua", citing: PageCitationHint(queryItems: items))
            let local = await landing(page, in: "frus1961-63v06", citing: PageCitationHint(queryItems: items))
            guard case .document = expected, case .document = local else {
                Issue.record("Nicaragua's page \(page) and v06's each hold a document")
                continue
            }
            #expect(expected != local, "Nicaragua's page \(page) and v06's hold different documents")
            cases.append(("frus1961-63v06", "d1", "frus1894Nicaragua",
                          "frusexplorer://doc/frus1894Nicaragua%23pg_\(page)/frus1894Nicaragua\(query)", page, expected))
        }
        let pairs = cases
        let answers = try await ServedFixture.run { client, _ in
            var answers: [ReaderLinkTarget] = []
            for item in pairs {
                answers.append(try ServedFixture.decode(ReaderLinkTarget.self,
                                                        try await client.execute(uri: Self.uri(item.href, volume: item.from, document: item.document),
                                                                                 method: .get)))
            }
            return answers
        }
        var landed = 0
        var unopened: [String] = []
        var offered: [String] = []
        for (item, answer) in zip(pairs, answers) {
            let comment = "\(item.from)/\(item.document) \(item.href)"
            #expect(answer.kind == "page" && answer.pageVolumeId == item.volume && answer.page == item.page, "\(comment)")
            let printed = await Self.printed(item.expected, catalogue: catalogue)
            Self.checkAnswer(answer, goesTo: item.expected, printed: printed, catalogue: catalogue, comment)
            switch item.expected {
            case .document:
                landed += 1
            case .unopenedPage:
                unopened.append("\(item.volume) \(item.href)")
                if printed != nil { offered.append("\(item.volume) \(item.href)") }
            case .volume:
                break
            }
        }
        #expect(landed > 600, "most pages of the three volumes place a document")
        // Nothing opens page 0 of a volume, nor a break named by an id it lacks; nor the page past the last that
        // `page_ranges` holds of Nicaragua (208) and of ve09p1 (363), which neither volume prints, where v06's (315)
        // begins its Index; nor Nicaragua's blank page [4], between the President's message and the Contents, outside
        // every division, which alone of these a volume prints, and so offers on history.state.gov.
        let chart = "frusexplorer://doc/%23pg-seq-1-chart-1"
        let expectedUnopened: Set<String> = [
            "frus1961-63v06 frusexplorer://doc/%23pg_0", "frus1961-63v06 \(chart)",
            "frus1894Nicaragua frusexplorer://doc/%23pg_0", "frus1894Nicaragua frusexplorer://doc/%23pg_4",
            "frus1894Nicaragua frusexplorer://doc/%23pg_208", "frus1894Nicaragua \(chart)",
            "frus1969-76ve09p1 frusexplorer://doc/%23pg_0", "frus1969-76ve09p1 frusexplorer://doc/%23pg_363",
            "frus1969-76ve09p1 \(chart)",
        ]
        #expect(unopened.count == expectedUnopened.count && Set(unopened) == expectedUnopened, "unopened \(unopened)")
        #expect(offered == ["frus1894Nicaragua frusexplorer://doc/%23pg_4"], "offered \(offered)")
        print("page links through the API: \(pairs.count) links, \(landed) placed on a document or a division, \(contentsMoved) of them sent from the Contents, where a line opens what begins on its page, and \(unopened.count) on a page nothing opens (\(unopened.joined(separator: "; "))), offered on history.state.gov for \(offered.joined(separator: ", ")), every one where PageLink sends it with the app's store")
    }

    /// Every page link the three fixture volumes print, on every page the reader opens (the kit's serializer's
    /// pages, `fixtures/golden/render`), read through the API, goes where the app's readers send it: the kit's `PageLink`
    /// for the link's form, an arabic page, a page of the front matter in Roman numerals (F7, L39) or a break named by its
    /// id (#2075), as both readers ask it, with the volumes the index holds as the device's and the app's `PageRangeStore`
    /// over the index; for a line of the volume's own Contents, what begins on its page first (`fromContents:`, #2074,
    /// L72), which the readers decide from the index's structure of the section they show; and on the volume's page in
    /// Browse, why and which page, with the printed page the kit offers there (#2107). The Contents of frus1961-63v06 and
    /// frus1969-76ve09p1 link their Preface and lists by Roman numerals, and v06's its Index by its first page, which the
    /// browser app's spec follows (web/e2e/page-links.spec.ts); frus1894Nicaragua's lists its documents by their pages.
    @Test func everyPageLinkTheFixturesPrintGoesWhereTheAppsReadersSendIt() async throws {
        let rendered = Repository.layout.golden.appendingPathComponent("render/html")
        var links: [(volume: String, document: String, href: String)] = []
        for volume in ParityFixtures.volumes {
            let folder = rendered.appendingPathComponent(volume)
            for file in try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() where file.hasSuffix(".html") {
                let html = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
                var seen = Set<String>()
                for match in html.matches(of: /href="(frusexplorer:\/\/doc\/[^"]*)"/) {
                    let href = String(match.1).replacingOccurrences(of: "&amp;", with: "&")
                    guard seen.insert(href).inserted, let url = URL(string: href),
                          case .crossReference(let target, let hrefVolume, _)? = FRUSURLScheme.readerLink(from: url) else { continue }
                    switch FRUSURLScheme.resolveCrossRefTarget(target, volumeId: hrefVolume) {
                    case .page, .romanPage, .pageAnchor:
                        links.append((volume, String(file.dropLast(".html".count)), href))
                    default:
                        continue
                    }
                }
            }
        }
        let built = try await FixtureIndex.value()
        let store = try PageRangeStore(databaseURL: built.index.database)
        let map = try JSONDecoder().decode(CitedPageMap.self,
                                           from: Data(contentsOf: ServedFixture.resources.appendingPathComponent("cited-page-map.json")))
        let catalogue = try Self.catalogue()
        var structures: [String: VolumeStructure] = [:]
        for volume in ParityFixtures.volumes {
            let structure = try await built.index.pipeline.cachedVolumeStructure(forVolumeId: volume)
            structures[volume] = try #require(structure, "the index holds \(volume)'s structure")
        }
        // Where the app's readers send each link, as `resolvePageReference`, `resolveRomanPageReference` and
        // `resolvePageAnchorReference` ask the kit, and the page the answer names.
        var expected: [(link: PageLink, form: String, page: Int?, pageVolume: String, contents: Bool, printed: URL?)] = []
        var movedByContents = 0
        for link in links {
            guard let url = URL(string: link.href),
                  case .crossReference(let target, let hrefVolume, let citing)? = FRUSURLScheme.readerLink(from: url) else { continue }
            let destination: PageLink
            let form: String
            var page: Int?
            let pageVolume: String
            var contents = false
            switch FRUSURLScheme.resolveCrossRefTarget(target, volumeId: hrefVolume) {
            case .page(let otherVolume, let number):
                pageVolume = otherVolume ?? link.volume
                form = "arabic"
                page = number
                contents = pageVolume == link.volume && structures[link.volume]?.isContents(sectionId: link.document) == true
                destination = await PageLink.destination(page: number, volumeId: pageVolume, citing: citing,
                                                         onDevice: ParityFixtures.volumes.contains(pageVolume),
                                                         store: store, map: { map }, fromContents: contents)
                if contents {
                    let outside = await PageLink.destination(page: number, volumeId: pageVolume, citing: citing, onDevice: true,
                                                             store: store, map: { map })
                    if outside != destination { movedByContents += 1 }
                }
            case .romanPage(let otherVolume, let number):
                pageVolume = otherVolume ?? link.volume
                form = "roman"
                contents = pageVolume == link.volume && structures[link.volume]?.isContents(sectionId: link.document) == true
                destination = await PageLink.destination(romanPage: number, volumeId: pageVolume,
                                                         onDevice: ParityFixtures.volumes.contains(pageVolume), store: store)
            case .pageAnchor(let otherVolume, let anchor):
                pageVolume = otherVolume ?? link.volume
                form = "anchor"
                destination = await PageLink.destination(pageAnchor: anchor, volumeId: pageVolume,
                                                         onDevice: ParityFixtures.volumes.contains(pageVolume), store: store)
            default:
                Issue.record("\(link.href) is no page link")
                continue
            }
            expected.append((destination, form, page, pageVolume, contents, await Self.printed(destination, catalogue: catalogue)))
        }
        let asked = links
        let answers = try await ServedFixture.run { client, _ in
            var answers: [ReaderLinkTarget] = []
            for link in asked {
                answers.append(try ServedFixture.decode(ReaderLinkTarget.self,
                                                        try await client.execute(uri: Self.uri(link.href, volume: link.volume, document: link.document), method: .get)))
            }
            return answers
        }
        #expect(answers.count == expected.count)
        var forms: [String: Int] = [:]
        var landings: [String: Int] = [:]
        var contentsLines = 0
        for ((link, answer), kit) in zip(zip(links, answers), expected) {
            let comment = "\(link.volume)/\(link.document) \(link.href)"
            #expect(answer.kind == "page" && answer.pageVolumeId == kit.pageVolume && answer.page == kit.page, "\(comment)")
            Self.checkAnswer(answer, goesTo: kit.link, printed: kit.printed, catalogue: catalogue, comment)
            forms[kit.form, default: 0] += 1
            if kit.contents { contentsLines += 1 }
            switch kit.link {
            case .document(let volume, _): landings[volume == link.volume ? "here" : "elsewhere", default: 0] += 1
            case .volume: landings["volume", default: 0] += 1
            case .unopenedPage: landings["unopened", default: 0] += 1
            }
        }
        // The two lines the browser app's spec follows, from v06's Contents: its Preface and its Index.
        for (href, section) in [("frusexplorer://doc/%23pg_III", "preface"), ("frusexplorer://doc/%23pg_315", "index")] {
            let line = zip(links, answers).first { $0.0.volume == "frus1961-63v06" && $0.0.document == "toc" && $0.0.href == href }?.1
            #expect(line?.destination?.volumeId == "frus1961-63v06" && line?.destination?.documentId == section, "v06's Contents line \(href)")
        }
        // Every link in the front matter's numbering is a Contents line, and no fixture names a break by its id. No
        // Contents line of theirs names a page where what begins on it is not what the page is printed in: the test
        // above sends each page of the store where that differs from the Contents.
        #expect(links.count == 423 && forms == ["arabic": 412, "roman": 11] && contentsLines == 112 && movedByContents == 0,
                "\(links.count) links, \(forms), \(contentsLines) Contents lines, \(movedByContents) moved")
        #expect(landings == ["here": 392, "elsewhere": 19, "volume": 12], "\(landings)")
        print("page links the fixtures print, through the API: \(links.count) (\(forms.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", "))), \(contentsLines) of them Contents lines, \(movedByContents) of which open what begins on the page in place of what the page is printed in; \(landings.sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", ")), every one where PageLink sends it from where the app's readers ask it")
    }

    /// The words the volume's page in Browse says when a page link opened it, the app's `FollowedPageLink.notice` and
    /// `printedPageTitle`, and the lines of both readers and of `VolumeView` that decide them, read from the app's source
    /// at the pin, with the server's lines that follow them and the browser app's: a page of a volume off the device,
    /// here one the server's index does not hold, which a server's line words; a page that nothing in a volume on the
    /// device opens, named as the link names it or, for a break named by its id, not named; and the printed page under
    /// either line. A pin move that changes one fails here until the web follows it.
    @Test func theFollowedPagesWordsAndLinesAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let handler = try sources.app("TEI/FRUSURLSchemeHandler.swift")
        let notDownloaded = "You followed a link to page %lld of this volume, which isn’t downloaded."
        let unopened = "You followed a link to page %@ of this volume. No document or section that the app can open is printed on that page, so the volume’s contents are shown instead."
        let noPage = "You followed a link to a page of this volume. No document or section that the app can open is printed on that page, so the volume’s contents are shown instead."
        let printed = "Open Page %@ on history.state.gov"
        for (key, value) in [("browser.volume.followedPage %lld", notDownloaded), ("browser.volume.followedPage.unopened %@", unopened),
                             ("browser.volume.followedPage.unopened.noPage", noPage), ("browser.volume.followedPage.printed %@", printed)] {
            #expect(NoteViewParityTests.writes(handler, key, value), "FRUSURLSchemeHandler.swift writes \(key) as \(value)")
        }
        NoteViewParityTests.expect(handler, holds: [
            // The printed page's title names the page as the link names it, and a break named by its id names none.
            "guard printedPage != nil else { return nil } let page: String switch reason { case .notDownloaded(let number): page = String(number) case .unopened(let named?): page = named case .unopened(nil): return nil }",
            // The catalogue's word and the device's copy of the volume, which the kit's `printedPage` reads.
            "return (entry != nil && entry?.provenance != .sideloaded, appState.downloadManager?.volumeURL(for: volumeId))",
            "var opensNothingInTheVolume: Bool { if case .unopened = reason { return true } return false }",
        ], file: "FRUSURLSchemeHandler.swift")
        // Both readers ask the kit from the section they show, and follow its answer alike.
        for reader in ["DocumentView/DocumentView.swift", "App/MacDocumentView.swift"] {
            NoteViewParityTests.expect(try sources.app(reader), holds: [
                "let structure = volumeId == shown.volumeId ? ((try? await pipeline?.cachedVolumeStructure(forVolumeId: volumeId)) ?? nil) : nil",
                "let destination = await PageLink.destination(page: page, volumeId: volumeId, citing: citing, onDevice: onDevice, store: store, map: { CitedPageMapStore.shared }, fromContents: structure?.isContents(sectionId: shown.sectionId) ?? false)",
                "let destination = await PageLink.destination(romanPage: page, volumeId: volumeId, onDevice: onDevice, store: store)",
                "let destination = await PageLink.destination(pageAnchor: anchor, volumeId: volumeId, onDevice: onDevice, store: store)",
                "let printed = await destination.printedPage(inCatalogue: source.inCatalogue, volumeFile: source.volumeFile)",
                "case .volume(let volumeId, let page): openCrossRefVolume(volumeId, followed: page.map { FollowedPageLink.Reason.notDownloaded(page: $0) }, printedPage: printedPage)",
                "openCrossRefVolume(volumeId, followed: .unopened(page: page), printedPage: printedPage)",
            ], file: reader)
        }
        // Browse's volume page: the line for a page nothing opens first, above the volume's contents, and the line for a
        // volume off the device under its download's heading, each with the printed page under it.
        NoteViewParityTests.expect(try sources.app("Browser/VolumeView.swift"), holds: [
            "if let followed = appState.followedPageLink, followed.volumeId == volume.volumeId, followed.opensNothingInTheVolume { Section { Label(followed.notice, systemImage: \"info.circle\") .font(.callout)",
            "FollowedPrintedPageButton(followed: followed) } } if followedHere { volumeStructureSection }",
            "!followed.opensNothingInTheVolume { Text(followed.notice) .font(.callout)",
            "if let url = followed.printedPage, let title = followed.printedPageTitle {",
        ], file: "VolumeView.swift")
        // The server's: the same questions of the kit, and the reasons it keeps for the browser app.
        NoteViewParityTests.expect(try SearchSetParityTests.server("Sources/FRUSLightAPI/ReaderLinks.swift"), holds: [
            "fromContents = structure.isContents(sectionId: documentId)",
            "try await follow(await PageLink.destination(page: page, volumeId: pageVolume, citing: citing, onDevice: Self.holds(served, pageVolume), store: served?.pages, map: { resources.citedPages }, fromContents: fromContents),",
            "try await follow(await PageLink.destination(romanPage: page, volumeId: pageVolume, onDevice: Self.holds(served, pageVolume), store: served?.pages),",
            "try await follow(await PageLink.destination(pageAnchor: anchor, volumeId: pageVolume, onDevice: Self.holds(served, pageVolume), store: served?.pages),",
            "case .volume(let landingVolume, let page): opened = landingVolume target.followedPage = page.map { .init(reason: \"notIndexed\", page: String($0)) }",
            "case .unopenedPage(let landingVolume, let page): opened = landingVolume target.followedPage = .init(reason: \"unopened\", page: page)",
            "inCatalogue: entry != nil && entry?.provenance != .sideloaded,",
        ], file: "ReaderLinks.swift")
        // The browser app's words: the app's, with the page in place of its placeholder, and for a volume off the device
        // a server's, which says whether it has the volume's TEI.
        let browse = try NoteViewParityTests.block("browse", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        NoteViewParityTests.expect(browse, holds: [
            "followedPageUnopened: (page?: string) => page === undefined ? '\(noPage)' : `\(unopened.replacingOccurrences(of: "%@", with: "${page}"))`,",
            "followedPagePrinted: (page: string) => `\(printed.replacingOccurrences(of: "%@", with: "${page}"))`,",
            "followedPage: (page: string, teiAvailable: boolean) => `You followed a link to page ${page} of this volume, which ${teiAvailable ? 'this server hasn’t indexed' : 'isn’t on this server'}.`,",
        ], file: "copy.ts")
        NoteViewParityTests.expect(try sources.web("browse/VolumeScreen.tsx"), holds: [
            "{followed?.reason === 'unopened' && (<FollowedPageNotice followed={followed}>{copy.browse.followedPageUnopened(followed.page)}</FollowedPageNotice>)}",
            "{followed?.reason === 'notIndexed' && followed.page !== undefined && !data.indexed && (<FollowedPageNotice followed={followed}>{copy.browse.followedPage(followed.page, data.teiAvailable)}</FollowedPageNotice>)}",
            "{followed.printedPage && followed.page !== undefined && (",
        ], file: "VolumeScreen.tsx")
    }

    /// What Browse's list of volumes says when it is empty, by what emptied it, read from the app's source at the pin: the
    /// sentence of its first page's search for text that matches no volume, and the two of a subseries's page, whose
    /// filters let none through, or whose downloaded-only filter alone hides them all (L162). The browser app's one list
    /// has a box for the text, a menu of the subseries and a checkbox for the volumes the server indexes, which stands in
    /// that filter's place and which its sentence names. Where it alone hides them, each offers Show All Volumes, which
    /// turns it off and leaves the rest (PLAN's S42b).
    @Test func theEmptyListOfVolumesSaysWhatEmptiedItAsTheAppsDoes() throws {
        let sources = NoteViewParityTests.Sources()
        let (corpus, subseries) = (try sources.app("Browser/CorpusView.swift"), try sources.app("Browser/SubseriesView.swift"))
        let heading = "No Matching Volumes", text = "No volume title or number matches this search.", filters = "No volumes match the current filters."
        #expect(NoteViewParityTests.writes(corpus, "browser.corpus.search.none", heading))
        #expect(NoteViewParityTests.writes(corpus, "browser.corpus.search.emptyDetail", text))
        #expect(NoteViewParityTests.writes(subseries, "browser.subseries.noResults", heading))
        #expect(NoteViewParityTests.writes(subseries, "browser.subseries.empty.filters", filters))
        #expect(NoteViewParityTests.writes(subseries, "browser.subseries.empty.downloadedOnly",
                                           "This list shows downloaded volumes only, and none of these is downloaded."))
        NoteViewParityTests.expect(subseries, holds: [
            "if volumes.isEmpty { let reason = vm.emptyReason(for: group.subseries, within: filterState) Text(reason.sentence)",
            "Button(String(localized: \"library.empty.showAll\", defaultValue: \"Show All Volumes\")) { appState.filterDownloadedOnly = false }",
        ], file: "SubseriesView.swift")
        NoteViewParityTests.expect(try sources.app("Browser/BrowserViewModel.swift"), holds: [
            "guard filterDownloadedOnly, downloadManager != nil else { return .noMatch } return ScopeAxis.scopedVolumes(taggedVolumes(for: subseries), state: scope).isEmpty ? .noMatch : .noneDownloaded",
        ], file: "BrowserViewModel.swift")
        NoteViewParityTests.expect(try NoteViewParityTests.block("browse", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")), holds: [
            "noMatches: '\(heading)',", "noMatchesDetail: '\(text)',", "noMatchesFilters: '\(filters)',",
            "noneIndexed: 'This list shows indexed volumes only, and none of these is indexed on this server.',", "showAll: 'Show All Volumes',",
        ], file: "copy.ts")
        NoteViewParityTests.expect(subseries, holds: ["if reason == .noneDownloaded {"], file: "SubseriesView.swift")
        NoteViewParityTests.expect(try sources.web("browse/CatalogueScreen.tsx"), holds: [
            "{matching.length > 0 && (<button type=\"button\" onClick={() => { indexedOnly.current?.focus(); update({ indexed: undefined }); }} > {copy.browse.showAll} </button>)}",
            "if (matching > 0) return copy.browse.noneIndexed; return subseries === undefined ? copy.browse.noMatchesDetail : copy.browse.noMatchesFilters;",
            "const shown = search.indexed ? matching.filter((volume) => volume.indexed) : matching;",
            "<h2>{copy.browse.noMatches}</h2> <p>{emptyListDetail(matching.length, search.subseries)}</p>",
        ], file: "CatalogueScreen.tsx")
    }

    /// What a volume's page and its sections' say once the volume, one added from a file, has been removed (L162, PLAN's
    /// S42b): the app's title, and a sentence of the web's own, since an admin adds a volume here and the reader can't.
    @Test func aRemovedVolumesPageSaysSoAsTheAppsDoes() throws {
        let sources = NoteViewParityTests.Sources()
        let presence = try sources.app("Browser/CorpusVolumePresence.swift")
        #expect(NoteViewParityTests.writes(presence, "browser.volume.removed", "Volume Removed"))
        #expect(NoteViewParityTests.writes(presence, "browser.volume.removed.detail",
                                           "You added this volume from your own file, so the app can’t download it. To read it again, add that file in Settings → Volumes & Storage."))
        NoteViewParityTests.expect(try sources.app("Browser/VolumeView.swift"), holds: [
            "Label(VolumeRemovedCopy.title, systemImage: VolumeRemovedCopy.symbol)", "Text(VolumeRemovedCopy.detail)",
        ], file: "VolumeView.swift")
        NoteViewParityTests.expect(try NoteViewParityTests.block("browse", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")), holds: [
            "removed: 'Volume Removed',",
            "removedDetail: 'An admin added this volume to this server from a file, and has since removed it. To read it again, ask the person who runs this server to add that file.',",
        ], file: "copy.ts")
        NoteViewParityTests.expect(try sources.web("browse/VolumeRemoved.tsx"), holds: [
            "<h2>{copy.browse.removed}</h2> <p>{copy.browse.removedDetail}</p>",
            "return query.data !== undefined && query.error instanceof ApiError && query.error.code === 'VOLUME_NOT_FOUND';",
        ], file: "VolumeRemoved.tsx")
        for screen in ["browse/VolumeScreen.tsx", "browse/SectionScreen.tsx", "graph/VolumeGraphScreen.tsx"] {
            NoteViewParityTests.expect(try sources.web(screen), holds: ["<VolumeRemoved />"], file: screen)
        }
    }

    /// Every link in the fixture volumes' pages to a printed page of another volume, read through the
    /// API, goes where the kit's `PageLink` sends it with the volume not on the device, and so where
    /// the app's readers send it (#1778, joshbotts/FRUS-Explorer#1784): this server holds only the
    /// three fixture volumes, so the bundled page map answers for each. Where the map names a
    /// document on the page, read as one page with the link's hint, the link lands on it, in a volume
    /// the server holds neither the TEI nor the index of; where it names none, the link opens the
    /// volume, as a link to the whole volume opens it, in Browse, which names the page and offers it on
    /// history.state.gov.
    ///
    /// 1.0's index resolves such a reference under rule C (#1747) through the same map. It stores the
    /// reference against the document the map names, unless the link ends a range across documents,
    /// which the index leaves on the page, as it leaves every page the map names nothing on.
    @Test func everyPageLinkIntoAnotherVolumeIsWhereTheIndexStoresIt() async throws {
        let rendered = Repository.layout.golden.appendingPathComponent("render/html")
        var links: [(volume: String, document: String, href: String)] = []
        for volume in ParityFixtures.volumes {
            let folder = rendered.appendingPathComponent(volume)
            for file in try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() where file.hasSuffix(".html") {
                let html = try String(contentsOf: folder.appendingPathComponent(file), encoding: .utf8)
                var seen = Set<String>()
                for match in html.matches(of: /href="(frusexplorer:\/\/doc\/([^"%\/]+)%23pg_[0-9]+[^"]*)"/) where match.2 != volume {
                    let href = String(match.1).replacingOccurrences(of: "&amp;", with: "&")
                    if seen.insert(href).inserted { links.append((volume, String(file.dropLast(".html".count)), href)) }
                }
            }
        }
        let map = try JSONDecoder().decode(CitedPageMap.self,
                                           from: Data(contentsOf: ServedFixture.resources.appendingPathComponent("cited-page-map.json")))
        let built = try await FixtureIndex.value()
        let index = try SQLiteConnection(built.copy.path, readOnly: true)
        defer { index.close() }
        func stored(_ volume: String, _ document: String, into target: String) throws -> Set<String> {
            Set(try index.query("""
                SELECT target_document_id FROM cross_references
                WHERE source_volume_id = ? AND source_document_id = ? AND target_volume_id = ?
                """, [.text(volume), .text(document), .text(target)]).compactMap { $0.first?.text })
        }
        let asked = links
        let answers = try await ServedFixture.run { client, _ in
            var answers: [ReaderLinkTarget] = []
            for link in asked {
                answers.append(try ServedFixture.decode(ReaderLinkTarget.self,
                                                        try await client.execute(uri: Self.uri(link.href, volume: link.volume, document: link.document), method: .get)))
            }
            return answers
        }
        var volumes = Set<String>()
        var named = 0
        var storedAsNamed = 0
        var opened = 0
        for (link, answer) in zip(links, answers) {
            // The kit's reading of the link, as the route reads it.
            guard let url = URL(string: link.href), case .crossReference(let target, let hrefVolume, let citing)? = FRUSURLScheme.readerLink(from: url),
                  case .page(let pageVolume?, let page) = FRUSURLScheme.resolveCrossRefTarget(target, volumeId: hrefVolume) else {
                Issue.record("\(link.href) is not read as a page of another volume")
                continue
            }
            volumes.insert(pageVolume)
            #expect(answer.kind == "page" && answer.pageVolumeId == pageVolume && answer.page == page, "\(link.href)")
            #expect(answer.volume?.indexed == false && answer.volume?.teiAvailable == false, "\(link.href)")
            let kept = try stored(link.volume, link.document, into: pageVolume)
            // Where the app's readers send the link, with the volume not on the device.
            switch PageLink.destination(page: page, volumeId: pageVolume, citing: citing, onDevice: false,
                                        deviceDocument: nil, map: map) {
            case .document(let landed, let document):
                named += 1
                #expect(landed == pageVolume)
                #expect(answer.destination?.volumeId == pageVolume && answer.destination?.documentId == document, "\(link.href)")
                #expect(answer.destination?.canonicalURL == FRUSCanonicalURL.string(volumeId: pageVolume, documentId: document))
                #expect(answer.volumeId == nil && answer.wholeVolumeLink == nil && answer.inPlace == false
                        && answer.followedPage == nil, "\(link.href)")
                // Rule C stores it against the same document, or leaves an end of a range on the page.
                if kept.contains(document) { storedAsNamed += 1 }
                #expect(kept.contains(document) || kept.contains("pg_\(page)"), "\(link.volume)/\(link.document) \(link.href): \(kept)")
            case .volume(let landed, let followed):
                opened += 1
                #expect(landed == pageVolume && followed == page)
                // The catalogue holds every one of the six, so each opens in Browse, which names the page and
                // offers it on history.state.gov (FRUS-Explorer#2107), as the app's volume page does.
                #expect(answer.destination == nil && answer.volumeId == pageVolume && answer.wholeVolumeLink == "browse", "\(link.href)")
                #expect(answer.url == FRUSCanonicalURL.volumeURL(volumeId: pageVolume)?.absoluteString)
                let printed = await PageLink.volume(volumeId: pageVolume, page: followed).printedPage(inCatalogue: true, volumeFile: nil)
                #expect(printed != nil && printed == FRUSCanonicalURL.pageURL(volumeId: pageVolume, page: String(page)))
                #expect(answer.followedPage == .init(reason: "notIndexed", page: String(page), printedPage: printed?.absoluteString),
                        "\(link.href)")
                #expect(kept.contains("pg_\(page)"), "\(link.volume)/\(link.document) \(link.href): \(kept)")
            case .unopenedPage:
                Issue.record("\(link.href) leads to an unopened page, though its volume is not on the device")
            }
        }
        #expect(links.count == 31 && volumes.count == 6)
        // frus1894Nicaragua d15's page 469 of frus1889, now d173, among them.
        #expect(named == 19 && storedAsNamed == 17 && opened == 12,
                "the map names \(named), the index stores \(storedAsNamed) against it, and \(opened) open the volume")
        print("page links into other volumes: \(links.count) into \(volumes.count) volumes this server does not hold, each where PageLink sends it: \(named) on the document the map names, \(storedAsNamed) of them stored against it under rule C, and \(opened) to the volume in Browse")
    }

    /// Every person in each fixture volume's list is counted as the app's card counts them, over
    /// the app's own `PersonMentionStore`; a person the volume's list lacks gets no count.
    @Test func everyPersonIsCountedAsTheAppCountsThem() async throws {
        let built = try await FixtureIndex.value()
        let store = try PersonMentionStore(databaseURL: built.index.database)
        let index = try SQLiteConnection(built.copy.path, readOnly: true)
        defer { index.close() }
        var people: [(volume: String, ref: String, expected: Int)] = []
        for row in try index.query("SELECT volume_id, ref FROM persons ORDER BY volume_id, ref") {
            guard let volume = row[0].text, let ref = row[1].text else { continue }
            let expected: Int
            if let rollup = try await store.rollupEntry(forVolumeId: volume, ref: ref) {
                expected = rollup.mentionCount
            } else {
                expected = try await store.documentCount(volumeId: volume, ref: ref)
            }
            people.append((volume, ref, expected))
        }
        #expect(people.count == 58 + 63, "v06's 58 persons and ve09p1's 63")
        let list = people
        let answers = try await ServedFixture.run { client, _ in
            var answers: [ReaderLinkTarget] = []
            for person in list {
                answers.append(try ServedFixture.decode(ReaderLinkTarget.self,
                                                        try await client.execute(uri: Self.uri("frusexplorer://person/\(person.ref)", volume: person.volume), method: .get)))
            }
            return answers
        }
        var counted = 0
        for (person, answer) in zip(list, answers) where answer.person != nil {
            #expect(answer.mentionCount == person.expected, "\(person.volume) \(person.ref)")
            // The card's line is the kit's (Copy-6m) where the app's sheet gives it, for a person mentioned at all.
            #expect(answer.mentionLine == (person.expected > 0
                ? ReaderCopy.personMentionCount(person.expected, locale: Locale(identifier: "en_US")) : nil), "\(person.volume) \(person.ref)")
            counted += 1
        }
        let khrushchev = zip(list, answers).first { $0.0.ref == "p_KNS2" }?.1
        #expect(khrushchev?.mentionCount == 120 && khrushchev?.person?.name == "Khrushchev, Nikita S.")
        #expect(counted >= list.count - 4, "the reader's lists hold nearly every person the index holds")
        NoteViewParityTests.expect(try SearchSetParityTests.app("DocumentView/DocumentView.swift"), holds: [
            #"if mentionCount > 0 { Label(ReaderCopy.personMentionCount(mentionCount), systemImage: "doc.text.magnifyingglass")"#,
            #"String(localized: "document.persons.noMentions", defaultValue: "Not found in indexed documents")"#,
        ], file: "DocumentView.swift")
        #expect(try NoteViewParityTests.block("card", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
            .contains("notMentioned: 'Not found in indexed documents'"))
        print("person counts through the API: \(counted) of \(list.count) persons in the reader's lists, each as the app counts them")
    }
}
