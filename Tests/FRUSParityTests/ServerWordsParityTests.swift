// The server's own words, each beside the app's sentence it stands for, and the marks the server and the browser set
// around a name the reader gave, by the kit's rule (PLAN's S38a).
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
    ]

    /// The app's files these sentences are in.
    enum SourceNames {
        static let seriesCopy = "SeriesAnalytics/SeriesAnalyticsCopy.swift"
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
            #expect(insideQuotes(sentence) == kits)
            #expect(browsers.contains("['\(sentence)', '\(kits)']"), "quotes.test.ts holds \(sentence) as \(kits)")
        }
        #expect(SemanticMapPlateScope.insideQuotes("Saved “Who Lost China?”.") == "Saved “Who Lost China?”")
    }
}
