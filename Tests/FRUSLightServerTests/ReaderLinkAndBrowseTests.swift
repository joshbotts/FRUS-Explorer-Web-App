// The reader's links, through GET …/documents/{d}/link, and browsing a volume's contents: its
// structure from the index or the TEI, a section's documents, and a document the index lacks.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Synchronization
import Testing

@testable import FRUSLightAPI

private let v06 = "frus1961-63v06"
private let v06Title = "Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges"

/// The link route's address for a link in `document` of frus1961-63v06.
private func linkURI(_ href: String, in document: String = "d1", volume: String = v06) -> String {
    var components = URLComponents()
    components.percentEncodedQuery = formEncoded(["href": href])
    return "/api/v1/volumes/\(volume)/documents/\(document)/link?\(components.percentEncodedQuery ?? "")"
}

/// A query string as a browser's URLSearchParams writes it.
private func formEncoded(_ fields: [String: String]) -> String {
    var allowed = CharacterSet.alphanumerics
    allowed.insert(charactersIn: "*-._")
    return fields.map { name, value in
        let encode = { (text: String) in text.addingPercentEncoding(withAllowedCharacters: allowed)!.replacingOccurrences(of: "%20", with: "+") }
        return "\(encode(name))=\(encode(value))"
    }.joined(separator: "&")
}

