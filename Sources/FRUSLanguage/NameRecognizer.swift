// The names model (PLAN's S34f): which of a line's tokens name a person, a place or an organization. It is an
// averaged perceptron over the splitter's tokens, as the lexical-class tagger is, that tags each token as outside
// a name, as the beginning of one or as inside one (the BIO tags), from the token, its shape, its neighbours, the
// lexical-class tagger's tags, the names of a list it carries (`NameLexicon`) that the tokens spell, and the tags it
// gave the two tokens before it. An inside tag follows only a tag of its own type, so a name is a run of one
// beginning and its insides. Its weights are kept, written and trained as the class tagger's are
// (`PerceptronModel`, `PerceptronTrainer`), in integers, so that it too tags the same on every architecture, and
// the same text, list and settings train the same model.

/// A name's type, as WordCloudKit's `WordCloudNameType` has them.
public enum NameType: String, Sendable, Hashable, CaseIterable, Codable {
    case person
    case place
    case organization

    /// The type as a tag writes it: PER, LOC or ORG.
    public var code: String {
        switch self {
        case .person: "PER"
        case .place: "LOC"
        case .organization: "ORG"
        }
    }

    /// The type's bit in a list's types (``NameLexicon``): 1, 2 or 4.
    public var bit: UInt8 {
        switch self {
        case .person: 1
        case .place: 2
        case .organization: 4
        }
    }
}

/// A list of names, each with its types, which the names model reads beside a line's tokens: whether a token begins
/// or continues a name the list holds, and that name's types.
///
/// A name is held by its keys: its tokens as ``WordSplitter`` splits it in running text, before a lowercase word and
/// before a capital, with the typewriter's punctuation, lowercased, joined by spaces ("u.s.", "guinea - bissau", and
/// "u.n." with "u.n ."; ``keys(_:)``). Over a line, at a token that begins with an uppercase letter, the longest name
/// of the list that the tokens from there spell is taken, and the matching goes on after it; any other token begins
/// none.
///
/// Version history:
///   1.0 — 2026-12-14 (FRUS Explorer Light, S34f): initial implementation
public struct NameLexicon: Sendable, Equatable {
    /// Each name's key and its types' bits (``NameType/bit``).
    public let names: [String: UInt8]
    /// The most tokens a name holds.
    let longest: Int

    /// A list of no names, which matches nothing.
    public static let empty = NameLexicon(keys: [:])

    /// A list of names by their keys.
    init(keys: [String: UInt8]) {
        names = keys
        longest = keys.keys.map { $0.split(separator: " ").count }.max() ?? 0
    }

    /// A list of `entries`, each a name as printed and its types, held by each of its keys (``keys(_:)``); a name given
    /// twice has the types of both, and one with no word, or no type, is left out.
    public init(_ entries: [(name: String, types: Set<NameType>)]) {
        var keys: [String: UInt8] = [:]
        for entry in entries {
            let bits = entry.types.reduce(UInt8(0)) { $0 | $1.bit }
            guard bits != 0 else { continue }
            for key in Self.keys(entry.name) where !key.isEmpty { keys[key, default: 0] |= bits }
        }
        self.init(keys: keys)
    }

    /// A name's keys: its tokens, with the typewriter's punctuation, lowercased, joined by spaces, as running text holds
    /// the name before a lowercase word and before a capital. The two differ where the splitter takes the name's last
    /// period as a sentence's end before a capital (``WordSplitter/initialismsEndingSentences``: "U.N." before "said",
    /// "U.N" and "." before "Security"); a name whose last period stays in its word before either ("U.S.") has one key.
    static func keys(_ name: String) -> Set<String> {
        Set(["x", "X"].map { next in
            let text = name + " " + next
            return WordSplitter.tokens(in: text).dropLast().map { Self.form(Substring(text.unicodeScalars[$0.range])) }
                .joined(separator: " ")
        })
    }

    /// A token as a key holds it.
    static func form(_ token: Substring) -> String { LineFeatures.typewriter(token).lowercased() }

