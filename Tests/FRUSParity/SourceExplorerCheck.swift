// Check 8 (docs/SPEC.md, Verification; PLAN's S22d): every source note of the fixture volumes resolved through
// the API, `GET …/documents/{d}/sources`, and each record held to the one the app's Source Explorer export
// generator builds for the same note, `SourceExplorerExportRunner.exportRecord` (FRUS-Explorer#1894), over the
// same bundled files.
//
// The notes are the generator's own reading of the TEI, `DocumentNoteExtractor` and `DocumentYearExtractor`, as
// its run reads each volume. For each, the API's answer gives what the server resolved through the kit: the note
// it stores, the year its panels read, the parse, the keys the parse gives, the lot the central files resolve,
// the Numerical File's rolls and the collection authority's record. The record built from the answer is the
// generator's record for the note the API returned, with each of those in place of the generator's own reading;
// the rest of the record is the generator's classification of that note (its strategy, the live route it
// records, why a lot missed the bundle, the volume-sources diagnostic), and the outcome is its precedence over
// the record's resolutions. The two records must be equal, field for field, under one rule of the export's own:
// a lot the bundle resolves is recorded as matched by the bundled lot-file index (`matchType` "lot", which the
// generator's `BundledLotResolver` writes for every one), where the kit's resolution keeps the bundle entry's own
// record of how NARA's harvest matched it: the API's must be that entry's, and every other field of the series is
// compared.
//
// The year comes first. Since FRUS-Explorer#2025 (for #1976) both of the app's views and the export read one year,
// the kit's `SourceExplorerDocumentContext.year(dateline:indexDateISO:volumeId:datelineApparentTypo:)`: the
// dateline's, else the document's own date's, and the date's where the dateline misprints its year (#2071). The
// export reads it from its parse of the volume (`DocumentYearExtractor`), and the server from its index of the same
// file, so the API's year is held to the export's: any other is the server's difference.
//
// Until then the two read different years, and the full corpus's run (PLAN's S25b) held such records by three rules
// of the export's own: the export's year for a dateline that gives none, the views' year wherever the two differed,
// and the kit's reading of a 1906–1910 file number in the Decimal File's form, which the export's core read as a
// Numerical File case (#1974). #2025 gave the export the kit's year and the kit's reading of a file number, so S32a's
// pin move took the three out: a record any of them held is now a difference.
//
// The generator's cores declare eight public names FRUSCoreKit declares too, CentralFilesIndex,
// CollectionAuthorityIndex, CountryRoll, LotFileEntry, NumericalFileIndex, NumericalFileRoll,
// SourceProvenanceIndex and VolumeSourcesIndex, and two the kit keeps internal: this file imports no FRUSCoreKit,
// and reads the API's JSON with its own types, as any client reads it.

import CentralFilesIndexGeneratorCore
import CollectionAuthorityGeneratorCore
import Foundation
import SourceExplorerExportGeneratorCore
import SourceNoteKit
import VolumeSourcesIndexGeneratorCore

public enum SourceExplorerCheck {

    /// A source note as the generator reads it from a volume.
    public struct Note: Sendable, Equatable {
        public let volumeId: String
        public let documentId: String
        public let note: String
        public let year: Int?

        public init(volumeId: String, documentId: String, note: String, year: Int?) {
            self.volumeId = volumeId
            self.documentId = documentId
            self.note = note
            self.year = year
        }
    }

    /// Every document's source note in `volumes`, read from their TEI in `directory` as the generator's run reads
    /// them, in each volume's order: each document's year from the kit's parse of its volume, as Source Explorer
    /// reads it, since FRUS-Explorer#2025.
    public static func notes(teiDirectory directory: URL, volumes: [String]) async throws -> [Note] {
        var notes: [Note] = []
        for volumeId in volumes {
            let file = directory.appendingPathComponent("\(volumeId).xml")
            let data = try Data(contentsOf: file)
            let years = try await DocumentYearExtractor.extract(fromXML: data, named: file.lastPathComponent,
                                                                volumeId: volumeId)
            for note in DocumentNoteExtractor.extract(fromXML: data, volumeId: volumeId) {
                notes.append(Note(volumeId: volumeId, documentId: note.documentId, note: note.note,
                                  year: note.documentId.isEmpty ? nil : years[note.documentId]))
            }
        }
        return notes
    }

