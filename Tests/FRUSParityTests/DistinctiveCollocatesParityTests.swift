// Distinctive and Collocates (PLAN's S29f) over the fixture index: each ranking through the API is the kit's
// `KeynessCloud.rank` of the same count's documents of the series against the same reference (PLAN's S38a), and each
// collocation through the API is the kit's `SearchService.collocation` over the same index, results and reference, each
// made here apart from the server: the count by the kit's `WordCloudCount.count` with the web's tagger over the fixture
// index's own pipeline, given the bundled semantic index's list of the series, the results by the fixture index's own
// search service, the configuration by the kit over the word lists decoded here, and the references by the kit's reading
// of the family's two files by URL. The refusals are the kit's, each in the app's words, or in the server's where the
// app's are a device's: a reader's settings the reference was not counted under, a reference another tokenizer counted,
// none at all, a scope of the whole series or of none of it, and one whose text the served index does not hold; and the
// scan runs on the queue it prefers, off Swift's cooperative pool.

import Dispatch
import FRUSCoreKit
import FRUSLanguage
import FRUSLightCore
import FRUSLightTestSupport
import FRUSParity
import Foundation
import Hummingbird
import HummingbirdTesting
import ParityFormat
import SemanticVectorsKit
import Testing
import WordCloudKit

@testable import FRUSLightAPI

/// What both suites read apart from the server, read once.
enum LanguageReadings {
    /// The family's references as the kit reads them by URL, with the digests of the app's word lists.
    static let references = KeynessReferences(
        dictionaryAt: RepositoryFiles.language.appendingPathComponent("keyness-baseline.json"),
        printedAt: RepositoryFiles.language.appendingPathComponent("keyness-baseline-printed.json"),
        lexiconsAt: ServedFixture.resources.appendingPathComponent("word-cloud-lexicons.json"),
        stopwordsAt: ServedFixture.resources.appendingPathComponent("word-cloud-stopwords.json"))

    /// Whether two doubles are one, but for the last bits a JSON round trip on Linux can move (S23d's lesson).
    static func same(_ a: Double, _ b: Double) -> Bool { abs(a - b) <= 1e-9 * max(1, abs(b)) }

    /// A request through the test client, its answer decoded, or what the server said instead. The client is the router's,
    /// which waits as long as an answer takes, where a live server's client gives up at 20 s.
    static func answer<T: Decodable>(_ type: T.Type, _ client: any TestClientProtocol, _ path: String) async throws -> T {
        let response = try await client.execute(uri: path, method: .get)
        guard response.status == .ok else { throw APIParityError("\(path): \(response.status.code) \(String(buffer: response.body))") }
        return try ServedFixture.decode(T.self, response)
    }

    /// A language folder of the family's clouds with other references beside them, or none: `references` maps each
    /// reference's name to the file it is a copy of.
    static func folder(references: [String: URL]) throws -> TemporaryDirectory {
        let directory = try TemporaryDirectory()
        for name in ["cloud-vectors-core.json", "cloud-vectors-volumes.json"] {
            try FileManager.default.copyItem(at: RepositoryFiles.language.appendingPathComponent(name),
                                             to: directory.url.appendingPathComponent(name))
        }
        for (name, source) in references {
            try FileManager.default.copyItem(at: source, to: directory.url.appendingPathComponent(name))
        }
        return directory
    }
}

/// Serialized, since its tests count the fixture volumes' words in a debug build beside the target's live servers, as
/// S29e's suite is (CI's warning, S29e's hand-over).
@Suite(.serialized) struct DistinctiveParityTests {
    typealias Fixture = WordCloudLiveParityTests.Fixture

    /// The kit's Distinctive reading of `count`, as the app's view ranks the count its cloud made
    /// (`WordCloudView.recomputeKeyness`), made apart: the count's tally of the scope's documents of the series, less
    /// `hidden`, against the app's limit of 1,000 (`WordCloudLoader.standardTermLimit`), the reference the kit's lookup finds
    /// for the reader's tuning and layer, the count's verdict and the tagger's identity, and the floor the tuning sets.
    static func kitsRanking(_ count: WordCloudResult, lens: WordCloudLens, hidden: Set<String> = [], tuning: WordCloudTuning = .standard,
                            includeDiplomatic: Bool = true, references: KeynessReferences = LanguageReadings.references) -> KeynessCloud.Outcome {
        let tagger = FRUSWordCloudTagger()
        return KeynessCloud.rank(distinctiveOf: count, hiding: hidden, termLimit: 1_000,
                                 availability: references.baseline(for: lens, tuning: tuning, includeDiplomatic: includeDiplomatic,
                                                                   languageAnalysis: count.languageAnalysis ?? tagger.health,
                                                                   tokenizer: tagger.identity),
                                 minimumScopeCount: KeynessCloud.minimumScopeCount(for: tuning))
    }

    /// The kit's ranking of `count`'s own terms, everything it counted, which is what a scope was ranked by before the kit
    /// ranked its documents of the series alone.
    static func rankingOfEverything(_ count: WordCloudResult, lens: WordCloudLens) -> KeynessCloud.Outcome {
        let tagger = FRUSWordCloudTagger()
        return KeynessCloud.rank(terms: count.terms, scopeTotal: count.totalTokenCount, fetchedTermCount: count.terms.count, termLimit: 1_000,
                                 lens: lens, tuning: .standard, includeDiplomatic: true, languageAnalysis: tagger.health,
                                 references: LanguageReadings.references, tokenizer: tagger.identity)
    }

    /// The kit's name of a refusal.
    static func reason(_ outcome: KeynessCloud.Outcome) -> String? {
        guard case .unavailable(let reason) = outcome else { return nil }
        switch reason {
        case .pending: return "pending"
        case .noArtifact: return "noArtifact"
        case .lensNotPriced: return "lensNotPriced"
        case .configurationMismatch: return "configurationMismatch"
        case .languageAnalysisUnavailable: return "languageAnalysisUnavailable"
        case .noTermsAboveFloor: return "noTermsAboveFloor"
        case .nothingOverRepresented: return "nothingOverRepresented"
        case .wholeSeries: return "wholeSeries"
        case .noSeriesDocuments: return "noSeriesDocuments"
        }
    }

