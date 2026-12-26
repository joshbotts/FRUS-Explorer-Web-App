// Same Settings for Others… (L47; PLAN's S33f): a document's eight choices given to other documents of its collection,
// from the document's row in the outline, as the app's sheet gives them (`CollectionSameSettingsSheet`). Which eight
// travel, and that nothing else does, is the kit's rule (`CollectionEntryChoices`): never a document's title, its date
// line, which of its notes and highlights print, or its headnote's text; a choice that follows is given as following.
// Which documents can take them is the kit's (`CollectionSameSettings.targets(for:in:)`), and so is the line the copy
// writes (`doneSentence(count:changed:source:)`). The sheet's read says what is given, each of the eight as the source's
// settings show it, and lists the documents that can take them; the copy writes the chosen ones, and answers what its
// *Undo* writes back. The web's own: the copy is refused where it would give the source's own Summary only to a document
// with no summary stored, as that document's own setting is refused it, since this server writes no summary at export.
//
// App code mirrored here, held to its source by CollectionParityTests:
// - `CollectionSameSettingsWrite.apply(from:to:)` and `undo(_:in:)` (`CollectionSameSettingsSheet.swift`): each target
//   but the source, a document, keeps its eight as they were for *Undo* and takes the source's, counted as changed where
//   one of the eight differed; *Undo* writes back each one the collection still holds;
// - `CollectionEntry.takeSameSettings(_:)`: the kit's `CollectionEntryChoices.applied(to:)` over the entry's values;
// - the sheet's `choiceWords(_:of:)`: the source's own value in its words, else what it follows;
// - the sheet's `name(of:)`, `CollectionOwnSettings.rowName(_:headers:)`, and its `give(from:to:)`, whose line counts the
//   documents chosen that the collection still holds;
// - `CollectionEditorView.sameSettingsAction(for:)`: a row offers it only in a collection that takes documents by hand,
//   which the routes refuse otherwise; the browser's `sameSettingsOffered` mirrors the rest, another document entry.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import Synchronization

/// What *Same Settings for Others…* shows of a document (L47): its name, the eight it gives, and the documents that can
/// take them.
public struct SameSettingsSheet: Codable, Equatable, Sendable, ResponseEncodable {
    public var entryId: String
    /// The source's name, as its row in a setting's list of the rows that set their own names it
    /// (`CollectionOwnSettings.rowName(_:headers:)`).
    public var sourceName: String
    /// Each of the eight, in the kit's order (`CollectionEntryChoices.settings`): its name and the source's choice, in
    /// the words its settings show, its own value or what it follows.
    public var settings: [Setting]
    /// The documents that can take them, in the outline's order (`CollectionSameSettings.targets(for:in:)`).
    public var targets: [Target]

    public struct Setting: Codable, Equatable, Sendable {
        /// A `CollectionSetting` raw value.
        public var setting: String
        /// `CollectionSetting.displayName`.
        public var label: String
        public var value: String
    }

    public struct Target: Codable, Equatable, Sendable {
        public var entryId: String
        public var name: String
        public var volumeId: String
        public var documentId: String
    }
}

/// A document's own choices for the eight (`CollectionEntryChoices`), each absent where it follows: what *Undo* writes
/// back.
public struct CollectionEntryChoiceValues: Codable, Equatable, Sendable {
    public var bodyDepth: String?
    public var summaryPromptId: String?
    public var footnotes: Bool?
    public var sourceNote: Bool?
    public var seeAlso: Bool?
    public var notes: Bool?
    public var highlights: Bool?
    public var headnote: Bool?

    /// The eight, by the names a body gives them.
    enum CodingKeys: String, CodingKey, CaseIterable {
        case bodyDepth, summaryPromptId, footnotes, sourceNote, seeAlso, notes, highlights, headnote
    }

