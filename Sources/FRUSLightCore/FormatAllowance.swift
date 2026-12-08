// S32a's allowance (PLAN's S32a and S32b): what the web holds back of the kit's research export until S32b, and
// nothing else. The kit at the pin writes format 8, which adds a 24th model type, a collection's saved template
// (FRUS-Explorer#2092, L47), and nine fields to a collection, an entry and a summary (#2053, L43, and L48), and the
// user store keeps no table or column of them until S32b's migration 10. So the web writes format 7, which its records
// fill, and reads 1 to 7, refusing a file of 8 as one of a version it does not read, rather than dropping what the file
// holds of 8's without a word. It names, too, the three app changes S32b follows with format 8 (`heldChanges`): the
// headnote drafts a research export carries (J45, FRUS-Explorer#2053), a collection file's headnote (#2055) and what a
// collection's copies keep (#2029), which the parity suites retire to S32b by these names. S32b empties it, and the
// tests that read it follow.

import FRUSCoreKit

/// What the web holds back of the kit's research export format until S32b: the kit's version 8, by the kit's own
/// account of what that version adds (`ResearchImportPlan.ModelType.since`, `ResearchImportPlan.Fields.since`).
public enum FormatAllowance {
    /// The format version the web writes, and the newest it reads.
    public static let writtenVersion = 7

    /// The kit's version the allowance holds back: its `currentFormatVersion` at the pin.
    public static let heldVersion = 8

    /// The versions an import reads: the kit's, up to the one the web writes.
    public static let readVersions = ResearchImportFile.supportedFormatVersions.clamped(to: 1...writtenVersion)

    /// The kit's model types of the held version, which the user store keeps no table of: a collection's saved
    /// template. The kit's envelope writes its key at every version, so the web's file at 7 carries
    /// `collectionTemplates` as an empty list, which a reader of 7 skips and the app reads as none.
    public static var heldTypes: [ResearchImportPlan.ModelType] {
        ResearchImportPlan.ModelType.allCases.filter { $0.since == heldVersion }
    }

    /// The kit's fields of the held version, each with the stored property of the app's model it is, which the user
    /// store keeps no column of, in the kit's order.
    public static let heldFields: [(field: ResearchImportPlan.Fields, property: String)] = [
        (.collectionCitationStyle, "citationStyle"),
        (.collectionOpening, "opening"),
        (.collectionWording, "labelsJSON"),
        (.collectionSeeAlso, "defaultIncludeRelatedDocuments"),
        (.entryDateLine, "dateLine"),
        (.sectionHeadnoteDefault, "headnoteDefault"),
        (.headnoteWriter, "writerName"),
        (.collectionDocumentBreak, "documentBreak"),
        (.collectionWordPageNumbers, "pageNumbersInWord"),
    ]

    /// The app's changes S32b follows with format 8, beyond the format itself, each by its pull request, with what the
    /// web does until then. The parity suites retire a held line to S32b only under one of these names.
    public static let heldChanges: [String: String] = [
        // L43's J45: the app's export carries a collection's headnote drafts whatever its summaries switch says, since a
        // draft is the author's own headnote.
        "FRUS-Explorer#2053": "A research export carries a collection's headnote drafts only with the AI's summaries, "
            + "as 1.0's does.",
        // L58: the kit's file writes a document's headnote as its text, with its writer's name, a held field, and no
        // longer its draft's id.
        "FRUS-Explorer#2055": "A collection's .fruscollection file carries no headnote, and an import reads one only by "
            + "the id a file from before L58 names, copying the importing account's draft.",
        // L29: an added entry lands before the back matter; a duplicate keeps every setting, the format 8 facts among
        // them, and its headnote drafts with their writers; a smart collection's snapshot keeps its settings.
        "FRUS-Explorer#2029": "A collection's copies keep 1.0's settings, and an added entry goes after every other.",
    ]

    /// The held fields' properties, by the app's model type that stores them.
    public static var heldProperties: [String: Set<String>] {
        Dictionary(heldFields.map { ($0.field.model.rawValue, Set([$0.property])) }, uniquingKeysWith: { $0.union($1) })
    }
}