    /// The fields of the API's answer the check reads.
    public struct Answer: Decodable, Sendable {
        public let volumeId: String
        public let documentId: String
        public let rawSourceNote: String
        public let dateline: String?
        public let year: Int?
        public let parsed: Parsed
        public let keys: Keys
        public let offline: Offline

        public struct Parsed: Decodable, Sendable {
            public let kind: String
            public let fields: [String: String]
        }

        public struct Keys: Decodable, Sendable {
            public let supportsArchivalNeighbors: Bool
            public let archivalNeighborKey: String?
            public let lotFileNorm: String?
            public let decimalClass: String?
            public let noteMarking: String?
        }

        public struct Offline: Decodable, Sendable {
            public let lotBundle: Resolution?
            public let numericalFileRolls: [Resolution]?
            public let numericalFileCoverageGap: Bool?
            public let collectionAuthority: Authority?
        }

        public struct Resolution: Decodable, Sendable {
            public let naId: String
            public let catalogURL: String
            public let title: String
            public let recordGroup: String?
            public let matchType: String?
            public let hmsMlrEntryNumbers: [String]?
            public let levelOfDescription: String?
            public let seriesNaId: String?
            public let seriesTitle: String?
            public let seriesHmsMlrEntryNumbers: [String]?
        }

        public struct Authority: Decodable, Sendable {
            public let id: String
            public let name: String
            public let naId: String?
            public let catalogURL: String?
        }
    }

    /// The generator's inputs, the bundled files in `resources`, read as its run reads them. Unchecked: the
    /// grammar's parser is not `Sendable`, and the check uses a comparator from one task at a time, as the
    /// generator's run uses its parser.
    public struct Comparator: @unchecked Sendable {
        let parser = SourceNoteParser()
        let lotResolver: BundledLotResolver
        let centralFiles: CentralFilesIndexGeneratorCore.CentralFilesIndex
        let volumeSources: VolumeSourcesIndexGeneratorCore.VolumeSourcesIndex
        let authority: AuthorityLookup

        public init(resources: URL) throws {
            let central = resources.appendingPathComponent("central-files-index.json")
            lotResolver = try BundledLotResolver(indexURL: central)
            centralFiles = try JSONDecoder().decode(CentralFilesIndexGeneratorCore.CentralFilesIndex.self,
                                                    from: Data(contentsOf: central))
            volumeSources = try JSONDecoder().decode(
                VolumeSourcesIndexGeneratorCore.VolumeSourcesIndex.self,
                from: Data(contentsOf: resources.appendingPathComponent("volume-sources-index.json")))
            authority = try AuthorityLookup(indexURL: resources.appendingPathComponent("collection-authority.json"))
        }

        /// The generator's record for a note and year.
        public func record(volumeId: String, documentId: String, note: String, year: Int?) -> SourceExplorerExportRecord {
            SourceExplorerExportRunner.exportRecord(
                volumeId: volumeId, documentId: documentId, rawNote: note, documentYear: year, parser: parser,
                lotResolver: lotResolver, centralFiles: centralFiles, volumeSources: volumeSources, authority: authority)
        }

