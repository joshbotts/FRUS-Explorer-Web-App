// The Mac's names for the fixture volumes' body texts (PLAN's S34f): the people, places and organizations
// NaturalLanguage finds, as the word cloud's People, Places and Organizations lenses walk a text, which
// `tools/mac-golden names` writes and `frus-parity names-report` compares the web's tagger with. SPEC expects
// no parity here: the report is information the owner reads, as the tags' is.

import Foundation

/// `fixtures/golden/language/names.json`: each fixture document's body text, by its digest, and the names
/// NaturalLanguage found in it, each with its type.
public struct LanguageNamesGolden: Codable, Equatable, Sendable {
    public var format: Int
    public var provenance: Provenance
    /// How the names were found, in words: the code path and the tagger's settings.
    public var configuration: String
    /// What NaturalLanguage could do on the Mac that made the file, as the readiness gate's verdict says:
    /// `lemmatizes`, `classifiesWords` and `recognizesNames`.
    public var health: [String: Bool]
    /// Every fixture document with a body text, volumes sorted, each volume's in the index's order: the
    /// documents of `language/tags.json`.
    public var documents: [LanguageNamesDocument]

    public static let currentFormat = 1

    public init(provenance: Provenance, configuration: String, health: [String: Bool], documents: [LanguageNamesDocument]) {
        self.format = Self.currentFormat
        self.provenance = provenance
        self.configuration = configuration
        self.health = health
        self.documents = documents
    }
}

/// One document's body text and its names.
public struct LanguageNamesDocument: Codable, Equatable, Sendable {
    public var volume: String
    public var document: String
    /// The SHA-256 of the body text's UTF-8, which the comparison holds the web's text to.
    public var textSHA256: String
    /// The body text's length in Unicode scalars.
    public var scalars: Int
    /// The names, as `LanguageNameCodec` writes them, empty for a text with none.
    public var names: String

    public init(volume: String, document: String, textSHA256: String, scalars: Int, names: String) {
        self.volume = volume
        self.document = document
        self.textSHA256 = textSHA256
        self.scalars = scalars
        self.names = names
    }
}

/// A name's type, as the kit's `WordCloudNameType` has them, by the letter the codec writes.
public enum LanguageNameType: String, CaseIterable, Codable, Sendable {
    case person = "P"
    case place = "L"
    case organization = "O"

    /// The lens that counts names of this type, as the app's lens bar names it.
    public var lensName: String {
        switch self {
        case .person: "People"
        case .place: "Places"
        case .organization: "Organizations"
        }
    }
}

/// A name: where it is in its text, in Unicode scalars, from its first word's start to its last word's end,
/// and its type.
public struct LanguageName: Hashable, Sendable {
    public var start: Int
    public var length: Int
    public var type: LanguageNameType

    public init(start: Int, length: Int, type: LanguageNameType) {
        self.start = start
        self.length = length
        self.type = type
    }

    public var end: Int { start + length }
}

/// A document's names as one line of text, so that the file diffs document by document.
///
/// Each name is `gap,length,type`, the names separated by single spaces: `gap`, the scalars between the end
/// of the name before (or the text's start) and this one's start; `length`, its length in scalars; and
/// `type`, its type's letter (``LanguageNameType``).
public enum LanguageNameCodec {
    /// The line for `names`, which must be in order and apart.
    public static func encode(_ names: [LanguageName]) -> String {
        var previousEnd = 0
        var fields: [String] = []
        fields.reserveCapacity(names.count)
        for name in names {
            fields.append("\(name.start - previousEnd),\(name.length),\(name.type.rawValue)")
            previousEnd = name.end
        }
        return fields.joined(separator: " ")
    }

    /// The names of a line, in a text of `scalars` Unicode scalars.
    /// - Throws: `GoldenError.malformed` for a line that is not in the form, or a name outside the text.
    public static func decode(_ line: String, scalars: Int) throws -> [LanguageName] {
        var names: [LanguageName] = []
        var previousEnd = 0
        for field in line.split(separator: " ") {
            let parts = field.split(separator: ",", omittingEmptySubsequences: false)
            guard parts.count == 3, let gap = Int(parts[0]), let length = Int(parts[1]), gap >= 0, length > 0,
                  gap <= scalars, length <= scalars, previousEnd + gap + length <= scalars,
                  let type = LanguageNameType(rawValue: String(parts[2])) else {
                throw GoldenError.malformed(GoldenFile.languageNames.rawValue, "\(field) is not a name of its text")
            }
            let start = previousEnd + gap
            names.append(LanguageName(start: start, length: length, type: type))
            previousEnd = start + length
        }
        return names
    }
}
