// S32a's allowance (PLAN's S32a and S32b): what the web holds back of the kit's research export until S32b, and
// nothing else. The kit at the pin writes format 8, which adds a 24th model type, a collection's saved template
// (FRUS-Explorer#2092, L47), and nine fields to a collection, an entry and a summary (#2053, L43, and L48), and the
// user store keeps no table or column of them until S32b's migration 10. So the web writes format 7, which its records
// fill, and reads 1 to 7, refusing a file of 8 as one of a version it does not read, rather than dropping what the file
// holds of 8's without a word. It holds one thing of a collection's file too: the headnote, which the kit's file
// carries as its text with its writer's name since L58 (FRUS-Explorer#2055). S32b empties it, and the tests that read
// it follow.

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

    /// Whether a collection's `.fruscollection` file goes without its headnotes. The kit's file writes a document's
    /// headnote as its text, with its writer's name, a held field, and no longer its draft's id (FRUS-Explorer#2055),
    /// so until S32b the web's file carries no headnote, and an import reads one only by the id a file from before
    /// L58 names, copying the importing account's draft. S32b writes and reads the text, and removes this.
    public static let fileHeadnotesHeld = true

    /// The held fields' properties, by the app's model type that stores them.
    public static var heldProperties: [String: Set<String>] {
        Dictionary(heldFields.map { ($0.field.model.rawValue, Set([$0.property])) }, uniquingKeysWith: { $0.union($1) })
    }
}