    /// Each token's match, by place: 0, or the types' bits of the list's name it is part of, with 8 added for the
    /// name's first token and 16 for any other.
    func matches(_ tokens: [Substring]) -> [UInt64] {
        var found = [UInt64](repeating: 0, count: tokens.count)
        guard longest > 0 else { return found }
        var index = 0
        while index < tokens.count {
            guard tokens[index].unicodeScalars.first?.properties.isUppercase == true else { index += 1; continue }
            var matched = 0, bits: UInt8 = 0
            var key = ""
            for length in 1...min(longest, tokens.count - index) {
                key += (length == 1 ? "" : " ") + Self.form(tokens[index + length - 1])
                if let types = names[key] { matched = length; bits = types }
            }
            guard matched > 0 else { index += 1; continue }
            found[index] = 8 | UInt64(bits)
            for inside in (index + 1)..<(index + matched) { found[inside] = 16 | UInt64(bits) }
            index += matched
        }
        return found
    }
}

/// What a token's tag says of names: that it is outside one, begins one or is inside one, of a type.
public enum NameTag: Sendable, Hashable {
    case outside
    case begin(NameType)
    case inside(NameType)

    /// The tags, in the order a model holds them: `O`, then each type's `B-` and `I-`.
    public static let all: [NameTag] = [.outside] + NameType.allCases.flatMap { [NameTag.begin($0), .inside($0)] }

    /// The tag's name: `O`, `B-PER`, `I-PER` and so on.
    public var name: String {
        switch self {
        case .outside: "O"
        case .begin(let type): "B-" + type.code
        case .inside(let type): "I-" + type.code
        }
    }

    /// The tag a name names.
    public init?(name: String) {
        guard let tag = Self.all.first(where: { $0.name == name }) else { return nil }
        self = tag
    }

    /// The type of the name the token is part of, or `nil` outside one.
    public var type: NameType? {
        switch self {
        case .outside: nil
        case .begin(let type), .inside(let type): type
        }
    }

    /// Whether this tag may follow `previous`: an inside tag only after a tag of its own type.
    public func mayFollow(_ previous: NameTag) -> Bool {
        guard case .inside(let type) = self else { return true }
        return previous.type == type
    }
}

/// The names model: a perceptron's weights over the BIO tags, the list of names its features read, and the rules
/// that read them.
///
/// ## The file
/// The magic `FRUSNMS` and the format's version, `1`; the weights' file, as `PerceptronModel` writes one, after its
/// length as a LEB128 varint, its tags the BIO tags (``NameTag/all``), each given the class `OtherWord`, which nothing
/// reads, and no tag dictionary; and the list (``NameLexicon``): its count, then each name's key, as a length and
/// UTF-8, in order, and its types' bits. A file that is the weights' alone is read with an empty list.
///
/// Version history:
///   1.0 — 2026-12-14 (FRUS Explorer Light, S34f): initial implementation
public struct NamesModel: Sendable, Equatable {
    /// The weights.
    public let weights: PerceptronModel
    /// The names the features read.
    public let lexicon: NameLexicon
    /// Each tag's meaning, by place.
    let nameTags: [NameTag]
    /// Whether each place may follow each other: `allowed[previous][next]`.
    let allowed: [[Bool]]
    /// The place of `O`.
    let outside: UInt8

    /// The file's first bytes.
    static let magic: [UInt8] = Array("FRUSNMS".utf8) + [1]

    /// A names model over weights whose tags are all BIO tags, `O` among them, and which hold no tag dictionary, with
    /// the list of names they were trained to read.
    /// - Throws: `PerceptronModelError` for weights of another kind.
    public init(weights: PerceptronModel, lexicon: NameLexicon = .empty) throws {
        let tags = try weights.tags.map { name -> NameTag in
            guard let tag = NameTag(name: name) else { throw PerceptronModelError("\(name) is not a name's tag") }
            return tag
        }
        guard let outside = tags.firstIndex(of: .outside) else { throw PerceptronModelError("a names model with no O") }
        guard weights.dictionaryCount == 0 else { throw PerceptronModelError("a names model with a tag dictionary") }
        self.weights = weights
        self.lexicon = lexicon
        self.nameTags = tags
        self.outside = UInt8(outside)
        allowed = tags.map { previous in tags.map { $0.mayFollow(previous) } }
    }

