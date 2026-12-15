// The web's names against the Mac's (PLAN's S34f): over the fixture volumes' body texts, the people, places and
// organizations both find, by type, as precision and recall against the Mac's; the clouds the kit counts of each
// names lens from each; and the persons the TEI marks (`persName`) beside People, which neither tagger reads.
// Information the owner reads before accepting the names: SPEC expects no parity here.

import FRUSCoreKit
import FRUSLanguage
import Foundation
import ParityFormat
import WordCloudKit

/// The comparison of the web's names with the Mac's over the golden file's documents.
public enum NamesComparison {
    /// A document's body text, the Mac's names in it, and the persons its TEI marks.
    public struct Document: Sendable {
        public let volume: String
        public let document: String
        public let text: String
        public let mac: [LanguageName]
        /// The TEI's `persName`s, each from its first scalar to its last in the body text, or `nil` where they could
        /// not be placed in it.
        public var teiPersons: [LanguageName]?
    }

    /// The body texts the golden file names, read from `pipeline`'s index, each held to the digest and the length the
    /// Mac recorded, with the Mac's names decoded against it.
    /// - Throws: `GoldenError.malformed` when a document is missing, its text differs from the Mac's or its names do
    ///   not read.
    public static func documents(golden: LanguageNamesGolden, pipeline: IndexingPipeline) async throws -> [Document] {
        var documents: [Document] = []
        for record in golden.documents {
            guard let text = try await pipeline.fetchDocumentBodyText(volumeId: record.volume, documentId: record.document) else {
                throw GoldenError.malformed(GoldenFile.languageNames.rawValue, "\(record.volume)/\(record.document) is not in the index")
            }
            guard ParityFormat.Digest.sha256(text) == record.textSHA256, text.unicodeScalars.count == record.scalars else {
                throw GoldenError.malformed(GoldenFile.languageNames.rawValue,
                                            "\(record.volume)/\(record.document)'s body text is not the one the Mac walked")
            }
            documents.append(Document(volume: record.volume, document: record.document, text: text,
                                      mac: try LanguageNameCodec.decode(record.names, scalars: record.scalars)))
        }
        return documents
    }

    // MARK: - The TEI's persons

    /// The two marks a `persName`'s text is put between while the body text is printed, which no body text holds.
    static let open: Unicode.Scalar = "\u{E000}", close: Unicode.Scalar = "\u{E001}"

    /// Places each `persName` of the documents' TEI in its body text: each volume parsed as the index parses it
    /// (`FRUSDocumentParser.parseVolumeFull(volumeURL:)`), each `persName`'s first text marked at its start and its last
    /// at its end, the body text printed as the index prints it (`IndexingPipeline.extractBodyText(from:)`), and the
    /// marks read out. A document whose text, its marks taken out, is not the index's is left unplaced.
    public static func placeTEIPersons(in documents: inout [Document], tei: URL) async throws {
        let volumes = Set(documents.map(\.volume))
        var parsed: [String: [String: [FRUSASTNode]]] = [:]
        for volume in volumes.sorted() {
            let parse = try await FRUSDocumentParser().parseVolumeFull(volumeURL: tei.appendingPathComponent(volume + ".xml"))
            parsed[volume] = Dictionary(parse.documents.map { ($0.documentId, $0.nodes) }, uniquingKeysWith: { first, _ in first })
        }
        for index in documents.indices {
            guard let nodes = parsed[documents[index].volume]?[documents[index].document] else { continue }
            let marked = IndexingPipeline.extractBodyText(from: nodes.map(markingPersons))
            var plain = String.UnicodeScalarView()
            var persons: [LanguageName] = []
            var starts: [Int] = []
            var offset = 0
            for scalar in marked.unicodeScalars {
                if scalar == open {
                    starts.append(offset)
                } else if scalar == close {
                    if let start = starts.popLast(), offset > start {
                        persons.append(LanguageName(start: start, length: offset - start, type: .person))
                    }
                } else {
                    plain.append(scalar)
                    offset += 1
                }
            }
            guard String(plain) == documents[index].text, starts.isEmpty else { continue }
            documents[index].teiPersons = persons.sorted { ($0.start, $0.length) < ($1.start, $1.length) }
        }
    }

