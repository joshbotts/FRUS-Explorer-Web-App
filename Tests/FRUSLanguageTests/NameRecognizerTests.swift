// The names model (S34f): its tags and the rule that an inside tag follows only its own type, the names a line's
// tags give, training on a small text of the suite's own, determinism, its list of names and its matches, its file,
// and the tagger's name walk over the model, a name of several words given as one with its type, every other word
// with none.

@testable import FRUSLanguage
import Testing

@Suite struct NameRecognizerTests {
    /// A small text whose names are tagged: each word, and its tag's name.
    static let sentences: [[(String, String)]] = [
        [("Rusk", "B-PER"), ("met", "O"), ("Dobrynin", "B-PER"), ("in", "O"), ("Moscow", "B-LOC"), (".", "O")],
        [("Secretary", "O"), ("Dean", "B-PER"), ("Rusk", "I-PER"), ("flew", "O"), ("to", "O"), ("Paris", "B-LOC"), (".", "O")],
        [("The", "O"), ("United", "B-ORG"), ("Nations", "I-ORG"), ("met", "O"), ("in", "O"), ("New", "B-LOC"), ("York", "I-LOC"), (".", "O")],
        [("Khrushchev", "B-PER"), ("wrote", "O"), ("to", "O"), ("Kennedy", "B-PER"), ("from", "O"), ("Moscow", "B-LOC"), (".", "O")],
        [("The", "O"), ("Department", "B-ORG"), ("of", "I-ORG"), ("State", "I-ORG"), ("cabled", "O"), ("Paris", "B-LOC"), (".", "O")],
        [("Kennedy", "B-PER"), ("visited", "O"), ("Berlin", "B-LOC"), ("in", "O"), ("June", "O"), (".", "O")],
        [("The", "O"), ("ambassador", "O"), ("met", "O"), ("Gromyko", "B-PER"), ("in", "O"), ("Geneva", "B-LOC"), (".", "O")],
        [("NATO", "B-ORG"), ("ministers", "O"), ("met", "O"), ("in", "O"), ("Paris", "B-LOC"), (".", "O")],
        // A title is outside the name, as MASC tags it.
        [("Mr.", "O"), ("Gromyko", "B-PER"), ("flew", "O"), ("to", "O"), ("Geneva", "B-LOC"), (".", "O")],
    ]

    /// The class tags the shared tagger gives each sentence, as the trainer reads them.
    static var lines: [NameTrainingLine] {
        let model = LanguageTagger.shared.model
        let places = Dictionary(uniqueKeysWithValues: NameTag.all.enumerated().map { ($0.element.name, UInt8($0.offset)) })
        return sentences.map { sentence in
            let tokens = sentence.map { Substring($0.0) }
            return NameTrainingLine(tokens: tokens, classTags: model.tag(line: tokens).map { model.tags[Int($0)] },
                                    tags: sentence.map { places[$0.1]! })
        }
    }

    static func trained(seed: UInt64 = 3, passes: Int = 10, lexicon: NameLexicon = .empty) -> NamesModel {
        var trainer = NamesTrainer(lexicon: lexicon)
        trainer.train(lines, passes: passes, seed: seed)
        return trainer.model()
    }

    @Test func theTagsAndTheirRule() {
        #expect(NameTag.all.map(\.name) == ["O", "B-PER", "I-PER", "B-LOC", "I-LOC", "B-ORG", "I-ORG"])
        #expect(NameTag.all.allSatisfy { NameTag(name: $0.name) == $0 } && NameTag(name: "B-MISC") == nil)
        #expect(NameTag.inside(.person).mayFollow(.begin(.person)) && NameTag.inside(.person).mayFollow(.inside(.person)))
        #expect(!NameTag.inside(.person).mayFollow(.outside) && !NameTag.inside(.person).mayFollow(.begin(.place)))
        #expect(NameTag.begin(.place).mayFollow(.begin(.place)) && NameTag.outside.mayFollow(.inside(.organization)))
        #expect(NameTag.inside(.organization).type == .organization && NameTag.outside.type == nil)
    }

