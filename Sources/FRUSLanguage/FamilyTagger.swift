// The web's tagger as WordCloudKit's tokenizers read a host's tagger (PLAN's S29d): the adapter S29c's
// `LanguageTagger.swift` sketched, to S29a's `WordCloudTagger` (FRUS-Explorer#1979, in the pin since S26b's
// move). Through it the kit's own tokenizers count with the web's words, lemmas and classes, by the kit's
// rules, so that the app's generator, `CloudVectorsRunner.run(tagger:cloudLenses:environment:)`, counts the
// family's clouds and references with it, and the server's live counts are to (S29e). Since S34f its name walk is
// the tagger's, so the kit's People, Places and Organizations lenses count the names the web's names model finds.

import Foundation
import WordCloudKit

/// The web's tagger, ``LanguageTagger``, as WordCloudKit reads a host's tagger: its identity, its health, and
/// its walk by word.
///
/// The identity is the family's (``LanguageIdentity/wordCloudIdentity``), so every file counted with it names
/// the family, and a reference of another identity refuses a scope it counted. The health says what
/// ``LanguageTagger`` says: lemmas and lexical classes, and names when it has a names model. The word walk is
/// ``LanguageTagger/enumerateWords(in:reading:using:)``, its reading and its classes mapped case for case; the
/// name walk is ``LanguageTagger/enumerateNames(in:using:)``, its types mapped case for case.
///
/// Version history:
///   1.0 — 2026-11-24 (FRUS Explorer Light, S29d): initial implementation
///   1.1 — 2026-12-14 (FRUS Explorer Light, S34f): the name walk is the tagger's
public struct FRUSWordCloudTagger: WordCloudTagger, Sendable {
    /// The tagger it walks.
    public let tagger: LanguageTagger

    /// The web's tagger over this module's model and lists, or another for a test.
    public init(_ tagger: LanguageTagger = .shared) {
        self.tagger = tagger
    }

    /// The family's identity.
    public var identity: WordCloudTokenizerIdentity { tagger.identity.wordCloudIdentity }

    /// What the tagger can do, in the kit's three flags.
    public var health: NaturalLanguageHealth {
        NaturalLanguageHealth(lemmatizes: tagger.lemmatizes, classifiesWords: tagger.classifiesWords,
                              recognizesNames: tagger.recognizesNames)
    }

    /// The tagger's word walk, under the reading the kit asks for, each word's class in the lenses' four. The tagger
    /// classes a line's words as it tags the line, so a word's class is read as the word is given, which costs nothing.
    public func enumerateWords(in text: String, reading: WordCloudTagReading,
                               using body: (_ range: Range<String.Index>, _ lemma: String?,
                                            _ lexicalClass: () -> WordCloudLexicalClass?) -> Bool) {
        tagger.enumerateWords(in: text, reading: LanguageReading(reading)) { range, lemma, lexicalClass in
            let lensClass = lexicalClass().map { WordCloudLexicalClass($0.lensClass) }
            return body(range, lemma) { lensClass }
        }
    }

    /// The tagger's name walk: each word of `text`, a name of several words given as one, with its name type.
    public func enumerateNames(in text: String,
                               using body: (_ range: Range<String.Index>, _ nameType: WordCloudNameType?) -> Bool) {
        tagger.enumerateNames(in: text) { range, type in body(range, type.map(WordCloudNameType.init)) }
    }
}

extension LanguageIdentity {
    /// The family's identity as WordCloudKit's files record a tokenizer: its name and its version.
    public var wordCloudIdentity: WordCloudTokenizerIdentity {
        WordCloudTokenizerIdentity(name: name, version: version)
    }
}

extension LanguageReading {
    /// The reading a kit's walk asks for, bit by bit by name, so that a reading the kit adds is not read as one
    /// of these.
    public init(_ reading: WordCloudTagReading) {
        self = []
        if reading.contains(.lemmas) { insert(.lemmas) }
        if reading.contains(.lexicalClasses) { insert(.lexicalClasses) }
    }
}

extension WordCloudNameType {
    /// The kit's type for a name type of the tagger's.
    public init(_ type: NameType) {
        switch type {
        case .person: self = .person
        case .place: self = .place
        case .organization: self = .organization
        }
    }
}

extension WordCloudLexicalClass {
    /// The kit's class for a lens class of the tagger's.
    public init(_ lensClass: LexicalClass.LensClass) {
        switch lensClass {
        case .noun: self = .noun
        case .verb: self = .verb
        case .adjective: self = .adjective
        case .other: self = .other
        }
    }
}