@Suite struct ReaderLinkRouteTests {
    @Test func aPersonOrATermLinkGivesTheVolumesEntry() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            let khrushchev = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_KNS2"), method: .get))
            #expect(khrushchev.kind == "person" && khrushchev.ref == "p_KNS2")
            #expect(khrushchev.person?.name == "Khrushchev, Nikita S.")
            #expect(khrushchev.person?.description == "Chairman of the Council of Ministers of the Soviet Union")
            let kennedy = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_KJF2"), method: .get))
            #expect(kennedy.person?.name == "Kennedy, John F.")
            #expect(kennedy.person?.description == "President of the United States until November 22, 1963")
            // A ref the volume's list lacks is answered, with no entry.
            let nobody = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_NOBODY"), method: .get))
            #expect(nobody.kind == "person" && nobody.ref == "p_NOBODY" && nobody.person == nil)
            let ussr = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://gloss/t_USSR1", in: "d3"), method: .get))
            #expect(ussr.kind == "gloss" && ussr.term?.term == "USSR")
            #expect(ussr.term?.definition?.split(whereSeparator: \.isWhitespace).joined(separator: " ") == "Union of Soviet Socialist Republics")
        }
    }

    /// A person's count is their rollup's, across the corpus, else their documents in the volume,
    /// as the app's card counts them; with no index served, there is none.
    @Test func aPersonIsCountedAsTheAppCountsThem() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            func count(_ ref: String) async throws -> Int? {
                try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/\(ref)"), method: .get)).mentionCount
            }
            // Khrushchev's rollup counts his two documents; Kennedy has no rollup, and two documents in v06.
            let khrushchev = try await count("p_KNS2"), kennedy = try await count("p_KJF2")
            #expect(khrushchev == 2 && kennedy == 2)
            // A person of the volume's list whom no indexed document mentions, and one the list lacks.
            let zorin = try await count("p_ZVA1"), nobody = try await count("p_NOBODY")
            #expect(zorin == 0 && nobody == nil)
        }
        // A rollup spans the corpus, so its count wins over the volume's.
        let rolled = try await ServerFixture(volumes: [v06])
        var export = SyntheticExport()
        export.rollupMentionCount = 120
        try export.write(to: rolled.files.liveIndex)
        await rolled.state.openExistingIndex(files: rolled.files)
        try await rolled.app.test(.router) { client in
            let khrushchev = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_KNS2"), method: .get))
            let kennedy = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_KJF2"), method: .get))
            #expect(khrushchev.mentionCount == 120 && kennedy.mentionCount == 2)
            // The card's line, the kit's (Copy-6m), and none for a person no indexed document mentions.
            #expect(khrushchev.mentionLine == "Mentioned in 120 indexed documents" && kennedy.mentionLine == "Mentioned in 2 indexed documents")
            let zorin = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_ZVA1"), method: .get))
            #expect(zorin.mentionCount == 0 && zorin.mentionLine == nil)
        }
        let before = try await ServerFixture(volumes: [v06])
        try await before.app.test(.router) { client in
            let khrushchev = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_KNS2"), method: .get))
            #expect(khrushchev.person?.name == "Khrushchev, Nikita S." && khrushchev.mentionCount == nil)
            // Before an import no volume is the index's, so a page the bundled page map names nothing
            // on opens its volume, where the kit's PageLink sends it, as a link to the whole volume,
            // which names the page and offers it on history.state.gov (FRUS-Explorer#2107).
            let page = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://doc/%23pg_1"), method: .get))
            #expect(page.destination == nil && page.volume?.indexed == false && page.volume?.teiAvailable == true)
            #expect(page.volumeId == v06 && page.wholeVolumeLink == "browse")
            #expect(page.followedPage == .init(reason: "notIndexed", page: "1",
                                               printedPage: "https://history.state.gov/historicaldocuments/frus1961-63v06/pg_1"))
        }
    }

    @Test func aCrossReferenceLandsWhereTheKitResolvesIt() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            func resolve(_ href: String, in document: String) async throws -> ReaderLinkTarget {
                try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI(href, in: document), method: .get))
            }
            // d2's footnote names Document 1, in the same volume.
            let d1 = try await resolve("frusexplorer://doc/%23d1", in: "d2")
            #expect(d1.kind == "document" && d1.target == "#d1" && d1.inPlace == false)
            #expect(d1.destination == .init(volumeId: v06, documentId: "d1", footnoteAnchor: nil, footnoteElementId: nil,
                                            canonicalURL: "https://history.state.gov/historicaldocuments/frus1961-63v06/d1"))
            #expect(d1.volume == .init(title: v06Title, teiAvailable: true, indexed: true))
            // d21 names a note of d16; the list of footnotes holds it as fnote-x-d16fn2.
            let note = try await resolve("frusexplorer://doc/%23d16fn2", in: "d21")
            #expect(note.destination?.documentId == "d16" && note.destination?.footnoteAnchor == "d16fn2")
            #expect(note.destination?.footnoteElementId == "fnote-x-d16fn2")
            #expect(note.inPlace == false)
            // A note of the document the link is in is shown in place.
            #expect(try await resolve("frusexplorer://doc/%23d2fn1", in: "d2").inPlace == true)
            // Another volume: in the catalogue, but neither mounted nor indexed here.
            let v05 = try await resolve("frusexplorer://doc/frus1961-63v05%23d28/frus1961-63v05", in: "d7")
            #expect(v05.destination?.volumeId == "frus1961-63v05" && v05.destination?.documentId == "d28")
            #expect(v05.volume?.teiAvailable == false && v05.volume?.indexed == false)
            #expect(v05.destination?.canonicalURL == "https://history.state.gov/historicaldocuments/frus1961-63v05/d28")
            // A page lands where the kit's PageLink sends it. In a volume the index holds, on the
            // document its page ranges place there: d1 and d2 begin pages 1 and 2.
            let page2 = try await resolve("frusexplorer://doc/%23pg_2", in: "d1")
            #expect(page2.kind == "page" && page2.page == 2 && page2.pageVolumeId == v06 && page2.inPlace == false)
            #expect(page2.destination?.documentId == "d2" && page2.destination?.footnoteAnchor == nil && page2.volume?.indexed == true)
            #expect(page2.volumeId == nil && page2.wholeVolumeLink == nil && page2.followedPage == nil)
            #expect(try await resolve("frusexplorer://doc/%23pg_1", in: "d2").destination?.documentId == "d1")
            // Where they place nothing, the bundled page map answers: page 3 holds d4, which the
            // synthetic index lacks.
            let mapped = try await resolve("frusexplorer://doc/%23pg_3", in: "d1")
            #expect(mapped.destination?.documentId == "d4" && mapped.volumeId == nil && mapped.volume?.indexed == true)
            // On page 313 the map names nothing either, and no division of the synthetic index begins on it or
            // prints it, so the link opens the volume's page in Browse, which says nothing in the volume opens the
            // page (FRUS-Explorer#2075) and offers it on history.state.gov, since this server's copy of the volume
            // prints it (#2107).
            let unopened = try await resolve("frusexplorer://doc/%23pg_313", in: "d2")
            #expect(unopened.kind == "page" && unopened.page == 313 && unopened.pageVolumeId == v06 && unopened.destination == nil)
            #expect(unopened.volumeId == v06 && unopened.wholeVolumeLink == "browse" && unopened.volume?.indexed == true)
            #expect(unopened.followedPage == .init(reason: "unopened", page: "313",
                                                   printedPage: "https://history.state.gov/historicaldocuments/frus1961-63v06/pg_313"))
            // A break named by its id alone, which nothing in the index holds, opens the same page, naming no page and
            // offering none.
            let chart = try await resolve("frusexplorer://doc/%23pg-seq-12-chart-1", in: "d2")
            #expect(chart.kind == "page" && chart.page == nil && chart.pageVolumeId == v06 && chart.destination == nil)
            #expect(chart.volumeId == v06 && chart.wholeVolumeLink == "browse")
            #expect(chart.followedPage == .init(reason: "unopened", page: nil, printedPage: nil))
            // A page of the front matter of a volume the index does not hold opens the volume, naming no page, as the
            // app's Browse names none (L39).
            let front = try await resolve("frusexplorer://doc/frus1961-63v14%23pg_XI/frus1961-63v14", in: "d21")
            #expect(front.kind == "page" && front.page == nil && front.pageVolumeId == "frus1961-63v14" && front.destination == nil)
            #expect(front.volumeId == "frus1961-63v14" && front.wholeVolumeLink == "browse" && front.followedPage == nil)
            // In a volume the index does not hold, on the document the map names: Volume XIV's
            // page 387, in d21, is d137, which this server can neither read nor search.
            let page = try await resolve("frusexplorer://doc/frus1961-63v14%23pg_387/frus1961-63v14", in: "d21")
            #expect(page.kind == "page" && page.page == 387 && page.pageVolumeId == "frus1961-63v14" && page.inPlace == false)
            #expect(page.destination?.volumeId == "frus1961-63v14" && page.destination?.documentId == "d137" && page.volumeId == nil)
            #expect(page.destination?.canonicalURL == "https://history.state.gov/historicaldocuments/frus1961-63v14/d137")
            #expect(page.volume?.indexed == false && page.volume?.teiAvailable == false)
            // Where the map names nothing, the volume opens, as a link to the whole volume opens it: in
            // Browse for one the catalogue holds, as d42's link to page 859 of Volume XIV does...
            let unmapped = try await resolve("frusexplorer://doc/frus1961-63v14%23pg_859/frus1961-63v14", in: "d42")
            #expect(unmapped.kind == "page" && unmapped.page == 859 && unmapped.destination == nil)
            #expect(unmapped.volumeId == "frus1961-63v14" && unmapped.wholeVolumeLink == "browse")
            #expect(unmapped.url == "https://history.state.gov/historicaldocuments/frus1961-63v14")
            #expect(unmapped.volume?.indexed == false && unmapped.volume?.teiAvailable == false)
            // ...which names the page and offers it on history.state.gov, which the editors cite as their volume prints it
            // (FRUS-Explorer#2107)...
            #expect(unmapped.followedPage == .init(reason: "notIndexed", page: "859",
                                                   printedPage: "https://history.state.gov/historicaldocuments/frus1961-63v14/pg_859"))
            // ...and on history.state.gov for one outside it.
            let outside = try await resolve("frusexplorer://doc/frus1961-63v13-15mSupp%23pg_5/frus1961-63v13-15mSupp", in: "preface")
            #expect(outside.kind == "page" && outside.destination == nil && outside.volume == nil)
            #expect(outside.volumeId == "frus1961-63v13-15mSupp" && outside.wholeVolumeLink == "web")
            #expect(outside.url == "https://history.state.gov/historicaldocuments/frus1961-63v13-15mSupp")
            // Browse alone says why a link brought the reader, so the site's page carries no reason.
            #expect(outside.followedPage == nil)
            let external = try await resolve("frusexplorer://doc/https%3A%2F%2Fhistory.state.gov%2Fabout", in: "d1")
            #expect(external.kind == "external" && external.url == "https://history.state.gov/about")
            #expect(try await resolve("frusexplorer://doc/%23fn3", in: "d1").kind == "unresolved")
            // A target naming a whole volume is the volume (joshbotts/FRUS-Explorer#1603): Volume V is in
            // the catalogue though neither mounted nor indexed here, and the microfiche supplement the
            // preface names is outside it.
            // Each opens where the kit's WholeVolumeLink sends it.
            let whole = try await resolve("frusexplorer://doc/frus1961-63v05", in: "preface")
            #expect(whole.kind == "volume" && whole.volumeId == "frus1961-63v05" && whole.target == "frus1961-63v05")
            #expect(whole.destination == nil && whole.volume?.teiAvailable == false && whole.volume?.indexed == false)
            #expect(whole.wholeVolumeLink == "browse" && whole.url == "https://history.state.gov/historicaldocuments/frus1961-63v05")
            let itself = try await resolve("frusexplorer://doc/frus1961-63v06", in: "preface")
            #expect(itself.kind == "volume" && itself.volume == .init(title: v06Title, teiAvailable: true, indexed: true))
            #expect(itself.wholeVolumeLink == "browse")
            let supplement = try await resolve("frusexplorer://doc/frus1961-63v13-15mSupp", in: "preface")
            #expect(supplement.kind == "volume" && supplement.volumeId == "frus1961-63v13-15mSupp" && supplement.volume == nil)
            // Outside the catalogue, the app opens the volume's page on history.state.gov, as the kit spells it.
            #expect(supplement.wholeVolumeLink == "web")
            #expect(supplement.url == "https://history.state.gov/historicaldocuments/frus1961-63v13-15mSupp")
            // No fixture volume has a broken reference.
            let broken = try await resolve("frusexplorer://brokenref/%23pg_700", in: "d1")
            #expect(broken.kind == "brokenReference" && broken.target == "#pg_700" && broken.brokenReference == nil)
            // An index's "See" reference names an entry of the index it is in (joshbotts/FRUS-Explorer#1875):
            // the kit reads the anchor's shape, and the reader scrolls the page on screen to the entry's
            // item, which the kit's serializer writes as `ix-` and the entry's id. Nothing is opened.
            let see = try await resolve("frusexplorer://doc/%23in1", in: "index")
            #expect(see.kind == "indexEntry" && see.target == "#in1" && see.inPlace == true)
            #expect(see.indexEntry == .init(volumeId: v06, anchor: "in1", elementId: "ix-in1"))
            #expect(see.destination == nil && see.volume == nil && see.volumeId == nil && see.url == nil)
            // The anchor's shape alone decides, as in the app: from any page of the volume, and for an
            // entry the index does not hold, which the page then does not find.
            #expect(try await resolve("frusexplorer://doc/%23in999", in: "d1").indexEntry
                    == .init(volumeId: v06, anchor: "in999", elementId: "ix-in999"))
            // One that names another volume's index, which the corpus does not have, is not in place:
            // the app's readers leave it alone.
            let other = try await resolve("frusexplorer://doc/frus1961-63v05%23in4/frus1961-63v05", in: "index")
            #expect(other.kind == "indexEntry" && other.inPlace == false)
            #expect(other.indexEntry == .init(volumeId: "frus1961-63v05", anchor: "in4", elementId: "ix-in4"))
            // Only `in` and digits, the whole anchor: a longer one is a document's, as before.
            #expect(try await resolve("frusexplorer://doc/%23in2a", in: "index").kind == "document")
        }
    }

    /// A line of the volume's own Contents opens what begins on its page, before a document the page is
    /// printed in (FRUS-Explorer#2074, L72), as the app's readers ask the kit
    /// (`PageLink.destination(page:volumeId:citing:onDevice:store:map:fromContents:)`, with the shown
    /// section's `VolumeStructure.isContents(sectionId:)`). Here d2 begins on page 2 and runs onto page 4,
    /// where chapter `ch2` begins: the Contents' link opens the chapter, and a document's opens d2. No line
    /// of the three fixture volumes' Contents differs so (`ReaderLinkParityTests` counts them).
    @Test func aContentsLineOpensWhatBeginsOnItsPage() async throws {
        // The volume's structure as the index stores it (`volume_structures`), whose Contents is the section `toc`.
        let structure = """
            {"volumeId":"\(v06)","sections":[\
            {"sectionId":"toc","divType":"table-of-contents","title":"Contents","documentIds":[],"subsections":[]},\
            {"sectionId":"ch1","divType":"chapter","title":"One","documentIds":["d1","d2"],"subsections":[]},\
            {"sectionId":"ch2","divType":"chapter","title":"Two","documentIds":[],"subsections":[]}]}
            """
        let fixture = try await servingSyntheticExport(volumes: [v06], edits: """
            INSERT INTO page_ranges (volume_id, document_id, section_id, page_number_type, page_number_int, page_number_raw, is_start)
            VALUES ('\(v06)', 'd2', 'd2', 'arabic', 4, '4', 0);
            INSERT INTO division_start_pages (volume_id, division_id, division_order, page_number_type, page_number_int, page_number_raw)
            VALUES ('\(v06)', 'ch2', 2, 'arabic', 4, '4');
            INSERT INTO volume_structures (volume_id, structure_json) VALUES ('\(v06)', '\(structure)');
            """)
        try await fixture.app.test(.router) { client in
            func opens(_ page: Int, from document: String) async throws -> String? {
                let answer = try decode(ReaderLinkTarget.self,
                                        try await client.execute(uri: linkURI("frusexplorer://doc/%23pg_\(page)", in: document), method: .get))
                #expect(answer.kind == "page" && answer.page == page && answer.pageVolumeId == v06 && answer.destination?.volumeId == v06)
                return answer.destination?.documentId
            }
            let chapter = try await opens(4, from: "toc"), printedIn = try await opens(4, from: "d1")
            #expect(chapter == "ch2" && printedIn == "d2")
            // A document that begins on the page comes first from the Contents too, and where nothing begins on
            // it the Contents' link opens what a document's does.
            let begins = try await opens(2, from: "toc"), runsOnto = try await opens(3, from: "toc")
            #expect(begins == "d2" && runsOnto == "d2")
        }
    }

    /// An index's "See" references (joshbotts/FRUS-Explorer#1875) are answered with the id of the item
    /// the kit's serializer writes for the entry they name. The fixture's references, read from its
    /// TEI, each name an entry of its index; the page the reader serves of the index, which it parses
    /// alone, as the app's Read Index does (`parseDocument(documentId:volumeURL:)`), is the kit's
    /// rendering of that parse, holds an item for each, and each of the page's "See" links is answered
    /// in place with that item's id.
    @Test func anIndexsSeeReferencesAreAnsweredWithTheItemsItsPageHolds() async throws {
        let url = RepositoryFiles.tei.appendingPathComponent("\(v06).xml")
        let tei = try String(contentsOf: url, encoding: .utf8)
        let anchors = Set(tei.matches(of: /target="#(in\d+)"/).map { String($0.1) })
        #expect(anchors.count == 8)
        #expect(anchors == Set(tei.matches(of: /<item xml:id="(in\d+)"/).map { String($0.1) }))
        let fixture = try await servingSyntheticExport(volumes: [v06])
        let ast = try #require(try await FRUSDocumentParser().parseDocument(documentId: "index", volumeURL: url))
        let lookups = try await fixture.reader.document(volume: v06, document: "d1").lookups
        let page = ReaderService.render(.init(ast: ast, lookups: lookups), volume: v06, classification: nil, part: .body,
                                        base: .root, brokenRefs: fixture.resources.brokenRefs).html
        #expect(Set(page.matches(of: /<li id="ix-(in\d+)">/).map { String($0.1) }) == anchors)
        let hrefs = Set(page.matches(of: /href="(frusexplorer:\/\/doc\/%23in\d+)"/).map { String($0.1) })
        #expect(hrefs.count == anchors.count)
        try await fixture.app.test(.router) { client in
            // The reader serves the index's page, the body the kit renders of the one section's parse.
            let served = try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/index/html?part=body", method: .get)
            #expect(served.status == .ok)
            #expect(String(buffer: served.body) == page, "the served index is the kit's rendering of the section parsed alone")
            for href in hrefs {
                let target = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI(href, in: "index"), method: .get))
                let entry = try #require(target.indexEntry, "\(href)")
                #expect(target.kind == "indexEntry" && target.inPlace == true && entry.volumeId == v06, "\(href)")
                #expect(entry.elementId == ReaderLinkRoutes.indexEntryPrefix + entry.anchor)
                #expect(page.contains("<li id=\"\(entry.elementId)\">"), "\(href): the page holds \(entry.elementId)")
            }
        }
        // The kit's landing script looks for the same id.
        #expect(IndexEntryLanding.script(keyExpression: "key").contains(#"document.getElementById("ix-" + key)"#))
    }

    /// Every link the reader's pages hold for the walk the browser suite takes is answered.
    @Test func everyLinkOnAFixturePageIsAnswered() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            for document in ["d1", "d2", "d3", "d7", "d21"] {
                let page = String(buffer: try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/\(document)/html", method: .get).body)
                let hrefs = Set(page.matches(of: /href="(frusexplorer:[^"]+)"/).map { String($0.1).replacingOccurrences(of: "&amp;", with: "&") })
                #expect(!hrefs.isEmpty, "\(document)")
                for href in hrefs {
                    let response = try await client.execute(uri: linkURI(href, in: document), method: .get)
                    #expect(response.status == .ok, "\(document): \(href)")
                    let target = try decode(ReaderLinkTarget.self, response)
                    // Every person and term the fixtures name is in its volume's lists.
                    if target.kind == "person" { #expect(target.person != nil, "\(href)") }
                    if target.kind == "gloss" { #expect(target.term != nil, "\(href)") }
                    // d7 and d21 name Volume V as a whole, which opens in Browse.
                    if target.kind == "volume" {
                        #expect(target.volumeId != nil && target.volume != nil && target.wholeVolumeLink == "browse", "\(href)")
                    }
                }
            }
        }
    }

    /// The bundled index's account of an unresolved reference: the page writes the reference as a
    /// broken one, and its link gives the reason.
    @Test func aBrokenReferenceCarriesTheIndexsAccount() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        let bundled = try TestResources.value()
        let index = try JSONDecoder().decode(BrokenRefsIndex.self, from: Data("""
            {"records":[{"sv":"frus1961-63v06","sd":"d2","t":"#d1","r":"unknownAnchor","rv":"frus1961-63v06","ra":"d1"}]}
            """.utf8))
        let resources = ServerResources(directory: bundled.directory, manifest: bundled.manifest, brokenRefs: index,
                                        citedPages: bundled.citedPages, indexing: bundled.indexing)
        let reader = ReaderService(volumesDirectory: fixture.files.volumesDirectory, resources: resources)
        let app = Application(router: buildRouter(state: fixture.state, resources: resources, reader: reader))
        try await app.test(.router) { client in
            let page = String(buffer: try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d2/html", method: .get).body)
            let href = try #require(page.firstMatch(of: /href="(frusexplorer:\/\/brokenref\/[^"]+)"/)).1
            #expect(href == "frusexplorer://brokenref/%23d1")
            let target = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI(String(href), in: "d2"), method: .get))
            #expect(target.kind == "brokenReference" && target.target == "#d1")
            #expect(target.brokenReference == .init(target: "#d1", reason: "unknownAnchor", resolvedVolume: v06, resolvedAnchor: "d1"))
        }
    }

    @Test func aLinkThatIsNotTheReadersIsRefused() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            let missing = try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d1/link", method: .get)
            #expect(try problem(missing, .badRequest).code == "INVALID_PARAMETER")
            for href in ["https://history.state.gov", "frusexplorer://figure/x.png"] {
                #expect(try problem(try await client.execute(uri: linkURI(href), method: .get), .badRequest).code == "INVALID_PARAMETER", "\(href)")
            }
            let extra = try await client.execute(uri: linkURI("frusexplorer://person/p_KNS2") + "&style=chicago", method: .get)
            #expect(try problem(extra, .badRequest).code == "UNKNOWN_PARAMETER")
            let unknown = try await client.execute(uri: linkURI("frusexplorer://person/p_KNS2", volume: "frus1961-63v99"), method: .get)
            #expect(try problem(unknown, .notFound).code == "VOLUME_NOT_FOUND")
            // A person needs the volume's TEI, which the server does not have for v05.
            let unmounted = try await client.execute(uri: linkURI("frusexplorer://person/p_KNS2", volume: "frus1961-63v05"), method: .get)
            #expect(try problem(unmounted, .notFound).code == "TEI_NOT_AVAILABLE")
            // The kit reads the link as the app does: a person's ref decoded twice, an empty one
            // named as the empty ref, which no entry has.
            let twice = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person/p_KNS%2532"), method: .get))
            #expect(twice.ref == "p_KNS2" && twice.person?.name == "Khrushchev, Nikita S.")
            let empty = try decode(ReaderLinkTarget.self, try await client.execute(uri: linkURI("frusexplorer://person"), method: .get))
            #expect(empty.kind == "person" && empty.ref == "" && empty.person == nil)
            // A link far longer than any the kit writes is refused before it is parsed.
            let long = "frusexplorer://doc/" + String(repeating: "d1fn", count: 1_000) + "!"
            #expect(try problem(try await client.execute(uri: linkURI(long), method: .get), .badRequest).code == "INVALID_PARAMETER")
        }
    }
}

