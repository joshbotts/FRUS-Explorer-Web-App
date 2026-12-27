// The app's words and the lines of its code that the web takes for saved searches, working corpora,
// volume scopes and Checklist Mode (PLAN's S17e, and PLAN's rule for view code: "mirrored with a
// parity test that reads the app's source at the pin"), read from the app's source and from the web's
// at once: the Save Search and Saved Searches sheets and the window's bookmark buttons; the Save
// Working Corpus sheet, the window's banner and the filter's corpora and scopes; Browse's Working
// Corpora and My Scopes and the scope editor; the checklist's strip and toggle; and the rules mirrored,
// the lists' orders, the checklist's marks and anchor (web/src/search/checklist.ts), how a search finds its
// person again in an index that has numbered people anew (`SearchPerson`), and the capture's account of what
// it saved (`CorpusCapture`, the kit's `ResultSetScope`). A pin move that changes one fails here until the
// web follows it.

import FRUSCoreKit
import FRUSLightAPI
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct SearchSetParityTests {
    static func app(_ path: String) throws -> String {
        NoteViewParityTests.flattened(try NoteViewParityTests.read(NoteViewParityTests.app, path))
    }

    static func kit(_ path: String) throws -> String {
        NoteViewParityTests.flattened(try NoteViewParityTests.read(NoteViewParityTests.upstream, path))
    }

    static func web(_ path: String) throws -> String {
        NoteViewParityTests.flattened(try NoteViewParityTests.read(NoteViewParityTests.web, path))
    }

    static func server(_ path: String) throws -> String {
        NoteViewParityTests.flattened(try String(contentsOf: RepositoryFiles.root.appendingPathComponent(path), encoding: .utf8))
    }

    /// Each word the web takes, where the app's source writes it under its key, and in copy.ts's block
    /// where the screen reads it.
    @Test func theAppsWordsAreTheWebs() throws {
        let raw = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let blocks = try Dictionary(uniqueKeysWithValues: ["savedSearches", "corpora", "scopes", "checklist", "axes"].map {
            ($0, try NoteViewParityTests.block($0, of: raw))
        })
        let sheet = try Self.app("App/SearchSheet.swift")
        let save = try Self.app("Search/SaveSearchSheet.swift")
        let saved = try Self.app("Search/SavedSearchesView.swift")
        let capture = try Self.app("Search/SaveWorkingCorpusSheet.swift")
        let filter = try Self.app("Search/SearchFilterView.swift")
        let corpora = try Self.app("Browser/CorpusBrowseView.swift")
        let scopes = try Self.app("Browser/ScopeBrowseView.swift")
        let editor = try Self.app("Browser/ScopeEditorView.swift")
        // The checklist strip's words, in the kit since Copy-6m (FRUS-Explorer#2202). The browser keeps them: they answer
        // the reader's marks as they make them, with no request.
        let strip = try Self.kit("FRUSCoreKit/Search/ChecklistCopy.swift")
        let browser = try Self.app("App/MacCorpusBrowserWindow.swift")
        let questions = try Self.app("Settings/DeleteQuestion.swift")
        let words: [(source: String, file: String, key: String, value: String, block: String, web: String)] = [
            (sheet, "SearchSheet", "search.saveSearch.a11y", "Save this search", "savedSearches", "save: 'Save this search'"),
            (sheet, "SearchSheet", "search.saveSearch.help", "Save this search so you can quickly run it again", "savedSearches",
             "saveHelp: 'Save this search so you can quickly run it again'"),
            (sheet, "SearchSheet", "search.savedSearches.a11y", "Saved searches", "savedSearches", "open: 'Saved searches'"),
            (sheet, "SearchSheet", "search.savedSearches.help", "Browse and re-run your saved searches", "savedSearches",
             "openHelp: 'Browse and re-run your saved searches'"),
            (save, "SaveSearchSheet", "search.saveSearch.title", "Save Search", "savedSearches", "saveTitle: 'Save Search'"),
            (save, "SaveSearchSheet", "search.saveSearch.section", "Name", "savedSearches", "nameLabel: 'Name'"),
            (save, "SaveSearchSheet", "search.saveSearch.placeholder", "Name this search", "savedSearches", "namePlaceholder: 'Name this search'"),
            (save, "SaveSearchSheet", "search.saveSearch.query", "Query", "savedSearches", "queryLabel: 'Query'"),
            (save, "SaveSearchSheet", "search.saveSearch.save", "Save", "savedSearches", "saveButton: 'Save'"),
            (save, "SaveSearchSheet", "search.saveSearch.cancel", "Cancel", "savedSearches", "cancel: 'Cancel'"),
            (saved, "SavedSearchesView", "savedSearches.title", "Saved Searches", "savedSearches", "title: 'Saved Searches'"),
            (saved, "SavedSearchesView", "savedSearches.empty.title", "No Saved Searches", "savedSearches", "emptyTitle: 'No Saved Searches'"),
            (saved, "SavedSearchesView", "savedSearches.done", "Done", "savedSearches", "done: 'Done'"),
            (saved, "SavedSearchesView", "savedSearches.rename.title", "Rename", "savedSearches", "renameTitle: 'Rename'"),
            (saved, "SavedSearchesView", "savedSearches.rename.placeholder", "Name", "savedSearches", "renamePlaceholder: 'Name'"),
            (saved, "SavedSearchesView", "savedSearches.rename.save", "Save", "savedSearches", "renameSave: 'Save'"),
            (saved, "SavedSearchesView", "savedSearches.rename.cancel", "Cancel", "savedSearches", "renameCancel: 'Cancel'"),
            (saved, "SavedSearchesView", "savedSearches.row.rename", "Rename", "savedSearches", "rename: 'Rename'"),
            (saved, "SavedSearchesView", "savedSearches.row.delete", "Delete", "savedSearches", "delete: 'Delete'"),
            (saved, "SavedSearchesView", "savedSearches.row.new", "NEW", "savedSearches", "newBadge: 'NEW'"),
            // The question before one is deleted (L174), which names it, or asks "Delete Saved Search?" of one with no name, and
            // says which smart collections it supplies.
            (questions, "DeleteQuestion", "savedSearches.delete.title", "Delete Saved Search?", "savedSearches",
             "deleteTitle: (name: string) => (name.trim() === '' ? 'Delete Saved Search?' :"),
            (questions, "DeleteQuestion", "settings.delete.title.named %@", "Delete “%@”?", "savedSearches", "`Delete “${name.trim()}”?`),"),
            (questions, "DeleteQuestion", "savedSearches.delete.smartCollection %@",
             "This search supplies the documents for the smart collection “%@”, which will have none without it.", "savedSearches",
             "`This search supplies the documents for the smart collection “${name}”, which will have none without it.`,"),
            (questions, "DeleteQuestion", "savedSearches.delete.smartCollections.many",
             "This search supplies the documents for %@ smart collections, which will have none without it.", "savedSearches",
             "`This search supplies the documents for ${count.toLocaleString('en-US')} smart collections, which will have none without it.`,"),
            // The app's other devices lose it too. Nothing syncs from this server, and a team's other members lose it: the web
            // says what goes and what stays, a team's page for everyone (`spaces.teams`).
            (questions, "DeleteQuestion", "settings.delete.message.syncs", "The app deletes it on your other devices too, once they sync.",
             "savedSearches", "deleteMessage: 'The saved search is deleted. The documents it finds are not.'"),
            (questions, "DeleteQuestion", "common.delete", "Delete", "savedSearches", "deleteConfirm: 'Delete'"),
            (questions, "DeleteQuestion", "common.cancel", "Cancel", "savedSearches", "deleteCancel: 'Cancel'"),
            (sheet, "SearchSheet", "search.corpus.save", "Save as Working Corpus…", "corpora", "save: 'Save as Working Corpus…'"),
            (sheet, "SearchSheet", "search.corpus.save.help", "Save these results as a named working corpus you can search inside later",
             "corpora", "saveHelp: 'Save these results as a named working corpus you can search inside later'"),
            (sheet, "SearchSheet", "search.corpusScope.clear.help", "Leave this working corpus and search the full scope again", "corpora",
             "leaveHelp: 'Leave this working corpus and search the full scope again'"),
            (sheet, "SearchSheet", "search.corpusScope.clear.a11y", "Leave this working corpus", "corpora", "leave: 'Leave this working corpus'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.title", "Save Working Corpus", "corpora", "saveTitle: 'Save Working Corpus'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.name.header", "Name", "corpora", "nameHeader: 'Name'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.name.placeholder", "Corpus name", "corpora", "namePlaceholder: 'Corpus name'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.duplicate", "You already have a corpus with this name. Both will be kept.", "corpora",
             "duplicate: 'You already have a corpus with this name. Both will be kept.'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.provenance.header", "Captured", "corpora", "captured: 'Captured'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.documents", "Documents", "corpora", "documents: 'Documents'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.query", "From", "corpora", "from: 'From'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.narrowedBy", "Narrowed by", "corpora", "narrowedBy: 'Narrowed by'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.indexed", "Volumes indexed now", "corpora", "indexedNow: 'Volumes indexed now'"),
            (capture, "SaveWorkingCorpusSheet", "corpus.save.footer",
             "The set is fixed at capture. Re-running the query later may find different documents; this corpus will not change, which is what makes counts taken inside it reproducible.",
             "corpora",
             "footer: 'The set is fixed at capture. Re-running the query later may find different documents; this corpus will not change, which is what makes counts taken inside it reproducible.'"),
            (filter, "SearchFilterView", "search.section.workingCorpora", "My Working Corpora", "corpora", "filterTitle: 'My Working Corpora'"),
            (filter, "SearchFilterView", "search.corpus.clear", "Clear working corpus", "corpora", "clear: 'Clear working corpus'"),
            (corpora, "CorpusBrowseView", "browser.corpora.title", "Working Corpora", "corpora", "title: 'Working Corpora'"),
            (corpora, "CorpusBrowseView", "browser.corpora.empty.title", "No Working Corpora", "corpora", "emptyTitle: 'No Working Corpora'"),
            (corpora, "CorpusBrowseView", "browser.corpora.untitled", "Untitled Corpus", "corpora", "untitled: 'Untitled Corpus'"),
            (corpora, "CorpusBrowseView", "browser.corpora.row.help", "Browse this corpus’s documents, grouped by volume", "corpora",
             "rowHelp: 'Browse this corpus’s documents, grouped by volume'"),
            (corpora, "CorpusBrowseView", "browser.corpora.unavailable.title", "Corpus Unavailable", "corpora",
             "unavailableTitle: 'Corpus Unavailable'"),
            (filter, "SearchFilterView", "search.section.customScopes", "My Volume Scopes", "scopes", "filterTitle: 'My Volume Scopes'"),
            (filter, "SearchFilterView", "search.scope.custom.none", "No indexed volumes", "scopes", "noneIndexedRow: 'No indexed volumes'"),
            (filter, "SearchFilterView", "search.scope.custom.hint", "Fills the volume picker with this scope’s indexed volumes", "scopes",
             "applyHint: 'Fills the volume picker with this scope’s indexed volumes'"),
            (scopes, "ScopeBrowseView", "browser.scopes.title", "My Scopes", "scopes", "title: 'My Scopes'"),
            (scopes, "ScopeBrowseView", "browser.scopes.empty.title", "No Scopes Yet", "scopes", "emptyTitle: 'No Scopes Yet'"),
            (scopes, "ScopeBrowseView", "browser.scopes.new", "New Scope", "scopes", "new: 'New Scope'"),
            (scopes, "ScopeBrowseView", "browser.scopes.new.help", "Create an empty scope and choose its volumes", "scopes",
             "newHelp: 'Create an empty scope and choose its volumes'"),
            (scopes, "ScopeBrowseView", "browser.scopes.untitled", "Untitled Scope", "scopes", "untitled: 'Untitled Scope'"),
            (scopes, "ScopeBrowseView", "browser.scopes.row.empty", "No volumes yet", "scopes", "rowEmpty: 'No volumes yet'"),
            (scopes, "ScopeBrowseView", "browser.scopes.edit.help", "Rename this scope or change its volumes", "scopes",
             "editHelp: 'Rename this scope or change its volumes'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.title", "Edit Scope", "scopes", "editTitle: 'Edit Scope'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.name.header", "Name", "scopes", "nameHeader: 'Name'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.name.prompt", "Scope name", "scopes", "namePrompt: 'Scope name'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.clearName.a11y", "Clear the scope name", "scopes", "clearName: 'Clear the scope name'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.addVolumes", "Add Volumes…", "scopes", "addVolumes: 'Add Volumes…'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.addVolumes.help", "Choose volumes from the All Volumes catalog", "scopes",
             "addVolumesHelp: 'Choose volumes from the All Volumes catalog'"),
            // A volume the catalog can't name, in the server's for the app's "this device’s".
            (editor, "ScopeEditorView", "browser.scopeEditor.unresolved", "Not in this device’s catalog", "scopes",
             "unresolved: 'Not in this server’s catalog'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.picker.done", "Done", "scopes", "pickerDone: 'Done'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.picker.cancel", "Cancel", "scopes", "pickerCancel: 'Cancel'"),
            (editor, "ScopeEditorView", "browser.scopeEditor.unavailable.title", "Scope Unavailable", "scopes",
             "unavailableTitle: 'Scope Unavailable'"),
            (sheet, "SearchSheet", "search.checklist.short", "Checklist", "checklist", "toggle: 'Checklist'"),
            (sheet, "SearchSheet", "search.checklist.toggle", "Checklist Mode", "checklist", "toggleName: 'Checklist Mode'"),
            (sheet, "SearchSheet", "search.checklist.on.help", "Checklist review mode — hide results as you review them", "checklist",
             "onHelp: 'Checklist review mode — hide results as you review them'"),
            (sheet, "SearchSheet", "search.checklist.off.help", "Turn off Checklist Mode and show every result", "checklist",
             "offHelp: 'Turn off Checklist Mode and show every result'"),
            (sheet, "SearchSheet", "search.checklist.markReviewed", "Mark Reviewed", "checklist", "markReviewed: 'Mark Reviewed'"),
            (sheet, "SearchSheet", "search.checklist.allReviewed.title", "All Results Reviewed", "checklist",
             "allReviewedTitle: 'All Results Reviewed'"),
            (sheet, "SearchSheet", "search.checklist.allReviewed.detail", "You’ve reviewed every result. Turn off Checklist Mode to see them again.",
             "checklist", "allReviewedDetail: 'You’ve reviewed every result. Turn off Checklist Mode to see them again.'"),
            (strip, "ChecklistStrip", "search.checklist.nothingHidden", "Nothing hidden", "checklist", "nothingHidden: 'Nothing hidden'"),
            (strip, "ChecklistStrip", "search.checklist.markPage", "Mark Page Reviewed", "checklist", "markPage: 'Mark Page Reviewed'"),
            (strip, "ChecklistStrip", "search.checklist.markPage.help", "Hide every result on this page as reviewed", "checklist",
             "markPageHelp: 'Hide every result on this page as reviewed'"),
            (strip, "ChecklistStrip", "search.checklist.undo", "Undo", "checklist", "undo: 'Undo'"),
            (strip, "ChecklistStrip", "search.checklist.undo.help", "Bring back the results the last Mark Page Reviewed hid", "checklist",
             "undoHelp: 'Bring back the results the last Mark Page Reviewed hid'"),
            (browser, "MacCorpusBrowserWindow", "browser.scopes.title", "My Scopes", "axes", "scopes: 'My Scopes'"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.source, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(blocks[word.block]?.contains(word.web) == true, "copy.ts's \(word.block) block holds \(word.web)")
        }
        // The words with a count or a name in them, as the app formats them and copy.ts's functions say them.
        let formats: [(source: String, file: String, line: String, block: String, web: String)] = [
            (saved, "SavedSearchesView", #"String(localized: "savedSearches.row.fresh %@", defaultValue: "+%@ since last run"), fresh.formatted())"#,
             "savedSearches", "fresh: (count: number) => `+${count.toLocaleString('en-US')} since last run`"),
            (sheet, "SearchSheet", #"String(localized: "search.corpusScope.label %@", defaultValue: "Inside “%@”"), name)"#,
             "corpora", "inside: (name: string) => `Inside “${name}”`"),
            // The volume the scope holds in the singular for one, as the app counts it through `CountCopy`.
            (filter, "SearchFilterView", #"Text(CountCopy.phrase(scope.volumeIds.count, one: String(localized: "search.scope.custom.indexed.one", defaultValue: "%2$@ of %1$@ volume indexed"), many: String(localized: "search.scope.custom.indexed.many", defaultValue: "%2$@ of %1$@ volumes indexed"), then: [ids.count.formatted()]))"#,
             "scopes", "`${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'volume' : 'volumes'} indexed`"),
            // A row's count in the singular for one, the caption's since FRUS-Explorer#2187 and the label VoiceOver reads
            // since FRUS-Explorer#2185, through `CountCopy`.
            (corpora, "CorpusBrowseView", #"var parts = [CountCopy.documents(corpus.documentCount)]"#,
             "corpora", "rowCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`"),
            (corpora, "CorpusBrowseView", #"defaultValue: "captured from “\(PinnedResultBase.quotable(query))”")"#,
             "corpora", "capturedFrom: (query: string) => `captured from “${query}”`"),
            (corpora, "CorpusBrowseView", #"String(localized: "browser.corpora.row.a11y.v2", defaultValue: "\(name), \(CountCopy.documents(documents))")"#,
             "corpora", "rowLabel: (name: string, count: number) => `${name}, ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`"),
            (scopes, "ScopeBrowseView", #"String(localized: "browser.scopes.row.a11y.v2", defaultValue: "\(name), \(CountCopy.volumes(volumes))")"#,
             "scopes", "rowLabel: (name: string, count: number) => `${name}, ${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'}`"),
            (scopes, "ScopeBrowseView", #"defaultValue: "\(CountCopy.volumes(volumes)) · edited \(modified.formatted(date: .abbreviated, time: .omitted))")"#,
             "scopes", "`${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'}${edited ? ` · edited ${edited}` : ''}`"),
            (scopes, "ScopeBrowseView", #"defaultValue: "Edit \(ScopeAxis.displayName(scope))")"#, "scopes", "edit: (name: string) => `Edit ${name}`"),
            (scopes, "ScopeBrowseView", #"one: String(localized: "browser.scopes.drill.caption.one", defaultValue: "%@ volume in this scope, by volume number."), many: String(localized: "browser.scopes.drill.caption.many", defaultValue: "%@ volumes in this scope, by volume number."))"#,
             "scopes", "drillCaption: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'} in this scope, by volume number.`"),
            // The members the server's catalog can't name, for the app's "this device’s".
            (scopes, "ScopeBrowseView", #"String(localized: "browser.scopes.drill.missing", defaultValue: "Entries referencing volumes outside this device’s catalog: \(missing).")"#,
             "scopes", "drillMissing: (count: number) => `Entries referencing volumes outside this server’s catalog: ${count.toLocaleString('en-US')}.`"),
            // A corpus's deletion is asked for by the name the list shows. The app's message says that its other devices
            // lose it too, and nothing syncs from this server: the web says what stays, and ends in the app's last sentence.
            (questions, "DeleteQuestion", #"String(localized: "settings.delete.title.named %@", defaultValue: "Delete “%@”?")"#,
             "corpora", "deleteTitle: (name: string) => `Delete “${name}”?`"),
            (questions, "DeleteQuestion", #"message: String(localized: "corpora.delete.message.one", defaultValue: "The app deletes it on your other devices too, once they sync. Any corpora you made from it stay as they are."))"#,
             "corpora", "deleteMessage: 'The corpus is deleted. Its documents, and searches saved inside it, are not. Any corpora you made from it stay as they are.'"),
            (editor, "ScopeEditorView", #"defaultValue: "Volumes (\(scope.volumeIds.count))")"#,
             "scopes", "volumesHeader: (count: number) => `Volumes (${count.toLocaleString('en-US')})`"),
            (editor, "ScopeEditorView", #"defaultValue: "Remove \(volumeId) from this scope")"#,
             "scopes", "remove: (volumeId: string) => `Remove ${volumeId} from this scope`"),
            (strip, "ChecklistStrip", #"String(localized: "search.checklist.hiddenBanner.v2 %@", defaultValue: "%@ reviewed hidden"), count.formatted(.number.locale(locale)))"#,
             "checklist", "hidden: (count: number) => `${count.toLocaleString('en-US')} reviewed hidden`"),
            (strip, "ChecklistStrip", #"one: String(localized: "search.checklist.marked.one", defaultValue: "%@ result marked reviewed"), many: String(localized: "search.checklist.marked.many", defaultValue: "%@ results marked reviewed")"#,
             "checklist", "marked: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'result' : 'results'} marked reviewed`"),
            (strip, "ChecklistStrip", #"one: String(localized: "search.checklist.undone.one", defaultValue: "%@ result is back in the list"), many: String(localized: "search.checklist.undone.many", defaultValue: "%@ results are back in the list")"#,
             "checklist", "undone: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'result is' : 'results are'} back in the list`"),
        ]
        for format in formats {
            #expect(format.source.contains(format.line), "\(format.file) holds \(format.line)")
            #expect(blocks[format.block]?.contains(format.web) == true, "copy.ts's \(format.block) block holds \(format.web)")
        }
    }

    /// The question before a saved search is deleted (L174, the web's since S42a): a row's Delete only asks, and the question
    /// names the collections linked to the search as their list does, one by its name, with the comma after it set inside its
    /// quotation mark, and several by how many.
    @Test func theQuestionBeforeASavedSearchGoesIsTheApps() throws {
        NoteViewParityTests.expect(try Self.app("Search/SavedSearchesView.swift"), holds: [
            "deleting.ask(.about(search, in: modelContext), of: search.id)",
            ".asksToDelete(row: search.id, $deleting) {",
        ], file: "SavedSearchesView.swift")
        NoteViewParityTests.expect(try Self.app("Settings/DeleteQuestion.swift"), holds: [
            "#Predicate { $0.savedSearchId == id }",
            "smartCollections: linked.map { CollectionEditorNaming.listName(savedName: $0.name) })",
            #"if smartCollections.count == 1, let collection = smartCollections.first { parts.append(SemanticMapPlateScope.insideQuotes(String(format: String( localized: "savedSearches.delete.smartCollection %@","#,
            "let shown = name.trimmingCharacters(in: .whitespacesAndNewlines) guard !shown.isEmpty else { return unnamed }",
        ], file: "DeleteQuestion.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "listName = CollectionEditorNaming.listName(savedName: collection.name)",
            "savedSearchId = collection.savedSearchId?.uuidString",
        ], file: "Collections.swift")
        NoteViewParityTests.expect(try Self.web("search/SavedSearches.tsx"), holds: [
            "onClick={() => { setFailure(null); setDeleting(item); }}",
            "supplies={collections.data?.items.filter((collection) => collection.savedSearchId === deleting.id).map((collection) => collection.listName)}",
            "return supplies.length === 1 ? insideQuotes(copy.savedSearches.deleteCollection(only)) : copy.savedSearches.deleteCollections(supplies.length);",
        ], file: "SavedSearches.tsx")
    }

    /// The lists' orders, as the app's queries sort them and the server's routes sort them: saved
    /// searches newest first, corpora by their capture, scopes by their last edit, and in the filter's
    /// sections both by name.
    @Test func theListsAreInTheAppsOrders() throws {
        NoteViewParityTests.expect(try Self.app("Search/SavedSearchesView.swift"), holds: [
            #"@Query(sort: \SavedSearch.createdAt, order: .reverse) private var savedSearchCopies: [SavedSearch]"#,
        ], file: "SavedSearchesView.swift")
        NoteViewParityTests.expect(try Self.app("Browser/CorpusBrowseView.swift"), holds: [
            #"@Query(sort: \WorkingCorpus.capturedAt, order: .reverse) private var corpora: [WorkingCorpus]"#,
        ], file: "CorpusBrowseView.swift")
        NoteViewParityTests.expect(try Self.app("Browser/ScopeBrowseView.swift"), holds: [
            #"@Query(sort: \CustomVolumeScope.lastModified, order: .reverse) private var scopes: [CustomVolumeScope]"#,
        ], file: "ScopeBrowseView.swift")
        NoteViewParityTests.expect(try Self.app("Search/SearchFilterView.swift"), holds: [
            #"@Query(sort: \CustomVolumeScope.name) private var customScopes: [CustomVolumeScope]"#,
        ], file: "SearchFilterView.swift")
        let server = try Self.server("Sources/FRUSLightAPI/SavedSearches.swift")
            + (try Self.server("Sources/FRUSLightAPI/WorkingCorpora.swift")) + (try Self.server("Sources/FRUSLightAPI/VolumeScopes.swift"))
        NoteViewParityTests.expect(server, holds: [
            "let (x, y) = (a.element.search.createdAt ?? .distantPast, b.element.search.createdAt ?? .distantPast) return x != y ? x > y : a.offset < b.offset",
            "let (x, y) = (a.element.corpus.capturedAt ?? .distantPast, b.element.corpus.capturedAt ?? .distantPast) return x != y ? x > y : a.offset < b.offset",
            "let (x, y) = (a.element.scope.lastModified ?? .distantPast, b.element.scope.lastModified ?? .distantPast) return x != y ? x > y : a.offset < b.offset",
        ], file: "the server's routes")
        // A corpus's page: each volume's documents by date, a document with none by the volume's first, and those of one day
        // by number (`CorporaAxis.ordered(_:dates:volumeEarliest:)`).
        NoteViewParityTests.expect(try Self.app("Browser/CorpusBrowseView.swift"), holds: [
            "let date = sortKey(dateISO: dates[document.key], volumeEarliest: volumeEarliest)",
            "return (document, date, DocumentPlace(volumeId: document.volumeId, documentId: document.documentId))",
            "a.date == b.date ? a.place < b.place : a.date < b.date",
        ], file: "CorpusBrowseView.swift")
        NoteViewParityTests.expect(server, holds: [
            #"func sortKey(_ id: String) -> String { dates["\(volumeId)/\(id)"] ?? earliest ?? "9999" }"#,
            "(id, sortKey(id), DocumentPlace(volumeId: volumeId, documentId: id))",
            "a.date == b.date ? a.place < b.place : a.date < b.date",
        ], file: "WorkingCorpora.swift")
        let filters = try Self.web("search/WorkingCorpora.tsx")
        NoteViewParityTests.expect(filters, holds: [
            "const items = [...(corpora.data?.items ?? [])].sort((a, b) => a.name.localeCompare(b.name, 'en-US'));",
            "const items = [...(scopes.data?.items ?? [])].sort((a, b) => a.name.localeCompare(b.name, 'en-US'));",
        ], file: "WorkingCorpora.tsx")
    }

    /// The checklist's rules, as the app's `ReviewedMarks` and `ChecklistAnchor` keep them and
    /// checklist.ts mirrors them, with the kit's quotation marks the history writer compares by.
    @Test func theChecklistsRulesAreTheMirrors() throws {
        NoteViewParityTests.expect(try Self.app("Search/ReviewedMarks.swift"), holds: [
            "mutating func mark(_ key: String) { keys.insert(key) lastBulkBatch.remove(key) }",
            "let fresh = Set(newKeys).subtracting(keys) guard !fresh.isEmpty else { return [] } keys.formUnion(fresh) lastBulkBatch = fresh",
            "let batch = lastBulkBatch keys.subtract(batch) lastBulkBatch = []",
            "if lastBulkBatch.contains(key), !otherwiseHidden.contains(key) { count += 1 }",
            "structuredTerms = [ran.phrase ?? \"\", ran.prefixWildcard ?? \"\"] + ran.excludedTerms guard ran.runsAsFilterOnly else {",
            "subjectBucket: ran.subjectBucketKey ?? ran.subjectBucket.map(String.init))",
            // One person by the most durable handle two browses share: in the app their entry, and else the number. An address
            // has no entry, and the web's is the number and the name together, by which the server finds them.
            "if let mine = personAnchor, let theirs = other.personAnchor { return mine == theirs } if let mine = personRollupId, let theirs = other.personRollupId { return mine == theirs }",
            "if namesAPerson, !namesTheSamePerson(as: next) { return false }",
            "guard SearchHistoryWriter.isSameQuery(query, next.query), structuredTerms == next.structuredTerms else { return false }",
            "if let subjectRef, subjectRef != next.subjectRef { return false } if let subjectBucket, subjectBucket != next.subjectBucket { return false }",
        ], file: "ReviewedMarks.swift")
        NoteViewParityTests.expect(try Self.app("App/MacSearchViewModel.swift"), holds: [
            "checklistMode ? readSinceEnabledKeys.union(markedReviewedKeys) : []",
            "}).subtracting(readSinceEnabledKeys).count",
        ], file: "MacSearchViewModel.swift")
        NoteViewParityTests.expect(try Self.kit("FTS5Store/FTS5InlineQueryParser.swift"), holds: [
            #"private static let typographicDoubleQuotationMarks: Set<Character> = [ "\u{201C}", "\u{201D}", "\u{201E}", "\u{201F}", "\u{FF02}", "\u{00AB}", "\u{00BB}", ]"#,
        ], file: "FTS5InlineQueryParser.swift")
        NoteViewParityTests.expect(try Self.web("search/checklist.ts"), holds: [
            "const keys = new Set(marks.keys).add(key); const lastBulkBatch = new Set(marks.lastBulkBatch); lastBulkBatch.delete(key);",
            "const fresh = new Set([...newKeys].filter((key) => !marks.keys.has(key))); if (fresh.size === 0) return { marks, fresh };",
            "if (marks.lastBulkBatch.has(key) && !otherwiseHidden.has(key)) count += 1;",
            "const structuredTerms = [state.phrase ?? '', state.prefixWildcard ?? '', ...(state.excludedTerms ?? [])];",
            "browse: { personRollupId: state.personRollupId, personLabel: state.personLabel, subjectBucket: state.subjectBucketKey ?? state.subjectBucket, },",
            "if (mine.personRollupId !== next.personRollupId) return false; return mine.personLabel === undefined || next.personLabel === undefined || mine.personLabel === next.personLabel;",
            "if (mine.personRollupId !== undefined && !namesTheSamePerson(mine, next)) return false;",
            "if (normalizingQuotationMarks(anchor.query) !== normalizingQuotationMarks(next.query)) return false;",
            "if (mine.subjectBucket !== undefined && mine.subjectBucket !== next.subjectBucket) return false;",
            "return checklist.on ? new Set([...checklist.readSinceEnabled, ...checklist.marks.keys]) : new Set();",
            "const typographicDoubleQuotationMarks = new Set(['\\u201C', '\\u201D', '\\u201E', '\\u201F', '\\uFF02', '\\u00AB', '\\u00BB']);",
        ], file: "checklist.ts")
    }

    /// What a capture says of the rows it saved, as the kit's `ResultSetScope` says it (FRUS-Explorer#2202, Copy-6m, moved
    /// it into the kit): the server builds the kit's scope over the capture's values, as the Mac's sheet reads its view
    /// model's, and records its sentences, the sheet's two warnings and when the capture is partial.
    @Test func theCapturesAccountIsTheMirror() throws {
        NoteViewParityTests.expect(try Self.app("Search/SaveWorkingCorpusSheet.swift"), holds: [
            #"Array(Set(results.map { "\($0.volumeId)/\($0.documentId)" })).sorted()"#,
            "sourceQuery: queryText.isEmpty ? nil : queryText,",
            "sourceDescription: scope.captureProvenanceDescription,",
            "indexedVolumeCountAtCapture: indexedVolumeCount,",
            "wasTruncatedAtCapture: scope.isCapturePartial, totalMatchCountAtCapture: scope.totalMatchCount)",
        ], file: "SaveWorkingCorpusSheet.swift")
        // The Mac's scope: the rows loaded and shown, the fetch's ceiling, the count, a capture cut short, the route and
        // what narrowed the rows.
        NoteViewParityTests.expect(try Self.app("App/MacSearchViewModel.swift"), holds: [
            "ResultSetScope(loaded: results.count, shown: displayedResults.count, fetchLimit: lastFetchLimit, totalMatchCount: totalMatchCount,",
            "appliedCorpusTruncation: filterVM?.appliedWorkingCorpusTruncation, route: executedRoute,",
            "narrowing: ResultSetScope.narrowing(ofRowsSignedBy: filterSignatureOfTheRows, route: executedRoute, askedOf: semanticDisclosure?.filtersAskedOf))",
        ], file: "MacSearchViewModel.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/WorkingCorpora.swift"), holds: [
            #"keys = Array(Set(shown.map { "\($0.volumeId)/\($0.documentId)" })).sorted()"#,
            "if let layer { return layer.kit }",
            "return ResultSetScope(loaded: loaded, shown: shown, fetchLimit: Self.fetchLimit, totalMatchCount: isMeaning ? nil : total,",
            "appliedCorpusTruncation: insideTruncatedCorpus ? .truncated(total: nil) : nil, route: isMeaning ? .meaning : .keywords, narrowing: narrowing, locale: SearchItem.locale)",
            "var isCapturePartial: Bool { scope.isCapturePartial }",
            "var totalMatchCount: Int? { scope.totalMatchCount }",
            "var truncationWarning: String? { scope.captureTruncationWarning }",
            "var checklistWarning: String? { scope.captureChecklistWarning }",
            "var provenance: String { scope.captureProvenanceDescription }",
            "ResultSetScope.narrowing(ofRowsSignedBy: signature, route: route, askedOf: askedOf, resources: resources, locale: SearchItem.locale)",
        ], file: "WorkingCorpora.swift")
        // Each case's sentences are the kit's: a complete search, one the fetch cut short, one Checklist Mode hides rows of,
        // one narrowed and one inside a corpus cut short, in the server's locale with its counts grouped.
        let english = Locale(identifier: "en_US")
        // A match of exactly as many as the server keeps is whole: the count says so, not the ceiling.
        for (loaded, shown, total, narrowing, truncated) in [(3, 3, 3, [String](), false), (7_500, 7_500, 12_345, [], false),
                                                             (7_500, 7_500, 7_500, [], false), (40, 38, 40, ["within 2 volumes"], false),
                                                             (5, 5, 5, [], true)] {
            let kit = ResultSetScope(loaded: loaded, shown: shown, fetchLimit: SearchRequest.retainedLimit, totalMatchCount: total,
                                     documentsOnPage: shown, pageCount: 1,
                                     appliedCorpusTruncation: truncated ? .truncated(total: nil) : nil,
                                     route: .keywords, narrowing: narrowing, locale: english)
            #expect(kit.captureTruncationWarning == nil || kit.captureTruncationWarning?.contains(loaded.formatted(.number.locale(english))) == true)
            if shown < loaded {
                #expect(kit.captureChecklistWarning?.contains((loaded - shown).formatted(.number.locale(english))) == true)
            }
            #expect(kit.isCapturePartial == (total > loaded || truncated), "\(loaded) of \(total)")
            #expect(kit.captureProvenanceDescription.hasPrefix("Search results"), "\(kit.captureProvenanceDescription)")
        }
        // The app lists 15,000 of a search on every device, as many as a corpus holds. The server keeps the 7,500 the Mac's
        // window listed before it: a longer list is a step of its own, for the pages, the readings and the memory it takes.
        // A capture says where it was cut either way.
        NoteViewParityTests.expect(try Self.app("App/MacSearchViewModel.swift"), holds: [
            "init(listLimit: Int = SearchViewModel.listCeiling) { self.listLimit = listLimit lastFetchLimit = listLimit",
            "let fetchLimit = listLimit",
        ], file: "MacSearchViewModel.swift")
        NoteViewParityTests.expect(try Self.app("Search/SearchViewModel.swift"), holds: [
            "nonisolated static let searchHardLimit: Int = 15_000",
        ], file: "SearchViewModel.swift")
        #expect(SearchRequest.retainedLimit == 7_500)
    }

    /// How much of a corpus the served index holds, which the browser says over the counts that several routes send it: the
    /// kit's sentence for volumes on a server (`WorkingCorpusResolution.coverageDescription(for:)`), with its noun in the
    /// singular for a corpus of one. The volume's and a section's own pages say the same of their documents.
    @Test func theBrowsersCoverageIsTheKitsForAServer() throws {
        let raw = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let phrase = "`${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'document' : 'documents'} indexed on this server`"
        #expect(try NoteViewParityTests.block("corpora", of: raw).contains("coverage: (indexed: number, total: number) => \(phrase)"))
        #expect(try NoteViewParityTests.block("browse", of: raw).contains("documentCoverage: (indexed: number, total: number) => \(phrase)"))
        for (indexed, total) in [(0, 1), (1, 1), (0, 12), (2, 5), (267, 267)] {
            let kit = WorkingCorpusResolution(indexedKeys: (0..<indexed).map { "v1/d\($0)" }, totalCount: total, missingVolumeIds: [])
            let browsers = phrase.replacingOccurrences(of: "${indexed.toLocaleString('en-US')}", with: String(indexed))
                .replacingOccurrences(of: "${total.toLocaleString('en-US')}", with: String(total))
                .replacingOccurrences(of: "${total === 1 ? 'document' : 'documents'}", with: total == 1 ? "document" : "documents")
            #expect(browsers == "`\(kit.coverageDescription(for: .server))`")
        }
    }

    /// A recall, as the Mac's window runs one and stamps it: the saved parameters inside the window's
    /// corpus and under no gate of their own, and the stamp counted from the saved search's own search;
    /// and the Save Search sheet's name, its words trimmed of spaces and never empty.
    @Test func aRecallIsTheMacs() throws {
        NoteViewParityTests.expect(try Self.app("App/MacSearchViewModel.swift"), holds: [
            "parameters = params.runningInside(workingCorpus: filterVM?.appliedWorkingCorpusKeys)",
        ], file: "MacSearchViewModel.swift")
        NoteViewParityTests.expect(try Self.app("Search/SavedSearchFreshnessEvaluator.swift"), holds: [
            "current = await count(of: saved, service: service, people: people)",
            "saved.recordRun(matchCount: current.matches, indexedVolumeCount: indexedVolumeCount, byPerson: current.byPerson, device: device)",
            "let current = await count(of: saved, service: service, people: people)",
            "switch freshness.evaluation(currentCount: current.matches, byPerson: current.byPerson, device: device) {",
            // No count of Documents only from an index that can't tell front matter's two sorts apart.
            "guard canCount(parameters, indexVersion: service.pipeline.installedDateIndexVersion) else { return (nil, false) }",
            "parameters.documentTypeFilter != .documentsOnly || !parameters.includeFrontMatter || indexVersion >= IndexingPipeline.historicalFrontMatterIndexVersion",
        ], file: "SavedSearchFreshnessEvaluator.swift")
        NoteViewParityTests.expect(try Self.app("Search/SaveSearchSheet.swift"), holds: [
            "var offeredName: String { words.trimmingCharacters(in: .whitespaces) }",
            "let trimmed = text.trimmingCharacters(in: .whitespaces) return trimmed.isEmpty ? nil : trimmed",
        ], file: "SaveSearchSheet.swift")
        NoteViewParityTests.expect(try Self.web("search/searchState.ts"), holds: [
            "...validateSearch(search), workingCorpusId: current.workingCorpusId,",
        ], file: "searchState.ts")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/SavedSearches.swift"), holds: [
            "search = SearchRequest.formFields(parameters.runningInside(workingCorpus: nil))",
            "SavedSearch(held, recalling: await SearchPerson.recalling(held.search.parameters, among: served?.persons))",
            "let trimmed = name.trimmingCharacters(in: .whitespaces)",
            // One count, which a badge compares and a run stamps, with whether it is of a person found in the index. The
            // server's index is every reader's, so it names no device.
            "let current = await badgeCount(held.search.parameters, for: access.space, in: store, served: served, context: nil)",
            "held.run = SavedSearchFreshness.run(at: UserStoreDate.rounded(time), matchCount: current.matches, indexedVolumeCount: served.indexedVolumeIds.count, byPerson: current.byPerson)",
            "let current = await badgeCount(held.search.parameters, for: access.space, in: store, served: served, context: context)",
            "switch mark.evaluation(currentCount: current.matches, byPerson: current.byPerson) {",
            "guard canCount(parameters, indexVersion: served.corpus.summary.indexVersion) else { return (nil, false) }",
            "parameters.documentTypeFilter != .documentsOnly || !parameters.includeFrontMatter || indexVersion >= IndexingPipeline.historicalFrontMatterIndexVersion",
        ], file: "SavedSearches.swift")
    }

    /// How a search finds its person again in an index that has numbered people anew, as the app's `PersonRollupRefresh` has
    /// it (FRUS-Explorer#2210) and `SearchPerson` mirrors it: by the name it keeps and the person's entry, with the kit's
    /// lookup; keeping its name where they still have their number; for no one, by a number no one has, where no volume
    /// names them; and by the person one volume's id stands for, where it stands for one. A count is of a person found, and
    /// none is taken of one the index doesn't hold, or before it has gathered anyone.
    @Test func aPersonIsFoundAgainAsTheAppFindsThem() throws {
        NoteViewParityTests.expect(try Self.app("Models/PersonRollupRefresh.swift"), holds: [
            "static let personNotOnDevice = -1",
            "let ref = (ref ?? \"\").trimmingCharacters(in: .whitespaces) self.ref = ref.isEmpty ? nil : ref",
            "self.init(rollupId: match.person.rollupId, label: match.person.entry.name, anchor: match.anchor)",
            "guard let held = binding.rollupId else { if binding.ref == nil { updated.anchor = nil } return (updated, false) }",
            "updated.rollupId = current updated.anchor = found.anchor if binding.anchor != nil || (binding.label ?? \"\").isEmpty { updated.label = found.person.entry.name }",
            "return rebind(binding, found: try await store.person(rollupId: rollupId, name: binding.label, anchor: binding.anchor))",
            "if dropped { found = binding found.rollupId = PersonFilterBinding.personNotOnDevice } else if found.rollupId == binding.rollupId, let label = binding.label, !label.isEmpty { found.label = label }",
            "let people = (try? await store?.people(withEntry: ref, in: binding.anchor?.volumeId, named: binding.label)) ?? [] if people.count == 1 { return (PersonFilterBinding(people[0]), nil) }",
            "updated.personBinding = await PersonRollupRefresh.filterToRun(personBinding, using: store).binding",
        ], file: "PersonRollupRefresh.swift")
        NoteViewParityTests.expect(try Self.app("Search/SavedSearchFreshnessEvaluator.swift"), holds: [
            "let parameters = await saved.searchParameters.findingPerson(using: people)",
            "if person != nil, !holdsPeople || person == PersonFilterBinding.personNotOnDevice { return (nil, false) } return (try? await service.searchCount(parameters: parameters), person != nil)",
        ], file: "SavedSearchFreshnessEvaluator.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/SearchPerson.swift"), holds: [
            "static let nobody = -1",
            "let id = (parameters.personRef ?? \"\").trimmingCharacters(in: .whitespaces) return id.isEmpty ? nil : id",
            "found.personRef = nil found.personRollupId = only.person.rollupId found.personAnchor = only.anchor found.personLabel = only.person.entry.name",
            "found.personAnchor = nil return SearchPerson(found, .noPerson)",
            "found.personRollupId = current found.personAnchor = match.anchor if isNameless(parameters) || (parameters.personAnchor != nil && current != number) { found.personLabel = name }",
            "match = try await people.person(rollupId: number, name: parameters.personLabel, anchor: parameters.personAnchor)",
            "guard let match, let current = match.person.rollupId else { found.personRollupId = nobody return SearchPerson(found, .notHere) }",
            "let holders = try await people.people(withEntry: id, in: parameters.personAnchor?.volumeId, named: parameters.personLabel) guard holders.count == 1, let only = holders.first else { return SearchPerson(found, .noPerson) }",
        ], file: "SearchPerson.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/SavedSearches.swift"), holds: [
            "case .notHere, .notGathered: return (nil, false)",
            "return (try await count(person.parameters, for: space, in: store, served: served, context: context), person.standing == .found)",
        ], file: "SavedSearches.swift")
        // A search an address says is made ready in one place, for every route that reads one.
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/UserSearch.swift"), holds: [
            "return try await SearchPerson.find(parameters, among: served.persons).parameters",
        ], file: "UserSearch.swift")
        // What is kept of one, a corpus's documents or a history row's count, is found by a person looked for again once it
        // has run: everyone can be numbered again meanwhile, which no test can time from outside a route.
        for (file, line) in [
            ("WorkingCorpora.swift", "try await SearchPerson.running(parameters, among: served.persons) { person in async let results = served.retained.results(of: person.parameters, in: scoped) let total = try await served.recent.count(of: person.parameters, in: scoped)"),
            ("History.swift", "let count = try await SearchPerson.running(parameters, among: served.persons) { person in try await SavedSearchRoutes.count(person.parameters,"),
            ("MeaningSearch.swift", "return try await SearchPerson.running(parameters, among: served.persons) { person in try await ran(question, parameters: person.parameters,"),
            // A list held to search within is for a person of its own, whom each hold of it finds.
            ("SearchWithin.swift", "return try await SearchPerson.running(within.search.parameters, among: served.persons) { _ in let list = try await heldList(within, searcher: searcher, served: served, resources: resources, engine: engine) return try await SearchPerson.running(outside, among: served.persons) { person in try await ran(text, outside: person.parameters,"),
        ] {
            NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/\(file)"), holds: [line], file: file)
        }
    }
}
