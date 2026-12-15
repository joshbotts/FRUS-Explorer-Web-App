// The web's tagger (PLAN's S29c): the word splitter, the lexical-class tagger and the lemmatizer
// together, under one identity, a name and a version with the digests of the model and the lists, which
// is the tokenizer family the web's clouds and references are counted in (S29d). Since S34f the names model
// is the fourth part, and its digest is in the version too.
//
// Its walk is the one WordCloudKit's `WordCloudTagger` asks of a host's tagger (FRUS-Explorer#1979, S29a):
// each word of a text in order, with its range, its lemma when the walk reads lemmas and a function that
// answers its lexical class. Since S29d the module conforms it to the kit's protocol, in the pin since S26b's
// move: `FRUSWordCloudTagger` (FamilyTagger.swift), with which the app's generator counts the family's clouds
// and references.

#if canImport(CryptoKit)
import CryptoKit
#else
import Crypto
#endif
import Foundation

/// What a word walk reads of each word besides its range, as WordCloudKit's `WordCloudTagReading` has it,
/// bit for bit: lemmas, then lexical classes.
public struct LanguageReading: OptionSet, Sendable, Hashable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    /// Each word's lemma.
    public static let lemmas = LanguageReading(rawValue: 1 << 0)
    /// Each word's lexical class.
    public static let lexicalClasses = LanguageReading(rawValue: 1 << 1)
}

/// The tokenizer family's identity: a name and a version, with the digests of the model, the lists and the names
/// model the version is made from.
public struct LanguageIdentity: Sendable, Hashable, Codable, CustomStringConvertible {
    /// The family's name.
    public let name: String
    /// Its version: the rules' version, a plus, and the first eight hex digits of the model's SHA-256 and
    /// of the lists', and, for a tagger that recognizes names, of the names model's, each after a stop, so that a
    /// new model, new lists or a new names model change it as a change of rule does.
    public let version: String
    /// The SHA-256 of the model's file.
    public let modelSHA256: String
    /// The SHA-256 of the lists, as ``WordNetLists/canonicalText`` writes them.
    public let listsSHA256: String
    /// The SHA-256 of the names model's file, or `nil` for a tagger that recognizes no names.
    public let namesSHA256: String?

    public init(name: String, rulesVersion: Int, modelSHA256: String, listsSHA256: String, namesSHA256: String? = nil) {
        self.name = name
        self.version = "\(rulesVersion)+\(modelSHA256.prefix(8)).\(listsSHA256.prefix(8))"
            + (namesSHA256.map { ".\($0.prefix(8))" } ?? "")
        self.modelSHA256 = modelSHA256
        self.listsSHA256 = listsSHA256
        self.namesSHA256 = namesSHA256
    }

    public var description: String { "\(name) \(version)" }
}

/// A word the tagger tagged: its range in the text, its tag, its class and its lemma.
public struct TaggedWord: Sendable, Equatable {
    public let range: Range<String.Index>
    public let tag: String
    public let lexicalClass: LexicalClass
    public let lemma: String?
}

/// The web's tagger: splitter, tagger, lemmatizer and names model, with the models and lists this module carries.
///
/// What it can do, in the terms of WordCloudKit's `NaturalLanguageHealth`: it lemmatizes and classifies
/// words, and, with a names model, recognizes the names of people, places and organizations, which the People,
/// Places and Organizations lenses count (S34f).
///
/// Version history:
///   1.0 — 2026-11-24 (FRUS Explorer Light, S29c): initial implementation
///   1.1 — 2026-12-14 (FRUS Explorer Light, S34f): the names model and the name walk
public final class LanguageTagger: Sendable {
    /// The family's name.
    public static let familyName = "FRUSLanguage"

    /// The rules' version: raised whenever a rule of the splitter, the tagger's class rules or the
    /// lemmatizer changes what the family counts, as a new model or new lists change the version by
    /// their digests.
    public static let rulesVersion = 1

    /// Whether it gives lemmas, as `NaturalLanguageHealth.lemmatizes` says.
    public let lemmatizes = true
    /// Whether it gives lexical classes, as `NaturalLanguageHealth.classifiesWords` says.
    public let classifiesWords = true
    /// Whether it names people, places and organizations, as `NaturalLanguageHealth.recognizesNames`
    /// says: when it has a names model.
    public var recognizesNames: Bool { names != nil }