    init(_ choices: CollectionEntryChoices) {
        bodyDepth = choices.bodyDepth
        summaryPromptId = choices.summaryPromptId?.uuidString
        footnotes = choices.footnotes
        sourceNote = choices.sourceNote
        seeAlso = choices.seeAlso
        notes = choices.notes
        highlights = choices.highlights
        headnote = choices.headnote
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CollectionRoutes.PresetUndo.AnyKey.self)
        let known = Set(CodingKeys.allCases.map(\.rawValue))
        if let unknown = container.allKeys.map(\.stringValue).sorted().first(where: { !known.contains($0) }) {
            throw CollectionRoutes.invalidField("undo", "\(unknown) is not one of the eight a document's settings give.")
        }
        let fields = try decoder.container(keyedBy: CodingKeys.self)
        bodyDepth = try fields.decodeIfPresent(String.self, forKey: .bodyDepth)
        summaryPromptId = try fields.decodeIfPresent(String.self, forKey: .summaryPromptId)
        footnotes = try fields.decodeIfPresent(Bool.self, forKey: .footnotes)
        sourceNote = try fields.decodeIfPresent(Bool.self, forKey: .sourceNote)
        seeAlso = try fields.decodeIfPresent(Bool.self, forKey: .seeAlso)
        notes = try fields.decodeIfPresent(Bool.self, forKey: .notes)
        highlights = try fields.decodeIfPresent(Bool.self, forKey: .highlights)
        headnote = try fields.decodeIfPresent(Bool.self, forKey: .headnote)
    }

    /// The kit's choices, a prompt's id read in any letter case; one that names no id is refused.
    func choices() throws -> CollectionEntryChoices {
        let prompt = try summaryPromptId.map { given in
            guard let id = UUID(uuidString: given) else { throw CollectionRoutes.invalidField("undo", "\(given) is no prompt's id.") }
            return id
        }
        return CollectionEntryChoices(bodyDepth: bodyDepth, summaryPromptId: prompt, footnotes: footnotes, sourceNote: sourceNote,
                                      seeAlso: seeAlso, notes: notes, highlights: highlights, headnote: headnote)
    }
}

/// What a copy's *Undo* writes back (`CollectionSameSettingsWrite.Undo`): each target's own eight as they were, by its id.
public struct CollectionSameSettingsUndo: Codable, Equatable, Sendable {
    public var before: [Before]

    public struct Before: Codable, Equatable, Sendable {
        public var entryId: String
        public var choices: CollectionEntryChoiceValues
    }
}

/// What *Give These Settings* did: the collection as it then stands, the kit's line, and what its *Undo* writes back.
public struct CollectionSameSettingsEdit: Codable, Equatable, Sendable, ResponseEncodable {
    public var collection: CollectionDetail
    public var sentence: String
    public var undo: CollectionSameSettingsUndo
}

enum CollectionSameSettingsRoutes {
    /// *Give These Settings*: the documents chosen, by their entries' ids.
    struct Give: Decodable { let targets: [String] }

