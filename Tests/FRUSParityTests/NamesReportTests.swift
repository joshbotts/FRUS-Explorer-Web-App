// The web's names against the Mac's over the fixtures (PLAN's S34f): the report over the golden names, which holds each
// document's body text to the one the Mac walked and so fails when the inputs differ, places the TEI's persons in every
// document, and prints the agreement by type, which SPEC asks no parity of and the owner accepts. The codec of the
// golden file's names reads back what it writes, and a name's walk is the tagger's.

import FRUSLanguage
@testable import FRUSParity
import Foundation
import ParityFormat
import Testing

@Suite struct NamesReportTests {
    @Test func theReportOverTheMacsNames() async throws {
        let layout = Repository.layout
        let status = try GoldenStatus(directory: layout.golden)
        guard status.isPresent(.languageNames) else {
            Issue.record("\(GoldenFile.languageNames.rawValue) is made on the owner's Mac and must be committed: run scripts/make-golden")
            return
        }
        let golden = try GoldenJSON.read(LanguageNamesGolden.self, from: status.url(.languageNames))
        let built = try await FixtureIndex.value()
        var documents = try await NamesComparison.documents(golden: golden, pipeline: built.index.pipeline)
        #expect(documents.count == golden.documents.count)
        try await NamesComparison.placeTEIPersons(in: &documents, tei: layout.tei)
        #expect(documents.allSatisfy { $0.teiPersons != nil }, "every document's persons placed in its body text")
        let resources = layout.upstream.appendingPathComponent(ParityIndex.resourcesPath)
        let report = try NamesComparison.report(documents: documents, golden: golden, tagger: LanguageTagger.shared, lists: resources)
        #expect(report.types.map(\.type) == ["People", "Places", "Organizations"])
        for row in report.types {
            #expect(row.mac > 0 && row.web > 0 && row.both > 0 && row.both <= min(row.mac, row.web), "\(row)")
        }
        #expect(report.tei.persons > 0 && report.tei.unplaced == 0 && report.tei.webFinds > 0 && report.tei.macFinds > 0)
        #expect(report.family == LanguageTagger.shared.identity.description)
        print(report.text)
    }

    @Test func theNamesCodecReadsBackWhatItWrites() throws {
        // "Mr. Rusk met Dobrynin in Moscow.", 32 scalars.
        let names = [LanguageName(start: 0, length: 8, type: .person), LanguageName(start: 13, length: 8, type: .person),
                     LanguageName(start: 25, length: 6, type: .place)]
        let line = LanguageNameCodec.encode(names)
        #expect(line == "0,8,P 5,8,P 4,6,L")
        #expect(try LanguageNameCodec.decode(line, scalars: 32) == names)
        #expect(try LanguageNameCodec.decode("", scalars: 32).isEmpty)
        #expect(throws: GoldenError.self) { try LanguageNameCodec.decode("0,99,P", scalars: 32) }
        #expect(throws: GoldenError.self) { try LanguageNameCodec.decode("0,3,X", scalars: 32) }
        #expect(throws: GoldenError.self) { try LanguageNameCodec.decode("0,3,P 30,3,L", scalars: 32) }
        #expect(throws: GoldenError.self) { try LanguageNameCodec.decode("0,0,P", scalars: 32) }
        #expect(LanguageNameType.allCases.map(\.lensName) == ["People", "Places", "Organizations"])
    }

    @Test func theWebsNamesAreTheTaggersInScalars() {
        let text = "Secretary Rusk met Ambassador Dobrynin in Moscow."
        let tagger = LanguageTagger.shared
        let names = NamesComparison.webNames(text, tagger: tagger)
        let scalars = text.unicodeScalars
        let walked = tagger.names(in: text).map { name in
            LanguageName(start: scalars.distance(from: scalars.startIndex, to: name.range.lowerBound),
                         length: scalars.distance(from: name.range.lowerBound, to: name.range.upperBound),
                         type: LanguageNameType(name.type))
        }
        #expect(names == walked)
        #expect(!names.isEmpty, "the tagger finds no name in \(text)")
    }
}