    /// The tagger over this module's models and lists, read on its first use.
    public static let shared: LanguageTagger = {
        do {
            return try LanguageTagger(modelFile: EmbeddedModel.bytes(), listsText: EmbeddedWordNet.canonicalText(),
                                      namesFile: EmbeddedNamesModel.bytes())
        } catch {
            fatalError("FRUSLanguage's embedded models or lists do not read: \(error)")
        }
    }()

    public let model: PerceptronModel
    public let lemmatizer: Lemmatizer
    public let identity: LanguageIdentity
    /// The names model, or `nil` for a tagger that recognizes no names.
    public let names: NamesModel?

    /// A tagger over a model's file, the lists' canonical text and, when it recognizes names, a names model's file.
    public init(modelFile: [UInt8], listsText: String, namesFile: [UInt8]? = nil) throws {
        model = try PerceptronModel(decoding: modelFile)
        lemmatizer = Lemmatizer(lists: try WordNetLists.parse(canonicalText: listsText))
        names = try namesFile.map { try NamesModel(decoding: $0) }
        identity = LanguageIdentity(name: Self.familyName, rulesVersion: Self.rulesVersion,
                                    modelSHA256: Self.sha256(modelFile), listsSHA256: Self.sha256(Array(listsText.utf8)),
                                    namesSHA256: namesFile.map(Self.sha256))
    }

    /// A tagger over a model, a lemmatizer and a names model already made, for tests and the trainers.
    public init(model: PerceptronModel, lemmatizer: Lemmatizer, identity: LanguageIdentity, names: NamesModel? = nil) {
        self.model = model
        self.lemmatizer = lemmatizer
        self.identity = identity
        self.names = names
    }

    /// SHA-256, as lowercase hex.
    public static func sha256(_ bytes: [UInt8]) -> String {
        SHA256.hash(data: bytes).map { byte in
            let hex = String(byte, radix: 16)
            return byte < 16 ? "0" + hex : hex
        }.joined()
    }

    // MARK: - The walk

    /// Calls `body` with each word of `text`, in order, without punctuation, whitespace or symbols, as
    /// WordCloudKit's `WordCloudTagger.enumerateWords(in:reading:using:)` asks.
    ///
    /// `body` is given the word's range in `text`; its lemma when `reading` holds ``LanguageReading/lemmas``,
    /// and `nil` when it does not or the word has none; and a function that answers its lexical class.
    /// A walk that reads neither lemmas nor classes only splits; one that reads either tags each line
    /// first. `body` returns `false` to stop the walk.
    public func enumerateWords(in text: String, reading: LanguageReading,
                               using body: (_ range: Range<String.Index>, _ lemma: String?,
                                            _ lexicalClass: () -> LexicalClass?) -> Bool) {
        let tokens = WordSplitter.tokens(in: text)
        guard !reading.isEmpty else {
            for token in tokens where token.kind == .word {
                guard body(token.range, nil, { nil }) else { return }
            }
            return
        }
        let readsLemmas = reading.contains(.lemmas)
        forEachLine(of: tokens, in: text) { token, printed, tag, lexicalClass in
            let lemma = readsLemmas ? lemmatizer.lemma(of: printed, as: lexicalClass) : nil
            return body(token.range, lemma, { lexicalClass })
        }
    }

    /// Every word of `text`, tagged: its range, tag, class and lemma.
    public func tagged(_ text: String) -> [TaggedWord] {
        let tokens = WordSplitter.tokens(in: text)
        var words: [TaggedWord] = []
        words.reserveCapacity(tokens.count)
        forEachLine(of: tokens, in: text) { token, printed, tag, lexicalClass in
            words.append(TaggedWord(range: token.range, tag: model.tags[Int(tag)], lexicalClass: lexicalClass,
                                    lemma: lemmatizer.lemma(of: printed, as: lexicalClass)))
            return true
        }
        return words
    }

