// Distinctive (PLAN's S29f): the Word Cloud's second measure, Size words by: Distinctive, which ranks a scope's live count
// (S29e) through the kit's `KeynessCloud.rank(distinctiveOf:hiding:termLimit:availability:minimumScopeCount:)` against the
// language family's reference (S29d) counted in the count's word form, as the app's view ranks the count its cloud made
// (`WordCloudView.recomputeKeyness`). What is ranked is the count's own tally of the scope's documents of the series
// (`WordCloudResult.series`, FRUS-Explorer#2299, since PLAN's S38a), those the bundled semantic index lists, since the
// reference counted those and nothing else: the front matter and the editors' notes that open a chapter, which a volume's
// index also holds, are left out of what is compared, and Frequency counts them with the rest. The words hidden from this
// cloud alone are left out of the tally's terms and not of its total, and the floor is the reader's tuning's. A scope that
// holds every document of the series has nothing to be compared with, and one that holds text and none of the series'
// documents has nothing to rank, and each says so. The references are the kit's reading of the family's two files by URL
// (`KeynessReferences(dictionaryAt:printedAt:lexiconsAt:stopwordsAt:)`), looked up under the reader's tuning and
// diplomatic layer, the count's own verdict and the server's tagger's identity, so that the kit's rule refuses a reader's
// settings the reference was not counted under, a reference another tokenizer counted, or word lists other than those it
// was counted over, each in the app's words (`WordCloudDisplayState.distinctiveUnavailableDetail`). The words for a count
// whose form has no reference are the server's, since the app's are a device's whose lemmatizer fails for a while
// (FRUS-Explorer#1972, open), and so are those for counts the server could not read, which its reader cannot mend.
//
// A family's list holds the fifty words its scope uses most and no token total, too few for a ranking, where the app
// re-ranks the thousand its count kept (`WordCloudLoader.standardTermLimit`): Distinctive counts the corpus, a subseries
// and a volume live, as the app's view does, and where the served index holds none of the scope's text it says so, in
// the web's words, beside the family's list.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import WordCloudKit

/// A cloud's Distinctive reading (PLAN's S29f): the kit's ranking of the scope's live count against the family's
/// reference, or why there is none, in the app's words.
public struct CloudDistinctive: Codable, Equatable, Sendable {
    /// `ranked`, or `unavailable` with its reason and the page's words for it.
    public var state: String
    /// Why there is no ranking: the kit's `KeynessCloud.Unavailable` (`noArtifact`, `lensNotPriced`,
    /// `configurationMismatch`, `languageAnalysisUnavailable`, `noTermsAboveFloor`, `nothingOverRepresented`, `wholeSeries`
    /// for a scope that holds every document of the series, `noSeriesDocuments` for one that holds text and none of them),
    /// or the web's `noCount`, a scope whose text the served index does not hold, and `noIndex`, while no index is served.
    public var reason: String?
    /// The title and the detail the page says a refusal in, "No Distinctive Ranking".
    public var message: CloudAnswer.Message?
    /// For `configurationMismatch`, the kit's names of what differs (`KeynessBaselineFile.Configuration.Mismatch`).
    public var mismatches: [String]?
    /// The words used more here than across the series, most distinctive first, as the app's keyness list draws them.
    public var scores: [Score]
    /// The cloud's layout input, `KeynessCloud.layoutTerms`: each score scaled to a size, never a count to show.
    public var layout: [CloudAnswer.Term]
    /// The header's count line under Distinctive, which counts the words ranked and the documents they were counted in
    /// (`headerCountLine`'s shown terms, and the series' documents of the scope).
    public var countLine: String?
    /// The documents of the scope that were ranked, its documents of the series, where the cloud's own `documentCount`
    /// counts its front matter and its chapters' notes too.
    public var documentCount: Int?
    /// What the ranking can and cannot see, under the measure bar (`WordCloudView.keynessCaveat`).
    public var caveat: String?
    /// The line a ranking of printed forms says (`WordCloudDisplayState.comparedAsPrintedNote`), the server's words.
    public var comparedAsPrinted: String?
    /// The ranking's facts, as the kit's `KeynessCloud.Ranking` holds them.
    public var candidateCount: Int?
    public var rankedAmongTopFrequent: Bool?
    public var minimumScopeCount: Int?
    public var referenceRetained: Int?
    public var referenceDistinct: Int?
    /// Every word the reference counted across the series under the lens, the other total a score is worked out from.
    public var referenceTotal: Int?
    public var referenceCutoffCount: Int?
    public var generated: String?
    /// `dictionary` or `printed`: the form the count and the reference were both counted in.
    public var wordForm: String?