@Suite struct VolumeContentsRouteTests {
    /// The synthetic export caches no structure, so the volume's comes from its TEI; the index's
    /// two documents are counted against it.
    @Test func aVolumesStructureComesFromItsTEIWhenTheIndexHasNone() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            let volume = try decode(Volume.self, try await client.execute(uri: "/api/v1/volumes/\(v06)", method: .get))
            #expect(volume.structureSource == "tei")
            let sections = try #require(volume.structure)
            func flatten(_ sections: [Volume.Section]) -> [Volume.Section] { sections.flatMap { [$0] + flatten($0.subsections) } }
            let all = Dictionary(flatten(sections).map { ($0.sectionId, $0) }, uniquingKeysWith: { first, _ in first })
            let compilation = try #require(all["comp1"])
            #expect(compilation.title.split(whereSeparator: \.isWhitespace).joined(separator: " ") == "Kennedy-Khrushchev Exchanges")
            #expect(compilation.documentCount == 120 && compilation.indexedDocumentCount == 2 && compilation.readable == false)
            #expect(compilation.documentIds.prefix(2) == ["d1", "d2"])
            // Browse opens a preface in the reader, which the parse makes a document, but not the list of
            // names, which the app's Browse opens as a list of its own, though the reader opens it.
            #expect(all["preface"]?.readable == true && all["preface"]?.canReadDirectly == true && all["preface"]?.isFrontMatter == true)
            #expect(all["persons"]?.readable == false && all["persons"]?.isFrontMatter == true)
            #expect(volume.documentCount == 120 && volume.indexedDocumentCount == 2)
        }
        // Neither an index's structure nor the TEI: no structure.
        let bare = try await ServerFixture()
        try await bare.app.test(.router) { client in
            let volume = try decode(Volume.self, try await client.execute(uri: "/api/v1/volumes/\(v06)", method: .get))
            #expect(volume.structure == nil && volume.structureSource == nil && volume.documentCount == nil)
        }
    }

    @Test func aSectionListsItsDocumentsFromTheIndexAndTheTEI() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            let page = try decode(VolumeSectionPage.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/sections/comp1", method: .get))
            #expect(page.volumeTitle == v06Title && page.structureSource == "tei" && page.path.isEmpty)
            #expect(page.documents.count == 120 && page.section.indexedDocumentCount == 2)
            // The index names its two; the rest are named by number, as the kit names a document.
            let first = page.documents[0]
            #expect(first.documentId == "d1" && first.header == "1. Telegram From the Embassy in the Soviet Union")
            #expect(first.inIndex && first.readable == true && !first.isEditorialNote)
            #expect(page.documents[2].header == "Document 3" && page.documents[2].documentNumber == "3")
            #expect(!page.documents[2].inIndex && page.documents[2].readable == true)
            let missing = try await client.execute(uri: "/api/v1/volumes/\(v06)/sections/nowhere", method: .get)
            #expect(try problem(missing, .notFound).code == "SECTION_NOT_FOUND")
        }
        let bare = try await ServerFixture()
        try await bare.app.test(.router) { client in
            let none = try await client.execute(uri: "/api/v1/volumes/\(v06)/sections/comp1", method: .get)
            #expect(try problem(none, .notFound).code == "SECTION_NOT_FOUND")
        }
    }

    /// A list names a document as the app's lists do (`DocumentDisplayTitle`), and the reader's heading
    /// takes the same name: an editorial note whose head says only what it is by its number, a document
    /// with no head by its id, and any other by its head.
    @Test func aListNamesADocumentAsTheAppsListsDo() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06], edits: """
            UPDATE document_cache SET header = 'Editorial Note', document_number = '2', is_editorial_note = 1
              WHERE volume_id = 'frus1961-63v06' AND document_id = 'd2';
            UPDATE document_cache SET header = '' WHERE volume_id = 'frus1894Nicaragua';
            """)
        try await fixture.app.test(.router) { client in
            let section = try decode(VolumeSectionPage.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/sections/comp1", method: .get))
            #expect(section.documents[0].displayTitle == "1. Telegram From the Embassy in the Soviet Union")
            #expect(section.documents[1].header == "Editorial Note" && section.documents[1].displayTitle == "Editorial Note 2")
            // A document the index lacks is named by the head the reader heads it by, its label from the TEI its header.
            #expect(section.documents[2].displayTitle == "3. Message From Chairmen Khrushchev and Brezhnev to President Kennedy")
            #expect(section.documents[2].header == "Document 3")
            let d3 = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d3", method: .get))
            #expect(d3.document.displayTitle == section.documents[2].displayTitle, "the row reads as the heading it opens")
            let order = try decode(DocumentList.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents?limit=1000", method: .get))
            #expect(order.items.first { $0.documentId == "d2" }?.displayTitle == "Editorial Note 2")
            let d2 = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d2", method: .get))
            #expect(d2.document.isEditorialNote && d2.document.displayTitle == "Editorial Note 2")
            let headless = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/frus1894Nicaragua/documents/d1", method: .get))
            #expect(headless.document.header.isEmpty && headless.document.displayTitle == "d1")
        }
        // A classification taken after the entry is made, as the reader takes the index's effective
        // one, renames it with it.
        var entry = DocumentEntry(documentId: "d2", volumeId: v06, documentNumber: "2", header: "Editorial Note",
                                  isEditorialNote: false, inIndex: true)
        #expect(entry.displayTitle == "Editorial Note")
        entry.classify(asEditorialNote: true)
        #expect(entry.isEditorialNote && entry.displayTitle == "Editorial Note 2")
    }

    /// The reader works without the index, so a document the index lacks, or every document before
    /// an import, is named from its TEI: headed as the app's reader heads a document it parsed, by the
    /// kit's display title of its parsed head (`parsedTitle(of:)`, S25c), which History titles a visit
    /// by too, with its label from the TEI as its header.
    @Test func aDocumentTheIndexLacksIsNamedFromItsTEI() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        try await fixture.app.test(.router) { client in
            let d3 = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d3", method: .get))
            #expect(d3.document.header == "Document 3" && d3.document.documentNumber == "3" && !d3.document.inIndex)
            #expect(d3.document.displayTitle == "3. Message From Chairmen Khrushchev and Brezhnev to President Kennedy")
            #expect(d3.previous == nil && d3.next == nil && d3.teiAvailable)
            #expect(d3.canonicalURL == "https://history.state.gov/historicaldocuments/frus1961-63v06/d3")
            // An editorial note whose head says only what it is takes its printed number, as the app's reader titles it.
            let d20 = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d20", method: .get))
            #expect(d20.document.displayTitle == "20. Editorial Note" && d20.document.isEditorialNote)
            // A prose section the parse makes a document is named by its title, as the kit's reading order names it.
            let intro = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/intro1", method: .get))
            #expect(intro.document.header == "Introduction" && intro.document.documentNumber == nil && !intro.document.inIndex)
            #expect(intro.document.displayTitle == "Introduction")
            // An indexed document's neighbours say whether the reader can open them.
            let d1 = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d1", method: .get))
            #expect(d1.next?.documentId == "d2" && d1.next?.readable == true)
        }
        let before = try await ServerFixture(volumes: [v06])
        try await before.app.test(.router) { client in
            let d1 = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d1", method: .get))
            #expect(d1.document.header == "Document 1" && !d1.document.inIndex)
            #expect(d1.document.displayTitle == "1. Message From Chairman Khrushchev to President-elect Kennedy")
            // A document neither the index nor the TEI holds still waits for the index.
            let missing = try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/d999", method: .get)
            #expect(try problem(missing, .serviceUnavailable).code == "INDEX_NOT_READY")
        }
    }

    /// Every section with an id of its own that a full parse leaves out is parsed alone, as the app's
    /// reader parses any division it is opened on (`ReaderService.sectionsReadAlone`): a back-of-volume
    /// index and a table of contents, which the app's Browse opens by Read; the lists of persons and of
    /// sources, which it opens as lists of their own, and a subseries' list of volumes, which it opens
    /// nowhere, all of which its reader turns to by Previous and Next; and the compilation, which a link
    /// opens as its heading. The reader serves each, named by its parsed head, and parses each once.
    /// The volume's contents mark readable only the two Read opens, so Browse links those alone to the
    /// reader, as the app's Browse does.
    @Test func theSectionsTheAppsReaderOpensAreParsedAlone() async throws {
        let fixture = try await servingSyntheticExport(volumes: [v06])
        let url = RepositoryFiles.tei.appendingPathComponent("\(v06).xml")
        // Each section, the title the reader heads it by, its parsed head, and its header, the outline's
        // title. The two differ only where markup splits the head: the kit's printed text spaces a
        // hyphen between two names (`IndexingPipeline.extractHeader`, #1421), as the app's reader heads
        // the compilation, where the outline's title joins them.
        let sections = [("index", "Index", "Index"), ("toc", "Contents", "Contents"), ("persons", "List of Names", "List of Names"),
                         ("sources", "List of Sources", "List of Sources"),
                         ("subseriesvols", "List of Kennedy Administration Volumes", "List of Kennedy Administration Volumes"),
                         ("comp1", "Kennedy - Khrushchev Exchanges", "Kennedy-Khrushchev Exchanges")]
        try await fixture.app.test(.router) { client in
            let volume = try decode(Volume.self, try await client.execute(uri: "/api/v1/volumes/\(v06)", method: .get))
            let all = OwnTextRouteTests.flatten(try #require(volume.structure))
            for id in ["index", "toc"] {
                #expect(all[id]?.readable == true && all[id]?.canReadDirectly == true, "\(id) opens in the reader from Browse")
            }
            #expect(all["index"]?.divType == "index" && all["toc"]?.divType == "table-of-contents")
            for id in ["persons", "sources", "subseriesvols", "comp1"] {
                #expect(all[id]?.readable == false && all[id]?.canReadDirectly == false, "\(id) does not open from Browse")
            }
            let lookups = try await fixture.reader.document(volume: v06, document: "d1").lookups
            for (id, title, header) in sections {
                let page = try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/\(id)/html?part=body", method: .get)
                #expect(page.status == .ok, "\(id)")
                // The page is the kit's rendering of a parse of the section alone, made here apart from the server's.
                let ast = try #require(try await FRUSDocumentParser().parseDocument(documentId: id, volumeURL: url))
                #expect(String(buffer: page.body) == ReaderService.render(.init(ast: ast, lookups: lookups), volume: v06, classification: nil,
                                                                           part: .body, base: .root, brokenRefs: fixture.resources.brokenRefs).html,
                        "\(id) is the kit's parse of the section alone")
                // Named by its parsed head, the kit's of the parse made here, with the outline's title for
                // its header; no number, and not in the index.
                let detail = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/\(id)", method: .get))
                #expect(IndexingPipeline.extractHeader(from: ast.nodes) == title, "\(id)'s parsed head")
                #expect(detail.document.displayTitle == title, "\(id): \(detail.document.displayTitle)")
                #expect(detail.document.header == header, "\(id): \(detail.document.header)")
                #expect(detail.document.documentNumber == nil && !detail.document.inIndex && detail.teiAvailable, "\(id)")
                #expect(detail.canonicalURL == "https://history.state.gov/historicaldocuments/\(v06)/\(id)")
                // A highlight there is judged against the page's version.
                let version = try await fixture.reader.renderingVersion(volume: v06, document: id)
                let whole = try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/\(id)/html", method: .get)
                #expect(whole.headers[ReaderRoutes.renderingVersionHeader] == version, "\(id)")
            }
            // The wrappers have no id to be opened by, and an id no division has is none.
            for id in ["front-1", "back-10", "nowhere"] {
                let page = try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/\(id)/html", method: .get)
                #expect(try problem(page, .notFound).code == "DOCUMENT_NOT_FOUND", "\(id)")
            }
        }
        // Each was parsed once, though asked for four times, and nothing else was.
        #expect(await fixture.reader.sectionParseCount == sections.count)
    }

    /// A section read alone is parsed once for requests that come together, kept while its volume's
    /// parse is, dropped with it, and parsed again from a file that changes, as the volume is.
    @Test func aSectionReadAloneIsKeptWithItsVolumesParse() async throws {
        let fixture = try await ServerFixture(volumes: ["frus1894Nicaragua", v06])
        let reader = ReaderService(volumesDirectory: fixture.files.volumesDirectory, resources: fixture.resources, capacity: 1)
        let bodies = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0..<8 { group.addTask { try await reader.body(volume: v06, document: "index").html } }
            return try await group.reduce(into: [String]()) { $0.append($1) }
        }
        #expect(Set(bodies).count == 1)
        #expect(await reader.parseCount == 1)
        #expect(await reader.sectionParseCount == 1, "eight requests, one parse of the index")
        _ = try await reader.renderingVersion(volume: v06, document: "index")
        #expect(await reader.sectionParseCount == 1, "kept beside the volume's parse")
        // A cache of one volume drops v06 for Nicaragua, and the index with it.
        _ = try await reader.body(volume: "frus1894Nicaragua", document: "d1")
        _ = try await reader.body(volume: v06, document: "index")
        #expect(await reader.parseCount == 3)
        #expect(await reader.sectionParseCount == 2, "the index went with its volume")
        // A changed file is parsed again, and the index read from it.
        let file = fixture.files.volumesDirectory.appendingPathComponent("\(v06).xml")
        let text = try String(contentsOf: file, encoding: .utf8)
        let changed = text.replacingOccurrences(of: "<head>Index</head>", with: "<head>Index of Names</head>")
        #expect(changed != text)
        try Data(changed.utf8).write(to: file, options: .atomic)
        #expect(try await reader.body(volume: v06, document: "index").html.contains("Index of Names"))
        #expect(await reader.parseCount == 4)
        #expect(await reader.sectionParseCount == 3)
    }

    /// A neighbour the reader cannot open is marked so, for the browser app to leave out: an index made
    /// from another copy of the volume, whose outline names a section the mounted TEI does not hold.
    /// Here the index's outline of frus1961-63v06 names its table of contents and its list of sources,
    /// which the TEI holds, and errata, which it does not, so the list's Next is the errata, marked not
    /// readable, as is the first document's Previous, and neither its page nor its details are served.
    @Test func aNeighbourTheMountedTEILacksIsMarkedNotReadable() async throws {
        let outline = #"{"sections":[{"divType":"front","documentIds":[],"sectionId":"front-1","subsections":["#
            + #"{"divType":"table-of-contents","documentIds":[],"sectionId":"toc","subsections":[],"title":"Contents"},"#
            + #"{"divType":"sources","documentIds":[],"sectionId":"sources","subsections":[],"title":"List of Sources"},"#
            + #"{"divType":"errata","documentIds":[],"sectionId":"errata","subsections":[],"title":"Errata"}],"title":"Front Matter"},"#
            + #"{"divType":"compilation","documentIds":["d1","d2"],"sectionId":"comp1","subsections":[],"#
            + #""title":"Kennedy-Khrushchev Exchanges"}],"volumeId":"frus1961-63v06"}"#
        let fixture = try await servingSyntheticExport(
            volumes: [v06], edits: "INSERT INTO volume_structures (volume_id, structure_json) VALUES ('\(v06)', '\(outline)');")
        try await fixture.app.test(.router) { client in
            func detail(_ id: String) async throws -> DocumentDetail {
                try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(v06)/documents/\(id)", method: .get))
            }
            let sources = try await detail("sources")
            #expect(sources.document.displayTitle == "List of Sources" && !sources.document.inIndex)
            #expect(sources.previous?.documentId == "toc" && sources.previous?.readable == true)
            #expect(sources.next?.documentId == "errata" && sources.next?.readable == false && sources.next?.inIndex == false)
            let d1 = try await detail("d1")
            #expect(d1.previous?.documentId == "errata" && d1.previous?.readable == false)
            #expect(d1.next?.documentId == "d2" && d1.next?.readable == true)
            for uri in ["/api/v1/volumes/\(v06)/documents/errata/html", "/api/v1/volumes/\(v06)/documents/errata"] {
                #expect(try problem(try await client.execute(uri: uri, method: .get), .notFound).code == "DOCUMENT_NOT_FOUND", "\(uri)")
            }
        }
    }

    /// Waits, a few seconds at most, for `condition`, which other tasks make true.
    static func eventually(_ what: String, _ condition: () -> Bool) async throws {
        let deadline = ContinuousClock.now + .seconds(10)
        while !condition() {
            guard ContinuousClock.now < deadline else { throw WaitTimeout(what: what) }
            try await Task.sleep(for: .milliseconds(5))
        }
    }

    struct WaitTimeout: Error, CustomStringConvertible {
        let what: String
        var description: String { "timed out waiting for \(what)" }
    }

    /// Two sections are parsed alone at once and the rest wait their turn, first come first served,
    /// each place passing to the parse that has waited longest, and freed when none waits.
    @Test func twoSectionsAreParsedAtOnceAndTheRestWaitTheirTurn() async throws {
        let slots = SectionParseSlots()
        await slots.acquire()
        await slots.acquire()
        let order = Mutex<[Int]>([])
        let third = Task { await slots.acquire(); order.withLock { $0.append(3) } }
        try await Self.eventually("the third to wait") { slots.waiting == 1 }
        let fourth = Task { await slots.acquire(); order.withLock { $0.append(4) } }
        try await Self.eventually("the fourth to wait") { slots.waiting == 2 }
        #expect(order.withLock { $0 }.isEmpty, "two places held, two wait")
        slots.release()
        await third.value
        #expect(order.withLock { $0 } == [3] && slots.waiting == 1, "the longest waiting takes the place freed")
        slots.release()
        await fourth.value
        #expect(order.withLock { $0 } == [3, 4] && slots.waiting == 0)
        // Freed with none waiting, both places take a parse at once again.
        slots.release()
        slots.release()
        await slots.acquire()
        await slots.acquire()
        #expect(slots.waiting == 0)
        slots.release()
        slots.release()
    }

    /// The reader's parse of a section alone takes a place: with both held, a request for a list waits,
    /// having started its parse, and is answered once a place is freed.
    @Test func aSectionsParseWaitsForAPlace() async throws {
        let fixture = try await ServerFixture(volumes: [v06])
        let reader = ReaderService(volumesDirectory: fixture.files.volumesDirectory, resources: fixture.resources)
        _ = try await reader.body(volume: v06, document: "d1")
        let slots = reader.sectionSlots
        await slots.acquire()
        await slots.acquire()
        let persons = Task { try await reader.body(volume: v06, document: "persons").html }
        try await Self.eventually("the list's parse to wait") { slots.waiting == 1 }
        #expect(await reader.sectionParseCount == 1)
        slots.release()
        #expect(try await persons.value.contains("List of Names"))
        slots.release()
        #expect(slots.waiting == 0)
    }

    /// TEI that will not parse is reported, not taken for a volume without contents.
    @Test func unreadableTEIIsReportedNotHidden() async throws {
        let fixture = try await ServerFixture()
        try FileManager.default.createDirectory(at: fixture.files.volumesDirectory, withIntermediateDirectories: true)
        let file = fixture.files.volumesDirectory.appendingPathComponent("\(v06).xml")
        try Data("<?xml version=\"1.0\"?>\n<TEI><text><body></TEI>".utf8).write(to: file)
        try await fixture.app.test(.router) { client in
            for uri in ["/api/v1/volumes/\(v06)", "/api/v1/volumes/\(v06)/sections/comp1", "/api/v1/volumes/\(v06)/documents/d1"] {
                let response = try await client.execute(uri: uri, method: .get)
                #expect(try problem(response, .internalServerError).code == "TEI_UNREADABLE", "\(uri)")
            }
        }
    }
}

