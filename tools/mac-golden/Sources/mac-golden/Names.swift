// names: the Mac's own people, places and organizations for the fixture volumes' body texts (PLAN's S34f),
// which frus-parity names-report compares the web's tagger with. The body texts are those tags reads, from
// the app's own pipeline over the fixtures; the names are NaturalLanguage's, walked as the pinned
// WordCloudTokenizer walks a text for the People, Places and Organizations lenses.

import Foundation
import ParityFormat
@testable import FRUSExplorer

let namesConfiguration = """
    The body texts are document_cache's body_text, as IndexingPipeline.fetchDocumentBodyText reads it, from \
    an index the app's own pipeline builds of the three fixture volumes in a scratch folder \
    (IndexingPipeline(fts5Store:databaseURL:volumesDirectory:resources:defaults:) with the submodule's \
    FRUSExplorer/Resources and an in-memory stamp store, indexVolume for each volume in sorted order), \
    every document with a body text, in the index's order: the documents of language/tags.json. Each text \
    is walked as the pinned WordCloudTokenizer walks one for the People, Places and Organizations lenses: \
    NaturalLanguageWordCloudTagger's enumerateNames, a new tagger from \
    NaturalLanguageReadiness.tagger(tagSchemes: [.nameType]), its string set and English pinned over the \
    whole text, enumerateTags by .word with the .nameType scheme, omitting punctuation, whitespace and other \
    tokens and joining names. Each word or joined name the walk tags as a personal name (P), a place name (L) \
    or an organization name (O) is kept, with its type, from its first scalar to its last; every other word \
    is left out. Offsets count Unicode scalars. A release build of the app module, with testing enabled, \
    compiled from the submodule unmodified.
    """

/// Where the names go.
enum NamesPaths {
    /// The golden file, from the repository's root.
    static let golden = "fixtures/golden/" + GoldenFile.languageNames.rawValue
}

func namesGolden(repo: Repository, out: URL) async throws {
    let inputs = try verifyFixtures(repo)
    let tagger = NaturalLanguageWordCloudTagger()
    let health = tagger.health
    guard health.recognizesNames else {
        throw ToolError("NaturalLanguage cannot recognize names in this process (\(health)): every lens would be empty. Run again once Settings ▸ Data & Recovery ▸ Diagnostics reads Full")
    }
    let scratch = try Scratch()
    defer { scratch.remove() }
    let database = scratch.directory.appendingPathComponent("names.db")
    let resources = try IndexingResources.loading(fromDirectory: repo.upstream.appendingPathComponent("FRUSExplorer/Resources"))
    let store = try FTS5Store(databaseURL: database)
    let pipeline = try IndexingPipeline(fts5Store: store, databaseURL: database, volumesDirectory: repo.url(ParityFixtures.teiPath),
                                        resources: resources, defaults: InMemoryIndexingStampStore())
    var documents: [LanguageNamesDocument] = []
    var counts: [LanguageNameType: Int] = [:]
    for volume in ParityFixtures.volumes.sorted() {
        try await pipeline.indexVolume(volume)
        let entries = try await pipeline.documents(forVolume: volume)
        var walked = 0
        for entry in entries {
            guard let text = try await pipeline.fetchDocumentBodyText(volumeId: volume, documentId: entry.documentId),
                  !text.isEmpty else { continue }
            let names = try naturalLanguageNames(text, tagger: tagger)
            for name in names { counts[name.type, default: 0] += 1 }
            documents.append(LanguageNamesDocument(
                volume: volume, document: entry.documentId, textSHA256: ParityFormat.Digest.sha256(text),
                scalars: text.unicodeScalars.count, names: LanguageNameCodec.encode(names)))
            walked += 1
        }
        note("names: \(volume), \(walked) documents of \(entries.count)")
    }
    let golden = LanguageNamesGolden(
        provenance: try repo.provenance(tool: "tools/mac-golden names", inputs: inputs),
        configuration: namesConfiguration,
        health: ["lemmatizes": health.lemmatizes, "classifiesWords": health.classifiesWords, "recognizesNames": health.recognizesNames],
        documents: documents)
    try GoldenJSON.write(golden, to: out)
    let tally = LanguageNameType.allCases.map { "\(counts[$0, default: 0]) \($0.lensName.lowercased())" }.joined(separator: ", ")
    note("names: \(documents.count) documents, \(tally), in \(repo.relativePath(out))")
}

/// NaturalLanguage's names in `text`, as the pinned WordCloudTokenizer's name walk reads them: each word or
/// joined name the walk types, in order, and nothing else.
func naturalLanguageNames(_ text: String, tagger: NaturalLanguageWordCloudTagger) throws -> [LanguageName] {
    let scalars = text.unicodeScalars
    var names: [LanguageName] = []
    var position = text.startIndex, offset = 0
    var outOfOrder = false
    tagger.enumerateNames(in: text) { range, type in
        guard range.lowerBound >= position else { outOfOrder = true; return false }
        let start = offset + scalars.distance(from: position, to: range.lowerBound)
        let length = scalars.distance(from: range.lowerBound, to: range.upperBound)
        position = range.upperBound
        offset = start + length
        let kind: LanguageNameType?
        switch type {
        case .person?: kind = .person
        case .place?: kind = .place
        case .organization?: kind = .organization
        case nil: kind = nil
        }
        if let kind, length > 0 { names.append(LanguageName(start: start, length: length, type: kind)) }
        return true
    }
    if outOfOrder { throw ToolError("NaturalLanguage's names came out of order") }
    return names
}