    /// Holds the server's reading to the kit's outcome, word for word and number for number: `documents`, the scope's documents
    /// of the series, which the ranking counted.
    static func expect(_ reading: CloudDistinctive?, isTheKits outcome: KeynessCloud.Outcome, documents: Int, _ label: String) {
        guard let reading else {
            Issue.record("\(label): no Distinctive reading")
            return
        }
        switch outcome {
        case .unavailable(let reason):
            #expect(reading.state == "unavailable" && reading.reason == Self.reason(outcome) && reading.scores.isEmpty, "\(label): \(reason)")
            #expect(reading.message?.title == "No Distinctive Ranking", "\(label)")
        case .ranked(let ranking):
            #expect(reading.state == "ranked", "\(label): \(reading.reason ?? "")")
            #expect(reading.scores.map(\.term) == ranking.scores.map(\.term), "\(label): the words, in the kit's order")
            for (served, kits) in zip(reading.scores, ranking.scores) {
                #expect(served.scopeCount == kits.scopeCount && served.referenceCount == kits.referenceCount
                        && LanguageReadings.same(served.logLikelihood, kits.logLikelihood) && LanguageReadings.same(served.logRatio, kits.logRatio)
                        && LanguageReadings.same(served.fold, kits.foldOverRepresentation) && served.unpriced == ranking.isUnpriced(kits),
                        "\(label): \(kits.term)")
            }
            #expect(reading.layout.map { "\($0.term) \($0.count)" } == KeynessCloud.layoutTerms(ranking.scores).map { "\($0.term) \($0.count)" },
                    "\(label): the cloud's layout input")
            #expect(reading.candidateCount == ranking.candidateCount && reading.rankedAmongTopFrequent == ranking.rankedAmongTopFrequent
                    && reading.minimumScopeCount == ranking.minimumScopeCount && reading.referenceRetained == ranking.referenceRetained
                    && reading.referenceDistinct == ranking.referenceDistinct && reading.referenceCutoffCount == ranking.referenceCutoffCount
                    && reading.generated == ranking.generated && reading.wordForm == ranking.wordForm.rawValue, "\(label): the ranking's facts")
            #expect(reading.referenceTotal == ranking.referenceTotal && reading.documentCount == documents, "\(label): what is compared")
            // The app's words over the kit's facts (`keynessCaveat`, `headerCountLine`), which the words suite holds to its source.
            let bound = ranking.rankedAmongTopFrequent
                ? "Ranked among this scope’s \(ranking.candidateCount.formatted(.number.locale(SearchItem.locale))) most frequent words."
                : "Ranked over every word occurring at least \(ranking.minimumScopeCount) times here."
            let cutoff = ranking.referenceCutoffCount.formatted(.number.locale(SearchItem.locale))
            #expect(reading.caveat == "\(bound) Unpriced: a word used fewer than \(cutoff) times in the whole series has no series-wide count, so it scores as if the series never used it.",
                    "\(label): the caveat")
            #expect(reading.countLine == CloudRules.countLine(terms: ranking.scores.count, documents: documents), "\(label): the count line")
            #expect(reading.comparedAsPrinted == nil && ranking.wordForm == .dictionary, "\(label): the web's tagger reduces every word")
        }
    }

    /// A cloud under Distinctive through the API, with the words hidden from it.
    static func cloud(_ client: any TestClientProtocol, _ scope: String, _ lens: WordCloudLens, hidden: [String] = []) async throws -> CloudAnswer {
        let encoded = scope.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!
        let words = hidden.map { "&hidden=\($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)" }.joined()
        return try await LanguageReadings.answer(CloudAnswer.self, client, "/api/v1/cloud?scope=\(encoded)&lens=\(lens.rawValue)&measure=keyness\(words)")
    }

    @Test func eachRankingThroughTheAPIIsTheKitsForTheSameCountsAndReference() async throws {
        let fixture = try await WordCloudLiveParityTests.shared.value
        let pipeline = fixture.pipeline
        try await ServedFixture.run { client, _ in
            // A volume, which the family holds a list of, counted live under Distinctive at the family's settings, as the
            // app's view counts every scope it ranks: every row the index holds of it.
            let rows = try await WordCloudLiveParityTests.rows("frus1961-63v06", in: pipeline)
            let volume = try await WordCloudLiveParityTests.kitsCount(rows, lens: .allTerms, seriesList: fixture.seriesList, pipeline: pipeline)
            let ranked = try await Self.cloud(client, "vol:frus1961-63v06", .allTerms)
            #expect(ranked.source == "live" && ranked.state == "terms" && ranked.documentCount == rows.count)
            #expect(ranked.terms.map { "\($0.term) \($0.count)" } == WordCloudLiveParityTests.lines(volume.terms), "the volume's count is the kit's")
            let outcome = Self.kitsRanking(volume, lens: .allTerms)
            guard case .ranked(let ranking) = outcome else {
                Issue.record("the kit ranks the volume: \(outcome)")
                return
            }
            #expect(ranking.scores.count > 20 && ranking.rankedAmongTopFrequent, "a volume's thousand words are a pool the limit cut")
            // What is ranked is the volume's documents of the series alone (FRUS-Explorer#2299): a count of them by themselves,
            // ranked whole, is the same ranking, and a ranking of every row, the front matter's among them, is another.
            let listed = WordCloudLiveParityTests.seriesDocuments(rows, on: fixture.seriesList)
            #expect(!listed.isEmpty && listed.count < rows.count, "\(listed.count) of the volume's \(rows.count) rows are the series'")
            Self.expect(ranked.distinctive, isTheKits: outcome, documents: listed.count, "the volume under All terms")
            let alone = try await WordCloudLiveParityTests.kitsCount(listed, lens: .allTerms, pipeline: pipeline)
            #expect(Self.rankingOfEverything(alone, lens: .allTerms) == outcome, "the documents of the series, counted and ranked by themselves")
            #expect(Self.rankingOfEverything(volume, lens: .allTerms) != outcome, "the front matter's words would change the ranking")

            // The words hidden from this cloud alone: ranked without them, the fetched count still the thousand.
            let hidden = ranking.scores.prefix(2).map(\.term)
            let without = try await Self.cloud(client, "vol:frus1961-63v06", .allTerms, hidden: hidden)
            Self.expect(without.distinctive, isTheKits: Self.kitsRanking(volume, lens: .allTerms, hidden: Set(hidden)), documents: listed.count,
                        "the volume without \(hidden)")
            #expect(without.distinctive?.scores.contains { hidden.contains($0.term) } == false)
            #expect(without.terms.count == ranked.terms.count, "the count's terms are the count's; the page hides them under Frequency")

            // The sentiment lens: each word with the lexicon's polarity.
            let sentimentCount = try await WordCloudLiveParityTests.kitsCount(rows, lens: .sentiment, seriesList: fixture.seriesList, pipeline: pipeline)
            let sentiment = try await Self.cloud(client, "vol:frus1961-63v06", .sentiment)
            Self.expect(sentiment.distinctive, isTheKits: Self.kitsRanking(sentimentCount, lens: .sentiment), documents: listed.count, "the volume under Sentiment")
            let host = try WordCloudParityTests.Host.open()
            #expect(sentiment.distinctive?.scores.allSatisfy { $0.polarity == host.lexicons.polarity(of: $0.term.lowercased()) } == true)

            // A document of another volume, whatever the kit's ranking of it says.
            let key = WordCloudDocumentKey(volumeId: "frus1969-76ve09p1", documentId: "d12")
            let one = try await WordCloudLiveParityTests.kitsCount([key], lens: .topics, seriesList: fixture.seriesList, pipeline: pipeline)
            let document = try await Self.cloud(client, "doc:frus1969-76ve09p1/d12", .topics)
            Self.expect(document.distinctive, isTheKits: Self.kitsRanking(one, lens: .topics), documents: 1, "a document under Topics")

            // Frequency carries no ranking, and takes no hidden word.
            let frequency = try await LanguageReadings.answer(CloudAnswer.self, client, "/api/v1/cloud?scope=vol%3Afrus1961-63v06&lens=allTerms")
            #expect(frequency.distinctive == nil && frequency.source == "family", "Frequency's list is the family's at its settings")
            let refused = try await client.execute(uri: "/api/v1/cloud?scope=corpus&lens=allTerms&hidden=treaty", method: .get)
            #expect(refused.status == .badRequest && String(buffer: refused.body).contains("INVALID_PARAMETER"))
        }
    }

    /// A series of `count` documents, the first of `volume`: the bundled index's file with that volume alone, cut short, so
    /// that a scope of a few documents holds the whole of it.
    static func series(ofTheFirst count: Int, of volume: String, in bundled: SemanticVectorIndex) -> SemanticVectorIndex {
        let file = bundled.file
        return SemanticVectorIndex(file: SemanticVectorsArtifacts.Index(
            schema: file.schema, generated: file.generated, provenance: file.provenance, harvestGenerated: file.harvestGenerated,
            harvestScriptSHA256: file.harvestScriptSHA256, documentCount: count,
            volumes: [SemanticVectorsArtifacts.VolumeEntry(volumeID: volume, rowOffset: 0, documentCount: count,
                                                           idSegments: [DocumentIDSegments.Segment(start: 0, id: "d1", count: count)])],
            subseries: file.subseries, retrieval: file.retrieval))
    }

    /// The two scopes Distinctive has nothing to rank or to compare (FRUS-Explorer#2299): one that holds text and none of the
    /// series' documents, a page of front matter asked for alone, and one that holds every document of the series, whatever
    /// else it holds. Front matter beside documents of the series is Frequency's alone: the documents are what is ranked.
    @Test func aScopeOfNoneOfTheSeriesOrOfTheWholeOfItIsRefusedInTheAppsWords() async throws {
        let fixture = try await WordCloudLiveParityTests.shared.value
        let volume = "frus1961-63v06"
        let rows = try await WordCloudLiveParityTests.rows(volume, in: fixture.pipeline)
        let listed = WordCloudLiveParityTests.seriesDocuments(rows, on: fixture.seriesList)
        let front = try #require(rows.first { !listed.contains($0) }, "a page of the volume the series' list leaves out")
        let first = try (1...12).map { number in
            try #require(listed.first { $0.documentId == "d\(number)" }, "\(volume)/d\(number)")
        }
        try await ServedFixture.run { client, _ in
            let alone = try await Self.cloud(client, "doc:\(front.volumeId)/\(front.documentId)", .allTerms)
            #expect(alone.source == "live" && alone.state == "terms" && alone.documentCount == 1 && !alone.terms.isEmpty, "Frequency counts the page")
            let reading = try #require(alone.distinctive)
            #expect(reading.state == "unavailable" && reading.reason == "noSeriesDocuments" && reading.scores.isEmpty && reading.countLine == nil)
            #expect(reading.message == .init(title: "No Distinctive Ranking", detail: "Distinctive counts the series’ documents alone, as the reference data does. This scope holds none of those documents, only front matter or the editors’ notes that open a chapter. Size words by frequency to see its most common words."),
                    "\(String(describing: reading.message))")
        }

        let references = LanguageReadings.references
        let lexicons = fixture.resources.familyClouds.lexicons(in: fixture.resources.directory)
        func distinctive(_ count: WordCloudResult) -> CloudDistinctive {
            CloudRules.distinctive(count, lens: .allTerms, settings: .standard, hidden: [], references: references, lexicons: lexicons)
        }
        // The page beside twelve documents of the series: counted with them, and left out of what is ranked.
        let both = try await WordCloudLiveParityTests.count([front] + first, fixture: fixture)
        let documents = try await WordCloudLiveParityTests.kitsCount(first, lens: .allTerms, seriesList: fixture.seriesList, pipeline: fixture.pipeline)
        let beside = distinctive(both)
        #expect(both.documentCount == 13 && beside.state == "ranked", "\(beside.reason ?? "")")
        Self.expect(beside, isTheKits: Self.kitsRanking(documents, lens: .allTerms), documents: 12, "twelve documents beside front matter")

        // A series of those twelve alone, which the same scope holds the whole of; and a scope short of one of them, ranked.
        let twelve = Self.series(ofTheFirst: 12, of: volume, in: fixture.seriesList)
        let whole = try await WordCloudLive.count([front] + first, lens: .allTerms, settings: .standard, served: fixture.served,
                                                  resources: fixture.resources, seriesList: twelve)
        let refused = distinctive(whole)
        Self.expect(refused, isTheKits: Self.kitsRanking(whole, lens: .allTerms), documents: 12, "the whole of a series")
        #expect(refused.reason == "wholeSeries" && refused.message?.detail == "Distinctive compares a scope with the whole series. This scope holds every document in the series, so there’s nothing to compare it with. Size words by frequency to see its most common words.",
                "\(String(describing: refused.message))")
        let short = try await WordCloudLive.count([front] + first.dropLast(), lens: .allTerms, settings: .standard, served: fixture.served,
                                                  resources: fixture.resources, seriesList: twelve)
        Self.expect(distinctive(short), isTheKits: Self.kitsRanking(short, lens: .allTerms), documents: 11, "a series but one")
        #expect(distinctive(short).state == "ranked")

        // A count made without the list, which a server that refused the file makes, has no documents of the series to rank,
        // and is never given for one that has.
        let unlisted = try await WordCloudLive.count(first, lens: .allTerms, settings: .standard, served: fixture.served,
                                                     resources: fixture.resources, seriesList: nil)
        #expect(distinctive(unlisted).reason == "noArtifact" && unlisted.documentCount == 12)
        #expect(!WordCloudLive.isReusable(unlisted, lens: .allTerms, seriesList: fixture.seriesList))
        #expect(WordCloudLive.isReusable(unlisted, lens: .allTerms, seriesList: nil) && WordCloudLive.isReusable(both, lens: .allTerms, seriesList: fixture.seriesList))
    }

    @Test func aReadersSettingsTheReferenceWasNotCountedUnderAreRefusedInTheAppsWords() async throws {
        try await ServedFixture.run { client, _ in
            let me = try ServedFixture.decode(Me.self, try await client.execute(uri: "/api/v1/me", method: .get))
            func patch(_ json: String) async throws {
                let response = try await client.execute(uri: "/api/v1/me/preferences", method: .patch,
                                                        headers: [.origin: "http://localhost:8080", CSRFTokens.header: me.csrfToken,
                                                                  .contentType: "application/json"],
                                                        body: ByteBuffer(string: #"{"wordCloud":\#(json)}"#))
                #expect(response.status == .ok, "\(json)")
            }
            // Each setting the kit's rule names, in the app's words, as the reference's lookup refuses it.
            let cases: [(json: String, mismatch: KeynessBaselineFile.Configuration.Mismatch, words: String)] = [
                (#"{"minLength":2}"#, .minimumLength, "“Minimum word length” is below 3"),
                (#"{"minLength":3,"foldPlurals":false}"#, .foldPlurals, "“Merge plural and singular forms” is off"),
                (#"{"foldPlurals":true,"filterMarkings":false}"#, .filterMarkings, "“Filter classification markings” is off"),
                (#"{"filterMarkings":true,"excludeBoilerplate":false}"#, .diplomaticLayer, "“Hide common diplomatic words” is off"),
            ]
            for each in cases {
                try await patch(each.json)
                let answer = try await Self.cloud(client, "doc:frus1961-63v06/d3", .allTerms)
                #expect(answer.state == "terms" && answer.source == "live", "\(each.mismatch): the count is the reader's")
                let reading = try #require(answer.distinctive, "\(each.mismatch)")
                #expect(reading.state == "unavailable" && reading.reason == "configurationMismatch" && reading.mismatches == [each.mismatch.rawValue],
                        "\(each.mismatch): \(reading.reason ?? "")")
                #expect(reading.message?.detail == "Distinctive compares this scope with the series’ word counts, and your Word Cloud settings count words differently: \(each.words). To use Distinctive, change that back in Settings → Word Cloud.",
                        "\(each.mismatch): \(reading.message?.detail ?? "")")
            }
            // Two settings at once, the last case's and a shorter word.
            try await patch(#"{"minLength":2}"#)
            let two = try await Self.cloud(client, "doc:frus1961-63v06/d3", .allTerms).distinctive
            #expect(two?.mismatches == ["diplomaticLayer", "minimumLength"], "\(two?.mismatches ?? [])")
            #expect(two?.message?.detail == "Distinctive compares this scope with the series’ word counts, and your Word Cloud settings count words differently: “Hide common diplomatic words” is off; “Minimum word length” is below 3. To use Distinctive, change those back in Settings → Word Cloud.",
                    "\(two?.message?.detail ?? "")")
            // A longer word than the reference's is no mismatch, nor is a higher count: each trims the scope, which the kit
            // ranks, its floor the reader's minimum count where that is above the measure's own three.
            try await patch(#"{"minLength":5,"minCount":5,"excludeBoilerplate":true}"#)
            let longer = try await Self.cloud(client, "vol:frus1961-63v06", .allTerms)
            #expect(longer.distinctive?.state == "ranked" && longer.distinctive?.scores.allSatisfy { $0.term.count >= 5 && $0.scopeCount >= 5 } == true)
            #expect(longer.distinctive?.minimumScopeCount == 5)

            // A volume the served index holds none of: the family's list, which Distinctive cannot rank, says why.
            let unheld = try await Self.cloud(client, "vol:frus1961-63v05", .allTerms)
            #expect(unheld.source == "family" && unheld.distinctive?.reason == "noCount" && unheld.distinctive?.state == "unavailable")
            #expect(unheld.distinctive?.message?.detail.contains("this server’s index holds none of them") == true)
        }
    }

    @Test func aReferenceAnotherTokenizerCountedOrNoneAtAllIsRefusedInTheAppsWords() async throws {
        let fixture = try await WordCloudLiveParityTests.shared.value
        let rows = try await WordCloudLiveParityTests.rows("frus1894Nicaragua", in: fixture.pipeline)
        let count = try await WordCloudLiveParityTests.count(rows, fixture: fixture)
        let apps = ServedFixture.resources
        // The app's bundled references, which NaturalLanguage counted, beside the family's clouds.
        let other = try LanguageReadings.folder(references: [
            "keyness-baseline.json": apps.appendingPathComponent("keyness-baseline.json"),
            "keyness-baseline-printed.json": apps.appendingPathComponent("keyness-baseline-printed.json"),
        ])
        let none = try LanguageReadings.folder(references: [:])
        for (folder, words) in [(other, "the reference was counted by another tokenizer"), (none, "")] {
            let resources = try ServerResources.load(from: ServedFixture.resources, language: folder.url)
            let references = resources.familyClouds.references(language: resources.languageDirectory, lists: resources.directory)
            let lexicons = resources.familyClouds.lexicons(in: resources.directory)
            let reading = CloudRules.distinctive(count, lens: .allTerms, settings: .standard, hidden: [], references: references, lexicons: lexicons)
            let kits = Self.kitsRanking(count, lens: .allTerms, references: KeynessReferences(
                dictionaryAt: folder.url.appendingPathComponent("keyness-baseline.json"),
                printedAt: folder.url.appendingPathComponent("keyness-baseline-printed.json"),
                lexiconsAt: apps.appendingPathComponent("word-cloud-lexicons.json"), stopwordsAt: apps.appendingPathComponent("word-cloud-stopwords.json")))
            Self.expect(reading, isTheKits: kits, documents: count.series?.documentCount ?? 0, words.isEmpty ? "no reference" : "another tokenizer's")
            if words.isEmpty {
                #expect(kits == .unavailable(.noArtifact))
                #expect(reading.message?.detail == "This server couldn’t read its word counts for the series, so Distinctive has nothing to compare this scope with. Ask the person who runs it to restart or update it.",
                        "\(reading.message?.detail ?? "")")
            } else {
                #expect(kits == .unavailable(.configurationMismatch([.tokenizer])))
                #expect(reading.mismatches == ["tokenizer"] && reading.message?.detail.contains(": \(words). To use Distinctive, change that back") == true,
                        "\(reading.message?.detail ?? "")")
            }
        }
    }
}

extension WordCloudLiveParityTests {
    /// The server's own count of `keys` under All terms at the standard settings, given the series' list as the server gives it.
    static func count(_ keys: [WordCloudDocumentKey], fixture: Fixture) async throws -> WordCloudResult {
        try await WordCloudLive.count(keys, lens: .allTerms, settings: .standard, served: fixture.served, resources: fixture.resources,
                                      seriesList: fixture.seriesList)
    }
}

/// Serialized, since its scans tag the fixture volumes' words in a debug build beside the target's live servers.
@Suite(.serialized) struct CollocatesParityTests {
    /// The kit's collocation of the search `query` says over the fixture index, made apart from the server, as the app's
    /// panel builds it: the results the server keeps, 7,500 at most, less `reviewed`; the kit's configuration over the word lists
    /// decoded here, at the app's own settings; the reference the kit's lookup gives it; and the kit's scan with the web's
    /// tagger.
    static func kits(_ query: String, window: Int, reviewed: Set<String> = []) async throws -> (CollocationAnalysis.Outcome, results: Int) {
        let service = try await FixtureIndex.value().index.service
        let parameters = try SearchRequest(formEncoded: query).parameters
        let kept = try await service.search(parameters: parameters, limit: 7_500, offset: 0)
            .filter { !reviewed.contains("\($0.volumeId)/\($0.documentId)") }
        guard !kept.isEmpty else { return (.unavailable(.noMatches), 0) }
        let host = try WordCloudParityTests.Host.open()
        let tagger = FRUSWordCloudTagger()
        let configuration = CollocationConfiguration.configured(tuning: .standard, includeDiplomatic: true, languageAnalysis: tagger.health,
                                                                stopwords: host.stopwords, lexicons: host.lexicons)
        guard case .available(let reference) = LanguageReadings.references.baseline(
            for: .allTerms, tuning: .standard, includeDiplomatic: true, languageAnalysis: tagger.health, tokenizer: tagger.identity)
        else { throw APIParityError("the family's reference is refused at the app's own settings") }
        let outcome = try await service.collocation(for: kept, parameters: parameters, windowSize: window, configuration: configuration,
                                                    reference: reference, tagger: tagger)
        return (outcome, kept.count)
    }

    /// Holds the server's collocates to the kit's outcome, word for word and number for number, with each order's.
    static func expect(_ served: SearchCollocates, isTheKits outcome: CollocationAnalysis.Outcome, window: Int, _ label: String) {
        #expect(served.window == window && served.windowChoices.map(\.value) == ["5", "10", "20", "50"]
                && served.orderChoices.map(\.title) == ["Evidence", "Concentration"], "\(label): the panel's controls")
        switch outcome {
        case .unavailable(let reason):
            #expect(served.state == "unavailable" && served.reason == CollocationRules.name(of: reason) && served.items.isEmpty, "\(label): \(reason)")
            #expect(served.caveat == nil && served.scoreNote == nil && served.unpricedNote == nil && served.printedFormsNote == nil,
                    "\(label): no list to note")
            #expect(served.message?.title == "No Collocates", "\(label)")
        case .ranked(let result):
            #expect(served.state == "ranked", "\(label): \(served.reason ?? "")")
            #expect(served.items.map(\.term) == result.scores.map(\.term), "\(label): the neighbours, in the kit's order")
            for (neighbour, kits) in zip(served.items, result.scores) {
                #expect(neighbour.nearby == kits.scopeCount && neighbour.corpusWide == kits.referenceCount
                        && LanguageReadings.same(neighbour.logLikelihood, kits.logLikelihood) && LanguageReadings.same(neighbour.logRatio, kits.logRatio)
                        && LanguageReadings.same(neighbour.fold, kits.foldOverRepresentation)
                        && neighbour.unpriced == (kits.referenceCount == 0 && result.referenceCutoffCount > 1), "\(label): \(kits.term)")
            }
            #expect(served.documentsScanned == result.documentsScanned && served.documentsInScope == result.documentsInScope
                    && served.documentsOffered == result.documentsOffered && served.anchorCount == result.anchorCount
                    && served.omittedAnchorCount == result.omittedAnchorCount && served.windowTokenCount == result.windowTokenCount
                    && served.minimumCount == result.minimumCount && served.referenceCutoffCount == result.referenceCutoffCount
                    && served.generated == result.generated && served.wordForm == result.wordForm.rawValue
                    && served.wasBounded == result.wasBounded, "\(label): what the scan read")
            // The two orders, made here as the app's `CollocationOrder.apply` makes them: G² down, and the multiple down
            // with the unpriced last, each tie broken by the word.
            let unpriced = { (score: KeynessScore) in score.referenceCount == 0 && result.referenceCutoffCount > 1 }
            let evidence = result.scores.sorted { ($0.logLikelihood, $1.term) > ($1.logLikelihood, $0.term) }.map(\.term)
            let effect = result.scores.sorted {
                unpriced($0) != unpriced($1) ? !unpriced($0) : ($0.logRatio, $1.term) > ($1.logRatio, $0.term)
            }.map(\.term)
            #expect(served.orders["evidence"]?.map { served.items[$0].term } == evidence, "\(label): Evidence")
            #expect(served.orders["effect"]?.map { served.items[$0].term } == effect, "\(label): Concentration")
            #expect(served.caveat?.contains(CollocationCaveatCopy.counted(occurrences: result.anchorCount, documents: result.documentsScanned,
                                                                          locale: SearchItem.locale)) == true,
                    "\(label): \(served.caveat ?? "")")
            // The note says how a phrase's words, or a proximity search's, were read, and how many occurrences the bound for one
            // document left out, where the scan's result says so and nowhere else.
            for together in [WordsSoughtTogether.inPhrase, .nearOneAnother] {
                #expect(served.caveat?.contains(CollocationCaveatCopy.eachWordCounts(together)) == (result.wordsSoughtTogether == together), "\(label): \(together)")
            }
            #expect(served.caveat?.hasSuffix(CollocationCaveatCopy.omitted(result.omittedAnchorCount, locale: SearchItem.locale)) == (result.omittedAnchorCount > 0),
                    "\(label): \(result.omittedAnchorCount) left out")
            // What a row's number is, and what *unpriced* means where a word is, each a row of its own the page places.
            #expect(served.scoreNote == CollocationCaveatCopy.score, "\(label): what the score is")
            #expect(served.unpricedNote == (result.scores.contains(where: unpriced)
                                            ? CollocationCaveatCopy.unpriced(cutoff: result.referenceCutoffCount, locale: SearchItem.locale) : nil),
                    "\(label): \(served.unpricedNote ?? "no definition")")
            #expect(served.caveat?.contains("Unpriced") == false && served.caveat?.contains("G²") == false, "\(label): neither is in the note")
            // Each row's numbers, the kit's sentence (FRUS-Explorer#2205).
            for neighbour in served.items {
                let fold = neighbour.fold >= 10
                    ? neighbour.fold.formatted(.number.precision(.fractionLength(0)).locale(SearchItem.locale))
                    : neighbour.fold.formatted(.number.precision(.fractionLength(1)).locale(SearchItem.locale))
                let counts = neighbour.unpriced
                    ? CollocationCaveatCopy.rowCountsUnpriced(fold: fold, nearby: neighbour.nearby, cutoff: result.referenceCutoffCount,
                                                              locale: SearchItem.locale)
                    : CollocationCaveatCopy.rowCounts(fold: fold, nearby: neighbour.nearby, seriesWide: neighbour.corpusWide,
                                                      locale: SearchItem.locale)
                #expect(neighbour.counts == counts, "\(label): \(neighbour.term)'s numbers")
            }
            #expect(served.printedFormsNote == nil && result.wordForm == .dictionary, "\(label): the web's tagger reduces every word")
        }
    }

    static func collocates(_ client: any TestClientProtocol, _ query: String) async throws -> SearchCollocates {
        try await LanguageReadings.answer(SearchCollocates.self, client, "/api/v1/search/collocates?\(query)")
    }

    @Test func eachCollocationThroughTheAPIIsTheKitsOverTheSameIndex() async throws {
        let service = try await FixtureIndex.value().index.service
        try await ServedFixture.run { client, _ in
            // Searches of the three volumes: a word in all three, a name in one, two words together, a phrase of them, the two
            // near one another, and a sparse name, each within a window the panel offers, the app's ten when none is asked.
            let searches: [(query: String, window: Int, together: WordsSoughtTogether?)] = [
                ("keywords=treaty", 10, nil), ("keywords=Berlin&window=5", 5, nil), ("keywords=nuclear%20test&window=20", 20, nil),
                ("keywords=%22nuclear%20test%22", 10, .inPhrase), ("keywords=NEAR%28nuclear%20test%2C%205%29", 10, .nearOneAnother),
                ("keywords=Mosquito&window=50", 50, nil), ("keywords=Zorin", 10, nil),
            ]
            for (query, window, together) in searches {
                let served = try await Self.collocates(client, query)
                let (outcome, results) = try await Self.kits(query.components(separatedBy: "&window=")[0], window: window)
                Self.expect(served, isTheKits: outcome, window: window, query)
                #expect(served.retainedCount == results && served.retainedLimit == 7_500, "\(query)")
                // A search that asked for its words together says that each of them counts wherever it stands (FRUS-Explorer#2338).
                if let together {
                    guard case .ranked(let result) = outcome else {
                        Issue.record("\(query): the kit ranks the search: \(outcome)")
                        continue
                    }
                    #expect(result.wordsSoughtTogether == together, "\(query)")
                }
            }

            // The fixtures hold every match the index has of "treaty", so the caveat measured every matching document, which it
            // opens with.
            let treaty = try await Self.collocates(client, "keywords=treaty")
            #expect(treaty.state == "ranked" && treaty.items.count > 10, "treaty: \(treaty.reason ?? "")")
            #expect(treaty.caveat?.hasPrefix("Measured over every result this search loaded, which is every matching document: ") == true, "\(treaty.caveat ?? "")")
            // What *unpriced* means is said where a list has a word so rare, and only there (FRUS-Explorer#2290): these volumes
            // have none near a treaty, and near the Mosquito Reservation names the series' counts leave out, as Wiltbank's.
            #expect(!treaty.items.contains(where: \.unpriced) && treaty.unpricedNote == nil, "\(treaty.unpricedNote ?? "a word near a treaty is unpriced")")
            let mosquito = try await Self.collocates(client, "keywords=Mosquito&window=50")
            let cutoff = (mosquito.referenceCutoffCount ?? 0).formatted(.number.locale(SearchItem.locale))
            #expect(mosquito.items.contains(where: \.unpriced) && mosquito.unpricedNote == "Unpriced: a word used fewer than \(cutoff) times in the whole series has no series-wide count, so it scores as if the series never used it.",
                    "\(mosquito.unpricedNote ?? "no word near the Mosquito Reservation is unpriced")")

            // In Checklist Mode, the results kept less those it hides, and the caveat counts them.
            let first = try await service.search(parameters: try SearchRequest(formEncoded: "keywords=treaty").parameters, limit: 3, offset: 0)
            let reviewed = first.map { "\($0.volumeId)/\($0.documentId)" }
            let fields = "keywords=treaty&" + reviewed.map { "reviewed=\($0.addingPercentEncoding(withAllowedCharacters: .alphanumerics)!)" }.joined(separator: "&")
            let hiding = try await Self.collocates(client, fields)
            let (outcome, results) = try await Self.kits("keywords=treaty", window: 10, reviewed: Set(reviewed))
            Self.expect(hiding, isTheKits: outcome, window: 10, "treaty in Checklist Mode")
            #expect(hiding.caveat?.contains("which is every matching document: ") == true
                    && hiding.caveat?.contains("that had indexed text. 3 reviewed documents are excluded.") == true, "\(hiding.caveat ?? "")")
            #expect(hiding.documentsInScope == results && results == treaty.documentsInScope.map { $0 - 3 })
            // The same as a POST of its form, for a Checklist Mode that hides more results than an address holds.
            let posted = try await client.execute(uri: "/api/v1/search/collocates", method: .post,
                                                  headers: [.contentType: "application/x-www-form-urlencoded"], body: ByteBuffer(string: fields))
            #expect(posted.status == .ok)
            #expect(try ServedFixture.decode(SearchCollocates.self, posted) == hiding, "the POST's answer is the address's")
            // In the date's order, which decides what a scan the budget stops reads; the fixtures' scans read every result.
            let dated = try await Self.collocates(client, "keywords=treaty&sort=dateAscending")
            #expect(dated.items == treaty.items && dated.documentsOffered == treaty.documentsOffered)

            // A search that matched nothing, and one with no word the scan can centre on.
            let none = try await Self.collocates(client, "keywords=zzyzx")
            #expect(none.state == "unavailable" && none.reason == "noMatches" && none.retainedCount == 0)
            #expect(none.message?.detail == "Collocates couldn’t find your words in the text of these results. It can’t use an exact-word search (=) or some wildcards, and it doesn’t look in your notes or summaries.")
            #expect(none.caveat == nil && none.scoreNote == nil && none.unpricedNote == nil, "a refusal has no list to note")
            // A window the panel does not offer is refused.
            let refused = try await client.execute(uri: "/api/v1/search/collocates?keywords=treaty&window=13", method: .get)
            #expect(refused.status == .badRequest && String(buffer: refused.body).contains("INVALID_PARAMETER"))
        }
    }

    @Test func theRefusalsAreTheKitsInTheAppsWords() async throws {
        let built = try await FixtureIndex.value()
        let results = try await built.index.service.search(parameters: try SearchRequest(formEncoded: "keywords=treaty").parameters, limit: 7_500, offset: 0)
        let parameters = try SearchRequest(formEncoded: "keywords=treaty").parameters
        let fixture = try await WordCloudLiveParityTests.shared.value
        let scoped = try fixture.served.ownSearch(for: nil)
        // A reader's settings the reference was not counted under: the kit's lookup refuses them before any scan.
        var settings = CloudSettings.standard
        settings.tuning.minimumLength = 2
        settings.includeDiplomatic = false
        let mismatch = try await CollocatesRoutes.outcome(of: results, parameters: parameters, window: 10, settings: settings, scoped: scoped,
                                                          resources: fixture.resources)
        #expect(mismatch == .unavailable(.configurationMismatch([.diplomaticLayer, .minimumLength])))
        #expect(CollocationRules.detail(for: try #require(mismatch.reason))
                == "Collocates compares your results with the series’ word counts, and your Word Cloud settings count words differently: “Hide common diplomatic words” is off; “Minimum word length” is below 3. To use Collocates, change those back in Settings → Word Cloud.")

        // A reference another tokenizer counted, the app's bundled ones, and none at all.
        let apps = ServedFixture.resources
        let other = try LanguageReadings.folder(references: [
            "keyness-baseline.json": apps.appendingPathComponent("keyness-baseline.json"),
            "keyness-baseline-printed.json": apps.appendingPathComponent("keyness-baseline-printed.json"),
        ])
        let none = try LanguageReadings.folder(references: [:])
        for (folder, expected) in [(other, CollocationAnalysis.Outcome.unavailable(.configurationMismatch([.tokenizer]))), (none, .unavailable(.noArtifact))] {
            let resources = try ServerResources.load(from: ServedFixture.resources, language: folder.url)
            let outcome = try await CollocatesRoutes.outcome(of: results, parameters: parameters, window: 10, settings: .standard, scoped: scoped,
                                                             resources: resources)
            #expect(outcome == expected)
        }
        #expect(CollocationRules.detail(for: .configurationMismatch([.tokenizer]))
            .contains(": the reference was counted by another tokenizer. To use Collocates, change that back"))
        #expect(CollocationRules.detail(for: .noArtifact)
                == "This server couldn’t read its word counts for the series, so Collocates has nothing to compare your results with. Ask the person who runs it to restart or update it.")
        // No results, before anything is read.
        #expect(try await CollocatesRoutes.outcome(of: [], parameters: parameters, window: 10, settings: .standard, scoped: scoped,
                                                   resources: fixture.resources) == .unavailable(.noMatches))
    }

    /// The web's tagger, noting the queue each of its walks runs on.
    final class QueueNotingTagger: WordCloudTagger, @unchecked Sendable {
        let inner = FRUSWordCloudTagger()
        private let lock = NSLock()
        private var noted: [String?] = []

        var queues: [String?] {
            lock.lock()
            defer { lock.unlock() }
            return noted
        }
        var identity: WordCloudTokenizerIdentity { inner.identity }
        var health: NaturalLanguageHealth { inner.health }

        private func note() {
            let queue = DispatchQueue.getSpecific(key: CollocationExecutor.label)
            lock.lock()
            noted.append(queue)
            lock.unlock()
        }

        func enumerateWords(in text: String, reading: WordCloudTagReading,
                            using body: (Range<String.Index>, String?, () -> WordCloudLexicalClass?) -> Bool) {
            note()
            inner.enumerateWords(in: text, reading: reading, using: body)
        }

        func enumerateNames(in text: String, using body: (Range<String.Index>, WordCloudNameType?) -> Bool) {
            note()
            inner.enumerateNames(in: text, using: body)
        }
    }

    @Test func theScansTaggingRunsOnTheQueueItPrefers() async throws {
        // The kit's scan as the route runs it, on a service of its own over the served index, which hops to the index's
        // pipeline for each chunk's texts and fans the chunk out before it tags: every walk of the tagger is on the queue.
        let fixture = try await WordCloudLiveParityTests.shared.value
        let scoped = try fixture.served.ownSearch(for: nil)
        let parameters = try SearchRequest(formEncoded: "keywords=treaty").parameters
        let results = try await scoped.service.search(parameters: parameters, limit: 7_500, offset: 0)
        let host = try WordCloudParityTests.Host.open()
        let tagger = QueueNotingTagger()
        let configuration = CollocationConfiguration.configured(tuning: .standard, includeDiplomatic: true, languageAnalysis: tagger.health,
                                                                stopwords: host.stopwords, lexicons: host.lexicons)
        guard case .available(let reference) = LanguageReadings.references.baseline(
            for: .allTerms, tuning: .standard, includeDiplomatic: true, languageAnalysis: tagger.health, tokenizer: tagger.identity)
        else { throw APIParityError("the family's reference is refused at the app's own settings") }
        let outcome = try await CollocationExecutor.run(label: "frus-light.collocates") {
            try await scoped.service.collocation(for: results, parameters: parameters, windowSize: 10, configuration: configuration,
                                                 reference: reference, tagger: tagger)
        }
        #expect(tagger.queues.count >= 2 && tagger.queues.allSatisfy { $0 == "frus-light.collocates" }, "\(tagger.queues)")
        let kits = try await Self.kits("keywords=treaty", window: 10).0
        #expect(outcome == kits, "the same scan as the kit's apart")
    }

    @Test func theScopeSentenceIsTheAppsForEachSet() {
        // Every match kept, a list as long as the 7,500 the server keeps among them, where the match is no longer; a match of
        // more than was kept; inside a corpus captured short; the reviewed documents Checklist Mode excludes, one and more; and a
        // search that asked for its words together, which the note says between the two: the kit's note (FRUS-Explorer#2205,
        // #2338) over the server's scope of each.
        func note(_ facts: CollocationScopeFacts, _ together: WordsSoughtTogether? = nil) -> String {
            facts.scope.collocationNote(occurrences: 1_234, documents: 56, wordsSoughtTogether: together)
        }
        let counted = "1,234 occurrences of your terms, in 56 documents that had indexed text"
        let complete = "Measured over every result this search loaded, which is every matching document: \(counted)."
        let capped = "Measured over every result this search loaded, not the page on screen: \(counted). Those are the highest-scoring matches, not a sample of all of them."
        #expect(note(.init(loaded: 30, shown: 30, total: 30, insideTruncatedCorpus: false)) == complete)
        #expect(note(.init(loaded: 7_500, shown: 7_500, total: 7_500, insideTruncatedCorpus: false)) == complete, "a full list that is the whole match")
        #expect(note(.init(loaded: 7_500, shown: 7_499, total: 9_012, insideTruncatedCorpus: false)) == capped + " 1 reviewed document is excluded.")
        #expect(note(.init(loaded: 40, shown: 40, total: 41, insideTruncatedCorpus: false)) == capped)
        #expect(note(.init(loaded: 12, shown: 10, total: 12, insideTruncatedCorpus: true)) == capped + " 2 reviewed documents are excluded.")
        #expect(note(.init(loaded: 30, shown: 29, total: 30, insideTruncatedCorpus: false), .inPhrase)
                == complete + " Each of your words counts wherever it stands in those documents, not only in the phrase. 1 reviewed document is excluded.")
        #expect(note(.init(loaded: 40, shown: 40, total: 41, insideTruncatedCorpus: false), .nearOneAnother)
                == capped + " Each of your words counts wherever it stands in those documents, not only near the others.")
    }

    @Test func theScanRunsOnTheQueueItPrefersOffTheCooperativePool() async throws {
        // A default actor's work follows the executor its caller's task prefers (SE-0417), as the search service's does,
        // once the task is on it: entered first, from a thread of the pool, it runs there, so `run` moves the task first.
        actor Probe {
            func queue() -> String? { DispatchQueue.getSpecific(key: CollocationExecutor.label) }
            func afterASuspension() async -> String? {
                await Task.yield()
                return DispatchQueue.getSpecific(key: CollocationExecutor.label)
            }
        }
        let probe = Probe()
        let preferred = try await CollocationExecutor.run(label: "frus-light.collocates") {
            (await probe.queue(), await probe.afterASuspension())
        }
        #expect(preferred.0 == "frus-light.collocates" && preferred.1 == "frus-light.collocates", "\(preferred)")
        #expect(await probe.queue() == nil, "without the preference, the pool")
    }
}

extension CollocationAnalysis.Outcome {
    /// The refusal, for a test.
    var reason: CollocationAnalysis.Unavailable? {
        if case .unavailable(let reason) = self { reason } else { nil }
    }
}