/// A section's own text (joshbotts/FRUS-Explorer#1536): the synthetic export's rows of the kit's
/// fixture for it, frus1969-76v01's first meeting and the conference around it, with the outline the
/// kit stores. FRUSParityTests holds every section of the kit's index of the file to the kit's rule.
@Suite struct OwnTextRouteTests {
    static let volume = SyntheticExport.ownTextVolume

    static func flatten(_ sections: [Volume.Section]) -> [String: Volume.Section] {
        var all: [String: Volume.Section] = [:]
        func walk(_ sections: [Volume.Section]) {
            for section in sections {
                if all[section.sectionId] == nil { all[section.sectionId] = section }
                walk(section.subsections)
            }
        }
        walk(sections)
        return all
    }

    /// The meeting's own text heads its page, above its documents, and the conference's heads its
    /// page, above the sections it holds; each opens in the reader between the entries the kit's
    /// reading order puts around it. A section whose own text the index lacks lists none.
    @Test func aSectionListsTheRowOfItsOwnText() async throws {
        let fixture = try await servingSyntheticExport(volumes: [Self.volume], includesOwnText: true)
        try await fixture.app.test(.router) { client in
            let volume = try decode(Volume.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)", method: .get))
            #expect(volume.structureSource == "index")
            let all = Self.flatten(try #require(volume.structure))
            #expect(Set(all.values.filter(\.hasOwnText).map(\.sectionId)) == ["comp1", "ch1"])
            // A leaf is read directly, and is no section's own text.
            #expect(all["t1"]?.hasOwnText == false && all["t1"]?.readable == true)

            let conference = try decode(VolumeSectionPage.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/sections/comp1", method: .get))
            let own = try #require(conference.ownText)
            #expect(own.documentId == "comp1" && own.header == "The Conference" && own.displayTitle == "The Conference")
            #expect(own.documentNumber == nil && own.inIndex && own.readable == true && !own.isEditorialNote)
            #expect(conference.documents.isEmpty && conference.section.hasOwnText)
            #expect(conference.section.subsections.first { $0.sectionId == "ch1" }?.hasOwnText == true)

            let meeting = try decode(VolumeSectionPage.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/sections/ch1", method: .get))
            #expect(meeting.ownText?.documentId == "ch1" && meeting.ownText?.displayTitle == "First Meeting")
            #expect(meeting.documents.map(\.documentId) == ["d1", "d2"] && meeting.documents.allSatisfy(\.inIndex))
            #expect(meeting.path.map(\.sectionId) == ["comp1"])

            // No row of its own: the key is left out.
            let second = try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/sections/ch2", method: .get)
            #expect(try decode(VolumeSectionPage.self, second).ownText == nil)
            #expect(!String(buffer: second.body).contains("ownText"))

            let row = try decode(DocumentDetail.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/ch1", method: .get))
            #expect(row.document.displayTitle == "First Meeting" && row.document.inIndex)
            #expect(row.previous?.documentId == "comp1" && row.next?.documentId == "d1" && row.next?.readable == true)
            let body = try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/ch1/html?part=body", method: .get)
            #expect(body.status == .ok && String(buffer: body.body).contains("Marshall and Brooke"))
        }
    }

    /// The rows are the index's: before an import the volume's outline is its TEI's and no section
    /// lists any, though the reader opens the meeting's own text from the TEI; and without the TEI
    /// the row is listed with nothing said of reading it.
    @Test func theRowsAreTheIndexs() async throws {
        let before = try await ServerFixture(volumes: [Self.volume])
        try await before.app.test(.router) { client in
            let volume = try decode(Volume.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)", method: .get))
            #expect(volume.structureSource == "tei")
            #expect(Self.flatten(try #require(volume.structure)).values.allSatisfy { !$0.hasOwnText })
            let meeting = try decode(VolumeSectionPage.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/sections/ch1", method: .get))
            #expect(meeting.ownText == nil && !meeting.section.hasOwnText)
            let body = try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/documents/ch1/html?part=body", method: .get)
            #expect(body.status == .ok)
        }
        let withoutTEI = try await servingSyntheticExport(includesOwnText: true)
        try await withoutTEI.app.test(.router) { client in
            let meeting = try decode(VolumeSectionPage.self, try await client.execute(uri: "/api/v1/volumes/\(Self.volume)/sections/ch1", method: .get))
            #expect(meeting.structureSource == "index" && meeting.ownText?.documentId == "ch1" && meeting.ownText?.readable == nil)
        }
    }
}
