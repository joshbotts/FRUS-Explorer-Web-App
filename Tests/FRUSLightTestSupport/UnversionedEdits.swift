// Every method of the store's that writes research takes the edit it makes since S38d: who makes it, when, and the
// version it was made from. A test that is about something else writes as the store wrote before S38d, as no one
// named and from no version read, through these, so that the many tests written before it say only what they test.
// The routes never reach them, since only the tests depend on this module: a route names its person and the version
// its page read (`SpaceAccess.edit(_:at:)`).

import FRUSCoreKit
import FRUSLightCore
import Foundation

/// A test's edit: no one named, from no version read, made whatever the record's version.
public func unversioned(at time: Date = Date()) -> RecordEdit {
    RecordEdit(by: nil, at: time)
}

extension NoteStore {
    public func createNote(in document: DocumentKey, bodyText: String, richText: [UInt8]?, projectIds: [String],
                           userTagIds: [String], selectedSummaryIds: [String], linkedHighlightId: String?,
                           for user: String, at now: Date) throws -> NoteRecord {
        try createNote(in: document, bodyText: bodyText, richText: richText, projectIds: projectIds, userTagIds: userTagIds,
                       selectedSummaryIds: selectedSummaryIds, linkedHighlightId: linkedHighlightId, for: user, at: now,
                       by: unversioned(at: now))
    }

    @discardableResult
    public func updateNote(_ id: String, body: ((NoteRecord) throws -> NoteBody)?, projectIds: [String],
                           userTagIds: [String], selectedSummaryIds: [String], for user: String,
                           at now: Date) throws -> NoteRecord {
        try updateNote(id, body: body, projectIds: projectIds, userTagIds: userTagIds, selectedSummaryIds: selectedSummaryIds,
                       for: user, at: now, by: unversioned(at: now))
    }

    public func deleteNote(_ id: String, for user: String) throws {
        try deleteNote(id, for: user, by: unversioned())
    }
}

extension HighlightStore {
    public func createHighlight(in document: DocumentKey, start: Int, end: Int, colorTag: String,
                                selectedText: String, renderingVersion: String, for user: String,
                                at now: Date) throws -> HighlightRecord {
        try createHighlight(in: document, start: start, end: end, colorTag: colorTag, selectedText: selectedText,
                            renderingVersion: renderingVersion, for: user, at: now, by: unversioned(at: now))
    }

    @discardableResult
    public func recolorHighlight(_ id: String, to colorTag: String, for user: String) throws -> HighlightRecord {
        try recolorHighlight(id, to: colorTag, for: user, by: unversioned())
    }

    @discardableResult
    public func anchorHighlight(_ id: String, renderingVersion: String, span: (start: Int, end: Int)?,
                                for user: String) throws -> HighlightRecord {
        try anchorHighlight(id, renderingVersion: renderingVersion, span: span, for: user, by: unversioned())
    }

    public func deleteHighlight(_ id: String, for user: String) throws {
        try deleteHighlight(id, for: user, by: unversioned())
    }
}

extension TagStore {
    public func createTag(named name: String, for user: String, at now: Date) throws -> UserTagRecord {
        try createTag(named: name, for: user, at: now, by: unversioned(at: now))
    }

    @discardableResult
    public func renameTag(_ id: String, to name: String, for user: String, at now: Date) throws -> UserTagRecord {
        try renameTag(id, to: name, for: user, at: now, by: unversioned(at: now))
    }

    @discardableResult
    public func deleteTag(_ id: String, for user: String, at now: Date) throws -> TagChange {
        try deleteTag(id, for: user, at: now, by: unversioned(at: now))
    }

    @discardableResult
    public func mergeTag(_ id: String, into target: String, for user: String, at now: Date) throws -> TagChange {
        try mergeTag(id, into: target, for: user, at: now, by: unversioned(at: now))
    }

    /// The document's tags after the change, as the store answered before S38d: without the set's version.
    @discardableResult
    public func setTags(_ ids: [String], of document: DocumentKey, for user: String, at now: Date) throws -> [UserTagRecord] {
        try setTags(ids, of: document, for: user, at: now, by: unversioned(at: now)).tags
    }

    @discardableResult
    public func removeTag(_ id: String, from document: DocumentKey, for user: String) throws -> [UserTagRecord] {
        try removeTag(id, from: document, for: user, by: unversioned()).tags
    }
}

extension ProjectStore {
    @discardableResult
    public func deleteProject(_ id: String, for user: String) throws -> Bool {
        try deleteProject(id, for: user, by: unversioned())
    }

    public func mergeProject(_ id: String, into target: String, for user: String, at now: Date) throws {
        try mergeProject(id, into: target, for: user, at: now, by: unversioned(at: now))
    }
}

