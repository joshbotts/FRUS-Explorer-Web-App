// The Manually Annotated Sub-Corpus's named entities (PLAN's S34f): each text's `-ne.xml`, whose nodes carry a
// label (person, location, org, date) and whose edges name the Penn Treebank tokens of `-penn.xml` each entity
// covers, which link the regions of `-seg.xml`, whose anchors count UTF-16 units in the text.

import FRUSLanguage
import Foundation
#if canImport(FoundationXML)
import FoundationXML
#endif

/// A name in a training text: its start and end in Unicode scalars, and its type.
struct NameSpan: Equatable {
    var start: Int
    var end: Int
    var type: NameType
}

/// A training text and its names, in order and apart.
struct NamedText {
    var path: String
    var text: String
    var names: [NameSpan]
}

/// What the reader read and what it left out.
struct NamesReading {
    var texts: [NamedText]
    /// The names kept, by MASC's label.
    var kept: [String: Int]
    /// The names left out: with no region, with no capital letter, or inside or across another.
    var unanchored = 0, uncapitalised = 0, overlapping = 0
    /// The texts that hold no `-ne.xml`.
    var withoutNames = 0

    var summary: String {
        let labels = kept.keys.sorted().map { "\(kept[$0]!) \($0)" }.joined(separator: ", ")
        return "masc names: \(texts.count) texts (\(withoutNames) more without names), \(labels); left out "
            + "\(unanchored) with no region, \(uncapitalised) with no capital letter, \(overlapping) inside or across another"
    }
}

enum MASCNamesReader {
    /// MASC's three labels the lenses count, by their types.
    static let types: [String: NameType] = ["person": .person, "location": .place, "org": .organization]

    /// Every text under `folder` with its `-ne.xml`, `-penn.xml` and `-seg.xml` beside it, in the order of their
    /// paths, and in `genres` when given: its person, location and organization names, each from its first token's
    /// start to its last token's end. A name with no capital letter is left out, since none of MASC's that has
    /// none is a name as printed ("his", "another", a colon), and so is one that starts inside the name before it.
    static func read(_ folder: URL, genres: Set<String>? = nil) throws -> NamesReading {
        let manager = FileManager.default
        guard let walk = manager.enumerator(at: folder, includingPropertiesForKeys: nil) else {
            throw ToolError("\(folder.path) cannot be read")
        }
        var texts: [URL] = []
        var withoutNames = 0
        for case let url as URL in walk where url.pathExtension == "txt" {
            if let genres, !genres.contains(url.deletingLastPathComponent().lastPathComponent) { continue }
            let base = url.deletingPathExtension().path
            guard manager.fileExists(atPath: base + "-penn.xml"), manager.fileExists(atPath: base + "-seg.xml") else { continue }
            if manager.fileExists(atPath: base + "-ne.xml") { texts.append(url) } else { withoutNames += 1 }
        }
        texts.sort { $0.path < $1.path }
        guard !texts.isEmpty else { throw ToolError("\(folder.path) holds no text with its -ne.xml, -penn.xml and -seg.xml") }
        var reading = NamesReading(texts: [], kept: [:], withoutNames: withoutNames)
        for url in texts {
            let base = url.deletingPathExtension().path
            let text = try String(contentsOf: url, encoding: .utf8)
            let regions = try GrAF.regions(URL(fileURLWithPath: base + "-seg.xml"))
            let tokens = try GrAF.parse(URL(fileURLWithPath: base + "-penn.xml")).nodes
            let entities = try GrAFNames.parse(URL(fileURLWithPath: base + "-ne.xml"))
            // Anchors count UTF-16 units, as the corpus's Java tools count characters; the spans count Unicode scalars.
            var scalarOfUnit: [Int] = []
            scalarOfUnit.reserveCapacity(text.utf16.count + 1)
            for (scalarIndex, scalar) in text.unicodeScalars.enumerated() {
                for _ in 0..<UTF16.width(scalar) { scalarOfUnit.append(scalarIndex) }
            }
            scalarOfUnit.append(text.unicodeScalars.count)
            let scalars = Array(text.unicodeScalars)
            var spans: [(span: NameSpan, label: String)] = []
            for (node, label) in entities.labels {
                guard let type = types[label] else { continue }
                let anchors = (entities.edges[node] ?? []).flatMap { tokens[$0] ?? [] }.compactMap { regions[$0] }
                guard let start = anchors.map(\.0).min(), let end = anchors.map(\.1).max(), start < end, end < scalarOfUnit.count else {
                    reading.unanchored += 1
                    continue
                }
                let span = NameSpan(start: scalarOfUnit[start], end: scalarOfUnit[end], type: type)
                guard scalars[span.start..<span.end].contains(where: { $0.properties.isUppercase }) else {
                    reading.uncapitalised += 1
                    continue
                }
                spans.append((span, label))
            }
            spans.sort { ($0.span.start, -$0.span.end) < ($1.span.start, -$1.span.end) }
            var names: [NameSpan] = []
            for (span, label) in spans {
                if let last = names.last, span.start < last.end {
                    reading.overlapping += 1
                    continue
                }
                names.append(span)
                reading.kept[label, default: 0] += 1
            }
            reading.texts.append(NamedText(path: url.path.replacingOccurrences(of: folder.path + "/", with: ""), text: text, names: names))
        }
        return reading
    }
}

/// A named-entity file's labels, by node, and the tokens each node's edges name.
final class GrAFNames: NSObject, XMLParserDelegate {
    var labels: [(node: String, label: String)] = []
    var edges: [String: [String]] = [:]
    private var failure: Error?

    static func parse(_ url: URL) throws -> GrAFNames {
        guard let parser = XMLParser(contentsOf: url) else { throw ToolError("\(url.lastPathComponent) cannot be read") }
        let graph = GrAFNames()
        parser.delegate = graph
        parser.shouldProcessNamespaces = false
        guard parser.parse() else {
            throw graph.failure ?? parser.parserError ?? ToolError("\(url.lastPathComponent) is not XML")
        }
        // In the order of the nodes' ids, so a run reads the same names whatever the file's order.
        graph.labels.sort { $0.node < $1.node }
        return graph
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?,
                qualifiedName qName: String?, attributes: [String: String] = [:]) {
        switch elementName {
        case "a":
            if let node = attributes["ref"], let label = attributes["label"] { labels.append((node, label)) }
        case "edge":
            if let from = attributes["from"], let to = attributes["to"] { edges[from, default: []].append(to) }
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, parseErrorOccurred parseError: Error) {
        failure = parseError
    }
}