    /// `node` with each `persName`'s first text marked at its start, after any space, and its last at its end, before
    /// any space, so that the printed text joins as it would unmarked.
    static func markingPersons(_ node: FRUSASTNode) -> FRUSASTNode {
        switch node {
        case .persName(let ref, let children):
            var marked = children.map(markingPersons)
            if let first = firstText(marked) { marked = editText(marked, at: first) { insert(open, inside: $0, atStart: true) } }
            if let last = lastText(marked) { marked = editText(marked, at: last) { insert(close, inside: $0, atStart: false) } }
            return .persName(ref: ref, children: marked)
        case .text, .formula, .lineBreak, .pageBreak, .elementSpace:
            return node
        case .document(let id, let attributes, let c): return .document(id: id, attributes: attributes, children: c.map(markingPersons))
        case .head(let c): return .head(children: c.map(markingPersons))
        case .dateline(let c): return .dateline(children: c.map(markingPersons))
        case .date(let when, let from, let to, let notBefore, let notAfter, let ana, let c):
            return .date(when: when, from: from, to: to, notBefore: notBefore, notAfter: notAfter, ana: ana, children: c.map(markingPersons))
        case .opener(let c): return .opener(children: c.map(markingPersons))
        case .closer(let c): return .closer(children: c.map(markingPersons))
        case .salute(let c): return .salute(children: c.map(markingPersons))
        case .paragraph(let c): return .paragraph(children: c.map(markingPersons))
        case .footnote(let id, let type, let number, let c):
            return .footnote(id: id, type: type, printedNumber: number, children: c.map(markingPersons))
        case .gloss(let ref, let c): return .gloss(ref: ref, children: c.map(markingPersons))
        case .crossReference(let target, let volume, let c):
            return .crossReference(target: target, targetVolumeId: volume, children: c.map(markingPersons))
        case .emphasis(let style, let c): return .emphasis(style: style, children: c.map(markingPersons))
        case .term(let c): return .term(children: c.map(markingPersons))
        case .table(let rows): return .table(rows.map(markingPersons))
        case .tableRow(let cells, let role): return .tableRow(cells.map(markingPersons), role: role)
        case .tableCell(let rows, let columns, let c): return .tableCell(rowSpan: rows, colSpan: columns, children: c.map(markingPersons))
        case .list(let type, let items): return .list(type: type, items: items.map(markingPersons))
        case .listItem(let id, let c): return .listItem(id: id, children: c.map(markingPersons))
        case .editorialNote(let c): return .editorialNote(c.map(markingPersons))
        case .titlePage(let c): return .titlePage(c.map(markingPersons))
        case .supplied(let c): return .supplied(c.map(markingPersons))
        case .sic(let c): return .sic(c.map(markingPersons))
        case .corr(let c): return .corr(c.map(markingPersons))
        case .figure(let graphic, let c): return .figure(graphic: graphic, children: c.map(markingPersons))
        case .attachment(let n, let c): return .attachment(n: n, children: c.map(markingPersons))
        case .unknown(let name, let attributes, let c): return .unknown(name: name, attributes: attributes, children: c.map(markingPersons))
        }
    }

    /// The path, child by child, to the first text with something besides spaces under `nodes`.
    static func firstText(_ nodes: [FRUSASTNode]) -> [Int]? {
        for (index, node) in nodes.enumerated() {
            if case .text(let text) = node {
                if text.contains(where: { !$0.isWhitespace }) { return [index] }
            } else if let path = firstText(node.children) {
                return [index] + path
            }
        }
        return nil
    }

    /// The path, child by child, to the last text with something besides spaces under `nodes`.
    static func lastText(_ nodes: [FRUSASTNode]) -> [Int]? {
        for (index, node) in nodes.enumerated().reversed() {
            if case .text(let text) = node {
                if text.contains(where: { !$0.isWhitespace }) { return [index] }
            } else if let path = lastText(node.children) {
                return [index] + path
            }
        }
        return nil
    }

    /// `nodes` with the text at `path` edited.
    static func editText(_ nodes: [FRUSASTNode], at path: [Int], _ edit: (String) -> String) -> [FRUSASTNode] {
        guard let index = path.first else { return nodes }
        var nodes = nodes
        if path.count == 1, case .text(let text) = nodes[index] {
            nodes[index] = .text(edit(text))
        } else {
            nodes[index] = replacingChildren(of: nodes[index], with: editText(nodes[index].children, at: Array(path.dropFirst()), edit))
        }
        return nodes
    }