extension ResearchRowStore {
    @discardableResult
    public func addResearchRow(_ table: UserStoreSchema.Table, _ values: [String: SQLiteValue], for user: String,
                               outsideSearch: Bool) throws -> RecordVersion {
        try addResearchRow(table, values, for: user, outsideSearch: outsideSearch, by: unversioned())
    }

    @discardableResult
    public func updateResearchRow(_ table: UserStoreSchema.Table, id: String, _ values: [String: SQLiteValue], for user: String,
                                  outsideSearch: Bool) throws -> ExportRow? {
        try updateResearchRow(table, id: id, values, for: user, outsideSearch: outsideSearch, by: unversioned())
    }

    @discardableResult
    public func deleteResearchRow(_ table: UserStoreSchema.Table, id: String, for user: String, outsideSearch: Bool) throws -> Bool {
        try deleteResearchRow(table, id: id, for: user, outsideSearch: outsideSearch, by: unversioned())
    }
}

extension SearchSetStore {
    @discardableResult
    public func addSearchSet(_ table: SearchSetTable, _ values: [String: SQLiteValue], for user: String) throws -> RecordVersion {
        try addSearchSet(table, values, for: user, by: unversioned())
    }

    @discardableResult
    public func updateSearchSet(_ table: SearchSetTable, id: String, _ values: [String: SQLiteValue],
                                for user: String) throws -> ExportRow? {
        try updateSearchSet(table, id: id, values, for: user, by: unversioned())
    }

    @discardableResult
    public func deleteSearchSet(_ table: SearchSetTable, id: String, for user: String) throws -> Bool {
        try deleteSearchSet(table, id: id, for: user, by: unversioned())
    }
}

extension TeamStore where Self: SearchSetStore {
    /// Keeps a member's run that counted the search as it is.
    @discardableResult
    public func keepMemberSearchRun(_ freshness: String, of search: String, by member: String, in space: String) throws -> Bool {
        let parameters = try searchSet(.savedSearches, id: search, of: space)?.values["parameters_data"]?.text
        return try keepMemberSearchRun(freshness, of: search, counting: parameters, by: member, in: space)
    }
}

extension CollectionStore {
    @discardableResult
    public func addCollection(_ change: CollectionChange, for user: String) throws -> CollectionRows {
        try addCollection(change, for: user, by: unversioned())
    }

    @discardableResult
    public func changeCollection(_ id: String, for user: String,
                                 _ change: @Sendable (CollectionRows) throws -> CollectionChange?) throws -> CollectionRows? {
        try changeCollection(id, for: user, by: unversioned(), change)
    }

    @discardableResult
    public func deleteCollection(_ id: String, for user: String) throws -> Bool {
        try deleteCollection(id, for: user, by: unversioned())
    }
}

extension VisitPlanStore {
    @discardableResult
    public func addVisitPlan(_ change: VisitPlanChange, for user: String) throws -> VisitPlanRows {
        try addVisitPlan(change, for: user, by: unversioned())
    }

    @discardableResult
    public func changeVisitPlan(_ id: String, for user: String,
                                _ change: @Sendable (VisitPlanRows) throws -> VisitPlanChange?) throws -> VisitPlanRows? {
        try changeVisitPlan(id, for: user, by: unversioned(), change)
    }

    @discardableResult
    public func deleteVisitPlan(_ id: String, for user: String) throws -> Bool {
        try deleteVisitPlan(id, for: user, by: unversioned())
    }
}

extension SummaryStore {
    public func createOwnSummary(in document: DocumentKey, text: String, responseFormat: String, for user: String,
                                 at now: Date) throws -> SummaryRecord {
        try createOwnSummary(in: document, text: text, responseFormat: responseFormat, for: user, at: now, by: unversioned(at: now))
    }

    @discardableResult
    public func updateOwnSummary(_ id: String, text: String, for user: String, at now: Date) throws -> SummaryRecord {
        try updateOwnSummary(id, text: text, for: user, at: now, by: unversioned(at: now))
    }

    public func deleteOwnSummary(_ id: String, for user: String) throws {
        try deleteOwnSummary(id, for: user, by: unversioned())
    }
}

extension AnnotationReviewStore {
    @discardableResult
    public func recordDocumentReview(of document: DocumentKey, contentHash: String, changeKind: String?,
                                     for user: String, at now: Date) throws -> AnnotationReviewRecord {
        try recordDocumentReview(of: document, contentHash: contentHash, changeKind: changeKind, for: user, at: now,
                                 by: unversioned(at: now))
    }
}

extension ResearchImportStore {
    public func importResearch(for user: String, _ plan: (ResearchRows) throws -> [ImportWrite]) throws -> ResearchImportResult {
        try importResearch(for: user, by: unversioned(), plan)
    }
}