    /// Reads a names model's file, or a weights' file alone, with an empty list.
    /// - Throws: `PerceptronModelError` for a file that is neither, or is cut short.
    public init(decoding bytes: [UInt8]) throws {
        guard bytes.starts(with: Self.magic) else {
            try self.init(weights: PerceptronModel(decoding: bytes))
            return
        }
        var input = ByteReader(bytes)
        _ = try input.bytes(Self.magic.count)
        let length = try input.count(limit: bytes.count)
        let weights = try PerceptronModel(decoding: try input.bytes(length))
        let count = try input.count(limit: bytes.count)
        var keys: [String: UInt8] = [:]
        var last: String?
        for _ in 0..<count {
            let key = try input.string()
            let bits = try input.byte()
            guard last.map({ $0 < key }) ?? true, !key.isEmpty, (1...7).contains(bits) else {
                throw PerceptronModelError("a list's name out of order, empty or with no type")
            }
            keys[key] = bits
            last = key
        }
        guard input.atEnd else { throw PerceptronModelError("bytes after the list") }
        try self.init(weights: weights, lexicon: NameLexicon(keys: keys))
    }

    /// The model's file, as the type's documentation lays it out.
    public func encoded() -> [UInt8] {
        var out = ByteWriter()
        out.bytes(Self.magic)
        let file = weights.encoded()
        out.varint(UInt64(file.count))
        out.bytes(file)
        out.varint(UInt64(lexicon.names.count))
        for key in lexicon.names.keys.sorted() {
            out.string(key)
            out.byte(lexicon.names[key]!)
        }
        return out.data
    }

    /// The tag at a place.
    public func tag(at place: UInt8) -> NameTag { nameTags[Int(place)] }

    /// The tags of a line's tokens, in order, each the highest scored of those that may follow the tag before it, a
    /// tie going to the tag that comes first.
    /// - Parameters:
    ///   - tokens: The line's tokens as printed, punctuation among them.
    ///   - classTags: The lexical-class tagger's tag for each token, by name.
    /// - Returns: Each token's tag's place.
    public func tag(line tokens: [Substring], classTags: [String]) -> [UInt8] {
        let features = NameLineFeatures(tokens, classTags: classTags, lexicon: lexicon)
        var tags = [UInt8](repeating: outside, count: tokens.count)
        var keys = [UInt32](repeating: 0, count: NameLineFeatures.keyCount)
        var scores = [Int64](repeating: 0, count: nameTags.count)
        var previous = outside, beforeThat = outside
        for index in tokens.indices {
            features.keys(at: index, previous: index == 0 ? NameLineFeatures.startTag : UInt64(previous),
                          beforeThat: index < 2 ? NameLineFeatures.start2Tag : UInt64(beforeThat), into: &keys)
            weights.score(keys, into: &scores)
            let tag = Self.best(scores, after: previous, allowed: allowed)
            tags[index] = tag
            beforeThat = previous
            previous = tag
        }
        return tags
    }

    /// The highest of `scores` among the places that may follow `previous`, a tie going to the place that comes
    /// first. `O` may follow anything, so there is always one.
    @inline(__always)
    static func best(_ scores: [Int64], after previous: UInt8, allowed: [[Bool]]) -> UInt8 {
        let row = allowed[Int(previous)]
        var best = -1
        for t in scores.indices where row[t] && (best < 0 || scores[t] > scores[best]) { best = t }
        return UInt8(best)
    }

    /// The names a line's tags give, by their tokens' places: each run of a beginning and the insides of its type
    /// that follow it.
    public func names(in tags: [UInt8]) -> [(tokens: Range<Int>, type: NameType)] {
        var names: [(tokens: Range<Int>, type: NameType)] = []
        var index = 0
        while index < tags.count {
            guard case .begin(let type) = nameTags[Int(tags[index])] else { index += 1; continue }
            var end = index + 1
            while end < tags.count, nameTags[Int(tags[end])] == .inside(type) { end += 1 }
            names.append((index..<end, type))
            index = end
        }
        return names
    }
}

/// The feature templates of the names model, by their number in the key, apart from the class tagger's.
enum NameTemplate: UInt64 {
    case bias = 101
    case word = 102
    case printed = 103
    case shape = 104
    case suffix = 105
    case prefix = 106
    case previousWord = 107
    case nextWord = 108
    case wordBeforeThat = 109
    case wordAfterThat = 110
    case previousShapeAndShape = 111
    case shapeAndNextShape = 112
    case classTag = 113
    case previousClassAndClass = 114
    case classAndNextClass = 115
    case previousName = 116
    case twoNames = 117
    case previousNameAndWord = 118
    case previousNameAndShape = 119
    case sentenceStartAndShape = 120
    case previousWordAndWord = 121
    case wordAndNextWord = 122
    case previousPrinted = 123
    case nextPrinted = 124
    case listed = 125
    case previousListed = 126
    case nextListed = 127
    case listedAndShape = 128
}

