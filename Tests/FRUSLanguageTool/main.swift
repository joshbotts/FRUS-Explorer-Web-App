// frus-language: the web tagger's tool (PLAN's S29c). It reads WordNet's database files into the lists
// the lemmatizer reads, trains the lexical-class tagger's model from a tagged text, writes the two files
// FRUSLanguage compiles them from, and evaluates a model on text it was not trained on; since S29d it counts
// the language family's clouds and references with the app's generator (Clouds.swift). It runs in
// swift:6.4-noble through scripts/swift, on a text kept outside the repository: neither WordNet's files
// nor the training text are committed, only what is made of them, with their provenance.

import FRUSLanguage
import Foundation

let usage = """
    usage: frus-language wordnet  --dict <WordNet's dict folder> --licence <its LICENSE file> --source <provenance> [--out <swift file>]
           frus-language train    --conllu <file>[,<file>...] | --masc <folder> [--treebank <folder>] [--genres <a,b>] | --tsv <file>
                                  --source <provenance> [--passes <n>] [--seed <n>] [--hold-out <n>]
                                  [--out <swift file>] [--model <file>]
           frus-language evaluate --conllu <file>[,<file>...] | --masc <folder> [--treebank <folder>] | --tsv <file> [--hold-out <n>] [--model <file>]
           frus-language train-names --masc <folder> [--genres <a,b>] --source <provenance> [--passes <n>] [--seed <n>]
                                  [--lexicon <file> --lexicon-source <provenance>] [--hold-out <n>] [--out <swift file>] [--model <file>]
           frus-language names-lexicon --wordnet <WordNet's dict folder> --out <file>
           frus-language evaluate-names --masc <folder> [--genres <a,b>] [--hold-out <n>] [--model <file>]
           frus-language names    <text file> [--model <file>]
           frus-language tag      <text file> [--model <file>]
           frus-language selftest [--write <file>]
           frus-language clouds   --volumes <folder> --corpus-commit <sha> --upstream <sha> [--repository <url>]
                                  [--manifest <file>] [--lexicons <file>] [--stopwords <file>] [--out <folder>]
                                  [--generated <yyyy-MM-dd>] [--verify-printed 1]
           frus-language provenance --corpus-commit <sha> --upstream <sha> [--repository <url>] [--out <folder>]
                                  [--manifest <file>] [--lexicons <file>] [--stopwords <file>]

      wordnet   WordNet's exception lists and single-word lemmas, in the lemmatizer's canonical text
                (default out: Sources/FRUSLanguage/EmbeddedWordNet.swift)
      train     the averaged perceptron over the text's lines, each re-split by the web's splitter and
                given the tag of the training token it overlaps most; with --hold-out n, every nth line is
                kept out of training and the model is scored on it (default out:
                Sources/FRUSLanguage/EmbeddedModel.swift; --model also writes the model's own file)
      evaluate  the model's tags and classes against a text's, over every nth line with --hold-out n, or
                every line (the embedded model, or --model's file)
      train-names the names model over MASC's person, location and organization names, each paragraph re-split by
                the web's splitter and tagged by the class tagger; with --hold-out n, every nth line is kept out of
                training and the model is scored on it, by type (default out: Sources/FRUSLanguage/EmbeddedNamesModel.swift;
                --model also writes the model's own file)
                With --lexicon, the model reads a list of names beside the text, which the model carries.
      names-lexicon the list of names: WordNet's proper nouns of named people and places and of groups, each with its
                types, a name a line
      evaluate-names the names model's names against MASC's, over every nth line with --hold-out n, or every line (the
                embedded model, or --model's file)
      names     a text file's names, one a line: its start and end in scalars, the name and its type
      tag       a text file's words, tags, classes and lemmas, one word a line
      selftest  the self-test's lines and digest over the embedded model and lists; --write writes the digest and
                the family's identity to the file the tests and the smoke test hold the binary to
                (fixtures/language/selftest.sha256)
      clouds    the app's cloud-vector generator with this tagger over the corpus's volumes, the cloud files
                carrying the six lenses the references price, and the family's provenance beside the four
                (default out: resources/language; the catalogue and word lists default to the pin's)
      provenance the provenance of the four files a run wrote, written again beside them, counting nothing

    --source is the provenance the generated file records: the text's name, address, licence and digest.
    """