    /// Calls `body` with each word of `text`, in order, a name of several words given as one, without punctuation,
    /// whitespace or symbols, with its name type, or `nil` for a word that is no name, as WordCloudKit's
    /// `WordCloudTagger.enumerateNames(in:using:)` asks. A name runs from its first word's start to its last word's
    /// end, the punctuation and symbols between them included ("Johnson & Johnson"); a punctuation mark or symbol
    /// the names model tags at a name's edge is left out of it. A person's name right after one of
    /// ``personalTitles`` begins at the title ("Mr. Rusk"), as NaturalLanguage joins them, where the names model,
    /// trained on text that leaves titles out of names, does not. Without a names model, every word is given with
    /// no type. `body` returns `false` to stop the walk.
    public func enumerateNames(in text: String,
                               using body: (_ range: Range<String.Index>, _ type: NameType?) -> Bool) {
        let tokens = WordSplitter.tokens(in: text)
        guard let names else {
            for token in tokens where token.kind == .word {
                guard body(token.range, nil) else { return }
            }
            return
        }
        var lineStart = 0
        while lineStart < tokens.count {
            var lineEnd = lineStart + 1
            while lineEnd < tokens.count, !tokens[lineEnd].startsLine { lineEnd += 1 }
            let line = Array(tokens[lineStart..<lineEnd])
            let printed = line.map { Substring(text.unicodeScalars[$0.range]) }
            let classTags = model.tag(line: printed).map { model.tags[Int($0)] }
            let tags = names.tag(line: printed, classTags: classTags)
            var index = 0
            for name in names.names(in: tags) {
                var first = name.tokens.lowerBound
                if name.type == .person, first > index, Self.personalTitles.contains(printed[first - 1]) { first -= 1 }
                for token in line[index..<first] where token.kind == .word {
                    guard body(token.range, nil) else { return }
                }
                index = name.tokens.upperBound
                let words = line[first..<name.tokens.upperBound].filter { $0.kind == .word }
                guard let first = words.first, let last = words.last else { continue }
                guard body(first.range.lowerBound..<last.range.upperBound, name.type) else { return }
            }
            for token in line[index...] where token.kind == .word {
                guard body(token.range, nil) else { return }
            }
            lineStart = lineEnd
        }
    }

    /// The titles NaturalLanguage joins to the person's name after them, as its walk of the fixture volumes on macOS
    /// 27.2.1 measured it (DEVLOG's Session 34f): of the names it read as people's right after "Mr.", it began 599 at
    /// the title and 83 after it, all 12 after "Mrs." and 41 of 43 after "Dr.", and "Ms." is taken with them; any other
    /// title it most often leaves apart ("President" 169 times of 169, "King" 115 of 116, "Ambassador" 82 of 96).
    static let personalTitles: Set<Substring> = ["Mr.", "Mrs.", "Ms.", "Dr."]

    /// The names in `text`, in order: each one's range and type.
    public func names(in text: String) -> [(range: Range<String.Index>, type: NameType)] {
        var found: [(range: Range<String.Index>, type: NameType)] = []
        enumerateNames(in: text) { range, type in
            if let type { found.append((range, type)) }
            return true
        }
        return found
    }

    /// Tags each line of `tokens` and calls `body` with each word, its printed form, its tag and its class,
    /// until `body` returns `false`.
    func forEachLine(of tokens: [LanguageToken], in text: String,
                     _ body: (_ token: LanguageToken, _ printed: Substring, _ tag: UInt8, _ lexicalClass: LexicalClass) -> Bool) {
        var lineStart = 0
        while lineStart < tokens.count {
            var lineEnd = lineStart + 1
            while lineEnd < tokens.count, !tokens[lineEnd].startsLine { lineEnd += 1 }
            let line = tokens[lineStart..<lineEnd]
            // Each token's own scalars, from the scalar view, which rounds no index to a grapheme cluster's boundary.
            let printed = line.map { Substring(text.unicodeScalars[$0.range]) }
            let tags = model.tag(line: printed)
            for (offset, token) in line.enumerated() where token.kind == .word {
                guard body(token, printed[offset], tags[offset], lexicalClass(at: offset, tags: tags, printed: printed)) else { return }
            }
            lineStart = lineEnd
        }
    }

    /// The class of the word at `index` of a line: the model's (`PerceptronModel.lexicalClass(at:tags:tokens:)`),
    /// but for a proper noun's tag (`NNP`, `NNPS`) on a word WordNet lists as an adjective and followed by a
    /// common noun in lowercase, which is an adjective, as NaturalLanguage reads "Libyan government" and
    /// "Soviet relations", while "Soviet Union" stays a noun.
    func lexicalClass(at index: Int, tags: [UInt8], printed: [Substring]) -> LexicalClass {
        let lexicalClass = model.lexicalClass(at: index, tags: tags, tokens: printed)
        guard lexicalClass == .noun, ["NNP", "NNPS"].contains(model.tags[Int(tags[index])]), index + 1 < tags.count,
              ["NN", "NNS"].contains(model.tags[Int(tags[index + 1])]),
              printed[index + 1].unicodeScalars.first?.properties.isLowercase == true,
              lemmatizer.lists[.adjective]?.lemmas.contains(printed[index].lowercased()) == true else { return lexicalClass }
        return .adjective
    }
}
