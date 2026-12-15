// The names model's training (PLAN's S34f): MASC's names aligned to the web's own tokens, a paragraph a line, the
// training run, and the held-out lines' names scored against MASC's, by type.

import FRUSLanguage
import Foundation

enum NamesTraining {
    /// The texts' lines as the trainer reads them: each paragraph (a blank line between two, as MASC breaks its
    /// lines inside one) re-split by the web's splitter, each token tagged by the class tagger, and given `B-` of a
    /// name's type when it is the first token to overlap that name, `I-` when it overlaps the name the token before
    /// it overlaps, and `O` when it overlaps none.
    static func lines(_ texts: [NamedText], classTagger: PerceptronModel) -> [NameTrainingLine] {
        let tagPlaces = Dictionary(uniqueKeysWithValues: NameTag.all.enumerated().map { ($0.element, UInt8($0.offset)) })
        var lines: [NameTrainingLine] = []
        for document in texts {
            let text = document.text
            let tokens = WordSplitter.tokens(in: text)
            let scalars = text.unicodeScalars
            var offset = 0, position = scalars.startIndex
            func scalarOffset(_ index: String.Index) -> Int {
                offset += scalars.distance(from: position, to: index)
                position = index
                return offset
            }
            var spanIndex = 0
            var printed: [Substring] = [], tags: [UInt8] = []
            var previousSpan: Int?
            func finishLine() {
                if !printed.isEmpty {
                    let classTags = classTagger.tag(line: printed).map { classTagger.tags[Int($0)] }
                    lines.append(NameTrainingLine(tokens: printed, classTags: classTags, tags: tags))
                }
                printed = []
                tags = []
                previousSpan = nil
            }
            var previousEnd = text.startIndex
            for token in tokens {
                let between = text[previousEnd..<token.range.lowerBound]
                if between.filter({ $0 == "\n" || $0 == "\r\n" || $0 == "\r" }).count >= 2 { finishLine() }
                previousEnd = token.range.upperBound
                let start = scalarOffset(token.range.lowerBound), end = scalarOffset(token.range.upperBound)
                while spanIndex < document.names.count, document.names[spanIndex].end <= start { spanIndex += 1 }
                var tag = NameTag.outside
                var overlapped: Int?
                if spanIndex < document.names.count, document.names[spanIndex].start < end {
                    let span = document.names[spanIndex]
                    tag = previousSpan == spanIndex ? .inside(span.type) : .begin(span.type)
                    overlapped = spanIndex
                }
                printed.append(Substring(text.unicodeScalars[token.range]))
                tags.append(tagPlaces[tag]!)
                previousSpan = overlapped
            }
            finishLine()
        }
        return lines
    }

    /// A training run: the model, its provenance and a summary.
    struct Run {
        var model: NamesModel
        var provenance: String
        var summary: String
    }

