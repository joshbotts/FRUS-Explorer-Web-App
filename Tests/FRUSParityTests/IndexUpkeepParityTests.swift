// The index's upkeep's mirrors of the app (PLAN's S21e), held to the app's source at the pin: the
// compaction's rule, `IndexCompaction` in `FRUSExplorer/Settings/SettingsComponents.swift`, app code, which
// `IndexCompactionRule` runs as written there; and the two notes beneath the citation of a volume the catalogue
// doesn't list, `DocumentViewModel.provenanceNote(readerAddedIt:)`'s sentences, made the server's. Every other rule
// the upkeep follows is the kit's, compiled from the submodule.

import FRUSCoreKit
@testable import FRUSLightAPI
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct IndexUpkeepParityTests {
    static let settingsComponents = "FRUSExplorer/Settings/SettingsComponents.swift"
    static let documentViewModel = "FRUSExplorer/DocumentView/DocumentViewModel.swift"

    static func web(_ path: String) throws -> String {
        try String(contentsOf: RepositoryFiles.root.appendingPathComponent(path), encoding: .utf8)
    }

    /// The compaction's constants and its availability are the app's, line for line, but the name the
    /// enum is called by.
    @Test func theCompactionRuleIsTheApps() throws {
        let (app, web) = (try LibraryParityTests.app(Self.settingsComponents), try Self.web("Sources/FRUSLightCore/IndexUpkeep.swift"))
        for constant in ["static let minimumWorthwhileBytes = 200 * 1024 * 1024", "static let freeSpaceSafetyMargin = 1.15"] {
            #expect(app.contains(constant), "\(constant)")
            #expect(web.contains("public \(constant)"), "\(constant)")
        }
        let function = "static func availability(statistics: IndexPageStatistics?, availableBytes: Int?) -> Availability {"
        let appBody = try LibraryParityTests.block(function, in: app)
        #expect(appBody.count > 10)
        #expect(try LibraryParityTests.block("public " + function, in: web).dropFirst() == appBody.dropFirst())
        #expect(IndexCompactionRule.minimumWorthwhileBytes == 200 * 1024 * 1024 && IndexCompactionRule.freeSpaceSafetyMargin == 1.15)
    }

    /// Each note is the app's sentence, "The app can’t confirm" this server's: a volume the reader added from a file, an
    /// admin's side-load here, and any other that the catalog, the app's there and this server's here, doesn't list. The app
    /// tells them apart by its record of what the reader side-loaded, and the server by its library's.
    @Test func theCitationsNotesAreTheApps() throws {
        let app = try LibraryParityTests.app(Self.documentViewModel)
        let lines = app.components(separatedBy: "\n")
        func sentence(_ key: String) throws -> String {
            let at = try #require(lines.firstIndex { $0.contains(#"String(localized: "\#(key)","#) }, "\(key)")
            let line = lines[at + 1].trimmingCharacters(in: .whitespaces)
            return try #require(line.split(separator: "\"", omittingEmptySubsequences: false).dropFirst().first.map(String.init))
        }
        let (sideloaded, unlisted) = (try sentence("citation.sideloaded.note"), try sentence("citation.unlisted.note"))
        #expect(sideloaded.contains("The app can’t confirm it’s published, so the citation has no history.state.gov link."))
        #expect(unlisted.contains("The app can’t confirm it’s published, so the citation has no history.state.gov link."))
        func servers(_ sentence: String) -> String {
            sentence.replacingOccurrences(of: "The app can’t confirm", with: "This server can’t confirm")
                .replacingOccurrences(of: "You added this volume from a file;", with: "An admin added this volume from a file;")
                .replacingOccurrences(of: "The app’s catalog doesn’t list", with: "This server’s catalog doesn’t list")
        }
        #expect(CitationRoutes.provenanceNote(adminAddedIt: true) == servers(sideloaded))
        #expect(CitationRoutes.provenanceNote(adminAddedIt: false) == servers(unlisted))
        #expect(app.contains("return Self.provenanceNote(readerAddedIt: DownloadManager.recordsSideload(of: entry.volumeId))"))
        #expect(try Self.web("Sources/FRUSLightAPI/Citation.swift")
            .contains("? provenanceNote(adminAddedIt: await library?.isSideloaded(cited.volumeId) ?? false) : nil"))
    }
}