        /// The generator's record for the note the API answered with, at the API's year, each resolution the API made
        /// in place of the generator's own, and the outcome by the generator's precedence over them.
        public func record(from answer: Answer) -> SourceExplorerExportRecord {
            let year = answer.year
            let base = record(volumeId: answer.volumeId, documentId: answer.documentId, note: answer.rawSourceNote,
                              year: year)
            // The bundle's entry for the lot the note cites, as the generator's cores read it.
            let rawLot = ExportClassification.rawLot(of: parser.parse(answer.rawSourceNote))
            let bundled = rawLot.flatMap { centralFiles.lotFile(normalized: BundledLotResolver.normalizeLot($0)) }
            // The lot rule: the bundle's series, matched by the bundled lot-file index, as the export records it, where
            // the API's record of the match is the bundle entry's own; any other stands, and the record differs.
            let lotBundle = answer.offline.lotBundle.map {
                ResolvedNAID(naId: $0.naId, catalogURL: $0.catalogURL, title: $0.title, recordGroup: $0.recordGroup,
                             matchType: $0.matchType != nil && $0.matchType == bundled?.matchType ? "lot" : $0.matchType ?? "",
                             hmsMlrEntryNumbers: $0.hmsMlrEntryNumbers,
                             levelOfDescription: $0.levelOfDescription, seriesNaId: $0.seriesNaId,
                             seriesTitle: $0.seriesTitle, seriesHmsMlrEntryNumbers: $0.seriesHmsMlrEntryNumbers)
            }
            // Why a lot the note cites missed the bundle, the generator's rule over the API's answer: a lot the bundle
            // holds but flags, or one it does not hold.
            var lotBundleMiss: String?
            if lotBundle == nil, rawLot != nil {
                lotBundleMiss = bundled?.ancestryLacksRecordGroup == true ? "flaggedAncestryLacksRecordGroup" : "notInBundle"
            }
            let rolls = answer.offline.numericalFileRolls.map {
                $0.map { NumericalRollRef(naId: $0.naId, title: $0.title, catalogURL: $0.catalogURL) }
            }
            let authority = answer.offline.collectionAuthority.map {
                AuthorityRef(id: $0.id, name: $0.name, naId: $0.naId, catalogURL: $0.catalogURL)
            }
            let resolution = ResolutionResults(
                liveLookupRoute: base.resolution.liveLookupRoute, lotBundle: lotBundle, lotBundleMiss: lotBundleMiss,
                numericalFileRolls: rolls, numericalFileCoverageGap: answer.offline.numericalFileCoverageGap,
                volumeSources: base.resolution.volumeSources, volumeSourcesKey: base.resolution.volumeSourcesKey,
                collectionAuthority: authority)
            return SourceExplorerExportRecord(
                id: "\(answer.volumeId)/\(answer.documentId)", rawNote: answer.rawSourceNote, documentYear: year,
                parsed: ParsedNoteDescription(kind: answer.parsed.kind, fields: answer.parsed.fields),
                strategy: base.strategy,
                derived: DerivedKeys(supportsArchivalNeighbors: answer.keys.supportsArchivalNeighbors,
                                     archivalNeighborKey: answer.keys.archivalNeighborKey,
                                     lotFileNorm: answer.keys.lotFileNorm, decimalClass: answer.keys.decimalClass,
                                     classificationMarking: answer.keys.noteMarking),
                resolution: resolution, offlineOutcome: Self.outcome(resolution).rawValue)
        }

        /// The record's outcome, the generator's precedence (`exportRecord`'s, which it keeps private): the strongest
        /// offline resolution the record holds.
        static func outcome(_ resolution: ResolutionResults) -> OfflineOutcome {
            if resolution.lotBundle != nil { return .resolvedLotBundle }
            if resolution.numericalFileRolls?.isEmpty == false { return .resolvedNumericalFile }
            if resolution.volumeSources != nil { return .resolvedVolumeSources }
            if resolution.collectionAuthority?.naId != nil { return .resolvedAuthorityOnly }
            if resolution.liveLookupRoute != "noCatalogRoute" { return .liveRouteOnly }
            return .noResolution
        }

        /// What one note's answer gives against the generator's record: the export's own record, or a difference.
        func compare(note: Note, response: Swift.Result<(status: Int, body: Data), any Error>) -> Finding {
            let key = "\(note.volumeId)/\(note.documentId)"
            let expected = record(volumeId: note.volumeId, documentId: note.documentId, note: note.note, year: note.year)
            let answer: Answer
            switch response {
            case .failure(let error):
                return .differs("\(key): \(error)")
            case .success(let (status, body)):
                guard status == 200 else { return .differs("\(key): \(status) \(String(decoding: body.prefix(300), as: UTF8.self))") }
                do {
                    answer = try JSONDecoder().decode(Answer.self, from: body)
                } catch {
                    return .differs("\(key): \(error)")
                }
            }
            // The year is the one rule's, which the export reads from its parse of the file the server indexed
            // (FRUS-Explorer#2025): any other is the server's difference, whatever the records hold.
            guard answer.year == note.year else {
                let dateline = answer.dateline.map { "\"\($0)\"" } ?? "none"
                return .differs("\(key): the API gives the year \(answer.year.map(String.init) ?? "none") for the dateline \(dateline), "
                                + "where the export reads \(note.year.map(String.init) ?? "none"), the one rule's over the same file")
            }
            let actual = record(from: answer)
            return actual == expected ? .identical(actual) : .differs("\(key): " + SourceExplorerCheck.difference(actual, expected))
        }
    }