    /// `list`, the names the model reads beside the text (``NameLists``), with its provenance.
    static func run(_ reading: NamesReading, classTagger: LanguageTagger, passes: Int, seed: UInt64, holdOut: Int,
                    source: String, list: (names: [(name: String, types: Set<NameType>)], source: String)? = nil) throws -> Run {
        let lexicon = list.map { NameLexicon($0.names) } ?? .empty
        let lines = Self.lines(reading.texts, classTagger: classTagger.model)
        var heldOut: Score?
        if holdOut > 0 {
            var trainer = NamesTrainer(lexicon: lexicon)
            let split = lines.enumerated()
            trainer.train(split.filter { $0.offset % holdOut != 0 }.map(\.element), passes: passes, seed: seed)
            heldOut = score(trainer.model(), on: split.filter { $0.offset % holdOut == 0 }.map(\.element))
        }
        var trainer = NamesTrainer(lexicon: lexicon)
        trainer.train(lines, passes: passes, seed: seed)
        let model = trainer.model()
        let bytes = model.encoded()
        let tokens = lines.reduce(0) { $0 + $1.tokens.count }
        var record: [String: Any] = [
            "trainingText": source,
            "corpus": "MASC 3.0.0's named entities (\(reading.texts.count) texts)",
            "names": reading.kept,
            "namesLeftOut": ["noRegion": reading.unanchored, "noCapitalLetter": reading.uncapitalised,
                             "insideOrAcrossAnother": reading.overlapping],
            "lines": lines.count,
            "tokens": tokens,
            "passes": passes,
            "seed": Int(seed),
            "passAccuracyPerThousand": trainer.passAccuracy,
            "tags": NameTag.all.map(\.name),
            "features": model.weights.featureCount,
            "weights": model.weights.weightCount,
            "bytes": bytes.count,
            "sha256": LanguageTagger.sha256(bytes),
            "classModelSHA256": classTagger.identity.modelSHA256,
            "splitterRulesVersion": LanguageTagger.rulesVersion,
        ]
        if let list {
            var listRecord: [String: Any] = ["source": list.source]
            for (key, count) in NameLists.summary(list.names) { listRecord[key] = count }
            record["lexicon"] = listRecord
        }
        if let heldOut {
            var types: [String: Any] = [:]
            for type in NameType.allCases {
                let row = heldOut.byType[type] ?? .init()
                types[type.rawValue] = ["masc": row.truth, "model": row.guessed, "both": row.both,
                                        "precision": row.precision, "recall": row.recall]
            }
            record["heldOut"] = ["everyNthLine": holdOut, "tokens": heldOut.tokens, "tagAccuracy": heldOut.tagAccuracy,
                                 "byType": types,
                                 "caveat": "The held-out lines are paragraphs of the training texts, and every line's class tags "
                                     + "are the class model's, trained on the same texts, so nearly right where FRUS's are not: "
                                     + "these figures flatter the model, and its agreement with the Mac's names is the measure "
                                     + "(DEVLOG's Session 34f)."]
        }
        let json = try JSONSerialization.data(withJSONObject: record, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        var summary = reading.summary + "\ntrain names: \(lines.count) lines, \(tokens) tokens, a list of \(list?.names.count ?? 0) names; passes "
            + trainer.passAccuracy.map(String.init).joined(separator: ", ") + " per thousand; "
            + "\(model.weights.featureCount) features, \(model.weights.weightCount) weights"
        if let heldOut { summary += "\nheld out: " + heldOut.report }
        return Run(model: model, provenance: String(decoding: json, as: UTF8.self), summary: summary)
    }

    /// A names model scored against a text's own names: the tags over every token, and the names, each right when
    /// the model finds the same tokens with the same type.
    struct Score {
        struct Row {
            var truth = 0, guessed = 0, both = 0
            var precision: Double { guessed == 0 ? 0 : Double(both) / Double(guessed) }
            var recall: Double { truth == 0 ? 0 : Double(both) / Double(truth) }
        }

        var tokens = 0, tagsRight = 0
        var byType: [NameType: Row] = [:]
        var tagAccuracy: Double { Double(tagsRight) / Double(max(tokens, 1)) }

        var report: String {
            var parts = [String(format: "%d tokens, tags %.4f", tokens, tagAccuracy)]
            for type in NameType.allCases {
                let row = byType[type] ?? Row()
                parts.append(String(format: "%@ %d, found %d, right %d: precision %.4f, recall %.4f",
                                    type.rawValue, row.truth, row.guessed, row.both, row.precision, row.recall))
            }
            return parts.joined(separator: "; ")
        }
    }

    static func score(_ model: NamesModel, on lines: [NameTrainingLine]) -> Score {
        var score = Score()
        for line in lines {
            let guessed = model.tag(line: line.tokens, classTags: line.classTags)
            score.tokens += line.tokens.count
            score.tagsRight += zip(guessed, line.tags).filter { $0 == $1 }.count
            let truth = Set(model.names(in: line.tags).map { "\($0.tokens.lowerBound)-\($0.tokens.upperBound)-\($0.type.rawValue)" })
            let found = Set(model.names(in: guessed).map { "\($0.tokens.lowerBound)-\($0.tokens.upperBound)-\($0.type.rawValue)" })
            for type in NameType.allCases {
                let suffix = "-" + type.rawValue
                let t = truth.filter { $0.hasSuffix(suffix) }, f = found.filter { $0.hasSuffix(suffix) }
                var row = score.byType[type] ?? Score.Row()
                row.truth += t.count
                row.guessed += f.count
                row.both += t.intersection(f).count
                score.byType[type] = row
            }
        }
        return score
    }
}