    /// `node` with its children replaced, for the kinds of node a `persName`'s text sits inside.
    static func replacingChildren(of node: FRUSASTNode, with c: [FRUSASTNode]) -> FRUSASTNode {
        switch node {
        case .persName(let ref, _): return .persName(ref: ref, children: c)
        case .emphasis(let style, _): return .emphasis(style: style, children: c)
        case .term(_): return .term(children: c)
        case .gloss(let ref, _): return .gloss(ref: ref, children: c)
        case .crossReference(let target, let volume, _): return .crossReference(target: target, targetVolumeId: volume, children: c)
        case .supplied(_): return .supplied(c)
        case .sic(_): return .sic(c)
        case .corr(_): return .corr(c)
        case .date(let when, let from, let to, let notBefore, let notAfter, let ana, _):
            return .date(when: when, from: from, to: to, notBefore: notBefore, notAfter: notAfter, ana: ana, children: c)
        case .footnote(let id, let type, let number, _): return .footnote(id: id, type: type, printedNumber: number, children: c)
        case .unknown(let name, let attributes, _): return .unknown(name: name, attributes: attributes, children: c)
        default: return node
        }
    }

    /// `text` with `mark` after its leading spaces, or before its trailing ones.
    static func insert(_ mark: Unicode.Scalar, inside text: String, atStart: Bool) -> String {
        var scalars = Array(text.unicodeScalars)
        if atStart {
            let at = scalars.firstIndex { !$0.properties.isWhitespace } ?? scalars.count
            scalars.insert(mark, at: at)
        } else {
            let at = (scalars.lastIndex { !$0.properties.isWhitespace }).map { $0 + 1 } ?? 0
            scalars.insert(mark, at: at)
        }
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars)
        return String(view)
    }

    // MARK: - The web's names

    /// The web's names of `text`, as the golden file keeps the Mac's: offsets in Unicode scalars, and the type.
    public static func webNames(_ text: String, tagger: LanguageTagger) -> [LanguageName] {
        let scalars = text.unicodeScalars
        var position = text.startIndex, offset = 0
        return tagger.names(in: text).map { name in
            let start = offset + scalars.distance(from: position, to: name.range.lowerBound)
            let length = scalars.distance(from: name.range.lowerBound, to: name.range.upperBound)
            position = name.range.upperBound
            offset = start + length
            return LanguageName(start: start, length: length, type: LanguageNameType(name.type))
        }
    }

    // MARK: - The clouds

    /// A tagger that gives the names it was made with: the Mac's, replayed through the kit's tokenizer.
    struct Replay: WordCloudTagger {
        let text: String
        let names: [LanguageName]
        var identity: WordCloudTokenizerIdentity { .naturalLanguage }
        var health: NaturalLanguageHealth { NaturalLanguageHealth(lemmatizes: true, classifiesWords: true, recognizesNames: true) }

        func enumerateWords(in text: String, reading: WordCloudTagReading,
                            using body: (_ range: Range<String.Index>, _ lemma: String?,
                                         _ lexicalClass: () -> WordCloudLexicalClass?) -> Bool) {}

        func enumerateNames(in text: String,
                            using body: (_ range: Range<String.Index>, _ nameType: WordCloudNameType?) -> Bool) {
            let scalars = text.unicodeScalars
            for name in names {
                let start = scalars.index(scalars.startIndex, offsetBy: name.start)
                let end = scalars.index(start, offsetBy: name.length)
                guard body(start..<end, WordCloudNameType(name.type)) else { return }
            }
        }
    }

    /// The kit's tokenizer for a names lens, as a cloud counts with the app's standard settings: common diplomatic
    /// words hidden, no hidden words of the reader's.
    static func tokenizer(_ lens: WordCloudLens, stopwords: WordCloudStopwordSet, lexicons: WordCloudLexiconSet) -> WordCloudTokenizer {
        WordCloudTokenizer.configured(tuning: .standard, lens: lens, includeDiplomatic: true, wordForm: .dictionary,
                                      stopwords: stopwords, lexicons: lexicons)
    }

    // MARK: - The report

    /// The report over `documents`, the web's names from `tagger`, the clouds counted with the app's word lists in
    /// `lists`.
    public static func report(documents: [Document], golden: LanguageNamesGolden, tagger: LanguageTagger,
                              lists: URL) throws -> NamesReport {
        let stopwords = try WordCloudStopwordSet(contentsOf: lists.appendingPathComponent("word-cloud-stopwords.json"))
        let lexicons = try WordCloudLexiconSet(contentsOf: lists.appendingPathComponent("word-cloud-lexicons.json"))
        var report = NamesReport(family: tagger.identity.description, namesSHA256: tagger.identity.namesSHA256 ?? "none",
                                 mac: golden.provenance.platform.os, documents: documents.count)
        var rows = Dictionary(uniqueKeysWithValues: LanguageNameType.allCases.map { ($0, NamesReport.TypeRow(type: $0.lensName)) })
        var macOnly: [LanguageNameType: [String: Int]] = [:], webOnly: [LanguageNameType: [String: Int]] = [:]
        var confusions: [String: Int] = [:]
        var clouds: [String: [LanguageNameType: (mac: [String: Int], web: [String: Int])]] = [:]
        var tei = NamesReport.TEIRow()
        let lenses: [LanguageNameType: WordCloudLens] = [.person: .people, .place: .places, .organization: .organizations]
        let tokenizers = lenses.mapValues { tokenizer($0, stopwords: stopwords, lexicons: lexicons) }
        let webTagger = FRUSWordCloudTagger(tagger)
        for document in documents {
            let scalars = Array(document.text.unicodeScalars)
            func printed(_ name: LanguageName) -> String { String(String.UnicodeScalarView(scalars[name.start..<name.end])) }
            let web = webNames(document.text, tagger: tagger)
            let macSpans = Dictionary(document.mac.map { ($0.start << 24 | $0.length, $0) }, uniquingKeysWith: { a, _ in a })
            let webSpans = Dictionary(web.map { ($0.start << 24 | $0.length, $0) }, uniquingKeysWith: { a, _ in a })
            for name in document.mac {
                rows[name.type]!.mac += 1
                let key = name.start << 24 | name.length
                if let other = webSpans[key] {
                    if other.type == name.type { rows[name.type]!.both += 1 } else {
                        confusions["\(printed(name)): \(name.type.lensName) → \(other.type.lensName)", default: 0] += 1
                    }
                } else {
                    macOnly[name.type, default: [:]][printed(name), default: 0] += 1
                }
                if web.contains(where: { $0.type == name.type && $0.start < name.end && name.start < $0.end }) {
                    rows[name.type]!.macOverlapped += 1
                }
            }
            for name in web {
                rows[name.type]!.web += 1
                if macSpans[name.start << 24 | name.length] == nil { webOnly[name.type, default: [:]][printed(name), default: 0] += 1 }
                if document.mac.contains(where: { $0.type == name.type && $0.start < name.end && name.start < $0.end }) {
                    rows[name.type]!.webOverlapped += 1
                }
            }
            for (type, tokenizer) in tokenizers {
                var mac: [String: Int] = [:], webCounts: [String: Int] = [:]
                _ = tokenizer.accumulate(from: document.text, into: &mac, tagger: Replay(text: document.text, names: document.mac))
                _ = tokenizer.accumulate(from: document.text, into: &webCounts, tagger: webTagger)
                var volume = clouds[document.volume, default: [:]][type, default: ([:], [:])]
                volume.mac.merge(mac, uniquingKeysWith: +)
                volume.web.merge(webCounts, uniquingKeysWith: +)
                clouds[document.volume, default: [:]][type] = volume
            }
            if let persons = document.teiPersons {
                tei.documents += 1
                tei.persons += persons.count
                func finds(_ names: [LanguageName], _ person: LanguageName) -> Bool {
                    names.contains { $0.type == .person && $0.start < person.end && person.start < $0.end }
                }
                tei.macFinds += persons.filter { finds(document.mac, $0) }.count
                tei.webFinds += persons.filter { finds(web, $0) }.count
            } else {
                tei.unplaced += 1
            }
        }
        report.types = LanguageNameType.allCases.map { rows[$0]! }
        report.tei = tei
        for type in LanguageNameType.allCases {
            var row = NamesReport.CloudRow(lens: type.lensName)
            for volume in clouds.keys.sorted() {
                guard let counts = clouds[volume]?[type] else { continue }
                row.macMentions += counts.mac.values.reduce(0, +)
                row.webMentions += counts.web.values.reduce(0, +)
                row.sharedMentions += counts.mac.reduce(0) { $0 + min($1.value, counts.web[$1.key] ?? 0) }
                let top = { (counts: [String: Int]) in
                    Set(counts.sorted { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) }.prefix(NamesReport.topTerms).map(\.key))
                }
                let macTop = top(counts.mac), webTop = top(counts.web)
                row.volumes.append(.init(volume: volume, macTop: macTop.count, shared: macTop.intersection(webTop).count,
                                         macTerms: macTop.sorted(), webTerms: webTop.sorted()))
            }
            report.clouds.append(row)
        }
        func commonest(_ counts: [String: Int]?, _ limit: Int = 30) -> [String] {
            (counts ?? [:]).sorted { $0.value > $1.value || ($0.value == $1.value && $0.key < $1.key) }.prefix(limit).map { "\($0.key) \($0.value)" }
        }
        report.macOnly = LanguageNameType.allCases.map { commonest(macOnly[$0]) }
        report.webOnly = LanguageNameType.allCases.map { commonest(webOnly[$0]) }
        report.confusions = commonest(confusions)
        return report
    }

    /// The names walked a second over `documents` by `tagger`, on one core, the best of three runs.
    public static func speed(documents: [Document], tagger: LanguageTagger) -> NamesReport.Speed {
        let texts = documents.map(\.text)
        var words = 0
        for text in texts { tagger.enumerateNames(in: text) { _, _ in words += 1; return true } }
        var best = Double.infinity
        for _ in 0..<3 {
            let start = DispatchTime.now().uptimeNanoseconds
            var seen = 0
            for text in texts { tagger.enumerateNames(in: text) { _, _ in seen += 1; return true } }
            best = min(best, Double(DispatchTime.now().uptimeNanoseconds - start) / 1e9)
        }
        return NamesReport.Speed(words: words, wordsWalkedPerSecond: Int(Double(words) / best),
                                 processors: ProcessInfo.processInfo.activeProcessorCount)
    }

    /// Each document's text and both taggers' names, a JSON line a document, for reading the differences.
    public static func details(documents: [Document], tagger: LanguageTagger) throws -> Data {
        struct Line: Encodable {
            let volume: String, document: String, text: String
            let mac: [[String]], web: [[String]], teiPersons: [[String]]?
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        var data = Data()
        for document in documents {
            let scalars = Array(document.text.unicodeScalars)
            func row(_ name: LanguageName) -> [String] {
                [String(name.start), String(name.end), name.type.rawValue, String(String.UnicodeScalarView(scalars[name.start..<name.end]))]
            }
            let line = Line(volume: document.volume, document: document.document, text: document.text,
                            mac: document.mac.map(row), web: webNames(document.text, tagger: tagger).map(row),
                            teiPersons: document.teiPersons?.map(row))
            data += try encoder.encode(line) + Data("\n".utf8)
        }
        return data
    }
}