/// What the names model reads of each token of a line, computed once a line.
///
/// The word is read as the class tagger reads it (`LineFeatures`): with the typewriter's punctuation, normalised
/// (`!HYPHEN`, `!YEAR`, `!DIGITS` or lowercased), and as printed; with its shape, its last and first three scalars
/// lowercased, its neighbours two either side, the class tagger's tags of it and its neighbours, where it stands in
/// its sentence: first in its line or after a full stop, after an opening bracket or quotation mark, after a colon,
/// or elsewhere; and its match in the model's list of names, and its neighbours'.
struct NameLineFeatures {
    /// The normalised word's hash, with two padding values on each side.
    let words: [UInt64]
    /// The printed word's hash, with the padding.
    let printed: [UInt64]
    /// The shape's code, with the padding.
    let shapes: [UInt64]
    /// The class tagger's tag's hash, with the padding.
    let classes: [UInt64]
    /// The last three scalars' hash, lowercased.
    let suffixes: [UInt64]
    /// The first three scalars' hash, lowercased.
    let prefixes: [UInt64]
    /// Where the token stands in its sentence.
    let starts: [UInt64]
    /// The token's match in the list of names (``NameLexicon/matches(_:)``), with one padding value on each side.
    let listed: [UInt64]

    /// The tag values of the two positions before a line.
    static let startTag: UInt64 = 0xFFFF_0001, start2Tag: UInt64 = 0xFFFF_0002
    /// The padding's shapes and classes.
    static let startShape: UInt64 = 0xF1, start2Shape: UInt64 = 0xF2, endShape: UInt64 = 0xE1, end2Shape: UInt64 = 0xE2
    static let startClass = FeatureHash.fnv("-START-CLASS-"), start2Class = FeatureHash.fnv("-START2-CLASS-")
    static let endClass = FeatureHash.fnv("-END-CLASS-"), end2Class = FeatureHash.fnv("-END2-CLASS-")

    /// How many keys a token has.
    static let keyCount = 28

    init(_ tokens: [Substring], classTags: [String], lexicon: NameLexicon) {
        precondition(tokens.count == classTags.count, "a class tag for each token")
        let count = tokens.count
        var words: [UInt64] = [LineFeatures.start2, LineFeatures.start]
        var printed: [UInt64] = [LineFeatures.start2, LineFeatures.start]
        var shapes: [UInt64] = [Self.start2Shape, Self.startShape]
        var classes: [UInt64] = [Self.start2Class, Self.startClass]
        var suffixes: [UInt64] = [], prefixes: [UInt64] = [], starts: [UInt64] = []
        words.reserveCapacity(count + 4)
        printed.reserveCapacity(count + 4)
        shapes.reserveCapacity(count + 4)
        classes.reserveCapacity(count + 4)
        suffixes.reserveCapacity(count)
        prefixes.reserveCapacity(count)
        starts.reserveCapacity(count)
        var previousToken: Substring?
        for (printedToken, classTag) in zip(tokens, classTags) {
            let token = LineFeatures.typewriter(printedToken)
            let shape = Shape(token)
            words.append(FeatureHash.fnv(LineFeatures.normalise(token, shape: shape)))
            printed.append(FeatureHash.fnv(token))
            shapes.append(shape.code)
            classes.append(FeatureHash.fnv(classTag))
            let lowered = Substring(token.lowercased())
            suffixes.append(FeatureHash.fnv(LineFeatures.lastThree(lowered)))
            prefixes.append(FeatureHash.fnv(Self.firstThree(lowered)))
            starts.append(Self.start(after: previousToken))
            previousToken = token
        }
        words += [LineFeatures.end, LineFeatures.end2]
        printed += [LineFeatures.end, LineFeatures.end2]
        shapes += [Self.endShape, Self.end2Shape]
        classes += [Self.endClass, Self.end2Class]
        self.words = words
        self.printed = printed
        self.shapes = shapes
        self.classes = classes
        self.suffixes = suffixes
        self.prefixes = prefixes
        self.starts = starts
        listed = [0] + lexicon.matches(tokens) + [0]
    }

