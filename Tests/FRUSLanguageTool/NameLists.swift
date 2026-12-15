// The names model's list of names (PLAN's S34f): the proper nouns of WordNet 3.0's named people and places and its
// groups, read from its noun database, and the list's own file, which `train-names --lexicon` reads. The model
// learns from MASC's names alone how far to trust the list (`NameLexicon`).

import FRUSLanguage
import Foundation

enum NameLists {
    /// WordNet's lexicographer files whose proper nouns the list takes, by number, and the type each gives:
    /// `noun.person` (18), `noun.location` (15) and `noun.group` (14).
    static let wordNetFiles: [Int: NameType] = [18: .person, 15: .place, 14: .organization]

    /// The proper nouns of `data.noun` in `dict`, each with the types of the synsets it is a word of: a word that
    /// begins with an uppercase letter, in a synset of a file ``wordNetFiles`` names, its underscores read as spaces.
    /// A person's or a place's synset is taken only as an instance, which WordNet marks by an instance hypernym (`@i`):
    /// a named individual, as Kennedy and Morocco are, not a kind, as a Nicaraguan, a Democrat or a European country is,
    /// which the list would otherwise call a name. A group's is taken either way, since WordNet keeps its
    /// organizations as kinds (the United Nations, the Senate).
    static func wordNet(dict: URL) throws -> [(name: String, types: Set<NameType>)] {
        let text = try String(contentsOf: dict.appendingPathComponent("data.noun"), encoding: .utf8)
        var types: [String: Set<NameType>] = [:]
        for line in text.split(separator: "\n") where !line.hasPrefix("  ") {
            // synset_offset lex_filenum ss_type w_cnt word lex_id [word lex_id...] p_cnt [pointer...] | gloss, each
            // pointer four fields: its symbol, the other synset's offset, its part of speech and source/target.
            let fields = line.split(separator: "|", maxSplits: 1)[0].split(separator: " ", omittingEmptySubsequences: true)
            guard fields.count > 4, let file = Int(fields[1]), let type = wordNetFiles[file],
                  let count = Int(fields[3], radix: 16), fields.count > 4 + 2 * count,
                  let pointers = Int(fields[4 + 2 * count]), fields.count >= 5 + 2 * count + 4 * pointers else { continue }
            let instance = (0..<pointers).contains { fields[5 + 2 * count + 4 * $0] == "@i" }
            guard instance || type == .organization else { continue }
            for index in 0..<count {
                let word = fields[4 + 2 * index].replacingOccurrences(of: "_", with: " ")
                guard word.unicodeScalars.first?.properties.isUppercase == true else { continue }
                types[word, default: []].insert(type)
            }
        }
        return types.keys.sorted().map { ($0, types[$0]!) }
    }

    /// The list's file: a name a line, its types' codes joined by commas, a tab, and the name as printed.
    static func write(_ entries: [(name: String, types: Set<NameType>)], to url: URL) throws {
        let lines = entries.map { entry in
            NameType.allCases.filter(entry.types.contains).map(\.code).joined(separator: ",") + "\t" + entry.name
        }
        try Data((lines.joined(separator: "\n") + "\n").utf8).write(to: url)
    }

    /// Reads a list's file.
    static func read(_ url: URL) throws -> [(name: String, types: Set<NameType>)] {
        let codes = Dictionary(uniqueKeysWithValues: NameType.allCases.map { ($0.code, $0) })
        return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").map { line in
            let parts = line.split(separator: "\t", maxSplits: 1)
            guard parts.count == 2 else { throw ToolError("a list's line with no tab: \(line)") }
            let types = try parts[0].split(separator: ",").map { code -> NameType in
                guard let type = codes[String(code)] else { throw ToolError("a list's line with an unknown type: \(line)") }
                return type
            }
            return (String(parts[1]), Set(types))
        }
    }

    /// A list's counts: its names, how many have each type, and the keys the model holds them by (``NameLexicon``),
    /// which differ from the names where two names share a key ("Ra" and "RA") or a name has two ("U.N.").
    static func summary(_ entries: [(name: String, types: Set<NameType>)]) -> [String: Int] {
        var counts = ["names": entries.count, "keys": NameLexicon(entries).names.count]
        for type in NameType.allCases {
            counts[type.rawValue] = entries.filter { $0.types.contains(type) }.count
        }
        return counts
    }
}