extension LanguageNameType {
    /// The golden file's type for a name type of the web's tagger.
    public init(_ type: NameType) {
        switch type {
        case .person: self = .person
        case .place: self = .place
        case .organization: self = .organization
        }
    }
}

extension WordCloudNameType {
    /// The kit's type for a golden file's name type.
    init(_ type: LanguageNameType) {
        switch type {
        case .person: self = .person
        case .place: self = .place
        case .organization: self = .organization
        }
    }
}

/// The names' agreement, as `frus-parity names-report` prints and writes it.
public struct NamesReport: Codable, Equatable, Sendable {
    /// How many of a volume's commonest terms a cloud's comparison reads.
    public static let topTerms = 25

    /// One type's names: the Mac's, the web's, and those both find at the same span with that type; and those
    /// either finds where the other finds one of that type overlapping it.
    public struct TypeRow: Codable, Equatable, Sendable {
        public var type: String
        public var mac = 0, web = 0, both = 0
        public var macOverlapped = 0, webOverlapped = 0
        /// The share of the web's names the Mac finds too.
        public var precision: Double { web == 0 ? 0 : Double(both) / Double(web) }
        /// The share of the Mac's names the web finds too.
        public var recall: Double { mac == 0 ? 0 : Double(both) / Double(mac) }
    }