    /// The first three scalars of `text`, or all of it when it is shorter.
    static func firstThree(_ text: Substring) -> Substring {
        let scalars = text.unicodeScalars
        guard let end = scalars.index(scalars.startIndex, offsetBy: 3, limitedBy: scalars.endIndex) else { return text }
        return Substring(scalars[..<end])
    }

    /// Where a token stands, given the token before it (with the typewriter's punctuation): 1 first in its line or
    /// after a full stop, a question mark or an exclamation mark; 2 after an opening bracket or quotation mark; 3
    /// after a colon; 0 elsewhere.
    static func start(after previous: Substring?) -> UInt64 {
        guard let previous else { return 1 }
        switch previous {
        case ".", "!", "?": return 1
        case "(", "[", "{", "\"", "'", "``", "`": return 2
        case ":": return 3
        default: return 0
        }
    }

    /// The keys of the token at `index` of the line, given the name tags of the two tokens before it, written into
    /// `keys`, which holds ``keyCount``.
    func keys(at index: Int, previous: UInt64, beforeThat: UInt64, into keys: inout [UInt32]) {
        let i = index + 2
        keys[0] = FeatureHash.key(NameTemplate.bias.rawValue, 0)
        keys[1] = FeatureHash.key(NameTemplate.word.rawValue, words[i])
        keys[2] = FeatureHash.key(NameTemplate.printed.rawValue, printed[i])
        keys[3] = FeatureHash.key(NameTemplate.shape.rawValue, shapes[i])
        keys[4] = FeatureHash.key(NameTemplate.suffix.rawValue, suffixes[index])
        keys[5] = FeatureHash.key(NameTemplate.prefix.rawValue, prefixes[index])
        keys[6] = FeatureHash.key(NameTemplate.previousWord.rawValue, words[i - 1])
        keys[7] = FeatureHash.key(NameTemplate.nextWord.rawValue, words[i + 1])
        keys[8] = FeatureHash.key(NameTemplate.wordBeforeThat.rawValue, words[i - 2])
        keys[9] = FeatureHash.key(NameTemplate.wordAfterThat.rawValue, words[i + 2])
        keys[10] = FeatureHash.key(NameTemplate.previousShapeAndShape.rawValue, shapes[i - 1], shapes[i])
        keys[11] = FeatureHash.key(NameTemplate.shapeAndNextShape.rawValue, shapes[i], shapes[i + 1])
        keys[12] = FeatureHash.key(NameTemplate.classTag.rawValue, classes[i])
        keys[13] = FeatureHash.key(NameTemplate.previousClassAndClass.rawValue, classes[i - 1], classes[i])
        keys[14] = FeatureHash.key(NameTemplate.classAndNextClass.rawValue, classes[i], classes[i + 1])
        keys[15] = FeatureHash.key(NameTemplate.previousName.rawValue, previous)
        keys[16] = FeatureHash.key(NameTemplate.twoNames.rawValue, previous, beforeThat)
        keys[17] = FeatureHash.key(NameTemplate.previousNameAndWord.rawValue, previous, words[i])
        keys[18] = FeatureHash.key(NameTemplate.previousNameAndShape.rawValue, previous, shapes[i])
        keys[19] = FeatureHash.key(NameTemplate.sentenceStartAndShape.rawValue, starts[index], shapes[i])
        keys[20] = FeatureHash.key(NameTemplate.previousWordAndWord.rawValue, words[i - 1], words[i])
        keys[21] = FeatureHash.key(NameTemplate.wordAndNextWord.rawValue, words[i], words[i + 1])
        keys[22] = FeatureHash.key(NameTemplate.previousPrinted.rawValue, printed[i - 1])
        keys[23] = FeatureHash.key(NameTemplate.nextPrinted.rawValue, printed[i + 1])
        keys[24] = FeatureHash.key(NameTemplate.listed.rawValue, listed[index + 1])
        keys[25] = FeatureHash.key(NameTemplate.previousListed.rawValue, listed[index])
        keys[26] = FeatureHash.key(NameTemplate.nextListed.rawValue, listed[index + 2])
        keys[27] = FeatureHash.key(NameTemplate.listedAndShape.rawValue, listed[index + 1], shapes[i])
    }
}