    /// What one note's comparison found.
    public enum Finding: Sendable, Equatable {
        /// The generator's own record.
        case identical(SourceExplorerExportRecord)
        /// What differs, or why the answer could not be read.
        case differs(String)
    }

    /// What the check found.
    public struct Result: Sendable, Codable, Equatable {
        /// The notes the generator read, and those of documents with no `xml:id`, which no address names.
        public var notes = 0
        public var withoutId = 0
        /// The notes whose records are the export's own.
        public var identical = 0
        /// Each note whose records differ, or whose answer the API refused, with what differs.
        public var differences: [String] = []
        /// The records by strategy and by outcome, for the summary line.
        public var byStrategy: [String: Int] = [:]
        public var byOutcome: [String: Int] = [:]

        public init() {}

        public var passes: Bool { differences.isEmpty && identical == notes - withoutId && identical > 0 }

        /// Takes one note's finding.
        mutating func take(_ finding: Finding) {
            switch finding {
            case .identical(let record):
                identical += 1
                byStrategy[record.strategy, default: 0] += 1
                byOutcome[record.offlineOutcome, default: 0] += 1
            case .differs(let difference):
                differences.append(difference)
            }
        }

        /// The summary: how many notes of how many volumes, and the strategies and outcomes they took.
        public func summary(volumes: Int) -> String {
            let strategies = byStrategy.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
            let outcomes = byOutcome.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
            if passes {
                return "check 8 passes: \(identical) source notes of \(volumes) volumes, every record the export generator's; "
                    + "strategies: \(strategies); outcomes: \(outcomes)"
                    + (withoutId > 0 ? "; \(withoutId) notes of documents with no id, which no address names" : "")
            }
            return "check 8 fails: \(identical) of \(notes - withoutId) source notes held, \(differences.count) differ"
        }
    }

    /// The API's path for a note's document.
    static func path(_ note: Note) -> String {
        "/api/v1/volumes/\(segment(note.volumeId))/documents/\(segment(note.documentId))/sources"
    }

    /// Resolves each note through the API with `get`, which fetches a path from the server, one at a time, and holds
    /// each record to the generator's.
    public static func run(notes: [Note], comparator: Comparator,
                           get: (String) async throws -> (status: Int, body: Data)) async -> Result {
        var result = Result()
        result.notes = notes.count
        for note in notes {
            guard !note.documentId.isEmpty else {
                result.withoutId += 1
                continue
            }
            let response: Swift.Result<(status: Int, body: Data), any Error>
            do {
                response = .success(try await get(path(note)))
            } catch {
                response = .failure(error)
            }
            result.take(comparator.compare(note: note, response: response))
        }
        return result
    }

    /// The same, with up to `parallel` answers asked at once, and each held to the generator's in the notes' order on
    /// the calling task, which alone uses the comparator. `progress` hears how many notes are done after each batch.
    public static func run(notes: [Note], comparator: Comparator, parallel: Int,
                           progress: (Int, Result) -> Void = { _, _ in },
                           get: @escaping @Sendable (String) async throws -> (status: Int, body: Data)) async -> Result {
        let width = max(1, parallel)
        var result = Result()
        result.notes = notes.count
        let addressed = notes.filter { !$0.documentId.isEmpty }
        result.withoutId = notes.count - addressed.count
        let batch = width * 64
        var start = 0
        while start < addressed.count {
            let notes = Array(addressed[start..<min(start + batch, addressed.count)])
            let responses = await answers(paths: notes.map { path($0) }, width: width, get: get)
            for (note, response) in zip(notes, responses) {
                result.take(comparator.compare(note: note, response: response))
            }
            start += notes.count
            progress(start, result)
        }
        return result
    }