/// A command and its options.
struct Arguments {
    let command: String
    var options: [String: String] = [:]
    var positional: [String] = []

    init(_ arguments: [String]) throws {
        guard let command = arguments.first else { throw ToolError("no command") }
        self.command = command
        var rest = arguments.dropFirst()
        while let next = rest.popFirst() {
            if next.hasPrefix("--") {
                guard let value = rest.popFirst() else { throw ToolError("\(next) needs a value") }
                guard options.updateValue(value, forKey: next) == nil else { throw ToolError("\(next) given twice") }
            } else {
                positional.append(next)
            }
        }
    }

    mutating func take(_ name: String) -> String? { options.removeValue(forKey: name) }

    mutating func int(_ name: String, default value: Int) throws -> Int {
        guard let text = take(name) else { return value }
        guard let number = Int(text), number >= 0 else { throw ToolError("\(name) takes a whole number") }
        return number
    }

    func finish() throws {
        if let name = options.keys.sorted().first { throw ToolError("\(command) takes no \(name)") }
    }
}

struct ToolError: Error, CustomStringConvertible {
    let description: String
    init(_ description: String) { self.description = description }
}

func note(_ line: String) {
    FileHandle.standardError.write(Data((line + "\n").utf8))
}

/// The training text the options name.
func corpus(_ arguments: inout Arguments) throws -> TrainingCorpus {
    let conllu = arguments.take("--conllu"), masc = arguments.take("--masc"), tsv = arguments.take("--tsv")
    switch (conllu, masc, tsv) {
    case let (files?, nil, nil):
        return try TrainingCorpus.conllu(files.split(separator: ",").map { URL(fileURLWithPath: String($0)) })
    case let (nil, folder?, nil):
        let genres = arguments.take("--genres").map { Set($0.split(separator: ",").map(String.init)) }
        return try TrainingCorpus.masc(URL(fileURLWithPath: folder), treebank: arguments.take("--treebank").map { URL(fileURLWithPath: $0) },
                                       genres: genres)
    case let (nil, nil, file?):
        return try TrainingCorpus.tsv(URL(fileURLWithPath: file))
    default:
        throw ToolError("name one text: --conllu, --masc or --tsv")
    }
}

/// The tagger with a names model's file in place of the embedded one, with that file's identity, or the embedded one.
func namesTagger(model path: String?) throws -> LanguageTagger {
    let shared = LanguageTagger.shared
    guard let path else { return shared }
    let bytes = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
    return LanguageTagger(model: shared.model, lemmatizer: shared.lemmatizer,
                          identity: LanguageIdentity(name: shared.identity.name, rulesVersion: LanguageTagger.rulesVersion,
                                                     modelSHA256: shared.identity.modelSHA256, listsSHA256: shared.identity.listsSHA256,
                                                     namesSHA256: LanguageTagger.sha256(bytes)),
                          names: try NamesModel(decoding: bytes))
}

/// The tagger over a model's file, with that file's identity, or the embedded one.
func tagger(model path: String?) throws -> LanguageTagger {
    guard let path else { return LanguageTagger.shared }
    let shared = LanguageTagger.shared
    let bytes = [UInt8](try Data(contentsOf: URL(fileURLWithPath: path)))
    return LanguageTagger(model: try PerceptronModel(decoding: bytes), lemmatizer: shared.lemmatizer,
                          identity: LanguageIdentity(name: shared.identity.name, rulesVersion: LanguageTagger.rulesVersion,
                                                     modelSHA256: LanguageTagger.sha256(bytes), listsSHA256: shared.identity.listsSHA256))
}