    /// One names lens's clouds: the mentions each counts, those both count under the same term, and each volume's
    /// commonest terms.
    public struct CloudRow: Codable, Equatable, Sendable {
        public struct Volume: Codable, Equatable, Sendable {
            public var volume: String
            public var macTop: Int
            public var shared: Int
            public var macTerms: [String]
            public var webTerms: [String]
        }

        public var lens: String
        public var macMentions = 0, webMentions = 0, sharedMentions = 0
        public var volumes: [Volume] = []
    }

    /// The TEI's persons: the documents where they were placed, how many, and how many each tagger finds as a person.
    public struct TEIRow: Codable, Equatable, Sendable {
        public var documents = 0, unplaced = 0, persons = 0, macFinds = 0, webFinds = 0
    }

    public struct Speed: Codable, Equatable, Sendable {
        public var words: Int
        public var wordsWalkedPerSecond: Int
        public var processors: Int
    }

    public var family: String
    public var namesSHA256: String
    public var mac: String
    public var documents: Int
    public var types: [TypeRow] = []
    public var clouds: [CloudRow] = []
    public var tei = TEIRow()
    public var speed: Speed?
    /// By type, in `LanguageNameType.allCases`' order: the commonest names the Mac finds and the web does not, at that
    /// span, and the other way round.
    public var macOnly: [[String]] = []
    public var webOnly: [[String]] = []
    /// The commonest names both find at the same span with different types.
    public var confusions: [String] = []