    @Test func aLinesTagsGiveItsNames() throws {
        let model = Self.trained()
        let places = Dictionary(uniqueKeysWithValues: NameTag.all.enumerated().map { ($0.element.name, UInt8($0.offset)) })
        let tags = ["B-PER", "I-PER", "O", "B-LOC", "B-LOC", "I-LOC", "B-ORG"].map { places[$0]! }
        let names = model.names(in: tags)
        #expect(names.map(\.tokens) == [0..<2, 3..<4, 4..<6, 6..<7])
        #expect(names.map(\.type) == [.person, .place, .place, .organization])
    }

    @Test func itLearnsItsText() {
        let model = Self.trained()
        for line in Self.lines {
            #expect(model.tag(line: line.tokens, classTags: line.classTags) == line.tags, "\(line.tokens.joined(separator: " "))")
        }
    }

    @Test func anInsideTagNeverFollowsAnotherType() {
        // Whatever the scores, the best tag after B-PER is never I-LOC or I-ORG, and after O never an inside tag.
        let allowed = NameTag.all.map { previous in NameTag.all.map { $0.mayFollow(previous) } }
        let insideLOC = UInt8(NameTag.all.firstIndex(of: .inside(.place))!)
        var scores = [Int64](repeating: 0, count: NameTag.all.count)
        scores[Int(insideLOC)] = 100
        let afterPerson = NamesModel.best(scores, after: UInt8(NameTag.all.firstIndex(of: .begin(.person))!), allowed: allowed)
        #expect(afterPerson == 0, "O, the first of the ties")
        let afterPlace = NamesModel.best(scores, after: UInt8(NameTag.all.firstIndex(of: .begin(.place))!), allowed: allowed)
        #expect(afterPlace == insideLOC)
    }

    @Test func theSameTextAndSeedMakeTheSameModel() {
        #expect(Self.trained(seed: 9).encoded() == Self.trained(seed: 9).encoded())
    }

    /// A list of names: each held by its tokens, lowercased; a name given twice has both types; and over a line, the
    /// longest name from a token that begins with a capital, its first token marked apart from the rest.
    static let lexicon = NameLexicon([("Soviet Union", [.place]), ("Soviet", [.place]), ("Washington", [.person]),
                                      ("Washington", [.place]), ("United Nations", [.organization]), ("U.S.", [.place]),
                                      ("Guinea-Bissau", [.place]), ("", [.person]), ("Nowhere", [])])