    /// One word of the ranking: the kit's `KeynessScore`, with the multiple the app's row says and whether the word is
    /// rarer across the series than the reference prices (`Ranking.isUnpriced`).
    public struct Score: Codable, Equatable, Sendable {
        public var term: String
        /// Occurrences in the scope's documents of the series, and in the whole series.
        public var scopeCount: Int
        public var referenceCount: Int
        /// Signed log-likelihood, G², which the list is ranked on.
        public var logLikelihood: Double
        /// Log₂ of the two relative frequencies, and the plain multiple it is (`foldOverRepresentation`).
        public var logRatio: Double
        public var fold: Double
        public var unpriced: Bool
        /// On the sentiment lens, the lexicon's polarity: 1, -1, or 0 for none.
        public var polarity: Int?
    }
}

extension CloudRules {
    /// `wordcloud.keyness.unavailable.title`.
    static var keynessTitle: String { appWords("wordcloud.keyness.unavailable.title", "No Distinctive Ranking") }

    /// The Distinctive reading of a live count, `WordCloudView.recomputeKeyness` on the server: the kit's ranking of the
    /// count's tally of the scope's documents of the series, less `hidden`, the words hidden from this cloud alone, against
    /// the reference the lookup finds in `references` for the count's own verdict (`keynessLanguageAnalysis`: the result's
    /// stamp, else the tagger's) and the server's tagger's identity, under the reader's tuning and diplomatic layer, whose
    /// minimum count is the floor where it is above the measure's own, as the app's `rank` passes them to the kit's.
    static func distinctive(_ result: WordCloudResult, lens: WordCloudLens, settings: CloudSettings, hidden: Set<String>,
                            references: KeynessReferences, lexicons: WordCloudLexiconSet) -> CloudDistinctive {
        let outcome = KeynessCloud.rank(
            distinctiveOf: result, hiding: hidden, termLimit: WordCloudLive.termLimit,
            availability: references.baseline(
                for: lens, tuning: settings.tuning, includeDiplomatic: settings.includeDiplomatic,
                languageAnalysis: result.languageAnalysis ?? WordCloudLive.tagger.health,
                tokenizer: WordCloudLive.tagger.identity),
            minimumScopeCount: KeynessCloud.minimumScopeCount(for: settings.tuning))
        switch outcome {
        case .unavailable(let reason):
            return unavailable(reason)
        case .ranked(let ranking):
            var reading = CloudDistinctive(state: "ranked", scores: [], layout: [])
            reading.scores = ranking.scores.map { score in
                CloudDistinctive.Score(term: score.term, scopeCount: score.scopeCount, referenceCount: score.referenceCount,
                                       logLikelihood: score.logLikelihood, logRatio: score.logRatio,
                                       fold: score.foldOverRepresentation, unpriced: ranking.isUnpriced(score),
                                       polarity: lens.colorsBySentiment ? lexicons.polarity(of: score.term.lowercased()) : nil)
            }
            reading.layout = KeynessCloud.layoutTerms(ranking.scores).map {
                CloudAnswer.Term(term: $0.term, count: $0.count,
                                 polarity: lens.colorsBySentiment ? lexicons.polarity(of: $0.term.lowercased()) : nil)
            }
            // `headerCountLine(for:shownTerms:documentCount:)` under keyness: the ranking's size, which is what is shown, and
            // the documents it was counted in, the series' of the scope.
            let documents = result.series?.documentCount ?? result.documentCount
            reading.countLine = countLine(terms: ranking.scores.count, documents: documents)
            reading.documentCount = documents
            reading.caveat = keynessCaveat(ranking)
            reading.comparedAsPrinted = comparedAsPrintedNote(ranking)
            reading.candidateCount = ranking.candidateCount
            reading.rankedAmongTopFrequent = ranking.rankedAmongTopFrequent
            reading.minimumScopeCount = ranking.minimumScopeCount
            reading.referenceRetained = ranking.referenceRetained
            reading.referenceDistinct = ranking.referenceDistinct
            reading.referenceTotal = ranking.referenceTotal
            reading.referenceCutoffCount = ranking.referenceCutoffCount
            reading.generated = ranking.generated
            reading.wordForm = ranking.wordForm.rawValue
            return reading
        }
    }