/// A line of names training text: its tokens as printed, the class tagger's tag of each, and the place of each
/// one's name tag in ``NameTag/all``.
public struct NameTrainingLine: Sendable, Equatable {
    public var tokens: [Substring]
    public var classTags: [String]
    public var tags: [UInt8]

    public init(tokens: [Substring], classTags: [String], tags: [UInt8]) {
        precondition(tokens.count == tags.count && tokens.count == classTags.count, "a class tag and a name tag for each token")
        self.tokens = tokens
        self.classTags = classTags
        self.tags = tags
    }
}

/// Trains the names model over lines of text whose names are tagged, as ``PerceptronTrainer`` trains the class
/// tagger: for each pass over the lines, in an order shuffled from the seed, each token is tagged by the current
/// weights, given the tags guessed before it and only among the tags that may follow the one before, and a wrong
/// guess moves each feature's weights, which are averaged in thousandths at the end. It keeps no tag dictionary.
///
/// Version history:
///   1.0 — 2026-12-14 (FRUS Explorer Light, S34f): initial implementation
public struct NamesTrainer {
    var perceptron = PerceptronTrainer(tags: NameTag.all.map(\.name),
                                       tagClasses: Array(repeating: .otherWord, count: NameTag.all.count))
    /// The list of names the features read, which the model carries.
    public let lexicon: NameLexicon

    /// Each pass's share of tokens tagged right as it was made, in thousandths.
    public private(set) var passAccuracy: [Int] = []

    public init(lexicon: NameLexicon = .empty) {
        self.lexicon = lexicon
    }

    /// Trains over `lines` for `passes` passes, in an order shuffled from `seed`.
    public mutating func train(_ lines: [NameTrainingLine], passes: Int, seed: UInt64) {
        let features = lines.map { NameLineFeatures($0.tokens, classTags: $0.classTags, lexicon: lexicon) }
        let allowed = NameTag.all.map { previous in NameTag.all.map { $0.mayFollow(previous) } }
        let outside = UInt8(NameTag.all.firstIndex(of: .outside)!)
        // Each tag's beginning: B- of an I- tag's type, and every other tag itself.
        let beginning = NameTag.all.map { tag -> UInt8 in
            guard case .inside(let type) = tag else { return UInt8(NameTag.all.firstIndex(of: tag)!) }
            return UInt8(NameTag.all.firstIndex(of: .begin(type))!)
        }
        var order = Array(lines.indices)
        var random = SplitMix64(seed: seed)
        var keys = [UInt32](repeating: 0, count: NameLineFeatures.keyCount)
        var scores = [Int64](repeating: 0, count: NameTag.all.count)
        for _ in 0..<passes {
            random.shuffle(&order)
            var right = 0, seen = 0
            for index in order {
                let line = lines[index]
                var previous = outside, beforeThat = outside
                for position in line.tokens.indices {
                    let truth = line.tags[position]
                    features[index].keys(at: position, previous: position == 0 ? NameLineFeatures.startTag : UInt64(previous),
                                         beforeThat: position < 2 ? NameLineFeatures.start2Tag : UInt64(beforeThat), into: &keys)
                    perceptron.score(keys, into: &scores)
                    let guess = NamesModel.best(scores, after: previous, allowed: allowed)
                    // An I- tag the tag guessed before it rules out is one the tagger cannot give there, so the model
                    // learns to begin the name at this token instead, and finds the rest of a name whose first word it
                    // missed.
                    let target = allowed[Int(previous)][Int(truth)] ? truth : beginning[Int(truth)]
                    perceptron.update(truth: target, guess: guess, keys: keys)
                    if guess == truth { right += 1 }
                    seen += 1
                    beforeThat = previous
                    previous = guess
                }
            }
            passAccuracy.append(seen == 0 ? 0 : right * 1000 / seen)
        }
    }

    /// The model: each weight's average in thousandths, as ``PerceptronTrainer/model()`` makes it, with the list.
    public func model() -> NamesModel {
        // The trainer's tags are the BIO tags and it keeps no dictionary, so the weights are a names model's.
        try! NamesModel(weights: perceptron.model(), lexicon: lexicon)
    }
}
