// The server's own words, each beside the app's sentence it stands for, and the marks the browser sets around a name the
// reader gave, by the kit's rule, which the server asks for its own (PLAN's S38a).
//
// The app's words are the web's wherever they hold. Where a sentence tells a reader what to do on a device (quit the app,
// update it), the web's says what a reader of a server can do. Each such sentence is here with the app's own text, so that
// a change to the app's fails this suite and is read, rather than passing unseen.

@testable import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@testable import FRUSLightAPI

@Suite struct ServerWordsParityTests {
    /// The app's sentences for a file it couldn't read, each with what the server's names, and where the server says it.
    static let unread: [(app: String, key: String, words: String, server: String, says: String)] = [
        (SourceNames.seriesCopy, "series.empty.message",
         "The app couldn’t read its data on volumes. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/AboutSeries.swift", #"serverCouldNotRead("its data on volumes")"#),
        (SourceNames.seriesCopy, "series.geography.empty.message",
         "The app couldn’t read its data on the places volumes cover. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/AboutSeries.swift", #"serverCouldNotRead("its data on the places volumes cover")"#),
        (SourceNames.seriesCopy, "series.provenance.empty.message",
         "The app couldn’t read its data on source notes. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/AboutSeries.swift", #"serverCouldNotRead("its data on source notes")"#),
        (SourceNames.seriesCopy, "series.admin.empty.message",
         "The app couldn’t read its data on administrations. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/AboutSeries.swift", #"serverCouldNotRead("its data on administrations")"#),
        (SourceNames.topCollections, "series.provenance.topCollections.volumesFallback",
         "The app couldn’t read its document counts, so these bars count volumes.",
         "Sources/FRUSLightAPI/AboutSeries.swift", #"serverCouldNotRead("its document counts", so: "these bars count volumes")"#),
        (SourceNames.archival, "archival.network.unavailable",
         "The app couldn’t read its data on archival collections. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/ArchivalAnalytics.swift", #"serverCouldNotRead("its data on archival collections")"#),
        (SourceNames.archival, "archival.network.unavailable",
         "The app couldn’t read its data on archival collections. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/ArchivalNetwork.swift", #"serverCouldNotRead("its data on archival collections")"#),
        (SourceNames.archival, "archival.flows.unavailable",
         "The app couldn’t read its data on references between collections. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/ArchivalAnalytics.swift", #"serverCouldNotRead("its data on references between collections")"#),
        (SourceNames.archival, "archival.flows.unavailable",
         "The app couldn’t read its data on references between collections. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/ArchivalFlows.swift", #"serverCouldNotRead("its data on references between collections")"#),
        (SourceNames.archival, "archival.caveats.noUsageIndex", "The app couldn’t read its document counts, so you can’t count by documents.",
         "Sources/FRUSLightAPI/ArchivalAnalytics.swift", #"serverCouldNotRead("its document counts", so: "you can’t count by documents")"#),
        (SourceNames.archival, "archival.caveats.noExternalIndex", "The app couldn’t read its data on unprinted material, so you can’t count unprinted pointers.",
         "Sources/FRUSLightAPI/ArchivalAnalytics.swift", #"serverCouldNotRead("its data on unprinted material", so: "you can’t count unprinted pointers")"#),
        (SourceNames.mapCopy, "semanticMap.unreadable",
         "The app couldn’t read its data for this map. Quit the app and open it again. If the map still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/SemanticMap.swift", #"serverCouldNotRead("its data for this map")"#),
        (SourceNames.mapCopy, "semanticMap.unreadable",
         "The app couldn’t read its data for this map. Quit the app and open it again. If the map still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/SeriesMaps.swift", #"serverCouldNotRead("its data for this map")"#),
        (SourceNames.mapCopy, "browser.clusters.missing",
         "The app couldn’t read its data on semantic clusters. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/Clusters.swift", #"serverCouldNotRead("its data on semantic clusters")"#),
        (SourceNames.wordCloud, "wordcloud.keyness.unavailable.noArtifact",
         "The app couldn’t read its word counts for the series, so Distinctive has nothing to compare this scope with. Quit the app and open it again. If Distinctive still doesn’t work, check for an update to the app.",
         "Sources/FRUSLightAPI/WordCloudDistinctive.swift",
         #"serverCouldNotRead("its word counts for the series", so: "Distinctive has nothing to compare this scope with")"#),
        (SourceNames.collocates, "search.collocation.unavailable.noArtifact",
         "The app couldn’t read its word counts for the series, so Collocates has nothing to compare your results with. Quit the app and open it again. If Collocates still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/Collocates.swift",
         #"serverCouldNotRead("its word counts for the series", so: "Collocates has nothing to compare your results with")"#),
        (SourceNames.annotations, "browser.annotations.unavailable.detail",
         "The app couldn’t read its data on the editors’ annotations. Quit the app and open it again. If this page still doesn’t load, check for an update to the app.",
         "Sources/FRUSLightAPI/Annotations.swift", #"serverCouldNotRead("its data on the editors’ annotations")"#),
        // The app's of a build without the vectors, which names no file and nobody to ask.
        (SourceNames.search, "search.semantic.error.unavailable.mac", "Searching by meaning is not available in this build.",
         "Sources/FRUSLightAPI/MeaningSearch.swift", #"serverCouldNotRead("its match files", so: "it can’t search by meaning")"#),
    ]

    /// The app's files these sentences are in.
    enum SourceNames {
        static let seriesCopy = "SeriesAnalytics/SeriesAnalyticsCopy.swift"
        static let topCollections = "SeriesAnalytics/TopCollectionsCard.swift"
        static let archival = "Analytics/ArchivalAnalyticsView.swift"
        /// The semantic map's sentences and Browse's clusters'.
        static let mapCopy = "Semantic/Map/SemanticMapCopy.swift"
        static let wordCloud = "Analytics/WordCloud/WordCloudView.swift"
        static let collocates = "Search/CollocationView.swift"
        static let search = "App/MacSearchViewModel.swift"
        static let annotations = "Browser/AnnotationsAxisViews.swift"
    }

    @Test func dataTheServerCouldNotReadIsSaidInItsOwnWords() throws {
        for line in Self.unread {
            let app = try ArchivalAndSeriesMirrorParityTests.source(line.app)
            #expect(NoteViewParityTests.writes(app, line.key, line.words), "the app writes \(line.key) as \(line.words)")
            let server = try ArchivalAndSeriesMirrorParityTests.source(line.server)
            #expect(server.contains(NoteViewParityTests.flattened(line.says)), "\(line.server) holds \(line.says)")
        }
        // The server's sentence, whole: what it names, and what the page then can't do.
        #expect(serverCouldNotRead("its data on volumes")
                == "This server couldn’t read its data on volumes. Ask the person who runs it to restart or update it.")
        #expect(serverCouldNotRead("its word counts for the series", so: "Collocates has nothing to compare your results with")
                == "This server couldn’t read its word counts for the series, so Collocates has nothing to compare your results with. Ask the person who runs it to restart or update it.")
    }

    /// The kit's sentences that speak of its reader's device, or tell the reader to update the app, whole as the server says
    /// them: a phrase of each is replaced, so a change to the kit's fails here rather than reaching a page as it is.
    @Test func theKitsSentencesOfADeviceAreSaidOfThisServer() {
        // A collection's file from a newer version. The other refusal says nothing of the app.
        #expect(NativeCollectionError.unsupportedVersion(3).errorDescription
                == "This collection was made with a newer version of FRUS Explorer (format 3). Update the app to open it.")
        #expect(CollectionFileRoutes.inServersWords(.unsupportedVersion(3))
                == "This collection was made with a newer version of FRUS Explorer (format 3). Ask the person who runs this server to update it.")
        #expect(CollectionFileRoutes.inServersWords(.notACollectionFile) == NativeCollectionError.notACollectionFile.errorDescription)
        // What a quotation's check found, of a document with no indexed text. None of the others speaks of a device.
        #expect(ExcerptReview.findingLine(.documentNotIndexed)
                == "There is no indexed text for this document on this device, so the quotation could not be checked.")
        #expect(DocumentChangeWords.inServersWords(ExcerptReview.findingLine(.documentNotIndexed))
                == "There is no indexed text for this document on this server, so the quotation could not be checked.")
        for outcome in [ExcerptVerifier.Outcome.verified, .notFound, .documentVanished, .inconclusive] {
            let finding = ExcerptReview.findingLine(outcome)
            #expect(!finding.contains("device") && DocumentChangeWords.inServersWords(finding) == finding, "\(outcome)")
        }
        // The two lines of the facet panel that name the app as the doer.
        #expect(FacetRoutes.server(FacetPanelCopy.provenanceCoverage(.init(parsed: 1_204, withRecordGroup: 310, matchCount: 1_640),
                                                                     locale: SearchItem.locale))
                == "The server read the source notes of 1,204 of 1,640 matches. Of those, 310 name a record group.")
        #expect(FacetRoutes.server(FacetPanelCopy.provenanceCoverage(.init(parsed: 1, withRecordGroup: 1, matchCount: 1),
                                                                     locale: SearchItem.locale))
                == "The server read the source notes of 1 of 1 match. Of those, 1 names a record group.")
        let unprepared = ResultSetFacets(
            matchCount: 3, years: [], undatedCount: 0, volumes: [], people: [], documentTypes: [], editorsFrontMatterCount: 0,
            provenance: [], provenanceCoverage: .init(parsed: 0, withRecordGroup: 0, matchCount: 3), subjects: [], subjectCoverage: 0,
            subjectsPrepared: false, bounds: [:])
        #expect(FacetRoutes.server(FacetPanelCopy.subjectsCoverage(unprepared, locale: SearchItem.locale))
                == "The server is still preparing subjects for its library, so this breakdown isn’t complete yet.")
        // An entry that a newer version wrote, which the editor's row says too (`CollectionParityTests`).
        #expect(CollectionEntryRoutes.unsupported().detail == "This server needs an update to show this entry.")
    }

    /// `quotes.test.ts` has the same sentences for the browser's rule.
    @Test func aNamesMarksAreSetAsTheKitSetsThem() throws {
        let sentences = [
            "Saved “Berlin”.", "Saved as “Berlin”. Find it under Working Corpora.", "The linked document is in “Berlin”, which isn’t here.",
            "Saved “Who Lost China?”.", "In “Who Lost China?”, which isn’t here.", "Saved “Relations with the U.S.S.R.”.",
            "In “Relations with the U.S.S.R.”, which isn’t here.", "Saved “The “Berlin” note”.", "Saved “Berlin”", "Saved “Berlin” here.",
            "Nothing is quoted here.",
        ]
        let browsers = try NoteViewParityTests.read(NoteViewParityTests.web, "quotes.test.ts")
        for sentence in sentences {
            let kits = SemanticMapPlateScope.insideQuotes(sentence)
            #expect(browsers.contains("['\(sentence)', '\(kits)']"), "quotes.test.ts holds \(sentence) as \(kits)")
        }
        #expect(SemanticMapPlateScope.insideQuotes("Saved “Who Lost China?”.") == "Saved “Who Lost China?”")
    }

    /// A list of names in quotation marks, as a refusal names the documents with no summary stored: the kit's, with the
    /// web's own end, how many others there are.
    @Test func aListOfNamesHasItsCommasInsideTheMarks() {
        #expect(SummariesNotStored.naming(["Berlin"]) == "“Berlin”")
        #expect(SummariesNotStored.naming(["Berlin", "Cuba"]) == "“Berlin” and “Cuba”")
        #expect(SummariesNotStored.naming(["Berlin", "Cuba", "Laos"]) == "“Berlin,” “Cuba,” and “Laos”")
        #expect(SummariesNotStored.naming(["Relations with the U.S.S.R.", "Cuba", "Laos"])
                == "“Relations with the U.S.S.R.,” “Cuba,” and “Laos”")
        #expect(SummariesNotStored.naming(["Berlin", "Who lost China?", "The “Berlin” note", "Laos"])
                == "“Berlin,” “Who lost China?,” “The “Berlin” note,” and 1 other document")
        #expect(SummariesNotStored.naming(["Berlin", "Cuba", "Laos", "Chile", "Peru"]) == "“Berlin,” “Cuba,” “Laos,” and 2 other documents")
    }
}