    /// A copy's *Undo*: what the copy's answer gave.
    struct Undo: Decodable { let undo: CollectionSameSettingsUndo }

    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, resources: ServerResources,
                    provider: ServedIndexProvider) {
        let store = services.store
        let now = services.now

        me.get("collections/:collectionId/entries/:entryId/same-settings") { request, context -> SameSettingsSheet in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let collection = try await CollectionRoutes.collection(try context.parameters.require("collectionId"), of: access.space, in: store)
            let index = try sourceIndex(try context.parameters.require("entryId"), in: collection)
            let entry = collection.entries[index]
            let targets = CollectionSameSettings.targets(for: entry.id, in: collection.entries)
            let headers = try await self.headers(of: [entry] + targets, provider: provider)
            let prompts = try await Blocking.run { try store.prompts(for: access.space.id) }
            let promptName: (UUID) -> String = { prompts[$0.uuidString] ?? CollectionEditing.promptNotFound }
            return SameSettingsSheet(
                entryId: entry.id.uuidString, sourceName: CollectionEditing.rowName(entry, headers: headers),
                settings: CollectionEntryChoices.settings.map { setting in
                    .init(setting: setting.rawValue, label: setting.displayName,
                          value: choiceWords(setting, of: index, in: collection, promptName: promptName))
                },
                targets: targets.map {
                    .init(entryId: $0.id.uuidString, name: CollectionEditing.rowName($0, headers: headers), volumeId: $0.volumeId,
                          documentId: $0.documentId)
                })
        }
        // *Give These Settings* (`CollectionSameSettingsSheet.give(from:to:)`): the documents chosen that can still take
        // them given the source's eight, with the kit's line and each one's eight as they were, for *Undo*. None of them
        // left, nothing is written; nor where the source's own Summary only would go to a document with no summary stored.
        me.post("collections/:collectionId/entries/:entryId/same-settings") { request, context -> CollectionSameSettingsEdit in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let entryId = try context.parameters.require("entryId")
            let body = try await JSONBody.decode(Give.self, from: request, fields: ["targets"])
            let chosen = Set(try body.targets.map { given in
                guard let target = UUID(uuidString: given) else { throw CollectionRoutes.invalidField("targets", "\(given) is no entry's id.") }
                return target
            })
            guard !chosen.isEmpty else { throw CollectionRoutes.invalidField("targets", "choose at least one document.") }
            // The source's heading and the chosen documents', read before the write, which name them in the line and in a
            // refusal; and the documents with a summary stored, which Summary only needs here.
            let held = try await CollectionRoutes.collection(id, of: access.space, in: store)
            let named = [held.entries[try sourceIndex(entryId, in: held)]] + held.entries.filter { chosen.contains($0.id) }
            let headers = try await self.headers(of: named, provider: provider)
            let summarized = try await CollectionRoutes.summarizedDocuments(of: access.space, in: store)
            let made = Mutex<(sentence: String, undo: CollectionSameSettingsUndo)?>(nil)
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                let index = try sourceIndex(entryId, in: collection)
                let source = collection.entries[index]
                let targets = CollectionSameSettings.targets(for: source.id, in: collection.entries).filter { chosen.contains($0.id) }
                guard !targets.isEmpty else {
                    throw APIProblem(.conflict, code: "TARGETS_GONE", detail: "None of the documents you chose is in the collection now.")
                }
                // The web's own: Summary only, the source's own depth, goes only to documents with a summary stored, as a
                // document's own setting is refused it otherwise (`CollectionRoutes.documentDepthNotOffered()`), since this
                // server writes no summary at export, where the app's does.
                if source.bodyDepthOverride == CollectionBodyDepth.summaryOnly.rawValue {
                    let without = targets.filter { !summarized.contains("\($0.volumeId)/\($0.documentId)") }
                    if !without.isEmpty { throw depthNotOffered(without.map { CollectionEditing.rowName($0, headers: headers) }) }
                }
                let applied = apply(from: source, to: Set(targets.map(\.id)), in: &collection.entries)
                let sentence = CollectionSameSettings.doneSentence(count: targets.count, changed: applied.changed,
                                                                   source: CollectionEditing.rowName(source, headers: headers))
                made.withLock { $0 = (sentence, applied.undo) }
            }
            guard let copy = made.withLock({ $0 }) else { throw CollectionRoutes.notFound(id) }
            return CollectionSameSettingsEdit(
                collection: try await CollectionRoutes.detail(rows, for: access.space, in: store, resources: resources,
                                                              provider: provider),
                sentence: copy.sentence, undo: copy.undo)
        }
        // A copy's *Undo* (`CollectionSameSettingsWrite.undo(_:in:)`): each target's eight written back as they were, for
        // those the collection still holds.
        me.post("collections/:collectionId/same-settings/undo") { request, context -> CollectionDetail in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("collectionId")
            let body = try await JSONBody.decode(Undo.self, from: request, fields: ["undo"])
            var before: [UUID: CollectionEntryChoices] = [:]
            for item in body.undo.before {
                guard let entry = UUID(uuidString: item.entryId) else {
                    throw CollectionRoutes.invalidField("undo", "\(item.entryId) is no entry's id.")
                }
                before[entry] = try item.choices.choices()
            }
            let held = before
            let rows = try await CollectionRoutes.changed(id, for: access.space, in: store, at: UserStoreDate.rounded(now()),
                                                          by: try access.edit(request, at: now())) { collection in
                undo(held, in: &collection.entries)
            }
            return try await CollectionRoutes.detail(rows, for: access.space, in: store, resources: resources,
                                                     provider: provider)
        }
    }

    // MARK: - The copy

    /// The source's place in a collection that takes documents by hand: a document entry. A smart collection's documents
    /// take no settings of their own in an export (#1619), so its rows offer none.
    static func sourceIndex(_ entryId: String, in collection: CollectionExport) throws -> Int {
        guard CollectionEditing.takesHandAddedEntries(collection) else {
            throw APIProblem(.conflict, code: "COLLECTION_IS_SMART", detail: "A smart collection’s documents take no settings of their own.")
        }
        let index = try CollectionEntryRoutes.index(of: entryId, in: collection)
        guard collection.entries[index].entryKind == .document else {
            throw APIProblem(.conflict, code: "NOT_A_DOCUMENT", detail: "Only a document gives its settings to others.")
        }
        return index
    }

    /// Summary only, the source's own depth, refused for the documents chosen that have no summary stored, as a
    /// document's own setting is refused it: named by their rows, three at most, as the export's refusal names them
    /// (`SummariesNotStored`), with the app's reason.
    static func depthNotOffered(_ names: [String]) -> APIProblem {
        let quoted = names.prefix(3).map { "“\($0)”" }
        let named = switch names.count {
        case 1: "\(quoted[0]) has none stored"
        case 2: "\(quoted[0]) and \(quoted[1]) have none stored"
        case 3: "\(quoted[0]), \(quoted[1]), and \(quoted[2]) have none stored"
        default: "\(quoted.joined(separator: ", ")), and \(names.count - 3) other \(names.count == 4 ? "document" : "documents") have none stored"
        }
        return APIProblem(.conflict, code: "DEPTH_NOT_OFFERED",
                          detail: "Summary only shows each document's summary, and \(named). \(SummariesNotStored.appsReason)")
    }

    /// `CollectionSameSettingsWrite.apply(from:to:)`: each entry of `entries` among `targets` but the source, a document,
    /// keeps its eight as they were and takes the source's (`CollectionEntry.takeSameSettings(_:)`); answers *Undo* and how
    /// many of them had another choice for one of the eight.
    static func apply(from source: CollectionEntryExport, to targets: Set<UUID>,
                      in entries: inout [CollectionEntryExport]) -> (undo: CollectionSameSettingsUndo, changed: Int) {
        let choices = CollectionEntryChoices(of: source)
        var before: [CollectionSameSettingsUndo.Before] = []
        var changed = 0
        for index in entries.indices where targets.contains(entries[index].id) {
            let target = entries[index]
            guard target.id != source.id && target.entryKind == .document else { continue }
            let own = CollectionEntryChoices(of: target)
            before.append(.init(entryId: target.id.uuidString, choices: CollectionEntryChoiceValues(own)))
            if !own.differences(from: choices).isEmpty { changed += 1 }
            entries[index] = choices.applied(to: target)
        }
        return (CollectionSameSettingsUndo(before: before), changed)
    }

    /// `CollectionSameSettingsWrite.undo(_:in:)`: writes back each entry's choices as they were before the copy, for those
    /// `entries` still holds.
    static func undo(_ before: [UUID: CollectionEntryChoices], in entries: inout [CollectionEntryExport]) {
        for index in entries.indices {
            if let choices = before[entries[index].id] { entries[index] = choices.applied(to: entries[index]) }
        }
    }

    /// The sheet's `choiceWords(_:of:)`: the source's choice for `setting` in the words its settings show, its own value
    /// (`CollectionOwnSettings.valueName`), or what it follows (`followedWords`).
    static func choiceWords(_ setting: CollectionSetting, of index: Int, in collection: CollectionExport,
                            promptName: (UUID) -> String) -> String {
        let entry = collection.entries[index]
        if CollectionEditing.ownValue(setting, of: entry) != nil {
            return CollectionEditing.valueName(setting, of: entry, promptName: promptName)
        }
        return CollectionEditing.followedWords(setting, of: index, in: collection, promptName: promptName)
    }

    /// The headers the served index gives `entries`' documents, keyed `volumeId/documentId`, which name a row with no
    /// title of the reader's, as the editor's `documentHeaders` does.
    static func headers(of entries: [CollectionEntryExport], provider: ServedIndexProvider) async throws -> [String: String] {
        let keys = entries.map { DocumentKey(volumeId: $0.volumeId, documentId: $0.documentId) }
        return await CollectionRoutes.documentFacts(keys, provider: provider).compactMapValues(\.header)
    }
}