    /// The refusal of `reason`, in the app's words (`WordCloudDisplayState.distinctiveUnavailableDetail`).
    static func unavailable(_ reason: KeynessCloud.Unavailable) -> CloudDistinctive {
        var reading = CloudDistinctive(state: "unavailable", scores: [], layout: [])
        reading.reason = name(of: reason)
        reading.message = .init(title: keynessTitle, detail: keynessDetail(reason))
        if case .configurationMismatch(let mismatches) = reason { reading.mismatches = mismatches.map(\.rawValue) }
        return reading
    }

    /// A scope whose text the served index does not hold, beside the family's list, the web's own words: its fifty words
    /// carry no token total, too few for a ranking.
    static var withoutCount: CloudDistinctive {
        var reading = CloudDistinctive(state: "unavailable", scores: [], layout: [])
        reading.reason = "noCount"
        reading.message = .init(title: keynessTitle,
                                detail: "Distinctive ranks a count of this scope’s own documents, and this server’s index holds none of them, so there’s nothing to rank. Its language family’s list keeps only the words the scope uses most.")
        return reading
    }

    /// The same while no index is served, none imported yet or one being installed, compacted or reset, the web's words.
    static var withoutIndex: CloudDistinctive {
        var reading = CloudDistinctive(state: "unavailable", scores: [], layout: [])
        reading.reason = "noIndex"
        reading.message = .init(title: keynessTitle,
                                detail: "Distinctive ranks a count of this scope’s own documents, and this server serves no index at the moment, so there’s nothing to count. Its language family’s list keeps only the words the scope uses most.")
        return reading
    }

    /// The kit's name of a reason, `KeynessCloud.Unavailable`'s case.
    static func name(of reason: KeynessCloud.Unavailable) -> String {
        switch reason {
        case .pending: "pending"
        case .noArtifact: "noArtifact"
        case .lensNotPriced: "lensNotPriced"
        case .configurationMismatch: "configurationMismatch"
        case .languageAnalysisUnavailable: "languageAnalysisUnavailable"
        case .noTermsAboveFloor: "noTermsAboveFloor"
        case .nothingOverRepresented: "nothingOverRepresented"
        case .wholeSeries: "wholeSeries"
        case .noSeriesDocuments: "noSeriesDocuments"
        }
    }