    init(family: String, namesSHA256: String, mac: String, documents: Int) {
        self.family = family
        self.namesSHA256 = namesSHA256
        self.mac = mac
        self.documents = documents
    }

    /// The report as the owner reads it.
    public var text: String {
        func percent(_ part: Int, _ whole: Int) -> String { whole == 0 ? "–" : String(format: "%.2f%%", 100 * Double(part) / Double(whole)) }
        var lines = [
            "The web's names against the Mac's, over the \(documents) fixture documents' body texts",
            "  family \(family) (names model \(namesSHA256.prefix(12))); the Mac's NaturalLanguage on \(mac)",
            "",
            "By type: a name agrees when both find it at the same span with the same type. Precision is the share of the",
            "web's names the Mac finds too, recall the share of the Mac's the web finds.",
        ]
        for row in types {
            lines.append("  \(row.type.padding(toLength: 13, withPad: " ", startingAt: 0)) Mac \(row.mac), web \(row.web), both \(row.both): "
                         + "precision \(percent(row.both, row.web)), recall \(percent(row.both, row.mac)); overlapping one of its type, "
                         + "\(percent(row.webOverlapped, row.web)) of the web's and \(percent(row.macOverlapped, row.mac)) of the Mac's")
        }
        lines += ["", "The clouds: each lens counted by the kit's tokenizer from each tagger's names, with the app's standard settings.",
                  "Mentions both count under the same term, and each volume's \(Self.topTerms) commonest terms the web's share:"]
        for row in clouds {
            let volumes = row.volumes.map { "\($0.volume) \($0.shared) of \($0.macTop)" }.joined(separator: ", ")
            lines.append("  \(row.lens.padding(toLength: 13, withPad: " ", startingAt: 0)) Mac \(row.macMentions), web \(row.webMentions), "
                         + "both \(row.sharedMentions) (\(percent(row.sharedMentions, row.macMentions)) of the Mac's, "
                         + "\(percent(row.sharedMentions, row.webMentions)) of the web's); \(volumes)")
        }
        lines += ["", "The TEI's marked persons (persName), \(tei.persons) in \(tei.documents) documents' body texts"
                  + (tei.unplaced > 0 ? " (\(tei.unplaced) documents' could not be placed)" : "") + ":",
                  "  the Mac finds \(tei.macFinds) as people (\(percent(tei.macFinds, tei.persons))), the web \(tei.webFinds) "
                  + "(\(percent(tei.webFinds, tei.persons)))"]
        if let speed {
            lines += ["", "Speed: \(speed.words) words and names walked at \(speed.wordsWalkedPerSecond) a second, one core of \(speed.processors)"]
        }
        for (index, type) in LanguageNameType.allCases.enumerated() {
            lines += ["", "\(type.lensName): the Mac's the web does not find at that span, commonest first:",
                      "  " + (index < macOnly.count ? macOnly[index] : []).joined(separator: "; "),
                      "\(type.lensName): the web's the Mac does not find at that span:",
                      "  " + (index < webOnly.count ? webOnly[index] : []).joined(separator: "; ")]
        }
        lines += ["", "Both find, with different types (Mac → web):", "  " + confusions.joined(separator: "; ")]
        return lines.joined(separator: "\n")
    }
}