do {
    var arguments = try Arguments(Array(CommandLine.arguments.dropFirst()))
    switch arguments.command {
    case "wordnet":
        guard let dict = arguments.take("--dict"), let licence = arguments.take("--licence"),
              let source = arguments.take("--source") else {
            throw ToolError("wordnet needs --dict, --licence and --source")
        }
        let out = arguments.take("--out") ?? "Sources/FRUSLanguage/EmbeddedWordNet.swift"
        try arguments.finish()
        let lists = try WordNetLists.read(dict: URL(fileURLWithPath: dict))
        let text = WordNetLists.canonicalText(lists)
        let licenceText = try String(contentsOf: URL(fileURLWithPath: licence), encoding: .utf8)
        try Generated.writeWordNet(text: text, source: source, licence: licenceText, lists: lists, to: URL(fileURLWithPath: out))
        for part in WordNetPart.allCases {
            note("wordnet: \(part.rawValue): \(lists[part]!.exceptions.count) exceptions, \(lists[part]!.lemmas.count) lemmas")
        }
        note("wordnet: \(text.utf8.count) bytes, SHA-256 \(LanguageTagger.sha256(Array(text.utf8))), in \(out)")
    case "train":
        let corpus = try corpus(&arguments)
        guard let source = arguments.take("--source") else { throw ToolError("train needs --source") }
        let passes = try arguments.int("--passes", default: 5)
        let seed = try arguments.int("--seed", default: 1)
        let holdOut = try arguments.int("--hold-out", default: 0)
        let out = arguments.take("--out") ?? "Sources/FRUSLanguage/EmbeddedModel.swift"
        let modelPath = arguments.take("--model")
        try arguments.finish()
        let run = try Training.run(corpus, passes: passes, seed: UInt64(seed), holdOut: holdOut, source: source)
        let bytes = run.model.encoded()
        if let modelPath { try Data(bytes).write(to: URL(fileURLWithPath: modelPath)) }
        try Generated.writeModel(bytes: bytes, provenance: run.provenance, to: URL(fileURLWithPath: out))
        note(run.summary)
        note("train: \(bytes.count) bytes, SHA-256 \(LanguageTagger.sha256(bytes)), in \(out)")
    case "evaluate":
        let corpus = try corpus(&arguments)
        let holdOut = try arguments.int("--hold-out", default: 0)
        let model = arguments.take("--model")
        try arguments.finish()
        let aligned = try corpus.alignedLines()
        let tagger = try tagger(model: model)
        let test = holdOut > 0 ? aligned.lines.enumerated().filter { $0.offset % holdOut == 0 }.map(\.element) : aligned.lines
        let score = Evaluation.score(tagger.model, on: test, tags: aligned.tags)
        print(score.report)
    case "train-names":
        guard let folder = arguments.take("--masc") else { throw ToolError("train-names needs --masc") }
        let genres = arguments.take("--genres").map { Set($0.split(separator: ",").map(String.init)) }
        guard let source = arguments.take("--source") else { throw ToolError("train-names needs --source") }
        let passes = try arguments.int("--passes", default: 5)
        let seed = try arguments.int("--seed", default: 1)
        let holdOut = try arguments.int("--hold-out", default: 0)
        let out = arguments.take("--out") ?? "Sources/FRUSLanguage/EmbeddedNamesModel.swift"
        let modelPath = arguments.take("--model")
        let listPath = arguments.take("--lexicon"), listSource = arguments.take("--lexicon-source")
        guard (listPath == nil) == (listSource == nil) else { throw ToolError("--lexicon and --lexicon-source go together") }
        try arguments.finish()
        var list: (names: [(name: String, types: Set<NameType>)], source: String)?
        if let listPath, let listSource { list = try (NameLists.read(URL(fileURLWithPath: listPath)), listSource) }
        let reading = try MASCNamesReader.read(URL(fileURLWithPath: folder), genres: genres)
        let run = try NamesTraining.run(reading, classTagger: LanguageTagger.shared, passes: passes, seed: UInt64(seed),
                                        holdOut: holdOut, source: source, list: list)
        let bytes = run.model.encoded()
        if let modelPath { try Data(bytes).write(to: URL(fileURLWithPath: modelPath)) }
        try Generated.writeNamesModel(bytes: bytes, provenance: run.provenance, to: URL(fileURLWithPath: out))
        note(run.summary)
        note("train names: \(bytes.count) bytes, SHA-256 \(LanguageTagger.sha256(bytes)), in \(out)")
    case "names-lexicon":
        guard let dict = arguments.take("--wordnet"), let out = arguments.take("--out") else {
            throw ToolError("names-lexicon needs --wordnet and --out")
        }
        try arguments.finish()
        let entries = try NameLists.wordNet(dict: URL(fileURLWithPath: dict))
        try NameLists.write(entries, to: URL(fileURLWithPath: out))
        note("names-lexicon: \(NameLists.summary(entries).sorted { $0.key < $1.key }.map { "\($0.value) \($0.key)" }.joined(separator: ", ")), in \(out)")
    case "evaluate-names":
        guard let folder = arguments.take("--masc") else { throw ToolError("evaluate-names needs --masc") }
        let genres = arguments.take("--genres").map { Set($0.split(separator: ",").map(String.init)) }
        let holdOut = try arguments.int("--hold-out", default: 0)
        let model = arguments.take("--model")
        try arguments.finish()
        let tagger = try namesTagger(model: model)
        guard let names = tagger.names else { throw ToolError("the tagger has no names model") }
        let reading = try MASCNamesReader.read(URL(fileURLWithPath: folder), genres: genres)
        let lines = NamesTraining.lines(reading.texts, classTagger: tagger.model)
        let test = holdOut > 0 ? lines.enumerated().filter { $0.offset % holdOut == 0 }.map(\.element) : lines
        print(reading.summary)
        print(NamesTraining.score(names, on: test).report)
    case "names":
        guard let path = arguments.positional.first, arguments.positional.count == 1 else { throw ToolError("names takes one file") }
        let model = arguments.take("--model")
        try arguments.finish()
        let text = try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
        let scalars = text.unicodeScalars
        for name in try namesTagger(model: model).names(in: text) {
            let start = scalars.distance(from: scalars.startIndex, to: name.range.lowerBound)
            let end = scalars.distance(from: scalars.startIndex, to: name.range.upperBound)
            print("\(start)\t\(end)\t\(text[name.range])\t\(name.type.rawValue)")
        }
    case "tag":
        guard let path = arguments.positional.first, arguments.positional.count == 1 else { throw ToolError("tag takes one file") }
        let model = arguments.take("--model")
        try arguments.finish()
        let text = try String(contentsOf: URL(fileURLWithPath: path), encoding: .utf8)
        let tagger = try tagger(model: model)
        for word in tagger.tagged(text) {
            print("\(text[word.range])\t\(word.tag)\t\(word.lexicalClass.rawValue)\t\(word.lemma ?? "-")")
        }
    case "selftest":
        let write = arguments.take("--write")
        try arguments.finish()
        let tagger = LanguageTagger.shared
        for line in LanguageSelftest.lines(tagger) { print(line) }
        let digest = LanguageSelftest.digest(tagger)
        print("digest \(digest)")
        if let write {
            try Data("\(digest)  \(tagger.identity)\n".utf8).write(to: URL(fileURLWithPath: write))
            note("selftest: \(digest), \(tagger.identity), in \(write)")
        }
    case "clouds":
        try Clouds.run(&arguments)
    case "provenance":
        try Clouds.provenance(&arguments)
    default:
        throw ToolError("unknown command \(arguments.command)")
    }
} catch let error as ToolError {
    note("frus-language: \(error)\n\(usage)")
    exit(2)
} catch {
    note("frus-language: \(error)")
    exit(1)
}