    /// What `get` answered for each path, in the paths' order, with at most `width` asked at once.
    ///
    /// Each child of the task group gives its answer as a `Heard`, a struct. The first form (S25b) gave the tuple
    /// `(Int, Swift.Result<(status: Int, body: Data), any Error>)`, whose index the debug build read back right and the
    /// release build the parity image runs read back as garbage (7359508660462642541 among indices 0 to 5), so that the
    /// force-unwrap of an answer trapped with no message (check 8 in CI's Compose smoke test). The same two fields in a
    /// struct read back right in both builds, as an `(Int, Int)` tuple does, measured in the release build itself. An
    /// index out of range, or a path whose answer was not kept, is a failure the check reports, never a trap.
    public static func answers(paths: [String], width: Int,
                               get: @escaping @Sendable (String) async throws -> (status: Int, body: Data)) async
        -> [Swift.Result<(status: Int, body: Data), any Error>] {
        let width = max(1, width)
        let kept = await withTaskGroup(of: Heard.self, returning: [Swift.Result<(status: Int, body: Data), any Error>?].self) { group in
            var kept = [Swift.Result<(status: Int, body: Data), any Error>?](repeating: nil, count: paths.count)
            for (index, path) in paths.enumerated() {
                // `width` are asked already: the next is asked once one of them is answered.
                if index >= width, let heard = await group.next(), kept.indices.contains(heard.index) {
                    kept[heard.index] = heard.response
                }
                group.addTask {
                    do {
                        return Heard(index: index, response: .success(try await get(path)))
                    } catch {
                        return Heard(index: index, response: .failure(error))
                    }
                }
            }
            while let heard = await group.next() {
                if kept.indices.contains(heard.index) { kept[heard.index] = heard.response }
            }
            return kept
        }
        return zip(paths, kept).map { path, answer in answer ?? .failure(Unanswered(path: path)) }
    }

    /// One path's answer, by the path's place: what a child of `answers`' task group gives.
    struct Heard: Sendable {
        let index: Int
        let response: Swift.Result<(status: Int, body: Data), any Error>
    }

    /// A path asked whose answer was not kept.
    struct Unanswered: Error, CustomStringConvertible {
        let path: String
        var description: String { "\(path) was asked, and no answer was kept" }
    }

    /// Each field of two records that differs, by name, with its value in each as JSON.
    public static func differingFields(_ actual: SourceExplorerExportRecord, _ expected: SourceExplorerExportRecord)
        -> [(name: String, actual: String, expected: String)] {
        func json<T: Encodable>(_ value: T) -> String {
            let encoder = JSONEncoder()
            encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
            return (try? encoder.encode(value)).map { String(decoding: $0, as: UTF8.self) } ?? "?"
        }
        var fields: [(name: String, actual: String, expected: String)] = []
        func compare<T: Encodable & Equatable>(_ name: String, _ a: T, _ b: T) {
            if a != b { fields.append((name, json(a), json(b))) }
        }
        compare("id", actual.id, expected.id)
        compare("rawNote", actual.rawNote, expected.rawNote)
        compare("documentYear", actual.documentYear, expected.documentYear)
        compare("parsed", actual.parsed, expected.parsed)
        compare("strategy", actual.strategy, expected.strategy)
        compare("derived", actual.derived, expected.derived)
        compare("liveLookupRoute", actual.resolution.liveLookupRoute, expected.resolution.liveLookupRoute)
        compare("lotBundle", actual.resolution.lotBundle, expected.resolution.lotBundle)
        compare("lotBundleMiss", actual.resolution.lotBundleMiss, expected.resolution.lotBundleMiss)
        compare("numericalFileRolls", actual.resolution.numericalFileRolls, expected.resolution.numericalFileRolls)
        compare("numericalFileCoverageGap", actual.resolution.numericalFileCoverageGap, expected.resolution.numericalFileCoverageGap)
        compare("volumeSources", actual.resolution.volumeSources, expected.resolution.volumeSources)
        compare("volumeSourcesKey", actual.resolution.volumeSourcesKey, expected.resolution.volumeSourcesKey)
        compare("collectionAuthority", actual.resolution.collectionAuthority, expected.resolution.collectionAuthority)
        compare("offlineOutcome", actual.offlineOutcome, expected.offlineOutcome)
        // A field the list does not name: both records, whole.
        if fields.isEmpty, actual != expected { fields.append(("record", json(actual), json(expected))) }
        return fields
    }

    /// Each field of two records that differs, the API's value then the generator's, as JSON.
    public static func difference(_ actual: SourceExplorerExportRecord, _ expected: SourceExplorerExportRecord) -> String {
        let fields = differingFields(actual, expected)
        if fields.count == 1, fields[0].name == "record" {
            return "the records differ: \(fields[0].actual) through the API, \(fields[0].expected) in the export"
        }
        return fields.map { "\($0.name) is \($0.actual) through the API, \($0.expected) in the export" }.joined(separator: "; ")
    }

    /// A path segment, its reserved characters escaped.
    static func segment(_ value: String) -> String {
        value.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? value
    }
}