    @Test func aListMatchesTheLongestNameFromACapital() {
        #expect(Self.lexicon.names == ["soviet union": 2, "soviet": 2, "washington": 3, "united nations": 4, "u.s.": 2,
                                       "guinea - bissau": 2])
        #expect(Self.lexicon.longest == 3)
        let tokens: [Substring] = ["The", "Soviet", "Union", "and", "the", "U.S.", "met", "in", "WASHINGTON", "and", "soviet",
                                   "Guinea", "-", "Bissau", "Soviet", "."]
        // A name's first token is marked 8 and the rest 16, each with its types' bits: a place 2, a person and a place 3.
        let place: UInt64 = 8 | 2, placeGoesOn: UInt64 = 16 | 2, both: UInt64 = 8 | 3
        let expected: [UInt64] = [0, place, placeGoesOn, 0, 0, place, 0, 0, both, 0, 0, place, placeGoesOn, placeGoesOn, place, 0]
        #expect(Self.lexicon.matches(tokens) == expected, "the lowercase soviet matches nothing")
        #expect(NameLexicon.empty.matches(tokens) == Array(repeating: 0, count: tokens.count))
        #expect(NameType.allCases.map(\.bit) == [1, 2, 4])
    }

    @Test func aListHoldsANameAsTextSplitsItBeforeEitherWord() {
        // The splitter keeps U.N.'s last period before a lowercase word and takes it as a sentence's end before a
        // capital, so the list holds both keys; U.S. keeps its period before either, and has one.
        #expect(NameLexicon.keys("U.N.") == ["u.n.", "u.n ."] && NameLexicon.keys("U.S.") == ["u.s."])
        let list = NameLexicon([("U.N.", [.organization])])
        #expect(list.names == ["u.n.": 4, "u.n .": 4])
        let organization: UInt64 = 8 | 4, goesOn: UInt64 = 16 | 4
        let texts: [(String, [UInt64])] = [("the U.N. said so", [0, organization, 0, 0]),
                                           ("the U.N. Security Council", [0, organization, goesOn, 0, 0])]
        for (text, expected) in texts {
            let tokens = WordSplitter.tokens(in: text).map { Substring(text.unicodeScalars[$0.range]) }
            #expect(list.matches(tokens) == expected, "\(text): \(tokens)")
        }
    }

    @Test func aListIsReadBesideTheWords() {
        let tokens: [Substring] = ["Rusk", "met", "Dobrynin", "in", "Washington", "."]
        let model = LanguageTagger.shared.model
        let classTags = model.tag(line: tokens).map { model.tags[Int($0)] }
        let listed = NameLineFeatures(tokens, classTags: classTags, lexicon: Self.lexicon)
        let unlisted = NameLineFeatures(tokens, classTags: classTags, lexicon: .empty)
        let washington: UInt64 = 8 | 3
        let expected: [UInt64] = [0, 0, 0, 0, 0, washington, 0, 0]
        #expect(listed.listed == expected)
        var withList = [UInt32](repeating: 0, count: NameLineFeatures.keyCount), withoutList = withList
        // The listed word's own keys differ, and only the four that read the list.
        listed.keys(at: 4, previous: 0, beforeThat: 0, into: &withList)
        unlisted.keys(at: 4, previous: 0, beforeThat: 0, into: &withoutList)
        #expect(withList[..<24] == withoutList[..<24] && withList[24] != withoutList[24] && withList[27] != withoutList[27])
        // The word before it reads it as its next word's.
        listed.keys(at: 3, previous: 0, beforeThat: 0, into: &withList)
        unlisted.keys(at: 3, previous: 0, beforeThat: 0, into: &withoutList)
        #expect(withList[26] != withoutList[26] && withList[..<26] == withoutList[..<26])
        // A model trained with the list carries it.
        #expect(Self.trained(lexicon: Self.lexicon).lexicon == Self.lexicon && Self.trained().lexicon == .empty)
    }

    @Test func theFileReadsBackAndRefusesAnotherKind() throws {
        for model in [Self.trained(), Self.trained(lexicon: Self.lexicon)] {
            let bytes = model.encoded()
            let read = try NamesModel(decoding: bytes)
            #expect(read == model && read.encoded() == bytes)
            #expect(bytes.starts(with: Array("FRUSNMS".utf8) + [1]))
        }
        // A weights' file alone reads as a model with an empty list.
        let weights = Self.trained().weights
        #expect(try NamesModel(decoding: weights.encoded()) == Self.trained())
        // A file cut short, or with bytes after the list, is refused.
        let bytes = Self.trained(lexicon: Self.lexicon).encoded()
        #expect(throws: PerceptronModelError.self) { try NamesModel(decoding: Array(bytes.dropLast())) }
        #expect(throws: PerceptronModelError.self) { try NamesModel(decoding: bytes + [0]) }
        // A list's names come sorted, each with a word and a type: one out of order or twice, empty, or with no type or
        // a bit no type has, is refused.
        let weightsFile = weights.encoded()
        func file(_ names: [(String, UInt8)]) -> [UInt8] {
            var out = ByteWriter()
            out.bytes(NamesModel.magic)
            out.varint(UInt64(weightsFile.count))
            out.bytes(weightsFile)
            out.varint(UInt64(names.count))
            for (key, bits) in names {
                out.string(key)
                out.byte(bits)
            }
            return out.data
        }
        #expect(try NamesModel(decoding: file([("soviet", 2), ("washington", 3)])).lexicon.names == ["soviet": 2, "washington": 3])
        for refused in [[("washington", 3), ("soviet", 2)], [("soviet", 2), ("soviet", 2)], [("", 2)], [("soviet", 0)],
                        [("soviet", 8)]] as [[(String, UInt8)]] {
            #expect(throws: PerceptronModelError.self, "\(refused)") { try NamesModel(decoding: file(refused)) }
        }
        // The class tagger's model is no names model: its tags are no name's.
        #expect(throws: PerceptronModelError.self) { try NamesModel(weights: LanguageTagger.shared.model) }
    }

    @Test func theTaggersWalkGivesANameWholeWithItsType() throws {
        let shared = LanguageTagger.shared
        let names = Self.trained()
        let tagger = LanguageTagger(model: shared.model, lemmatizer: shared.lemmatizer,
                                    identity: LanguageIdentity(name: "FRUSLanguage", rulesVersion: 1, modelSHA256: shared.identity.modelSHA256,
                                                               listsSHA256: shared.identity.listsSHA256,
                                                               namesSHA256: LanguageTagger.sha256(names.encoded())),
                                    names: names)
        #expect(tagger.recognizesNames)
        let text = "Secretary Dean Rusk flew to Paris. The United Nations met in New York."
        var walk: [String] = []
        tagger.enumerateNames(in: text) { range, type in
            walk.append("\(text[range])\(type.map { "/\($0.rawValue)" } ?? "")")
            return true
        }
        #expect(walk == ["Secretary", "Dean Rusk/person", "flew", "to", "Paris/place", "The", "United Nations/organization",
                         "met", "in", "New York/place"])
        #expect(tagger.names(in: text).map { "\(text[$0.range])" } == ["Dean Rusk", "Paris", "United Nations", "New York"])
        // Every word the plain walk gives, the name walk gives, inside a name or by itself.
        var words: [String] = []
        tagger.enumerateWords(in: text, reading: []) { range, _, _ in words.append(String(text[range])); return true }
        #expect(walk.map { $0.split(separator: "/")[0] }.joined(separator: " ") == words.joined(separator: " "))
        // It stops when told.
        var count = 0
        tagger.enumerateNames(in: text) { _, _ in count += 1; return count < 3 }
        #expect(count == 3)
    }

    @Test func aPersonsNameAfterMrBeginsAtTheTitle() {
        let shared = LanguageTagger.shared
        let tagger = LanguageTagger(model: shared.model, lemmatizer: shared.lemmatizer, identity: shared.identity, names: Self.trained())
        // The model tags the title outside the name, as it learned; the walk gives the person with the title, once.
        let text = "Mr. Gromyko flew to Geneva."
        var walk: [String] = []
        tagger.enumerateNames(in: text) { range, type in
            walk.append("\(text[range])\(type.map { "/\($0.rawValue)" } ?? "")")
            return true
        }
        #expect(walk == ["Mr. Gromyko/person", "flew", "to", "Geneva/place"])
        #expect(LanguageTagger.personalTitles == ["Mr.", "Mrs.", "Ms.", "Dr."])
    }

    @Test func withoutANamesModelEveryWordHasNoType() {
        let shared = LanguageTagger.shared
        let plain = LanguageTagger(model: shared.model, lemmatizer: shared.lemmatizer,
                                   identity: LanguageIdentity(name: "FRUSLanguage", rulesVersion: 1, modelSHA256: shared.identity.modelSHA256,
                                                              listsSHA256: shared.identity.listsSHA256))
        #expect(!plain.recognizesNames && plain.identity.namesSHA256 == nil)
        #expect(plain.identity.version == "1+\(shared.identity.modelSHA256.prefix(8)).\(shared.identity.listsSHA256.prefix(8))")
        let text = "Rusk met Dobrynin in Moscow."
        var walk: [String] = []
        plain.enumerateNames(in: text) { range, type in
            #expect(type == nil)
            walk.append(String(text[range]))
            return true
        }
        #expect(walk == ["Rusk", "met", "Dobrynin", "in", "Moscow"])
    }
}