    /// `WordCloudDisplayState.distinctiveUnavailableDetail(_:)`: why there is no ranking, always with the reason, and with
    /// the fix when there is one. The words for counts of the series the server could not read are the server's, since the
    /// app's tell its reader to quit and open it again; and so are those for a count in a form no reference this server holds
    /// was counted in, in the kit's health's terms, since the app's say that a device's lemmatizer may recover
    /// (FRUS-Explorer#1972).
    static func keynessDetail(_ reason: KeynessCloud.Unavailable) -> String {
        switch reason {
        case .pending:
            return appWords("wordcloud.keyness.unavailable.pending", "Loading the series’ word counts…")
        case .noArtifact:
            return serverCouldNotRead("its word counts for the series", so: "Distinctive has nothing to compare this scope with")
        case .lensNotPriced:
            return appWords("wordcloud.keyness.unavailable.names", "Distinctive can’t rank names, because the app has no count of them for the whole series. Choose Frequency, or a lens that doesn’t show names.")
        case .configurationMismatch(let mismatches):
            let differences = settingDifferences(mismatches)
            return String(format: differences.count > 1
                ? appWords("wordcloud.keyness.unavailable.mismatch.several %@", "Distinctive compares this scope with the series’ word counts, and your Word Cloud settings count words differently: %@. To use Distinctive, change those back in Settings → Word Cloud.")
                : appWords("wordcloud.keyness.unavailable.mismatch %@", "Distinctive compares this scope with the series’ word counts, and your Word Cloud settings count words differently: %@. To use Distinctive, change that back in Settings → Word Cloud."),
                differences.joined(separator: "; "))
        case .languageAnalysisUnavailable:
            return "These words were counted as printed, because this server’s tagger doesn’t reduce them to their dictionary forms, and this server couldn’t read its counts of printed words for the series. Choose Frequency instead."
        case .noTermsAboveFloor(let minimum):
            return CountCopy.phrase(
                minimum,
                one: appWords("wordcloud.keyness.unavailable.floor.one", "No word appears at least %@ time in this scope, so Distinctive ranks nothing: a word used once or twice can top a ranking while telling you nothing about the documents."),
                many: appWords("wordcloud.keyness.unavailable.floor.many", "No word appears at least %@ times in this scope, so Distinctive ranks nothing: a word used once or twice can top a ranking while telling you nothing about the documents."),
                locale: SearchItem.locale)
        case .nothingOverRepresented:
            // Said of what the scope is compared with, the family's reference over the whole series, as the app says it
            // since FRUS-Explorer#2187.
            return appWords("wordcloud.keyness.unavailable.nothingDistinctive.v2", "Compared with the whole series, no word is used more often in this scope. Its vocabulary is typical of the series.")
        case .wholeSeries:
            // All Indexed Volumes on a server that holds every volume, or a volume scope of all of them.
            return appWords("wordcloud.keyness.unavailable.wholeSeries", "Distinctive compares a scope with the whole series. This scope holds every document in the series, so there’s nothing to compare it with. Size words by frequency to see its most common words.")
        case .noSeriesDocuments:
            // A page of front matter or an editors' note that opens a chapter, asked for on its own, or a tag or a
            // collection that holds only such pages.
            return appWords("wordcloud.keyness.unavailable.noSeriesDocuments", "Distinctive counts the series’ documents alone, as the reference data does. This scope holds none of those documents, only front matter or the editors’ notes that open a chapter. Size words by frequency to see its most common words.")
        }
    }

    /// `WordCloudView.keynessCaveat(_:)`: what the ranking can and cannot see, stated on screen: whether the cloud's term
    /// limit or the floor bounded the candidates, and the reference's cut, below which a word is unpriced, not absent.
    static func keynessCaveat(_ ranking: KeynessCloud.Ranking) -> String {
        var parts: [String] = []
        if ranking.rankedAmongTopFrequent {
            parts.append(String(format: appWords("wordcloud.keyness.caveat.truncated %@", "Ranked among this scope’s %@ most frequent words."),
                                grouped(ranking.candidateCount)))
        } else {
            parts.append(CountCopy.phrase(ranking.minimumScopeCount,
                                          one: appWords("wordcloud.keyness.caveat.complete.one", "Ranked over every word occurring at least %@ time here."),
                                          many: appWords("wordcloud.keyness.caveat.complete.many", "Ranked over every word occurring at least %@ times here."),
                                          locale: SearchItem.locale))
        }
        if ranking.referenceCutoffCount > 1 {
            // Collocates' wording, with its count grouped (FRUS-Explorer#2205, the app's answer 451).
            parts.append(String(format: appWords("wordcloud.keyness.caveat.reference %@", "Unpriced: a word used fewer than %@ times in the whole series has no series-wide count, so it scores as if the series never used it."),
                                grouped(ranking.referenceCutoffCount)))
        }
        return parts.joined(separator: " ")
    }

    /// `WordCloudDisplayState.comparedAsPrintedNote(_:)`: the line a ranking of printed forms says, or none for one of
    /// dictionary forms, in the server's words, since the app's are a device's whose lemmatizer fails for a while. This
    /// server's tagger reduces words to their dictionary forms, so its counts never say it.
    static func comparedAsPrintedNote(_ ranking: KeynessCloud.Ranking) -> String? {
        guard ranking.wordForm == .printed else { return nil }
        return "Counted and compared as printed: this server’s tagger doesn’t reduce words to their dictionary forms, so “negotiate” and “negotiated” are two words, here and in the series’ word counts. A device that does reduce them can rank these words differently."
    }
}
