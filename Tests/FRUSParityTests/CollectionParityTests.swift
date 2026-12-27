// The app's words and the lines of its code the web takes for collections and their editor (PLAN's
// S18d, and PLAN's rule for view code: "mirrored with a parity test that reads the app's source at the
// pin"), read from the app's source, the kit's and the web's at once: the Collections tab, the New
// Collection sheet, the Add to Collection picker, the Research rail's Collections section and the
// selection bar's Excerpt; the editor's Contents, Add menu, Sort by Date, rows and chips; Collection
// settings with the presets and the composition; the entry inspector; Add Documents and Add
// Highlighted Passages; and the rules mirrored, the server's over the export's values
// (CollectionEditing.swift, Collections.swift, CollectionEntries.swift) and the browser app's over the
// server's answers (web/src/collections/collectionRules.ts). A pin move that changes one fails here
// until the web follows it.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@testable import FRUSLightAPI

@Suite struct CollectionParityTests {
    static func app(_ path: String) throws -> String { try SearchSetParityTests.app(path) }
    static func kit(_ path: String) throws -> String { try SearchSetParityTests.kit(path) }
    static func web(_ path: String) throws -> String { try SearchSetParityTests.web(path) }
    static func server(_ path: String) throws -> String { try SearchSetParityTests.server(path) }

    /// Each word the web takes, where the app's or the kit's source writes it under its key, and in
    /// copy.ts's block where the screen reads it.
    @Test func theAppsWordsAreTheWebs() throws {
        let raw = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let blocks = try Dictionary(uniqueKeysWithValues: ["app", "collections", "collectionEditor", "collectionSettings", "collectionInspector",
                                                           "addHighlights", "addDocuments", "collectionSameSettings"].map {
            ($0, try NoteViewParityTests.block($0, of: raw))
        })
        let tabs = try Self.app("App/MainTabView.swift")
        let list = try Self.app("Collections/CollectionListView.swift")
        let model = try Self.app("Models/Collection.swift")
        let picker = try Self.app("Collections/CollectionPickerSheet.swift")
        // The picker's and the list's words Copy-6m moved into the kit (FRUS-Explorer#2202): the browser keeps those its own
        // state says, each held here; a row's count is the server's (`CollectionListItem.countLine`).
        let pickerCopy = try Self.kit("FRUSCoreKit/Collections/CollectionPickerCopy.swift")
        let screenCopy = try Self.kit("FRUSCoreKit/Collections/CollectionScreenCopy.swift")
        let rail = try Self.app("DocumentView/ResearchRailView.swift")
        let bar = try Self.app("DocumentView/FloatingSelectionBar.swift")
        let editor = try Self.app("Collections/CollectionEditorView.swift")
        let preview = try Self.app("Collections/CollectionPreviewView.swift")
        let data = try Self.app("Collections/CollectionEntryData.swift")
        let rows = try Self.app("Collections/CollectionEntryRows.swift")
        let composition = try Self.app("Collections/CollectionCompositionRows.swift")
        let sameSettings = try Self.app("Collections/CollectionSameSettingsSheet.swift")
        let inspector = try Self.app("Collections/CollectionEntryInspector.swift")
        let excerpts = try Self.app("Collections/CollectionExcerpts.swift")
        let passages = try Self.app("Collections/CollectionSelectedPassages+App.swift")
        let addDocuments = try Self.app("Collections/CollectionAddDocumentsSheet.swift")
        let outline = try Self.app("Collections/CollectionOutline+App.swift")
        // The kit's words for a setting's values, which step 1's lists and the inspector's choices print (L44).
        let settingKit = try Self.kit("FRUSCoreKit/Collections/CollectionExporter.swift")
        let exporter = try Self.kit("FRUSCoreKit/Collections/CollectionExporter.swift")
        let blocksKit = try Self.kit("FRUSCoreKit/Collections/CollectionGeneratedBlockType.swift")
        let naming = try Self.kit("FRUSCoreKit/Collections/CollectionEditorNaming.swift")
        let words: [(source: String, file: String, key: String, value: String, block: String, web: String)] = [
            (tabs, "MainTabView", "tab.collections", "Collections", "app", "collections: 'Collections'"),
            (list, "CollectionListView", "collections.nav.title", "Collections", "collections", "title: 'Collections'"),
            (list, "CollectionListView", "collections.toolbar.new", "New Collection", "collections", "new: 'New Collection'"),
            (list, "CollectionListView", "collections.toolbar.new.accessibility", "Create new collection", "collections",
             "newLabel: 'Create new collection'"),
            (list, "CollectionListView", "collections.empty.title", "No Collections", "collections", "emptyTitle: 'No Collections'"),
            (list, "CollectionListView", "collections.empty.description", "Create a collection to group documents for export.", "collections",
             "emptyDetail: 'Create a collection to group documents for export.'"),
            (list, "CollectionListView", "collections.empty.action", "New Collection", "collections", "emptyAction: 'New Collection'"),
            (list, "CollectionListView", "collections.filterBanner.showAll", "Show All", "collections", "showAll: 'Show All'"),
            (list, "CollectionListView", "collections.filterBanner.untitledProject", "Untitled Project", "collections",
             "untitledProject: 'Untitled Project'"),
            (list, "CollectionListView", "collection.duplicate.action", "Duplicate", "collections", "duplicate: 'Duplicate'"),
            // A row's Rename and its Rename Collection alert, and the question before a delete (FRUS-Explorer#1831).
            // A row's first action since L35 (FRUS-Explorer#2049), the export sheet from the list (PLAN's S33f).
            (list, "CollectionListView", "collection.editor.actions.export", "Export…", "collections", "export: 'Export…'"),
            (list, "CollectionListView", "common.rename", "Rename", "collections", "rename: 'Rename'"),
            (list, "CollectionListView", "collection.rename.title", "Rename Collection", "collections", "renameTitle: 'Rename Collection'"),
            (list, "CollectionListView", "collection.editor.name.placeholder", "Collection Name", "collections",
             "renamePlaceholder: 'Collection Name'"),
            (list, "CollectionListView", "common.cancel", "Cancel", "collections", "renameCancel: 'Cancel'"),
            (list, "CollectionListView", "common.save", "Save", "collections", "renameSave: 'Save'"),
            // Nothing here syncs to a reader's other devices, so this question and an entry's, below, leave them out.
            (model, "Collection", "collection.delete.confirm.message.one",
             "Its section headings, note blocks and headnotes go with it, on your other devices too once they sync. The documents in it, and your notes and highlights on them, stay.",
             "collections",
             "deleteMessage: 'Its section headings, note blocks and headnotes go with it. The documents in it, and your notes and highlights on them, stay.'"),
            (model, "Collection", "common.delete", "Delete", "collections", "deleteConfirm: 'Delete'"),
            (list, "CollectionListView", "common.cancel", "Cancel", "collections", "deleteCancel: 'Cancel'"),
            (model, "Collection", "collection.smart.listLabel", "Smart collection", "collections", "smartLabel: 'Smart collection'"),
            (model, "Collection", "collection.picker.smart", "Smart collection. Its documents come from its saved search.", "collections",
             "smartSentence: 'Smart collection. Its documents come from its saved search.'"),
            (pickerCopy, "CollectionPickerCopy", "collection.picker.nav.title", "Add to Collection", "collections", "pickerTitle: 'Add to Collection'"),
            (picker, "CollectionPickerSheet", "collection.picker.title.excerpt", "Add Excerpt to Collection", "collections",
             "pickerTitleExcerpt: 'Add Excerpt to Collection'"),
            (picker, "CollectionPickerSheet", "collection.picker.newCollection", "New Collection", "collections", "pickerNew: 'New Collection'"),
            (picker, "CollectionPickerSheet", "collection.picker.newCollection.help", "Create a new collection", "collections",
             "pickerNewHelp: 'Create a new collection'"),
            (picker, "CollectionPickerSheet", "collection.picker.search.placeholder", "Search collections…", "collections",
             "pickerSearch: 'Search collections…'"),
            (picker, "CollectionPickerSheet", "collection.picker.empty", "No Collections", "collections", "pickerEmpty: 'No Collections'"),
            (picker, "CollectionPickerSheet", "collection.picker.empty.hint", "Use the button above to create one.", "collections",
             "pickerEmptyHint: 'Use the button above to create one.'"),
            (picker, "CollectionPickerSheet", "collection.picker.cancel", "Cancel", "collections", "pickerCancel: 'Cancel'"),
            (picker, "CollectionPickerSheet", "collection.picker.added.a11y", "Added", "collections", "pickerAdded: 'Added'"),
            // A document the collection held, since FRUS-Explorer#1941 (L19): its mark, and the mark's spoken name.
            (pickerCopy, "CollectionPickerCopy", "collection.picker.alreadyIn.mark", "Already here", "collections",
             "pickerAlreadyIn: 'Already here'"),
            (pickerCopy, "CollectionPickerCopy", "collection.picker.alreadyIn.a11y", "Already in this collection", "collections",
             "pickerAlreadyInLabel: 'Already in this collection'"),
            (pickerCopy, "CollectionPickerCopy", "collection.picker.addFailed.title", "Not Added", "collections", "addFailedTitle: 'Not Added'"),
            (rail, "ResearchRailView", "panel.collections.title", "Collections", "collections", "railTitle: 'Collections'"),
            (rail, "ResearchRailView", "panel.collections.empty", "Not in any collection yet.", "collections",
             "railEmpty: 'Not in any collection yet.'"),
            (rail, "ResearchRailView", "panel.collections.add", "Add to Collection", "collections", "railAdd: 'Add to Collection'"),
            (bar, "FloatingSelectionBar", "selectionBar.excerpt", "Excerpt", "collections", "excerpt: 'Excerpt'"),
            (naming, "CollectionEditorNaming", "collection.untitled.name", "Untitled Collection", "collectionEditor", "untitled: 'Untitled Collection'"),
            (editor, "CollectionEditorView", "collection.editor.docs.header", "Contents", "collectionEditor", "contents: 'Contents'"),
            (editor, "CollectionEditorView", "collection.editor.docs.empty",
             "No content yet. Add documents, headings, notes, and apparatus from the toolbar above.", "collectionEditor",
             "empty: 'No content yet. Add documents, headings, notes, and apparatus from the toolbar above.'"),
            (editor, "CollectionEditorView", "collection.add.menu.label", "Add", "collectionEditor", "add: 'Add'"),
            (editor, "CollectionEditorView", "collection.add.menu",
             "Add documents, a section heading, a note block, highlighted passages, or an apparatus block", "collectionEditor",
             "addLabel: 'Add documents, a section heading, a note block, highlighted passages, or an apparatus block'"),
            (editor, "CollectionEditorView", "collection.editor.addDocuments.button", "Add Documents…", "collectionEditor",
             "addDocuments: 'Add Documents…'"),
            (editor, "CollectionEditorView", "collection.add.heading", "Add Section Heading", "collectionEditor", "addHeading: 'Add Section Heading'"),
            (editor, "CollectionEditorView", "collection.add.prose", "Add Note Block", "collectionEditor", "addProse: 'Add Note Block'"),
            (editor, "CollectionEditorView", "collection.add.highlights", "Add Highlighted Passages…", "collectionEditor",
             "addHighlights: 'Add Highlighted Passages…'"),
            (editor, "CollectionEditorView", "collection.add.apparatus", "Apparatus", "collectionEditor", "apparatus: 'Apparatus'"),
            (editor, "CollectionEditorView", "collection.sort.date", "Sort by Date", "collectionEditor", "sortByDate: 'Sort by Date'"),
            (editor, "CollectionEditorView", "collection.editor.settings.title", "Collection settings", "collectionEditor",
             "settings: 'Collection settings'"),
            (data, "CollectionEntryData", "collection.sort.date.scope.whole", "Across the Whole Collection", "collectionEditor",
             "sortWhole: 'Across the Whole Collection'"),
            // What each scope can do to the reader's sections, its item's second line (L173).
            (data, "CollectionEntryData", "collection.sort.date.scope.whole.detail", "Documents can move to another section",
             "collectionEditor", "sortWholeDetail: 'Documents can move to another section'"),
            (data, "CollectionEntryData", "collection.sort.date.scope.sections", "Within Each Section", "collectionEditor",
             "sortSections: 'Within Each Section'"),
            (data, "CollectionEntryData", "collection.sort.date.scope.sections.detail", "Documents stay in their sections",
             "collectionEditor", "sortSectionsDetail: 'Documents stay in their sections'"),
            (rows, "CollectionEntryRows", "collection.section.expand", "Expand section", "collectionEditor", "expandSection: 'Expand section'"),
            (rows, "CollectionEntryRows", "collection.section.collapse", "Collapse section", "collectionEditor", "collapseSection: 'Collapse section'"),
            (rows, "CollectionEntryRows", "collection.heading.placeholder", "Section heading", "collectionEditor",
             "headingPlaceholder: 'Section heading'"),
            (rows, "CollectionEntryRows", "collection.section.configure", "Section defaults", "collectionEditor", "sectionDefaults: 'Section defaults'"),
            (rows, "CollectionEntryRows", "collection.section.inspect.help", "Set export defaults for every document in this section",
             "collectionEditor", "sectionDefaultsHelp: 'Set export defaults for every document in this section'"),
            (rows, "CollectionEntryRows", "collection.section.delete.confirm.title", "Delete Section?", "collectionEditor",
             "deleteSectionTitle: 'Delete Section?'"),
            (rows, "CollectionEntryRows", "collection.section.delete.confirm.action", "Delete Section", "collectionEditor",
             "deleteSectionAction: 'Delete Section'"),
            (rows, "CollectionEntryRows", "collection.section.rename", "Rename", "collectionEditor", "rename: 'Rename'"),
            (rows, "CollectionEntryRows", "collection.section.defaults", "Section Defaults…", "collectionEditor",
             "sectionDefaultsMenu: 'Section Defaults…'"),
            (rows, "CollectionEntryRows", "collection.section.indent", "Indent", "collectionEditor", "indent: 'Indent'"),
            (rows, "CollectionEntryRows", "collection.section.outdent", "Outdent", "collectionEditor", "outdent: 'Outdent'"),
            (rows, "CollectionEntryRows", "collection.section.deleteHeadingOnly", "Delete Heading Only", "collectionEditor",
             "deleteHeadingOnly: 'Delete Heading Only'"),
            (rows, "CollectionEntryRows", "collection.section.deleteSection", "Delete Section", "collectionEditor", "deleteSection: 'Delete Section'"),
            // A row's remove, by its kind, as the trash button names it since FRUS-Explorer#1941 (L19); a heading's are the
            // section menu's. The web's `remove` and `removeHelp` records each hold the four.
            (rows, "CollectionEntryRows", "collection.entry.delete.a11y.prose", "Delete note block", "collectionEditor",
             "prose: 'Delete note block'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.a11y.excerpt", "Remove excerpt", "collectionEditor",
             "excerpt: 'Remove excerpt'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.a11y.generated", "Remove block", "collectionEditor",
             "generated: 'Remove block'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.a11y.document", "Remove document", "collectionEditor",
             "document: 'Remove document'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.help.prose", "Delete this note block and its text", "collectionEditor",
             "prose: 'Delete this note block and its text'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.help.excerpt", "Remove this excerpt from the collection",
             "collectionEditor", "excerpt: 'Remove this excerpt from the collection'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.help.generated", "Remove this block from the collection",
             "collectionEditor", "generated: 'Remove this block from the collection'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.help", "Remove this document from the collection", "collectionEditor",
             "document: 'Remove this document from the collection'"),
            // A row's question before its delete takes the reader's work, since FRUS-Explorer#1941 (L19): its title, its action
            // and its message for what the row holds, each under the holding's name in the web's three records, and its Cancel.
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.title.prose", "Delete Note Block?", "collectionEditor",
             "noteBlockText: 'Delete Note Block?'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.title.heading", "Delete Heading?", "collectionEditor",
             "sectionDefaults: 'Delete Heading?'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.title.document", "Remove Document?", "collectionEditor",
             "documentHeadnote: 'Remove Document?', documentSettings: 'Remove Document?'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.action.prose", "Delete Note Block", "collectionEditor",
             "noteBlockText: 'Delete Note Block',"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.action.heading", "Delete Heading", "collectionEditor",
             "sectionDefaults: 'Delete Heading',"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.action.document", "Remove Document", "collectionEditor",
             "documentHeadnote: 'Remove Document', documentSettings: 'Remove Document',"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.message.prose",
             "Its text goes with it, on your other devices too once they sync.", "collectionEditor",
             "noteBlockText: 'Its text goes with it.'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.message.heading",
             "Its section defaults go with it, on your other devices too once they sync. The entries under it stay.", "collectionEditor",
             "sectionDefaults: 'Its section defaults go with it. The entries under it stay.'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.message.headnote",
             "Its headnote and its settings in this collection go with it, on your other devices too once they sync. The document, and your notes and highlights on it, stay.",
             "collectionEditor",
             "documentHeadnote: 'Its headnote and its settings in this collection go with it. The document, and your notes and highlights on it, stay.'"),
            (rows, "CollectionEntryRows", "collection.entry.delete.confirm.message.settings",
             "Its settings in this collection go with it, on your other devices too once they sync. The document, and your notes and highlights on it, stay.",
             "collectionEditor",
             "documentSettings: 'Its settings in this collection go with it. The document, and your notes and highlights on it, stay.'"),
            (rows, "CollectionEntryRows", "common.cancel", "Cancel", "collectionEditor", "entryDeleteCancel: 'Cancel'"),
            (rows, "CollectionEntryRows", "collection.entry.configure", "Configure", "collectionEditor", "configure: 'Configure'"),
            (rows, "CollectionEntryRows", "collection.entry.configure.hint", "Opens this document’s settings", "collectionEditor",
             "configureHint: 'Opens this document’s settings'"),
            (rows, "CollectionEntryRows", "collection.entry.moveUp", "Move Up", "collectionEditor", "moveUp: 'Move Up'"),
            (rows, "CollectionEntryRows", "collection.entry.moveDown", "Move Down", "collectionEditor", "moveDown: 'Move Down'"),
            (rows, "CollectionEntryRows", "collection.entry.openDocument", "Open Document", "collectionEditor", "openDocument: 'Open Document'"),
            // A document's row gives its settings to others (L47, FRUS-Explorer#2092, PLAN's S33f).
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.action", "Same Settings for Others…", "collectionEditor",
             "sameSettings: 'Same Settings for Others…'"),
            (rows, "CollectionEntryRows", "collection.entry.duplicate", "Also in collection", "collectionEditor", "duplicate: 'Also in collection'"),
            (rows, "CollectionEntryRows", "collection.entry.generated.unsupported", "Unsupported block", "collectionEditor",
             "generatedUnsupported: 'Unsupported block'"),
            // The app's reader updates the app. A server's is updated by the person who runs it, here and for an entry below.
            (rows, "CollectionEntryRows", "collection.entry.generated.unsupported.detail", "Update FRUS Explorer to resolve this block.",
             "collectionEditor", "generatedUnsupportedDetail: 'This server needs an update to resolve this block.'"),
            (rows, "CollectionEntryRows", "collection.entry.generated.caption",
             "Generated from this collection’s documents at export and in the preview.", "collectionEditor",
             "generatedCaption: 'Generated from this collection’s documents at export and in the preview.'"),
            (rows, "CollectionEntryRows", "collection.entry.unrecognized.title", "Unsupported entry", "collectionEditor",
             "unrecognizedTitle: 'Unsupported entry'"),
            (rows, "CollectionEntryRows", "collection.entry.unrecognized.detail", "Update FRUS Explorer to view this entry.", "collectionEditor",
             "unrecognizedDetail: 'This server needs an update to show this entry.'"),
            (rows, "CollectionEntryRows", "collection.entry.chip.notesOff", "Notes off", "collectionEditor", "notesOff: 'Notes off'"),
            (rows, "CollectionEntryRows", "collection.entry.chip.notes.one", "1 note", "collectionEditor", "count === 1 ? '1 note'"),
            (rows, "CollectionEntryRows", "collection.entry.chip.highlightsOff", "Highlights off", "collectionEditor",
             "highlightsOff: 'Highlights off'"),
            (rows, "CollectionEntryRows", "collection.entry.chip.headnote", "Headnote", "collectionEditor", "headnote: 'Headnote'"),
            (rows, "CollectionEntryRows", "collection.entry.chip.seeAlso", "See also", "collectionEditor", "seeAlso: 'See also'"),
            (exporter, "CollectionExporter", "collection.entry.chip.bodyDepth.full", "Full", "collectionEditor", "full: 'Full'"),
            (exporter, "CollectionExporter", "collection.entry.chip.bodyDepth.summary", "Summary", "collectionEditor", "summaryOnly: 'Summary'"),
            (exporter, "CollectionExporter", "collection.entry.chip.bodyDepth.index", "Index", "collectionEditor", "index: 'Index'"),
            (exporter, "CollectionExporter", "collection.entry.chip.bodyDepth.selectedPassages", "Passages", "collectionEditor",
             "selectedPassages: 'Passages'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.bibliography", "Bibliography", "collectionEditor",
             "bibliography: 'Bibliography'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.chronology", "Chronology", "collectionEditor",
             "chronology: 'Chronology'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.archivalSources", "Sources & Archives", "collectionEditor",
             "archivalSources: 'Sources & Archives'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.personsIndex", "Persons Index", "collectionEditor",
             "personsIndex: 'Persons Index'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.thematicIndex", "Thematic Index", "collectionEditor",
             "thematicIndex: 'Thematic Index'"),
            // The kit's other four, which the Add menu and step 2 offer since S33b.
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.documentsCited", "Documents Cited, Not Included", "collectionEditor",
             "documentsCited: 'Documents Cited, Not Included'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.abbreviations", "Abbreviations & Terms", "collectionEditor",
             "abbreviations: 'Abbreviations & Terms'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.archivalFilesCited", "Archival Files Cited", "collectionEditor",
             "archivalFilesCited: 'Archival Files Cited'"),
            (blocksKit, "CollectionGeneratedBlockType", "collection.generated.noteOnTheText", "Note on the Text", "collectionEditor",
             "noteOnTheText: 'Note on the Text'"),
            (rows, "CollectionEntryRows", "collection.entry.generated.noteOnTheText.caption",
             "Written from your overrides on what the collection’s documents print: your titles, dates and headnotes, and what is left out. Prints nothing where there is nothing to say.",
             "collectionEditor",
             "generatedNoteCaption: 'Written from your overrides on what the collection’s documents print: your titles, dates and headnotes, and what is left out. Prints nothing where there is nothing to say.'"),
            (preview, "CollectionPreviewView", "collection.editor.name.header", "Name", "collectionSettings", "nameHeader: 'Name'"),
            (editor, "CollectionEditorView", "collection.editor.name.placeholder", "Collection Name", "collectionSettings",
             "namePlaceholder: 'Collection Name'"),
            (editor, "CollectionEditorView", "collection.editor.name.accessibility", "Collection name", "collectionSettings",
             "nameLabel: 'Collection name'"),
            (preview, "CollectionPreviewView", "collection.editor.note.header", "Note", "collectionSettings", "noteHeader: 'Note'"),
            (editor, "CollectionEditorView", "collection.editor.note.placeholder", "Optional note about this collection…", "collectionSettings",
             "notePlaceholder: 'Optional note about this collection…'"),
            (editor, "CollectionEditorView", "collection.editor.note.accessibility", "Collection note", "collectionSettings",
             "noteLabel: 'Collection note'"),
            (editor, "CollectionEditorView", "collection.editor.note.add", "Add a note", "collectionSettings", "addNote: 'Add a note'"),
            (editor, "CollectionEditorView", "collection.editor.note.add.accessibility", "Add a collection note", "collectionSettings",
             "addNoteLabel: 'Add a collection note'"),
            (preview, "CollectionPreviewView", "collection.frontmatter.header", "Title Page & Introduction", "collectionSettings",
             "frontMatterHeader: 'Title Page & Introduction'"),
            (editor, "CollectionEditorView", "collection.frontmatter.footer",
             "Rendered on the exported title page; the introduction opens the body, after the table of contents and before the first document. Leave blank to keep the plain document layout.",
             "collectionSettings",
             "frontMatterFooter: 'Rendered on the exported title page; the introduction opens the body, after the table of contents and before the first document. Leave blank to keep the plain document layout.'"),
            (editor, "CollectionEditorView", "collection.frontmatter.subtitle.placeholder", "Subtitle (title page)", "collectionSettings",
             "subtitlePlaceholder: 'Subtitle (title page)'"),
            (editor, "CollectionEditorView", "collection.frontmatter.subtitle.accessibility", "Collection subtitle", "collectionSettings",
             "subtitleLabel: 'Collection subtitle'"),
            (editor, "CollectionEditorView", "collection.frontmatter.author.placeholder", "Author", "collectionSettings",
             "authorPlaceholder: 'Author'"),
            (editor, "CollectionEditorView", "collection.frontmatter.author.accessibility", "Author line", "collectionSettings",
             "authorLabel: 'Author line'"),
            (editor, "CollectionEditorView", "collection.frontmatter.introduction.label", "Introduction", "collectionSettings",
             "introduction: 'Introduction'"),
            (composition, "CollectionCompositionRows", "collection.frontmatter.colophon.toggle", "Include colophon", "collectionSettings",
             "colophon: 'Include colophon'"),
            (composition, "CollectionCompositionRows", "collection.frontmatter.projectProvenance.toggle", "Stamp active project on export",
             "collectionSettings", "projectProvenance: 'Stamp active project on export'"),
            (composition, "CollectionCompositionRows", "collection.frontmatter.methodAppendix.toggle", "Append the query log", "collectionSettings",
             "methodAppendix: 'Append the query log'"),
            (composition, "CollectionCompositionRows", "collection.frontmatter.methodAppendix.subtitle",
             "Every search you ran under the active project, with its scope and result count.", "collectionSettings",
             "methodAppendixDetail: 'Every search you ran under the active project, with its scope and result count.'"),
            (composition, "CollectionCompositionRows", "composition.presets.active", "Active", "collectionSettings", "presetActive: 'Active'"),
            // Step 1, Documents (L44, FRUS-Explorer#2058; PLAN's S33a): its row under Template, read as Step 1, Documents; its
            // templates' header, footer and hint; the line's Undo; See also's line; and Citations & wording (L43).
            (composition, "CollectionCompositionRows", "collection.settings.steps.header", "Template", "collectionSettings", "stepsHeader: 'Template'"),
            (composition, "CollectionCompositionRows", "collection.settings.steps.footer",
             "Choose how each document is presented, then what is added around the documents. Each step can be opened by itself.",
             "collectionSettings",
             "stepsFooter: 'Choose how each document is presented, then what is added around the documents. Each step can be opened by itself.'"),
            (composition, "CollectionCompositionRows", "collection.settings.step %lld %@", "%lld · %@", "collectionSettings",
             "step: (number: number, title: string) => `${number} · ${title}`"),
            (composition, "CollectionCompositionRows", "collection.settings.step.accessibility %lld %@", "Step %lld, %@", "collectionSettings",
             "stepName: (number: number, title: string) => `Step ${number}, ${title}`"),
            (composition, "CollectionCompositionRows", "collection.settings.documents", "Documents", "collectionSettings", "documents: 'Documents'"),
            (composition, "CollectionCompositionRows", "collection.documents.templates.header", "Templates", "collectionSettings",
             "templatesHeader: 'Templates'"),
            (composition, "CollectionCompositionRows", "collection.documents.templates.footer",
             "A template sets the seven settings below and nothing else: not the apparatus, nor what a section or a document sets for itself.",
             "collectionSettings",
             "templatesFooter: 'A template sets the seven settings below and nothing else: not the apparatus, nor what a section or a document sets for itself.'"),
            (composition, "CollectionCompositionRows", "collection.template.hint",
             "Sets the seven settings below. Undo stays offered while this screen is open.", "collectionSettings",
             "templateHint: 'Sets the seven settings below. Undo stays offered while this screen is open.'"),
            (composition, "CollectionCompositionRows", "collection.settings.undo", "Undo", "collectionSettings", "undo: 'Undo'"),
            // Your Templates (L47, FRUS-Explorer#2092, PLAN's S33f): the section's header, Save as Template… and its hint, the
            // name field's words, and a saved card's menu. Its footer and the line a save writes say this server where the
            // app says each of the user's devices, held below.
            (composition, "CollectionCompositionRows", "collection.savedTemplate.header", "Your Templates", "collectionSettings",
             "savedTemplatesHeader: 'Your Templates'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.saveAction", "Save as Template…", "collectionSettings",
             "saveTemplate: 'Save as Template…'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.saveAction.hint",
             "Keeps the seven settings below as a template you name.", "collectionSettings",
             "saveTemplateHint: 'Keeps the seven settings below as a template you name.'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.name.new", "Name for the new template", "collectionSettings",
             "templateNameNew: 'Name for the new template'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.name.rename %@", "New name for %@", "collectionSettings",
             "templateNameRename: (name: string) => `New name for ${name}`"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.name.prompt", "Template name", "collectionSettings",
             "templateNamePrompt: 'Template name'"),
            (composition, "CollectionCompositionRows", "common.cancel", "Cancel", "collectionSettings", "templateNameCancel: 'Cancel'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.name.saveButton", "Save Template", "collectionSettings",
             "templateNameSave: 'Save Template'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.name.renameButton", "Rename", "collectionSettings",
             "templateNameRenameButton: 'Rename'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.rename", "Rename…", "collectionSettings",
             "templateRename: 'Rename…'"),
            (composition, "CollectionCompositionRows", "collection.savedTemplate.delete", "Delete Template", "collectionSettings",
             "templateDelete: 'Delete Template'"),
            // Same Settings for Others' sheet (L47, PLAN's S33f): its title, what it gives and never does, whom to, Choose
            // All and None, Give with no document chosen, the line where the source has gone, and Done. The eight's names and
            // values are the kit's, which the server gives.
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.title", "Same Settings for Others", "collectionSameSettings",
             "title: 'Same Settings for Others'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.source.header %@", "The settings of %@",
             "collectionSameSettings", "sourceHeader: (name: string) => `The settings of ${name}`"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.source.footer",
             "Gives the eight settings above, as they are here. A setting on “Follow” stays “Follow,” so a document elsewhere in the collection may get a different value. Titles, date lines, selected notes and highlights, and headnote text are never changed.",
             "collectionSameSettings",
             "sourceFooter: 'Gives the eight settings above, as they are here. A setting on “Follow” stays “Follow,” so a document elsewhere in the collection may get a different value. Titles, date lines, selected notes and highlights, and headnote text are never changed.'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.targets.header", "Give them to", "collectionSameSettings",
             "targetsHeader: 'Give them to'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.none",
             "This collection has no other document to give these settings to.", "collectionSameSettings",
             "none: 'This collection has no other document to give these settings to.'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.setting.own.chooseAll", "Choose All", "collectionSameSettings",
             "chooseAll: 'Choose All'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.setting.own.chooseNone", "Choose None", "collectionSameSettings",
             "chooseNone: 'Choose None'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.give.none", "Give These Settings", "collectionSameSettings",
             "giveNone: 'Give These Settings'"),
            (sameSettings, "CollectionSameSettingsSheet", "collection.sameSettings.gone", "This document is no longer in the collection.",
             "collectionSameSettings", "gone: 'This document is no longer in the collection.'"),
            (sameSettings, "CollectionSameSettingsSheet", "common.done", "Done", "collectionSameSettings", "done: 'Done'"),
            (composition, "CollectionCompositionRows", "composition.seeAlso.subtitle",
             "Under each document, the documents it cites that are also part of this collection.", "collectionSettings",
             "seeAlsoSubtitle: 'Under each document, the documents it cites that are also part of this collection.'"),
            (composition, "CollectionCompositionRows", "composition.group.citations", "Citations & wording", "collectionSettings",
             "citationsHeader: 'Citations & wording'"),
            (composition, "CollectionCompositionRows", "composition.citationStyle", "Citation style", "collectionSettings",
             "citationStyle: 'Citation style'"),
            (composition, "CollectionCompositionRows", "composition.wording", "Wording", "collectionSettings", "wording: 'Wording'"),
            (composition, "CollectionCompositionRows", "composition.wording.subtitle",
             "Your own words for the labels an export prints. A word left empty prints the app’s default.", "collectionSettings",
             "wordingSubtitle: 'Your own words for the labels an export prints. A word left empty prints the app’s default.'"),
            (composition, "CollectionCompositionRows", "composition.wording.field.accessibility %@", "%@, printed as", "collectionSettings",
             "wordingField: (word: string) => `${word}, printed as`"),
            // The page (L48, PLAN's S33e), under Citations & wording: its header; Between documents, by the kit's names, with
            // the kit's line under it for each choice; and Page numbers in Word. Its footer is held with the paper's words, in
            // this browser where the app's paper is the device's.
            (composition, "CollectionPageRows", "composition.group.page", "Page", "collectionSettings", "pageHeader: 'Page'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.label", "Between documents", "collectionSettings",
             "documentBreak: 'Between documents'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.formatDefault", "Each format’s own", "collectionSettings",
             "formatDefault: 'Each format’s own'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.newPage", "A new page for each", "collectionSettings",
             "newPage: 'A new page for each'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.runOn", "Run on", "collectionSettings", "runOn: 'Run on'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.formatDefault.sentence",
             "A PDF starts each document on a new page, a printed web page starts a new page after each document, and a Word file runs on.",
             "collectionSettings",
             "formatDefault: 'A PDF starts each document on a new page, a printed web page starts a new page after each document, and a Word file runs on.'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.newPage.sentence",
             "Each document starts on a new page, in a PDF, a printed web page and a Word file.", "collectionSettings",
             "newPage: 'Each document starts on a new page, in a PDF, a printed web page and a Word file.'"),
            (exporter, "CollectionDocumentBreak", "collection.page.break.runOn.sentence",
             "Each document follows the one before it on the page, in a PDF, a printed web page and a Word file.", "collectionSettings",
             "runOn: 'Each document follows the one before it on the page, in a PDF, a printed web page and a Word file.'"),
            (composition, "CollectionPageRows", "composition.page.numbersInWord", "Page numbers in Word", "collectionSettings",
             "pageNumbersInWord: 'Page numbers in Word'"),
            (composition, "CollectionPageRows", "composition.page.numbersInWord.subtitle",
             "At the foot of each page of the Word file. A PDF numbers its pages whatever this says.", "collectionSettings",
             "pageNumbersInWordSubtitle: 'At the foot of each page of the Word file. A PDF numbers its pages whatever this says.'"),
            // Step 2, Apparatus (L44, FRUS-Explorer#2058; PLAN's S33b): its row, read as Step 2, Apparatus; the one tap's hint
            // under the rows; step 1's Next: Apparatus; the shortcuts, with the kit's names for All and None; the blocks'
            // header and footer; what the Note on the Text would say (L58); and On export. The contents list's and the word
            // cloud's words are held below, and the three switches' above.
            (composition, "CollectionCompositionRows", "collection.settings.apparatus", "Apparatus", "collectionSettings", "apparatus: 'Apparatus'"),
            (composition, "CollectionCompositionRows", "collection.settings.offer.hint %@", "Suggested for %@. Adds and removes nothing else.",
             "collectionSettings", "offerHint: (template: string) => `Suggested for ${template}. Adds and removes nothing else.`"),
            (composition, "CollectionCompositionRows", "collection.documents.next", "Next: Apparatus", "collectionSettings",
             "documentsNext: 'Next: Apparatus'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.shortcuts.header", "Shortcuts", "collectionSettings",
             "shortcutsHeader: 'Shortcuts'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.shortcut.suggestedMenu", "Suggested for…", "collectionSettings",
             "suggestedMenu: 'Suggested for…'"),
            (exporter, "CollectionApparatusShortcut", "collection.apparatus.shortcut.all", "All", "collectionSettings", "shortcutAll: 'All'"),
            (exporter, "CollectionApparatusShortcut", "collection.apparatus.shortcut.none", "None", "collectionSettings", "shortcutNone: 'None'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.shortcuts.footer",
             "A shortcut sets the contents list, the word cloud and the blocks below, adding and removing. It leaves the three switches at the end as they are.",
             "collectionSettings",
             "shortcutsFooter: 'A shortcut sets the contents list, the word cloud and the blocks below, adding and removing. It leaves the three switches at the end as they are.'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.contents.header", "Contents and overview", "collectionSettings",
             "contentsHeader: 'Contents and overview'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.blocks.header", "Blocks", "collectionSettings", "blocksHeader: 'Blocks'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.blocks.footer",
             "A ticked block has its row in the outline, a Chronology first and the others at the end. Unticking removes the row; the outline’s Apparatus menu still adds one.",
             "collectionSettings",
             "blocksFooter: 'A ticked block has its row in the outline, a Chronology first and the others at the end. Unticking removes the row; the outline’s Apparatus menu still adds one.'"),
            (composition, "CollectionCompositionRows", "composition.noteOnTheText.line",
             "This collection’s export adds your own changes to what FRUS volumes printed: it adds your titles or headnotes, or leaves something out. A Note on the Text would say so.",
             "collectionSettings",
             "noteOnTheTextLine: 'This collection’s export adds your own changes to what FRUS volumes printed: it adds your titles or headnotes, or leaves something out. A Note on the Text would say so.'"),
            (composition, "CollectionCompositionRows", "collection.apparatus.export.header", "On export", "collectionSettings",
             "exportHeader: 'On export'"),
            // Step 1's settings by the kit's names for them (`CollectionSetting.displayName`), which the app's controls read
            // since L44, and the two openings (`CollectionDocumentSettings.openingName(_:)`).
            (exporter, "CollectionSetting", "collection.setting.opening", "Opening", "collectionSettings", "opening: 'Opening'"),
            (exporter, "CollectionSetting", "collection.setting.bodyDepth", "Body depth", "collectionSettings", "bodyDepth: 'Body depth'"),
            (exporter, "CollectionSetting", "collection.setting.summaryPrompt", "Summary prompt", "collectionSettings",
             "summaryPrompt: 'Summary prompt'"),
            (exporter, "CollectionSetting", "collection.setting.footnotes", "Footnotes", "collectionSettings", "footnotes: 'Footnotes'"),
            (exporter, "CollectionSetting", "collection.setting.sourceNote", "Archival source note", "collectionSettings",
             "sourceNote: 'Archival source note'"),
            (exporter, "CollectionSetting", "collection.setting.seeAlso", "See also", "collectionSettings", "seeAlso: 'See also'"),
            (exporter, "CollectionSetting", "collection.setting.notes", "Research notes", "collectionSettings", "notes: 'Research notes'"),
            (exporter, "CollectionSetting", "collection.setting.highlights", "Highlights in body", "collectionSettings",
             "highlights: 'Highlights in body'"),
            (exporter, "CollectionSetting", "collection.setting.headnotes", "Headnotes", "collectionSettings", "headnotes: 'Headnotes'"),
            (exporter, "CollectionDocumentSettings", "composition.opening.volumeHeading", "The volume’s heading leads", "collectionSettings",
             "volumeHeading: 'The volume’s heading leads'"),
            (exporter, "CollectionDocumentSettings", "composition.opening.citation", "The citation leads", "collectionSettings",
             "citation: 'The citation leads'"),
            // The six templates, named for what they do since FRUS-Explorer#1952 (L25, the app's decision 139), three renamed
            // by L44, each with its line of what each document prints and, for three, what it needs.
            (exporter, "CollectionPreset", "collection.preset.fullTextAsPrinted", "Full text as printed", "collectionSettings",
             "name: 'Full text as printed'"),
            (exporter, "CollectionPreset", "collection.preset.fullTextWithAnnotations", "Full text with your annotations", "collectionSettings",
             "name: 'Full text with your annotations'"),
            (exporter, "CollectionPreset", "collection.preset.summaries", "Summaries", "collectionSettings", "name: 'Summaries'"),
            (exporter, "CollectionPreset", "collection.preset.citationsWithNotes", "Citations with your notes", "collectionSettings",
             "name: 'Citations with your notes'"),
            (exporter, "CollectionPreset", "collection.preset.citationsWithSourceNotes", "Citations with source notes", "collectionSettings",
             "name: 'Citations with source notes'"),
            (exporter, "CollectionPreset", "collection.preset.fullTextWithEverything", "Full text with everything", "collectionSettings",
             "name: 'Full text with everything'"),
            (exporter, "CollectionPreset", "collection.preset.fullTextAsPrinted.documents", "Full text · footnotes · source notes",
             "collectionSettings", "subtitle: 'Full text · footnotes · source notes'"),
            (exporter, "CollectionPreset", "collection.preset.fullTextWithAnnotations.documents",
             "Full text · source notes · notes · highlights · headnotes", "collectionSettings",
             "subtitle: 'Full text · source notes · notes · highlights · headnotes'"),
            (exporter, "CollectionPreset", "collection.preset.summaries.documents", "A summary of each · notes", "collectionSettings",
             "subtitle: 'A summary of each · notes'"),
            (exporter, "CollectionPreset", "collection.preset.citationsWithNotes.documents", "The citation alone · notes", "collectionSettings",
             "subtitle: 'The citation alone · notes'"),
            (exporter, "CollectionPreset", "collection.preset.citationsWithSourceNotes.documents", "The citation alone · source notes",
             "collectionSettings", "subtitle: 'The citation alone · source notes'"),
            (exporter, "CollectionPreset", "collection.preset.fullTextWithEverything.documents", "Full text · every option", "collectionSettings",
             "subtitle: 'Full text · every option'"),
            (exporter, "CollectionPreset", "collection.preset.summaries.needs",
             "Needs a summary prompt, and Apple Intelligence for a document with no summary yet.", "collectionSettings",
             "needs: 'Needs a summary prompt, and Apple Intelligence for a document with no summary yet.'"),
            (exporter, "CollectionPreset", "collection.preset.headnotes.needs", "A headnote prints only where the document has one.",
             "collectionSettings", "needs: 'A headnote prints only where the document has one.'"),
            (composition, "CollectionCompositionRows", "composition.group.documentContent", "Document content", "collectionSettings",
             "documentContent: 'Document content'"),
            (exporter, "CollectionExporter", "export.bodyDepth.full", "Full document", "collectionSettings", "full: 'Full document'"),
            (exporter, "CollectionExporter", "export.bodyDepth.summaryOnly", "Summary only", "collectionSettings", "summaryOnly: 'Summary only'"),
            (exporter, "CollectionExporter", "export.bodyDepth.index", "Index / outline", "collectionSettings", "index: 'Index / outline'"),
            (exporter, "CollectionExporter", "export.bodyDepth.selectedPassages", "Selected passages", "collectionSettings",
             "selectedPassages: 'Selected passages'"),
            (composition, "CollectionCompositionRows", "composition.summaryPrompt.none", "Select…", "collectionSettings",
             "summaryPromptNone: 'Select…'"),
            (composition, "CollectionCompositionRows", "composition.group.annotations", "Your annotations", "collectionSettings",
             "annotations: 'Your annotations'"),
            (composition, "CollectionCompositionRows", "composition.includeWordCloud", "Word-cloud overview", "collectionSettings",
             "wordCloud: 'Word-cloud overview'"),
            (composition, "CollectionCompositionRows", "composition.tocStyle", "Contents list", "collectionSettings", "tocStyle: 'Contents list'"),
            (exporter, "CollectionExporter", "export.tocStyle.citation", "Citation", "collectionSettings", "citation: 'Citation'"),
            (exporter, "CollectionExporter", "export.tocStyle.headerAndDateline", "Header & Dateline", "collectionSettings",
             "headerAndDateline: 'Header & Dateline'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.section.title", "Section Details", "collectionInspector",
             "sectionTitle: 'Section Details'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.title", "Document Details", "collectionInspector",
             "documentTitle: 'Document Details'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.loading", "Loading document details…", "collectionInspector",
             "loading: 'Loading document details…'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.document", "Document", "collectionInspector", "document: 'Document'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.volume", "Volume", "collectionInspector", "volume: 'Volume'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.titleOverride", "Title override", "collectionInspector",
             "titleOverride: 'Title override'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.titleOverride.caption",
             "Overrides the document title in the table of contents and the export heading. Leave blank to use the derived title.",
             "collectionInspector",
             "titleOverrideCaption: 'Overrides the document title in the table of contents and the export heading. Leave blank to use the derived title.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.section.heading", "Section", "collectionInspector", "section: 'Section'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.yourData", "Your Annotations", "collectionInspector",
             "yourAnnotations: 'Your Annotations'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.noNotes", "No research notes", "collectionInspector",
             "noNotes: 'No research notes'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.highlight.one", "1 highlight", "collectionInspector",
             "count === 1 ? '1 highlight'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.excerpt.inserted", "Inserted", "collectionInspector",
             "inserted: 'Inserted'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.excerpt.insert", "Insert as Excerpt", "collectionInspector",
             "insertExcerpt: 'Insert as Excerpt'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.excerpt.noText",
             "No stored passage text — open the document and re-create this highlight to excerpt it.", "collectionInspector",
             "noText: 'No stored passage text — open the document and re-create this highlight to excerpt it.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.summary", "AI summary", "collectionInspector", "summary: 'AI summary'"),
            // A prompt that's gone, wherever a collection's settings name the one they were given (L174).
            (outline, "CollectionOutline+App", "collection.setting.prompt.notFound", "Prompt not found", "collectionSettings",
             "promptNotFound: 'Prompt not found'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.overrides", "Export Overrides", "collectionInspector",
             "overrides: 'Export Overrides'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.sectionDefaults", "Section Defaults", "collectionInspector",
             "sectionDefaults: 'Section Defaults'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.excerpts", "Excerpts in This Collection", "collectionInspector",
             "excerpts: 'Excerpts in This Collection'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.excerpts.caption",
             "Reorder or delete excerpts in the collection list. Insert new ones from the highlight rows above.", "collectionInspector",
             "excerptsCaption: 'Reorder or delete excerpts in the collection list. Insert new ones from the highlight rows above.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.headnote", "Headnote", "collectionInspector", "headnote: 'Headnote'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.provenance", "Provenance", "collectionInspector",
             "provenance: 'Provenance'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.noSource", "No archival source note indexed", "collectionInspector",
             "noSource: 'No archival source note indexed'"),
            // A document's and a section's settings since S33c (L43, L44; FRUS-Explorer#2053, #2058 and #2154): the date line
            // and its two captions; the notes' and passages' checkboxes, named by their opening words, and their captions;
            // the choices' captions; and step 1's lists of the rows that set their own, in the kit's words for a value.
            (inspector, "CollectionEntryInspector", "collection.inspector.dateLine", "Date line", "collectionInspector", "dateLine: 'Date line'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.dateLine.placeholder", "Date line, such as Moscow, 22 February 1946",
             "collectionInspector", "dateLinePlaceholder: 'Date line, such as Moscow, 22 February 1946'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.dateLine.caption",
             "Prints under your title, above the words As published: and the volume’s own heading and dateline.", "collectionInspector",
             "dateLineCaption: 'Prints under your title, above the words As published: and the volume’s own heading and dateline.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.dateLine.withoutTitle",
             "Not printed: a date line that you set prints only under a title of yours. Give the document a title to print it.",
             "collectionInspector",
             "dateLineWithoutTitle: 'Not printed: a date line that you set prints only under a title of yours. Give the document a title to print it.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.note.include %@", "Include the note “%@”", "collectionInspector",
             "noteInclude: (opening: string) => `Include the note “${opening}”`"),
            (inspector, "CollectionEntryInspector", "collection.inspector.note.selectionCaption",
             "Selected notes are included when research notes apply to this document. Unselecting every note turns notes off for it.",
             "collectionInspector",
             "noteCaption: 'Selected notes are included when research notes apply to this document. Unselecting every note turns notes off for it.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.highlight.include %@", "Include the passage “%@”", "collectionInspector",
             "highlightInclude: (opening: string) => `Include the passage “${opening}”`"),
            (inspector, "CollectionEntryInspector", "collection.inspector.highlight.includeColour %@", "Include the %@ highlight",
             "collectionInspector", "highlightIncludeColour: (colour: string) => `Include the ${colour} highlight`"),
            (inspector, "CollectionEntryInspector", "collection.inspector.highlight.selectionCaption",
             "Selected passages are included when highlights apply to this document. Unselecting every passage turns highlights off for it.",
             "collectionInspector",
             "highlightCaption: 'Selected passages are included when highlights apply to this document. Unselecting every passage turns highlights off for it.'"),
            // At Selected passages (L46): the highlights' caption, a collection file's passages and their two lines, and
            // the mark on a passage the export leaves out (#2090, L113).
            (inspector, "CollectionEntryInspector", "collection.inspector.highlight.passagesCaption",
             "At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the document’s heading only. Highlights in body says whether the passages print in their colors.",
             "collectionInspector",
             "passagesCaption: 'At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the document’s heading only. Highlights in body says whether the passages print in their colors.'"),
            // The same where the document keeps a collection file's passages, which print then (FRUS-Explorer#2217, L134).
            (inspector, "CollectionEntryInspector", "collection.inspector.highlight.passagesCaption.fileKept",
             "At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the passages from the collection file instead. Highlights in body says whether the passages print in their colors.",
             "collectionInspector",
             "passagesCaptionFileKept: 'At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the passages from the collection file instead. Highlights in body says whether the passages print in their colors.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.passages.fromFile", "From the collection file", "collectionInspector",
             "fromFile: 'From the collection file'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.passages.fromFile.prints",
             "These passages came with the collection file, and print until you select passages of your own above.", "collectionInspector",
             "fromFilePrints: 'These passages came with the collection file, and print until you select passages of your own above.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.passages.fromFile.kept",
             "These passages came with the collection file. They are kept, and print again if no passage of yours is selected.",
             "collectionInspector",
             "fromFileKept: 'These passages came with the collection file. They are kept, and print again if no passage of yours is selected.'"),
            (passages, "CollectionSelectedPassages+App", "collection.passages.mark.leftOut", "Left out", "collectionInspector", "leftOut: 'Left out'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.override.related.caption.v2",
             #"Adds a \u{201C}See also\u{201D} line listing cross-referenced documents that are also in this collection."#, "collectionInspector",
             #"relatedCaption: 'Adds a \u{201C}See also\u{201D} line listing cross-referenced documents that are also in this collection.'"#),
            (inspector, "CollectionEntryInspector", "collection.inspector.overrides.caption.v2",
             "“Follow” uses the setting of the section this document is in, or the collection’s if no section sets one. Any other choice applies to this document only, and later changes to the section or collection won’t change it.",
             "collectionInspector",
             "overridesCaption: '“Follow” uses the setting of the section this document is in, or the collection’s if no section sets one. Any other choice applies to this document only, and later changes to the section or collection won’t change it.'"),
            (inspector, "CollectionEntryInspector", "collection.inspector.sectionDefaults.caption.v2",
             "Documents in this section adopt these settings as their defaults. You can override them for each document.", "collectionInspector",
             "sectionDefaultsCaption: 'Documents in this section adopt these settings as their defaults. You can override them for each document.'"),
            (composition, "CollectionCompositionRows", "collection.setting.ownCount.hint %@",
             "Lists the sections and documents that set %@ for themselves.", "collectionSettings",
             "ownCountHint: (setting: string) => `Lists the sections and documents that set ${setting} for themselves.`"),
            (composition, "CollectionCompositionRows", "collection.setting.own.chooseAll", "Choose All", "collectionSettings",
             "ownChooseAll: 'Choose All'"),
            (composition, "CollectionCompositionRows", "collection.setting.own.chooseNone", "Choose None", "collectionSettings",
             "ownChooseNone: 'Choose None'"),
            (composition, "CollectionCompositionRows", "collection.setting.own.clear", "Clear", "collectionSettings", "ownClear: 'Clear'"),
            (composition, "CollectionCompositionRows", "collection.setting.own.clear.hint",
             "The chosen sections and documents follow the collection again.", "collectionSettings",
             "ownClearHint: 'The chosen sections and documents follow the collection again.'"),
            (settingKit, "CollectionExporter", "collection.setting.on", "On", "collectionSettings", "on: 'On'"),
            (settingKit, "CollectionExporter", "collection.setting.off", "Off", "collectionSettings", "off: 'Off'"),
            (excerpts, "CollectionExcerpts", "collection.addHighlights.title", "Add Highlighted Passages", "addHighlights",
             "title: 'Add Highlighted Passages'"),
            (excerpts, "CollectionExcerpts", "collection.addHighlights.empty.title", "No Highlighted Passages", "addHighlights",
             "emptyTitle: 'No Highlighted Passages'"),
            (excerpts, "CollectionExcerpts", "collection.addHighlights.empty.detail",
             "Highlight passages in this collection’s documents to insert them here as excerpts.", "addHighlights",
             "emptyDetail: 'Highlight passages in this collection’s documents to insert them here as excerpts.'"),
            (excerpts, "CollectionExcerpts", "common.cancel", "Cancel", "addHighlights", "cancel: 'Cancel'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.title", "Add Documents", "addDocuments", "title: 'Add Documents'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.cancel", "Cancel", "addDocuments", "cancel: 'Cancel'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tab.picker", "Find documents", "addDocuments",
             "tabs: 'Find documents'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tab.search", "Search", "addDocuments", "search: 'Search'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tab.browse", "Browse", "addDocuments", "browse: 'Browse'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.search.placeholder", "Search indexed documents", "addDocuments",
             "searchPlaceholder: 'Search indexed documents'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.badge.editorial", "Editorial note", "addDocuments",
             "editorialNote: 'Editorial note'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.browse.filter", "Filter volumes by title or ID", "addDocuments",
             "filter: 'Filter volumes by title or ID'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.browse.back", "Volumes", "addDocuments", "back: 'Volumes'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.browse.selectAll", "Select All", "addDocuments",
             "selectAll: 'Select All'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.browse.deselectAll", "Deselect All", "addDocuments",
             "deselectAll: 'Deselect All'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.inCollection", "In collection", "addDocuments",
             "inCollection: 'In collection'"),
            // Its Citations and Tags (S25d), and the editor's footer, which names all four tabs.
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tab.citations", "Citations", "addDocuments", "citations: 'Citations'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tab.tags", "Tags", "addDocuments", "tags: 'Tags'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.citations.placeholder",
             "Paste citations or history.state.gov links, one per line…", "addDocuments",
             "citationsPlaceholder: 'Paste citations or history.state.gov links, one per line…'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.citations.resolve", "Resolve", "addDocuments", "resolve: 'Resolve'"),
            // The hint names the server's index where the app's names the device's.
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.citations.hint",
             "Each line is resolved against the FRUS manifest and your local index — footnotes, bibliography entries, and document links all work.",
             "addDocuments",
             "citationsHint: 'Each line is resolved against the FRUS manifest and this server’s index — footnotes, bibliography entries, and document links all work.'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.citations.empty", "Nothing to resolve — paste at least one line.",
             "addDocuments", "citationsEmpty: 'Nothing to resolve — paste at least one line.'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tags.none",
             "No user tags yet. Tag documents or research notes to gather them here.", "addDocuments",
             "tagsNone: 'No user tags yet. Tag documents or research notes to gather them here.'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tags.back", "Tags", "addDocuments", "tagsBack: 'Tags'"),
            (addDocuments, "CollectionAddDocumentsSheet", "collection.addDocs.tags.empty", "No documents carry this tag.", "addDocuments",
             "tagsEmpty: 'No documents carry this tag.'"),
            (editor, "CollectionEditorView", "collection.editor.addDocuments.footer",
             "Search the index, browse volumes, paste citations or history.state.gov links, or gather a tag. New documents are added to the end of the list.",
             "collectionEditor",
             "addDocumentsFooter: 'Search the index, browse volumes, paste citations or history.state.gov links, or gather a tag. New documents are added to the end of the list.'"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.source, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(blocks[word.block]?.contains(word.web) == true, "copy.ts's \(word.block) block holds \(word.web)")
        }
        // Your Templates' footer (L47), the app's words but for where a template is listed: on each of the user's devices in
        // the app, on this server on the web (PLAN's rule 5); the line a save writes is the server's, held in
        // CollectionTemplateTests.
        let templatesFooter = "Save the seven settings below as a named template so you can reuse them for other collections. Templates you save are listed here for every collection, on each of your devices. Renaming or deleting templates doesn’t affect collections that use them."
        #expect(NoteViewParityTests.writes(composition, "collection.savedTemplate.footer", templatesFooter))
        let serverFooter = templatesFooter.replacingOccurrences(of: "for every collection, on each of your devices.", with: "for every collection on this server.")
        #expect(serverFooter != templatesFooter && blocks["collectionSettings"]?.contains("savedTemplatesFooter: '\(serverFooter)'") == true,
                "copy.ts's collectionSettings block holds Your Templates' footer, on this server")
        // Give's name counts the documents chosen, one or many through `CountCopy.phrase`, the count grouped.
        #expect(NoteViewParityTests.writes(sameSettings, "collection.sameSettings.give.one", "Give %@ Document These Settings"))
        #expect(NoteViewParityTests.writes(sameSettings, "collection.sameSettings.give.many", "Give %@ Documents These Settings"))
        #expect(blocks["collectionSameSettings"]?.contains(
            "give: (count: number) => count === 1 ? 'Give 1 Document These Settings' : `Give ${count.toLocaleString('en-US')} Documents These Settings`,") == true)
        // The page's footer (L48), the app's words but for where the paper is kept: on the device in the app, in this
        // browser on the web (PLAN's rule 5).
        let pageFooter = "Paper size, Letter or A4, is chosen when you export a PDF or a Word file, and kept on this device for every collection."
        #expect(NoteViewParityTests.writes(composition, "composition.group.page.footer", pageFooter))
        let browserFooter = pageFooter.replacingOccurrences(of: "kept on this device", with: "kept in this browser")
        #expect(browserFooter != pageFooter && blocks["collectionSettings"]?.contains("pageFooter: '\(browserFooter)'") == true,
                "copy.ts's collectionSettings block holds the page's footer, kept in this browser")
        // The Collections settings' words 1.0 wrote, which the app's two steps (FRUS-Explorer#2058), its document's and
        // section's settings and its EditableContent review (#2154) no longer write, and which the web wrote until S33c took
        // the app's settings and the words above: written by neither.
        let goneWords: [(change: String, source: String, file: String, key: String, value: String, block: String, web: String)] = [
            ("FRUS-Explorer#2058", rows, "CollectionEntryRows", "collection.section.bodyDepth.default", "Default", "collectionEditor", "sectionBodyDefault: 'Default'"),
            ("FRUS-Explorer#2058", rows, "CollectionEntryRows", "collection.section.bodyDepth.label", "Section body", "collectionEditor", "sectionBody: 'Section body'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.note.include", "Include this research note when notes apply",
             "collectionInspector", "noteInclude: 'Include this research note when notes apply'"),
            ("FRUS-Explorer#2154", inspector, "CollectionEntryInspector", "collection.inspector.note.selectionCaption",
             "Checked notes are included when research notes apply to this document. Unselecting every note turns notes off for it.",
             "collectionInspector",
             "noteCaption: 'Checked notes are included when research notes apply to this document. Unselecting every note turns notes off for it.'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.highlight.include", "Include this passage when highlights apply",
             "collectionInspector", "highlightInclude: 'Include this passage when highlights apply'"),
            ("FRUS-Explorer#2154", inspector, "CollectionEntryInspector", "collection.inspector.highlight.selectionCaption",
             "Checked passages are included when highlights apply to this document. Unselecting every passage turns highlights off for it.",
             "collectionInspector",
             "highlightCaption: 'Checked passages are included when highlights apply to this document. Unselecting every passage turns highlights off for it.'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.resolvesOn", "Default → On", "collectionInspector",
             "resolvesOn: 'Default → On'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.resolvesOff", "Default → Off", "collectionInspector",
             "resolvesOff: 'Default → Off'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.default", "Default", "collectionInspector", "default: 'Default'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.on", "On", "collectionInspector", "on: 'On'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.off", "Off", "collectionInspector", "off: 'Off'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.highlights", "Highlights", "collectionInspector",
             "highlights: 'Highlights'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.notes", "Research notes", "collectionInspector",
             "notes: 'Research notes'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.sourceNote", "Source note", "collectionInspector",
             "sourceNote: 'Source note'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.footnotes", "Footnotes", "collectionInspector",
             "footnotes: 'Footnotes'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.prompt", "Summary prompt", "collectionInspector",
             "prompt: 'Summary prompt'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.override.related", "Related documents", "collectionInspector",
             "related: 'Related documents'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.entry.bodyDepth.default", "Default", "collectionInspector",
             "bodyDepthDefault: 'Default'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.entry.bodyDepth.label", "Body depth", "collectionInspector",
             "bodyDepth: 'Body depth'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.overrides.caption",
             "Default follows the section’s setting when its heading sets one, else the collection’s composition.", "collectionInspector",
             "overridesCaption: 'Default follows the section’s setting when its heading sets one, else the collection’s composition.'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.sectionDefaults.caption",
             "Documents in this section use these settings unless they set their own. Default falls through to the collection’s composition.",
             "collectionInspector",
             "sectionDefaultsCaption: 'Documents in this section use these settings unless they set their own. Default falls through to the collection’s composition.'"),
            ("FRUS-Explorer#2058", inspector, "CollectionEntryInspector", "collection.inspector.headnote.toggle", "Show a summary above the document",
             "collectionInspector", "headnoteToggle: 'Show a summary above the document'"),
        ]
        for word in goneWords {
            #expect(!NoteViewParityTests.writes(word.source, word.key, word.value),
                    "\(word.file) writes \(word.key) as \(word.value) again (\(word.change)): hold it rather than leave it gone")
            #expect(blocks[word.block]?.contains(word.web) == false, "copy.ts's \(word.block) block keeps \(word.web), which the app no longer writes")
        }
        // Each template's card in copy.ts's entry for it, as the kit words it (L44): its name, its line of what each document
        // prints, and what it needs where it needs anything (`CollectionPreset.needs`), so that a template that comes to need
        // something, or no longer does, fails here.
        let settingsWords = try #require(blocks["collectionSettings"])
        for preset in CollectionPreset.allCases {
            let card = try #require(settingsWords.range(of: "\(preset.rawValue): { name: '\(preset.displayName)', subtitle: '\(preset.subtitle)'"),
                                    "copy.ts's \(preset.rawValue) card is the kit's")
            let rest = settingsWords[card.upperBound...].prefix { $0 != "}" }
            #expect(rest.contains("needs:") == (preset.needs != nil), "\(preset.rawValue)'s needs are the kit's")
            if let needs = preset.needs { #expect(rest.contains("needs: '\(needs)'"), "\(preset.rawValue) needs \(needs)") }
        }
        // 1.0's words for the sheet's templates and its groups' help, which the app's step 1 (S33a's) writes none of: gone
        // from the web too.
        for gone in ["presetsHeader", "presetHint", "documentContentHelp", "annotationsHelp", "Summaries with overview",
                     "Citations with archival sources", "Everything included", "Footnotes · source notes · bibliography · archives",
                     "Notes · highlights · headnotes · chronology · persons", "AI summaries · notes · word cloud · chronology · themes",
                     "Citation list · notes · bibliography · themes", "Citation list · source notes · archives · persons",
                     "Full text · all options · all five sections"] {
            #expect(!settingsWords.contains(gone), "copy.ts's collectionSettings block keeps \(gone), which 1.0's sheet wrote")
        }
        // 1.0's Analysis & apparatus, which the app's step 2 (S33b's) takes the place of: written by neither the app nor the web.
        for (key, gone) in [("composition.group.analysis", "Analysis & apparatus"),
                            ("composition.group.analysis.help", "Generated overviews and the contents-list style.")] {
            #expect(!NoteViewParityTests.writes(composition, key, gone), "CollectionCompositionRows writes \(key) as \(gone) again")
            #expect(!settingsWords.contains(gone), "copy.ts's collectionSettings block keeps \(gone), which 1.0's sheet wrote")
        }
        // The words with a count or a name in them, as the app formats them and copy.ts's functions say them.
        let mac = try Self.app("Collections/MacCollectionManagerView.swift")
        let formats: [(source: String, file: String, line: String, block: String, web: String)] = [
            // What the picker says aloud of a choice (L19).
            (pickerCopy, "CollectionPickerCopy", #"String(localized: "collection.picker.announce.added", defaultValue: "Added to “\(collectionName)”")"#,
             "collections", "pickerAnnounceAdded: (name: string) => `Added to “${name}”`"),
            (pickerCopy, "CollectionPickerCopy", #"String(localized: "collection.picker.announce.alreadyIn", defaultValue: "Already in “\(collectionName)”")"#,
             "collections", "pickerAnnounceAlreadyIn: (name: string) => `Already in “${name}”`"),
            (picker, "CollectionPickerSheet", #"String(localized: "collection.picker.docCount", defaultValue: "\(documentCount) document\(documentCount == 1 ? "" : "s")")"#,
             "collections", "documentCount: (count: number) => `${count.toLocaleString('en-US')} document${count === 1 ? '' : 's'}`"),
            // The list's banner, the kit's since Copy-6m: the browser keeps it, since the reader's choice of every project or
            // the active one and two answers, the projects and the collections, say it.
            (screenCopy, "CollectionScreenCopy", #"defaultValue: "Showing collections from every project, including ones outside “\(projectName)”.")"#,
             "collections", "showingAll: (project: string) => `Showing collections from every project, including ones outside “${project}”.`"),
            (list, "CollectionListView", #"defaultValue: "Scope to “\(activeProjectDisplayName)”")"#,
             "collections", "scopeToProject: (project: string) => `Scope to “${project}”`"),
            (screenCopy, "CollectionScreenCopy", #"defaultValue: "Showing collections for “%2$@”. %1$@ other collection is hidden."),"#,
             "collections", "? `Showing collections for “${project}”. 1 other collection is hidden.`"),
            (screenCopy, "CollectionScreenCopy", #"defaultValue: "Showing collections for “%2$@”. %1$@ other collections are hidden."),"#,
             "collections", ": `Showing collections for “${project}”. ${hidden.toLocaleString('en-US')} other collections are hidden.`,"),
            (screenCopy, "CollectionScreenCopy", #"defaultValue: "Showing collections for “\(projectName)”.")"#,
             "collections", "filteredNoHidden: (project: string) => `Showing collections for “${project}”.`"),
            // `CollectionDeletion.title(for:)` for the one collection a row deletes.
            (model, "Collection", #"String(localized: "collection.delete.confirm.title.named", defaultValue: "Delete “\(name)”?")"#,
             "collections", "deleteTitle: (name: string) => `Delete “${name}”?`"),
            (picker, "CollectionPickerSheet", #"defaultValue: "No collections match “\(searchText)”.")"#,
             "collections", "pickerNoResults: (text: string) => `No collections match “${text}”.`"),
            (mac, "MacCollectionManagerView", #"Text("New Collection").font(.headline)"#, "collections", "newTitle: 'New Collection'"),
            (mac, "MacCollectionManagerView", #"Section("Name") { TextField("Collection Name", text: $name)"#, "collections",
             "newNamePlaceholder: 'Collection Name'"),
            (mac, "MacCollectionManagerView", #"Button("Cancel") { dismiss() }"#, "collections", "newCancel: 'Cancel'"),
            (mac, "MacCollectionManagerView", #"Button("Create") { createAndDismiss() }"#, "collections", "newCreate: 'Create'"),
            (rows, "CollectionEntryRows", #"String(localized: "collection.section.collapsedCount %lld", defaultValue: "%lld hidden"), Int64(sectionEntryCount))"#,
             "collectionEditor", "hidden: (count: number) => `${count} hidden`"),
            // A section's question (`CollectionHeadingRow.deleteSectionMessage(entries:)`): a heading with nothing under it
            // has a sentence of its own.
            (rows, "CollectionEntryRows", #"guard entries > 0 else { return String(localized: "collection.section.delete.confirm.message.none", defaultValue: "Deletes this heading. It contains no entries.") }"#,
             "collectionEditor", "deleteSectionMessage: (count: number) => count === 0 ? 'Deletes this heading. It contains no entries.'"),
            (rows, "CollectionEntryRows", #"one: String(localized: "collection.section.delete.confirm.message.one", defaultValue: "Deletes this heading and the %@ entry it contains."),"#,
             "collectionEditor", ": count === 1 ? 'Deletes this heading and the 1 entry it contains.'"),
            (rows, "CollectionEntryRows", #"many: String(localized: "collection.section.delete.confirm.message.many", defaultValue: "Deletes this heading and the %@ entries it contains."))"#,
             "collectionEditor", ": `Deletes this heading and the ${count.toLocaleString('en-US')} entries it contains.`"),
            (rows, "CollectionEntryRows", #"defaultValue: "Document \(primaryLine)")"#,
             "collectionEditor", "documentLabel: (title: string) => `Document ${title}`"),
            (rows, "CollectionEntryRows", #"defaultValue: "Excerpt from \(entry.documentId): \(entry.text ?? "")")"#,
             "collectionEditor", "excerptLabel: (documentId: string, text: string) => `Excerpt from ${documentId}: ${text}`"),
            (rows, "CollectionEntryRows", #"defaultValue: "Lists \(count) document\(count == 1 ? "" : "s").")"#,
             "collectionEditor", "generatedCount: (count: number) => `Lists ${count.toLocaleString('en-US')} document${count === 1 ? '' : 's'}.`"),
            (rows, "CollectionEntryRows", #"defaultValue: "Generated block: \(title)")"#,
             "collectionEditor", "generatedLabel: (title: string) => `Generated block: ${title}`"),
            (rows, "CollectionEntryRows", #"many: String(localized: "collection.entry.chip.notes.other", defaultValue: "%@ notes")))"#,
             "collectionEditor", "notes: (count: number) => (count === 1 ? '1 note' : `${count.toLocaleString('en-US')} notes`)"),
            // Add Documents' toast and its button, the kit's since Copy-6m: the browser keeps them, since what it added and
            // what the reader chose count them.
            (screenCopy, "CollectionScreenCopy", #"one: String(localized: "collection.addDocs.addedToast.one %@", defaultValue: "Added %@ document"),"#,
             "collectionEditor", "addedOne: 'Added 1 document'"),
            (screenCopy, "CollectionScreenCopy", #"many: String(localized: "collection.addDocs.addedToast.many %@", defaultValue: "Added %@ documents"),"#,
             "collectionEditor", "addedMany: (count: number) => `Added ${count.toLocaleString('en-US')} documents`"),
            (inspector, "CollectionEntryInspector", #"many: String(localized: "collection.inspector.highlight.many", defaultValue: "%@ highlights")))"#,
             "collectionInspector", "highlightCount: (count: number) => (count === 1 ? '1 highlight' : `${count.toLocaleString('en-US')} highlights`)"),
            (inspector, "CollectionEntryInspector", #"defaultValue: "AI summary — \(name)")"#,
             "collectionInspector", "summaryFromPrompt: (name: string) => `AI summary — ${name}`"),
            (excerpts, "CollectionExcerpts", #"defaultValue: "Insert \(selectedIds.count) Excerpt\(selectedIds.count == 1 ? "" : "s")")"#,
             "addHighlights", "insert: (count: number) => `Insert ${count} Excerpt${count === 1 ? '' : 's'}`"),
            (screenCopy, "CollectionScreenCopy", #"return String(localized: "collection.addDocs.add.none", defaultValue: "Add Documents")"#,
             "addDocuments", "count === 0 ? 'Add Documents'"),
            (screenCopy, "CollectionScreenCopy", #"one: String(localized: "collection.addDocs.add.one %@", defaultValue: "Add %@ Document"),"#,
             "addDocuments", ": `Add ${count.toLocaleString('en-US')} ${count === 1 ? 'Document' : 'Documents'}`"),
            (screenCopy, "CollectionScreenCopy", #"many: String(localized: "collection.addDocs.add.many %@", defaultValue: "Add %@ Documents"),"#,
             "addDocuments", ": `Add ${count.toLocaleString('en-US')} ${count === 1 ? 'Document' : 'Documents'}`"),
            // A line of the Citations tab that named no document (S25d); its tally over the lines is the server's
            // (`AddDocumentsCitations.tally`, the kit's `CollectionScreenCopy.citationsResolved`).
            (addDocuments, "CollectionAddDocumentsSheet",
             #"Text(String(localized: "collection.addDocs.citations.noMatchPrefix", defaultValue: "No match — \(reason)"))"#,
             "addDocuments", "noMatch: (reason: string) => `No match — ${reason}`"),
        ]
        for format in formats {
            #expect(format.source.contains(format.line), "\(format.file) holds \(format.line)")
            #expect(blocks[format.block]?.contains(format.web) == true, "copy.ts's \(format.block) block holds \(format.web)")
        }
        // The banner's three sentences and the picker's go through `insideQuotes` on both sides, whose period goes inside the
        // marks around the name (L169).
        NoteViewParityTests.expect(screenCopy, holds: [
            #"SemanticMapPlateScope.insideQuotes(String( localized: "collections.filterBanner.showingAll","#,
            #"return SemanticMapPlateScope.insideQuotes(String( localized: "collections.filterBanner.filtered.noHidden","#,
            #"return SemanticMapPlateScope.insideQuotes(CountCopy.phrase( hidden, one: String(localized: "collections.filterBanner.filtered.withHidden.one %1$@ %2$@","#,
        ], file: "CollectionScreenCopy.swift")
        NoteViewParityTests.expect(try Self.web("collections/CollectionsScreen.tsx"), holds: [
            "const scopeLine = insideQuotes( showAll ? copy.collections.showingAll(projectName) : hidden > 0 ? copy.collections.filteredWithHidden(projectName, hidden) : copy.collections.filteredNoHidden(projectName), );",
        ], file: "CollectionsScreen.tsx")
        NoteViewParityTests.expect(picker, holds: [#"Text(SemanticMapPlateScope.insideQuotes(String( localized: "collection.picker.noResults","#],
                                   file: "CollectionPickerSheet.swift")
        NoteViewParityTests.expect(try Self.web("collections/CollectionPicker.tsx"), holds: ["<p>{insideQuotes(words.pickerNoResults(search))}</p>"],
                                   file: "CollectionPicker.tsx")
        // Sort by Date's two items, each with its second line, dimmed where two documents are not there to put in order
        // (`CollectionDateSortItems`, `CollectionDateSort.isOffered(for:savedSearchId:)`, L173).
        NoteViewParityTests.expect(editor, holds: [
            "Label(scope.displayLabel, systemImage: scope.systemImage) Text(scope.detail)",
            "CollectionDateSort.isOffered(for: sortedEntries, savedSearchId: collection.savedSearchId)",
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(data, holds: [
            "SmartCollectionRule.takesHandAddedEntries(savedSearchId: savedSearchId) && outline.lazy.filter { $0.entryKind == .document }.prefix(2).count == 2",
        ], file: "CollectionEntryData.swift")
        NoteViewParityTests.expect(try Self.web("collections/CollectionEditorScreen.tsx"), holds: [
            "label: copy.collectionEditor.sortWhole, detail: copy.collectionEditor.sortWholeDetail, disabled: !sortable,",
            "label: copy.collectionEditor.sortSections, detail: copy.collectionEditor.sortSectionsDetail, disabled: !sortable,",
            "const sortable = sortIsOffered(detail);",
        ], file: "CollectionEditorScreen.tsx")
        NoteViewParityTests.expect(try Self.web("collections/collectionRules.ts"), holds: [
            "return collection.takesHandAddedEntries && collection.entries.filter((entry) => entry.kind === 'document').length > 1;",
        ], file: "collectionRules.ts")
        // The inspector's choices since L44 (FRUS-Explorer#2058) say what they follow, *Follow the section: On*, the kit's
        // words (`CollectionSetting.follows(_:fromSection:)`), which the server sends as each choice's first item, where
        // 1.0's read *Default → On*; and See also's caption no longer says when it is off. Neither is written since S33c.
        for gone in [#"defaultValue: "Default → \(text)")"#,
                     #"defaultValue: "Adds a \u{201C}See also\u{201D} line listing cross-referenced documents that are also in this collection. Off unless turned on here or on the section.")"#] {
            #expect(!inspector.contains(NoteViewParityTests.flattened(gone)), "CollectionEntryInspector.swift writes \(gone) again")
        }
        #expect(blocks["collectionInspector"]?.contains("Default →") == false && blocks["collectionInspector"]?.contains("Off unless turned on") == false)
        NoteViewParityTests.expect(settingKit, holds: [
            #"? String(localized: "collection.setting.followSection", defaultValue: "Follow the section: \(value)")"#,
            #": String(localized: "collection.setting.followCollection", defaultValue: "Follow the collection: \(value)")"#,
        ], file: "CollectionExporter.swift")
        #expect(CollectionSetting.follows("On", fromSection: true) == "Follow the section: On"
                && CollectionSetting.follows("Full document", fromSection: false) == "Follow the collection: Full document")
        // The server's own words, the app's: an untitled section, a note's untitled row, a copy's name.
        #expect(CollectionEditorNaming.untitledSection == "Untitled section")
        NoteViewParityTests.expect(inspector, holds: [#"String(localized: "collection.entry.note.emptyPreview", defaultValue: "Untitled Note")"#],
                                   file: "CollectionEntryInspector.swift")
        #expect(CollectionEntryRoutes.notePreview("  ") == "Untitled Note")
        NoteViewParityTests.expect(model, holds: [#"String(localized: "collection.duplicate.name %@", defaultValue: "%@ copy"), base)"#],
                                   file: "Collection.swift")
        #expect(CollectionEditing.duplicateName("Berlin") == "Berlin copy")
        // The picker's refusals, the kit's since FRUS-Explorer#2202, which the app's sheet and the server both call.
        NoteViewParityTests.expect(picker, holds: [#"case .smartCollection: return addFailureSmartCollection"#,
                                                   #"case .overLimit(let count, let limit): return addFailureOverLimit(count: count, limit: limit, locale: locale)"#],
                                   file: "CollectionPickerSheet.swift")
        #expect(CollectionRoutes.smart().detail == CollectionPickerCopy.addFailureSmartCollection
                && CollectionRoutes.smart().detail == "This is a smart collection: its saved search chooses its documents, so you can’t add any by hand.")
    }

    /// What a Sort by Date did, its line and its Undo (`CollectionDateSort`, L173; PLAN's S42b): the rule and its words, which
    /// the server keeps, beside the app's; and the line in both editors, how long it is offered and what the next sort is
    /// told, beside the browser app's.
    @Test func sortByDatesLineAndUndoAreTheApps() throws {
        let data = try Self.app("Collections/CollectionEntryData.swift")
        let editing = try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift")
        NoteViewParityTests.expect(data, holds: [
            "let documents = before.filter { $0.entryKind == .document } documentCount = documents.count let old = Self.headings(in: before), new = Self.headings(in: after) changedSectionCount = documents.count { old[$0.id] != new[$0.id] }",
            "if entry.entryKind == .heading { heading = entry.id } else if entry.entryKind == .document, let heading { byDocument[entry.id] = heading }",
            "var changedOrder: Bool { orderBefore != orderAfter }",
            #"guard changedOrder else { return String(localized: "collection.sort.date.change.none", defaultValue: "These documents were already in date order.") }"#,
            "let documents = CountCopy.documents(documentCount, locale: locale) guard changedSectionCount > 0 else {",
            #"String(localized: "collection.sort.date.change.sorted", defaultValue: "Sorted %@ by date."), documents)"#,
            #"let moved = String(localized: "collection.sort.date.change.moved", defaultValue: "Sorted %2$@ by date. That moved %1$@ of them to another section.") return CountCopy.phrase(changedSectionCount, one: moved, many: moved, then: [documents], locale: locale)"#,
            "let sort = CollectionDateSort(from: last?.ownOrder(of: outline) ?? outline, to: sorted)",
            "func stands(in outline: [CollectionEntry]) -> Bool { outline.map(\\.id) == orderAfter }",
            "guard stands(in: outline) else { return nil }",
            "guard entries[id]?.isEmpty == false else { return nil } return entries[id]?.removeFirst()",
            "guard let own = ownOrder(of: outline) else { return } outline = own CollectionEntryOrdering.renumber(outline, in: collection)",
        ], file: "CollectionEntryData.swift")
        NoteViewParityTests.expect(editing, holds: [
            "let documents = before.filter { $0.entryKind == .document } documentCount = documents.count let old = Self.headings(in: before), new = Self.headings(in: after) changedSectionCount = documents.count { old[$0.id] != new[$0.id] }",
            "if entry.entryKind == .heading { heading = entry.id } else if entry.entryKind == .document, let heading { byDocument[entry.id] = heading }",
            "var changedOrder: Bool { orders.before != orders.after }",
            #"guard changedOrder else { return appWords("collection.sort.date.change.none", "These documents were already in date order.") }"#,
            "let documents = CountCopy.documents(documentCount, locale: SearchItem.locale) guard changedSectionCount > 0 else {",
            #"appWords("collection.sort.date.change.sorted", "Sorted %@ by date."), documents)"#,
            #"let moved = appWords("collection.sort.date.change.moved", "Sorted %2$@ by date. That moved %1$@ of them to another section.") return CountCopy.phrase(changedSectionCount, one: moved, many: moved, then: [documents], locale: SearchItem.locale)"#,
            "let sort = DateSort(from: last.flatMap { ownOrder($0, of: collection.entries) } ?? collection.entries, to: sorted)",
            "guard outline.map(\\.id) == orders.after else { return nil }",
            "guard entries[id]?.isEmpty == false else { return nil } return entries[id]?.removeFirst()",
            "guard let own = ownOrder(orders, of: collection.entries) else { return false } collection.entries = own renumber(&collection.entries) return true",
        ], file: "CollectionEditing.swift")

        // Both editors draw the line while the order the sort left stands, with Undo where it changed the reader's own; drop it
        // for good at the first change of that order; and tell the next sort of it. The app says it again for each sort, whose
        // row is its own, and the web's is a new line in its status region.
        for path in ["Collections/CollectionEditorView.swift", "Collections/MacCollectionManagerView.swift"] {
            NoteViewParityTests.expect(try Self.app(path), holds: [
                "if let dateSort, dateSort.stands(in: sortedEntries) {",
                "CollectionDateSortLine(sort: dateSort) { undoDateSort() }",
                "documentDates: documentDates, manifest: manifest, after: dateSort)",
                "dateSort?.undo(outline: &sortedEntries, in: collection) dateSort = nil",
            ], file: path)
        }
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEditorView.swift"), holds: [
            #"CollectionChangeLine(sentence: sort.sentence(), identifier: "collection.sort.date.change", onUndo: sort.changedOrder ? onUndo : nil) .id(sort.id)"#,
            ".onChange(of: outline.map(\\.id)) { _, order in if let last = sort, last.orderAfter != order { sort = nil } }",
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(try Self.web("collections/CollectionEditorScreen.tsx"), holds: [
            "const sortStands = sortRead && dateSortStands(entries, dateSort.order); if (sortRead && !sortStands) setDateSort(null); const sorted = editor && sortStands ? dateSort : null;",
            #"<div role="status" className="change-line"> {sorted && ( <p key={sorted.serial} id={`${contentsId}-sorted`}> {sorted.sentence} </p> )} </div> {editor && sorted?.undo && ("#,
            "onClick={() => void undoSort(editor, sorted, sorted.undo!)} > {copy.collectionSettings.undo}",
            "sentence: answer.sentence, undo: answer.undo, order: answer.collection.entries.map((entry) => entry.id),",
        ], file: "CollectionEditorScreen.tsx")
        NoteViewParityTests.expect(try Self.web("collections/collectionRules.ts"), holds: [
            "return entries.length === order.length && entries.every((entry, at) => entry.id === order[at]);",
        ], file: "collectionRules.ts")
        NoteViewParityTests.expect(try Self.web("api/collections.ts"), holds: [
            "{ scope, last: last.current }, undefined, read); last.current = edit.undo; return edit;",
        ], file: "collections.ts")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEntries.swift"), holds: [
            "sentence: sort.sentence, undo: sort.changedOrder ? sort.orders : nil)",
        ], file: "CollectionEntries.swift")
    }

    /// The server's mirrors of the app's editor rules over its models, each held by the lines the app's
    /// source writes them in.
    @Test func theServersMirrorsAreTheApps() throws {
        NoteViewParityTests.expect(try Self.app("Collections/CollectionOutline+App.swift"), holds: [
            // normalize
            "for item in linearize(entries) where item.entry.entryKind == .heading { if item.entry.level != item.depth { item.entry.level = item.depth } }",
            // canIndent and canOutdent
            "guard level < maxLevel else { return false }",
            "for i in stride(from: headingIndex - 1, through: 0, by: -1) where items[i].entry.entryKind == .heading { return items[i].depth >= level }",
            "return false // first heading: indenting would orphan it above level 1", "return items[headingIndex].depth > 1",
            // indent, outdent and their shift
            "guard canIndent(headingIndex, in: items) else { return } shiftSection(at: headingIndex, by: +1, items: items) normalize(entries)",
            "guard canOutdent(headingIndex, in: items) else { return } shiftSection(at: headingIndex, by: -1, items: items) normalize(entries)",
            "items[i].entry.level = min(max(items[i].depth + delta, 1), maxLevel)",
            // the move
            "guard let order = movedOrder(sorted.map(StructuralRef.init), fromIndex: fromIndex, toOffset: toOffset) else { return nil }",
            "init(isHeading: entry.entryKind == .heading, level: entry.level, bodyDepthOverride: entry.bodyDepthOverride)",
        ], file: "CollectionOutline+App.swift")
        let data = try Self.app("Collections/CollectionEntryData.swift")
        NoteViewParityTests.expect(data, holds: [
            // ordering
            "if a.sortOrder != b.sortOrder { return a.sortOrder < b.sortOrder }", "case (nil, nil): return a.id.uuidString < b.id.uuidString",
            "for (index, entry) in outline.enumerated() { entry.sortOrder = index }",
            // appendBlock
            "guard SmartCollectionRule.takesHandAddedEntries(savedSearchId: collection.savedSearchId) else { return nil }",
            #"let entry = CollectionEntry(collectionId: collection.id, documentId: "", volumeId: "", sortOrder: nextSortOrder(in: collection, outline: outline)) entry.entryKind = kind entry.text = """#,
            // Sort by Date
            "if let d = entry.dateRange.earliest { volumeDateMap[entry.volumeId] = d }",
            "if entry.entryKind == .heading, !run.isEmpty {",
            #"let aDate = documentDates["\(a.volumeId)/\(a.documentId)"] ?? volumeDateMap[a.volumeId] ?? "9999""#,
            "return entries.map { $0.entryKind == .document ? (docs.next() ?? $0) : $0 }",
            // and its tail (`CollectionDateSort.apply`, L173): a sort that moves nothing writes nothing.
            "let sorted = CollectionEntryData.sortedByDate(outline, documentDates: documentDates, manifest: manifest, withinSections: scope == .withinSections)",
            "guard sorted.map(\\.id) != outline.map(\\.id) else { return sort } outline = sorted CollectionEntryOrdering.renumber(outline, in: collection) return sort",
        ], file: "CollectionEntryData.swift")
        // An added entry lands before the back matter since FRUS-Explorer#2029 (L29), as the server's appends do since S32b:
        // the back matter is the apparatus after the last entry of another kind, moved up past what is added, with room.
        NoteViewParityTests.expect(data, holds: [
            "static let backMatterRoom = CollectionDocumentDiscovery.bulkDocumentLimit",
            "if let last = ordered.lastIndex(where: { $0.entryKind != .generated }) { return ordered[(last + 1)...] }",
            #"let leads = ordered.prefix { entry in CollectionGeneratedBlockType(rawValue: entry.generatedBlockType ?? "")?.defaultPosition == .frontMatter } return ordered[leads.endIndex...]"#,
            "static func nextSortOrder(in collection: Collection, outline: [CollectionEntry] = [], count: Int = 1) -> Int {",
            "let back = backMatter(of: ordered) let next = (ordered[..<back.startIndex].map(\\.sortOrder).max() ?? -1) + 1",
            "if let first = back.first, first.sortOrder < next + count { for (offset, block) in back.enumerated() { block.sortOrder = next + count + backMatterRoom + offset } } return next",
            "outline.insert(entry, at: outline.firstIndex { $0.sortOrder > entry.sortOrder } ?? outline.endIndex)",
            "modelContext.insert(entry) insertAppended(entry, into: &outline) return entry",
        ], file: "CollectionEntryData.swift")
        #expect(try Self.app("Collections/CollectionDocumentAppend.swift").contains("static let bulkDocumentLimit = 1_000"))
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "guard sorted.map(\\.id) != collection.entries.map(\\.id) else { return sort } collection.entries = sorted renumber(&collection.entries) return sort",
            "static let bulkDocumentLimit = 1_000", "static let backMatterRoom = bulkDocumentLimit",
            "if let last = ordered.lastIndex(where: { $0.entryKind != .generated }) { return (last + 1)..<ordered.endIndex }",
            #"let leads = ordered.prefix { entry in CollectionGeneratedBlockType(rawValue: entry.generatedBlockType ?? "")?.defaultPosition == .frontMatter } return leads.endIndex..<ordered.endIndex"#,
            "let back = backMatter(of: collection.entries) let next = (collection.entries[..<back.lowerBound].map(\\.sortOrder).max() ?? -1) + 1",
            "if let first = back.first, collection.entries[first].sortOrder < next + count { for (offset, index) in back.enumerated() { collection.entries[index].sortOrder = next + count + backMatterRoom + offset } } return next",
            "collection.entries.insert(entry, at: collection.entries.firstIndex { $0.sortOrder > entry.sortOrder } ?? collection.entries.endIndex)",
        ], file: "CollectionEditing.swift")
        let editor = try Self.app("Collections/CollectionEditorView.swift")
        NoteViewParityTests.expect(editor, holds: [
            // finishOutlineMutation: renumbered, then normalized
            "private func finishOutlineMutation() { reindexEntries() CollectionOutline.normalize(sortedEntries) try? modelContext.save() }",
            // the deletes
            "let range = CollectionOutline.sectionRange(of: index, in: items) guard range.upperBound <= sortedEntries.count else { return }",
            // A row's delete since FRUS-Explorer#1941 (L19): the entry and the headnote draft it owns, as before, at once or after
            // the row's question when it holds the reader's work, which `aRowsDeleteAsksAsTheAppsDoes` holds.
            "GeneratedSummary.deleteHeadnoteDraft(for: sortedEntries[index], in: modelContext) modelContext.delete(sortedEntries[index]) sortedEntries.remove(at: index)",
            "removeEntry(at: index) finishOutlineMutation()",
            // the move
            "let to = newOffset >= visible.count ? sortedEntries.count : visible[newOffset]",
            "guard let reordered = CollectionOutline.applyingMove( sortedEntries, fromIndex: from, toOffset: to) else { return } sortedEntries = reordered finishOutlineMutation()",
            // the commits and recordEdit: the name, and the Rename alert's, where a name left empty keeps the old (#1831)
            "collection.name = fieldText.trimmingCharacters(in: .whitespacesAndNewlines)",
            "static func name(_ fieldText: String, to collection: Collection) -> Bool { guard !CollectionEditorNaming.fieldAgrees(fieldText, withSavedName: collection.name) else { return false } collection.name = fieldText.trimmingCharacters(in: .whitespacesAndNewlines) return true }",
            "static func rename(_ fieldText: String, to collection: Collection) -> Bool { guard !fieldText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false } return name(fieldText, to: collection) }",
            "let trimmed = fieldText.trimmingCharacters(in: .whitespacesAndNewlines) collection[keyPath: keyPath] = trimmed.isEmpty ? nil : trimmed",
            "guard collection[keyPath: keyPath] != isOn else { return false }",
            "if let projectId = appState.activeProjectId, !collection.projectIds.contains(projectId) { collection.projectIds.append(projectId) }",
            "let trimmed = plain.trimmingCharacters(in: .whitespacesAndNewlines) if trimmed.isEmpty { collection.introductionText = nil collection.introductionRichText = nil",
        ], file: "CollectionEditorView.swift")
        // The apparatus (L44, FRUS-Explorer#2058; PLAN's S33b): the editor adds a block, applies one of step 2's changes and
        // puts one back through `CollectionApparatusRows`, one rule for the iOS editor and the Mac window, where 1.0's editor
        // put a block first or last itself; then renumbers, and after a change of step 2's normalizes too. None records an
        // edit. The server's mirrors, beside the app's.
        NoteViewParityTests.expect(editor, holds: [
            "CollectionApparatusRows.insert(type, into: collection, outline: &sortedEntries, modelContext: modelContext) reindexEntries()",
            "let undo = CollectionApparatusRows.apply(target, to: collection, outline: &sortedEntries, modelContext: modelContext) finishOutlineMutation() return undo",
            "CollectionApparatusRows.undo(undo, collection: collection, outline: &sortedEntries, modelContext: modelContext) finishOutlineMutation()",
        ], file: "CollectionEditorView.swift")
        for gone in ["entry.entryKind = .generated entry.generatedBlockType = type.rawValue",
                     "case .frontMatter: sortedEntries.insert(entry, at: 0) case .backMatter: sortedEntries.append(entry) } reindexEntries()"] {
            #expect(!editor.contains(NoteViewParityTests.flattened(gone)), "the editor puts a block in place itself again: \(gone)")
        }
        NoteViewParityTests.expect(try Self.app("Collections/CollectionOutline+App.swift"), holds: [
            "guard entry.entryKind == .generated, let raw = entry.generatedBlockType else { return nil } return CollectionGeneratedBlockType(rawValue: raw)",
            "CollectionApparatusSettings(contentsStyle: CollectionToCStyle(rawValue: collection.tocStyle) ?? .citation, wordCloud: collection.includeWordCloud, blocks: blocks(in: outline))",
            "switch type.defaultPosition { case .frontMatter: return 0 case .backMatter: guard type != .noteOnTheText else { return outline.count } var index = outline.count while index > 0, blockType(of: outline[index - 1]) == .noteOnTheText { index -= 1 } return index }",
            "entry.entryKind = .generated entry.generatedBlockType = type.rawValue entry.collection = collection modelContext.insert(entry) let place = min(max(index ?? insertionIndex(for: type, in: outline), 0), outline.count) outline.insert(entry, at: place) return entry",
            "let before = settings(of: collection, outline: outline) let tocStyle = collection.tocStyle, wordCloud = collection.includeWordCloud",
            "for (index, entry) in outline.enumerated() { if let type = blockType(of: entry), !target.blocks.contains(type) { removed.append((index, type)) } } for item in removed.reversed() { modelContext.delete(outline[item.index]) outline.remove(at: item.index) }",
            "for type in target.orderedBlocks where !blocks(in: outline).contains(type) { added.append(insert(type, into: collection, outline: &outline, modelContext: modelContext).id) }",
            "if collection.tocStyle != target.contentsStyle.rawValue { collection.tocStyle = target.contentsStyle.rawValue } if collection.includeWordCloud != target.wordCloud { collection.includeWordCloud = target.wordCloud } return Undo(removed: removed, added: added, tocStyle: tocStyle, includeWordCloud: wordCloud, change: CollectionApparatusChange(from: before, to: target))",
            "let added = Set(undo.added) for index in outline.indices.reversed() where added.contains(outline[index].id) { modelContext.delete(outline[index]) outline.remove(at: index) } for item in undo.removed { insert(item.type, into: collection, outline: &outline, at: item.index, modelContext: modelContext) }",
            "if collection.tocStyle != undo.tocStyle { collection.tocStyle = undo.tocStyle } if collection.includeWordCloud != undo.includeWordCloud { collection.includeWordCloud = undo.includeWordCloud }",
            // L50: the line of coverage, from the document rows with both ids.
            "guard let layer = type.coverageLayer, let collection, collection.savedSearchId == nil else { return nil }",
            ".filter { $0.entryKind == .document && !$0.volumeId.isEmpty && !$0.documentId.isEmpty } .map(\\.volumeId) return CollectionBlockCoverage(layer: layer, volumeIds: volumeIds, index: index)?.line()",
        ], file: "CollectionOutline+App.swift")
        let editing = try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift")
        NoteViewParityTests.expect(editing, holds: [
            "let entry = insert(type, into: &collection.entries, time: time) renumber(&collection.entries) return entry",
            "guard entry.entryKind == .generated, let raw = entry.generatedBlockType else { return nil } return CollectionGeneratedBlockType(rawValue: raw)",
            "CollectionApparatusSettings(contentsStyle: CollectionToCStyle(rawValue: storedTocStyle(collection)) ?? .citation, wordCloud: storedWordCloud(collection), blocks: blocks(in: collection.entries))",
            "switch type.defaultPosition { case .frontMatter: return 0 case .backMatter: guard type != .noteOnTheText else { return outline.count } var index = outline.count while index > 0, blockType(of: outline[index - 1]) == .noteOnTheText { index -= 1 } return index }",
            "entry.generatedBlockType = type.rawValue let place = min(max(index ?? insertionIndex(for: type, in: outline), 0), outline.count) outline.insert(entry, at: place) return entry",
            "let before = apparatus(collection) let tocStyle = collection.tocStyle, wordCloud = collection.includeWordCloud",
            "for (index, entry) in collection.entries.enumerated() { if let type = blockType(of: entry), !target.blocks.contains(type) { removed.append((index, type)) } } for item in removed.reversed() { collection.entries.remove(at: item.index) }",
            "for type in target.orderedBlocks where !blocks(in: collection.entries).contains(type) { added.append(insert(type, into: &collection.entries, time: time).id) }",
            "if storedTocStyle(collection) != target.contentsStyle.rawValue { collection.tocStyle = target.contentsStyle.rawValue } if storedWordCloud(collection) != target.wordCloud { collection.includeWordCloud = target.wordCloud } finishOutlineMutation(&collection.entries)",
            // Undo takes out only blocks' rows of those it names, where the app's takes out any: the browser holds the
            // record the app keeps in memory, so an id it names of another kind of row is passed over (S33b's review).
            "for index in collection.entries.indices.reversed() where added.contains(collection.entries[index].id) && collection.entries[index].entryKind == .generated { collection.entries.remove(at: index) }",
            "insert(type, into: &collection.entries, at: item.index, time: time)",
            "if collection.tocStyle != undo.tocStyle { collection.tocStyle = undo.tocStyle } if collection.includeWordCloud != undo.includeWordCloud { collection.includeWordCloud = undo.includeWordCloud } finishOutlineMutation(&collection.entries)",
            "guard let layer = type.coverageLayer, collection.savedSearchId == nil else { return nil }",
            ".filter { $0.entryKind == .document && !$0.volumeId.isEmpty && !$0.documentId.isEmpty } .map(\\.volumeId) return CollectionBlockCoverage(layer: layer, volumeIds: volumeIds, index: index)?.line(locale: locale)",
        ], file: "CollectionEditing.swift")
        // Step 2 (`CollectionApparatusStep`) and the one tap under its row: a shortcut's apparatus, a tick's and the tap's,
        // each from the collection's as it stands; and the server's, made from the collection as its write finds it.
        let step = try Self.app("Collections/CollectionCompositionRows.swift")
        NoteViewParityTests.expect(step, holds: [
            "let current = CollectionApparatusRows.settings(of: collection, outline: CollectionApparatusRows.liveOutline(of: collection))",
            "ForEach(CollectionPreset.suggestionOrder(for: collection.documentSettings)) { preset in Button(CollectionApparatusShortcut.suggested(preset).title) { apply(.suggested(preset), to: current) } }",
            "Button(CollectionApparatusShortcut.all.title) { apply(.all, to: current) }",
            "Button(CollectionApparatusShortcut.none.title) { apply(.none, to: current) }",
            "var target = current if on { target.blocks.insert(type) } else { target.blocks.remove(type) } _ = host.applyApparatus(target)",
            "lastChange = host.applyApparatus(shortcut.applied(to: current))",
            "} else if let offer = CollectionApparatusSettings.offer(documents: collection.documentSettings, apparatus: apparatus) { Button { offerUndo = host.applyApparatus(offer.adding) } label: { Label(CollectionApparatusChange(from: apparatus, to: offer.adding).addLabel,",
            "if type == .noteOnTheText, !current.blocks.contains(type), CollectionApparatusStep.wantsNoteOnTheText(collection) {",
            "if let coverage = CollectionApparatusRows.coverageLine(for: type, in: collection) {",
            // L58: the Note's line, by the export's rule, the headnotes looked up only where nothing else would be said.
            "guard collection.savedSearchId == nil else { return false }",
            "let options = CollectionExportOptions(composing: export) let entries = values.map { CollectionContentAssembly.Entry($0, proseParagraphs: nil) } if CollectionContentAssembly.noteOnTheText(over: entries, collection: export, options: options, headnote: { _, _ in nil }).hasSomethingToSay { return true }",
            "preferredPromptId: promptId, authorLine: collection.authorLine, in: context) .map { CollectionHeadnoteWriter(authorship: $0.summaryAuthorship ?? .aiGenerated, storedName: $0.writerName ?? CollectionHeadnoteWriter.unnamed, authorLine: nil) } }.hasSomethingToSay",
        ], file: "CollectionCompositionRows.swift")
        // The app's lookup, by which an entry has a headnote where the summary it chose has words, else where a summary of
        // its document that is no headnote draft has words; the set the server reads for the second, in the same terms;
        // and the kit's Note, which names a headnote's writer wherever a document has one, so that who wrote it changes
        // what the Note says and not whether it says anything.
        NoteViewParityTests.expect(try Self.app("Collections/NativeCollectionFormat+App.swift"), holds: [
            "if let sid = summaryId, let chosen = try? context.fetch(FetchDescriptor<GeneratedSummary>(predicate: #Predicate { $0.id == sid })).first, !chosen.responseText.isEmpty {",
            "predicate: #Predicate { $0.volumeId == vid && $0.documentId == did && !$0.isHeadnoteDraft }))) ?? []) .filter { !$0.responseText.isEmpty }",
        ], file: "NativeCollectionFormat+App.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightCore/UserCollections.swift"), holds: [
            "SELECT DISTINCT volume_id, document_id FROM summaries WHERE user_id = ? AND is_headnote_draft <> 1 AND response_text <> ''",
        ], file: "UserCollections.swift")
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Collections/CollectionGeneratedBlocks.swift"), holds: [
            "for document in documents { guard let writer = document.headnote else { continue }",
            "guard !groups.isEmpty else { return nil }",
        ], file: "CollectionGeneratedBlocks.swift")
        NoteViewParityTests.expect(editing, holds: [
            "let options = CollectionExportOptions(composing: export) let entries = export.entries.map { CollectionContentAssembly.Entry($0, proseParagraphs: nil) } if CollectionContentAssembly.noteOnTheText(over: entries, collection: export, options: options, headnote: { _, _ in nil }).hasSomethingToSay { return true }",
            "if !asked.contains(where: { summarized.contains($0.document) }) {",
            #"let chosen = entry.headnoteSummaryId.map(chosenWithWords.contains) ?? false return chosen || summarized.contains("\(entry.volumeId)/\(entry.documentId)") ? .appleIntelligence : nil }.hasSomethingToSay"#,
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "CollectionEditing.wantsNoteOnTheText(collection, summarized: summarized) { id in try await Blocking.run { try store.summary(id.uuidString, of: space.id).map { !$0.responseText.isEmpty } ?? false } }",
        ], file: "Collections.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "case \"all\": return CollectionApparatusShortcut.all.applied(to: current)",
            "case \"none\": return CollectionApparatusShortcut.none.applied(to: current)",
            "return CollectionApparatusShortcut.suggested(preset).applied(to: current)",
            "var target = current if ticked { target.blocks.insert(type) } else { target.blocks.remove(type) } return target",
            "return CollectionApparatusSettings.offer(documents: documents, apparatus: current)?.adding ?? current",
            "let target = try Self.target(of: body, from: CollectionEditing.apparatus(collection), documents: CollectionEditing.documentSettings(collection)) let applied = CollectionEditing.applyApparatus(target, to: &collection, at: time)",
            "CollectionEditing.undoApparatus(body.undo, to: &collection, at: time)",
            "apparatusSuggestions: CollectionPreset.suggestionOrder(for: settings).map { .init(template: $0.rawValue, title: CollectionApparatusShortcut.suggested($0).title) }",
            "apparatusOffer: offer.map { .init(template: $0.preset.rawValue, label: CollectionApparatusChange(from: apparatus, to: $0.adding).addLabel) }",
        ], file: "Collections.swift")
        // Step 1's choice (L44, PLAN's S33a), where 1.0's editor applied a preset's fields and added its blocks: a template
        // writes its seven and nothing else, keeping the fields as stored for its Undo, which writes them back, with the
        // kit's line of what changed; and the server's mirror, whose answer carries the line and the fields.
        let composition = try Self.app("Collections/CollectionCompositionRows.swift")
        NoteViewParityTests.expect(composition, holds: [
            "let before = collection.documentFields let old = collection.documentSettings collection.applyDocuments(documents)",
            "lastChoice = Choice(template: template, before: before, sentence: old.changeSentence(to: documents))",
            "collection.documentFields = choice.before",
        ], file: "CollectionCompositionRows.swift")
        #expect(!editor.contains("applyFields(to:") && !editor.contains("apparatusBlocks(notAlreadyIn:"),
                "the editor adds no template's blocks: a template sets step 1 alone (decision 157)")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "let before = documentFields(of: collection) let old = documentSettings(collection) applyDocuments(documents, to: &collection) return (before, old.changeSentence(to: documents))",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "let choice = CollectionEditing.choose(chosen.documents, in: &collection) made.withLock { $0 = choice }",
            "CollectionEditing.setDocumentFields(body.before, to: &collection)",
        ], file: "Collections.swift")
        // Your Templates (L47, PLAN's S33f). Step 1 lists the templates the user saved in the kit's order, draws chosen
        // those whose seven are the collection's, refuses a save where a template has them already, and writes a saved
        // card's seven as it writes one of the six; a save keeps the collection's seven under the name typed, with the
        // kit's line and an Undo that deletes it; a rename writes the name and stamps it; a delete says so with the kit's
        // line, and its Undo saves the template again under its id, its name and its seven, made now but for the day it was
        // first made. The server's mirrors, beside the app's: a template is the export's record, saved as the model's init
        // writes it.
        NoteViewParityTests.expect(composition, holds: [
            "CollectionSavedTemplates.sorted(CollectionTemplate.oneCopyEach(templateCopies).map(\\.savedTemplate))",
            "let savedInForce = Set(CollectionSavedTemplates.inForce(settings, among: saved).map(\\.id))",
            "saveButton(refusal: CollectionSavedTemplates.saveRefusal(for: settings, saved: saved))",
            #"CollectionTemplateCard(title: template.name, subtitle: CollectionSavedTemplates.documentsLine(template.documents), needs: nil, isInForce: inForce.contains(template.id), identifier: "collection.savedTemplate.card") { choose(template) }"#,
            "private func choose(_ template: CollectionSavedTemplate) { choose(template.documents, as: .saved(template.id)) }",
            "guard let name = CollectionSavedTemplates.validName(draftName), let context = collection.modelContext else { return }",
            "let template = CollectionTemplate(name: name, documents: collection.documentSettings) context.insert(template)",
            "lastTemplateChange = TemplateChange(sentence: CollectionSavedTemplates.savedSentence(name: name)) { CollectionTemplate.delete(id, in: context)",
            "case .rename(let id, _): CollectionTemplate.rename(id, to: name, in: context)",
            "let createdAt = CollectionTemplate.copies(of: template.id, in: context).first?.createdAt",
            "lastTemplateChange = TemplateChange(sentence: CollectionSavedTemplates.deletedSentence(name: template.name)) { let restored = CollectionTemplate(name: template.name, documents: template.documents) restored.id = template.id restored.createdAt = createdAt ?? restored.createdAt",
        ], file: "CollectionCompositionRows.swift")
        NoteViewParityTests.expect(try Self.app("Models/CollectionTemplate.swift"), holds: [
            "self.id = UUID() self.name = name self.opening = Self.openingValue(documents.opening) self.bodyDepth = documents.bodyDepth.rawValue self.includeFootnotes = documents.footnotes self.includeSourceNote = documents.sourceNote self.includeNotes = documents.notes self.applyHighlights = documents.highlights self.includeHeadnotes = documents.headnotes let now = Date.now createdAt = now lastModified = now",
            "(opening == .volumeHeading ? CollectionDocumentPlan.Opening.volumeHeading : CollectionDocumentPlan.Opening.citation).rawValue",
            "for copy in copies(of: id, in: context) { copy.name = name copy.lastModified = .now }",
            "for copy in copies(of: id, in: context) { context.delete(copy) }",
        ], file: "CollectionTemplate.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionTemplates.swift"), holds: [
            "CollectionTemplateExport(id: UUID(), name: name, opening: openingValue(documents.opening), bodyDepth: documents.bodyDepth.rawValue, includeFootnotes: documents.footnotes, includeSourceNote: documents.sourceNote, includeNotes: documents.notes, applyHighlights: documents.highlights, includeHeadnotes: documents.headnotes, createdAt: time, lastModified: time)",
            "(opening == .volumeHeading ? CollectionDocumentPlan.Opening.volumeHeading : CollectionDocumentPlan.Opening.citation).rawValue",
            "let order = CollectionSavedTemplates.sorted(records.map(\\.record.savedTemplate)).map(\\.id)",
            "if let refusal = CollectionSavedTemplates.saveRefusal(for: settings, saved: saved) {",
            "let record = made(name: name, documents: settings, at: UserStoreDate.rounded(time))",
            #"let values: [String: SQLiteValue] = ["name": .text(name), "last_modified": MacImport.date(UserStoreDate.rounded(time))]"#,
            "sentence: CollectionSavedTemplates.deletedSentence(name: held.name),",
            "var record = made(name: name, documents: body.documents.settings, at: UserStoreDate.rounded(time)) record.id = id record.createdAt = createdAt ?? record.createdAt",
        ], file: "CollectionTemplates.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "let savedInForce = Set(CollectionSavedTemplates.inForce(settings, among: saved).map(\\.id))",
            "saveRefusal: CollectionSavedTemplates.saveRefusal(for: settings, saved: saved),",
            "let template = try CollectionTemplateRoutes.record(row).savedTemplate chosen = (template.name, template.documents)",
        ], file: "Collections.swift")
        // Same Settings for Others… (L47, PLAN's S33f): each document chosen but the source keeps its eight as they were for
        // Undo and takes the source's, counted as changed where one of the eight differed, the eight the kit's rule writes
        // as the app's entry writes them; Undo writes back each one the collection still holds; the sheet names each of the
        // eight by the source's own value, else what it follows; and its line counts the documents chosen that can take
        // them. The server's mirrors, beside the app's.
        let sameSettings = try Self.app("Collections/CollectionSameSettingsSheet.swift")
        NoteViewParityTests.expect(sameSettings, holds: [
            "func takeSameSettings(_ choices: CollectionEntryChoices) { bodyDepthOverride = choices.bodyDepth summaryPromptIdOverride = choices.summaryPromptId includeFootnotesOverride = choices.footnotes includeSourceNoteOverride = choices.sourceNote includeRelatedDocuments = choices.seeAlso includeNotesOverride = choices.notes applyHighlightsOverride = choices.highlights includeHeadnote = choices.headnote }",
            "for target in targets where target.id != source.id && target.entryKind == .document { let own = target.sameSettingsChoices before[target.id] = own if !own.differences(from: choices).isEmpty { changed += 1 } target.takeSameSettings(choices) }",
            "for entry in entries { if let choices = undo.before[entry.id] { entry.takeSameSettings(choices) } }",
            "return CollectionSameSettings.targets(for: source.id, in: documentEntries.map(CollectionEntryExport.init)) .compactMap { byId[$0.id] }",
            "CollectionOwnSettings.rowName(entry, headers: request.headers)",
            "if CollectionOwnSettings.ownValue(setting, of: source) != nil { return CollectionOwnSettings.valueName(setting, of: source, promptName: promptName) } return CollectionOwnSettings.followedWords(setting, by: source, promptName: promptName)",
            "give(from: source, to: targets.filter { chosen.contains($0.id) })",
            "lastCopy = (CollectionSameSettings.doneSentence(count: targets.count, changed: result.changed, source: name(of: source)), result.undo)",
        ], file: "CollectionSameSettingsSheet.swift")
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Collections/CollectionSameSettings.swift"), holds: [
            "var copy = entry copy.bodyDepthOverride = bodyDepth copy.summaryPromptIdOverride = summaryPromptId copy.includeFootnotesOverride = footnotes copy.includeSourceNoteOverride = sourceNote copy.includeRelatedDocuments = seeAlso copy.includeNotesOverride = notes copy.applyHighlightsOverride = highlights copy.includeHeadnote = headnote return copy",
        ], file: "CollectionSameSettings.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionSameSettings.swift"), holds: [
            "for index in entries.indices where targets.contains(entries[index].id) { let target = entries[index] guard target.id != source.id && target.entryKind == .document else { continue } let own = CollectionEntryChoices(of: target)",
            "if !own.differences(from: choices).isEmpty { changed += 1 } entries[index] = choices.applied(to: target)",
            "if let choices = before[entries[index].id] { entries[index] = choices.applied(to: entries[index]) }",
            "let targets = CollectionSameSettings.targets(for: source.id, in: collection.entries).filter { chosen.contains($0.id) }",
            "let sentence = CollectionSameSettings.doneSentence(count: targets.count, changed: applied.changed, source: CollectionEditing.rowName(source, headers: headers))",
            "sourceName: CollectionEditing.rowName(entry, headers: headers),",
            "if CollectionEditing.ownValue(setting, of: entry) != nil { return CollectionEditing.valueName(setting, of: entry, promptName: promptName) } return CollectionEditing.followedWords(setting, of: index, in: collection, promptName: promptName)",
            "guard CollectionEditing.takesHandAddedEntries(collection) else {",
        ], file: "CollectionSameSettings.swift")
        // The list's Rename Collection alert saves what `rename` commits, and no more: no `recordEdit()`, so
        // the collection stays in the projects it was in (#1831). The server's mirrors, beside the app's.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionListView.swift"), holds: [
            #"Button(String(localized: "common.save", defaultValue: "Save")) { if CollectionEditorCommit.rename(name, to: collection) { try? modelContext.save() } }"#,
        ], file: "CollectionListView.swift")
        let listSource = try NoteViewParityTests.read(NoteViewParityTests.app, "Collections/CollectionListView.swift")
        let alertStart = try #require(listSource.range(of: "private struct CollectionRenameAlert: ViewModifier {"))
        let alertEnd = listSource.range(of: "\n}\n", range: alertStart.upperBound..<listSource.endIndex)?.upperBound ?? listSource.endIndex
        let renameAlert = listSource[alertStart.lowerBound..<alertEnd]
        #expect(renameAlert.contains("CollectionEditorCommit.rename(name, to: collection)"))
        #expect(!renameAlert.contains("recordEdit") && !renameAlert.contains("projectIds"),
                "the Rename alert never reaches the editor's recordEdit(), nor any project of the collection's")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "guard !CollectionEditorNaming.fieldAgrees(fieldText, withSavedName: collection.name) else { return false } collection.name = fieldText.trimmingCharacters(in: .whitespacesAndNewlines) return true",
            "guard !fieldText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false } return name(fieldText, to: &collection)",
        ], file: "CollectionEditing.swift")
        var named = CollectionRoutes.newCollection(name: "Berlin", projectIds: [], at: Date(timeIntervalSince1970: 0))
        #expect(!CollectionEditing.rename(" \n", to: &named) && named.name == "Berlin", "a name left empty keeps the old one")
        #expect(!CollectionEditing.rename(" Berlin ", to: &named), "nor is a name written that says what the saved one does")
        #expect(CollectionEditing.rename("\tBonn ", to: &named) && named.name == "Bonn")
        #expect(CollectionEditing.name("  ", to: &named) && named.name == "", "the editor's Name writes an empty one")
        let discovery = try Self.app("Collections/CollectionAddDocumentsSheet.swift")
        NoteViewParityTests.expect(discovery, holds: [
            // Since FRUS-Explorer#2029 the add makes room for every document ahead of the back matter, each put in its place.
            "var next = CollectionEntryOrdering.nextSortOrder(in: collection, outline: sortedEntries, count: refs.count) for ref in refs {",
            "modelContext.insert(entry) CollectionEntryOrdering.insertAppended(entry, into: &sortedEntries) next += 1",
            "let nextOrder = CollectionEntryOrdering.nextSortOrder(in: collection)",
            "for entry in entries where entry.entryKind == .document { counts[documentKey(volumeId: entry.volumeId, documentId: entry.documentId), default: 0] += 1 } return Set(counts.filter { $0.value > 1 }.keys)",
        ], file: "CollectionAddDocumentsSheet.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionPickerSheet.swift"), holds: [
            "guard !existing.contains(where: { $0.entryKind == .document && $0.documentId == entry.documentId && $0.volumeId == entry.volumeId }) else {",
            "CollectionExcerpts.appendToCollection(excerpt, collection: collection, modelContext: modelContext)",
        ], file: "CollectionPickerSheet.swift")
        let excerpts = try Self.app("Collections/CollectionExcerpts.swift")
        NoteViewParityTests.expect(excerpts, holds: [
            "var next = CollectionEntryOrdering.nextSortOrder(in: collection, outline: sortedEntries, count: captures.count) for capture in captures {",
            "modelContext.insert(entry) CollectionEntryOrdering.insertAppended(entry, into: &sortedEntries) next += 1",
            "let nextOrder = CollectionEntryOrdering.nextSortOrder(in: collection) let entry = makeEntry(from: capture, collectionId: collection.id, sortOrder: nextOrder)",
            "guard !highlight.selectedText.isEmpty else { return nil }",
            "renderingVersion: highlight.renderingVersion.isEmpty ? nil : highlight.renderingVersion, colorTag: highlight.colorTag)",
            "entry.entryKind = .excerpt entry.text = capture.text entry.excerptStart = capture.start entry.excerptEnd = capture.end entry.excerptRenderingVersion = capture.renderingVersion entry.excerptColorTag = capture.colorTag",
        ], file: "CollectionExcerpts.swift")
        let model = try Self.app("Models/Collection.swift")
        NoteViewParityTests.expect(model, holds: [
            // the footnote flags
            "includeFootnotes = footnotes includeSourceNote = sourceNote footnoteStyle = Self.bestFitFootnoteStyleRawValue(footnotes: footnotes, sourceNote: sourceNote)",
            // the document count and SmartCollectionRule
            "(documentEntries ?? []).count { $0.entryKind == .document }", "savedSearchId == nil",
            "case .document, .heading, .prose, .excerpt: return true case .generated, .unrecognized: return false",
            // the duplicate: what it copies
            #"let base = name.isEmpty ? String(localized: "collection.untitled.name", defaultValue: "Untitled Collection") : name"#,
            "copy.subtitle = subtitle copy.authorLine = authorLine copy.introductionText = introductionText copy.introductionRichText = introductionRichText copy.includeColophon = includeColophon",
            "copy.savedSearchId = savedSearchId",
            "for entry in (documentEntries ?? []).sorted(by: { $0.sortOrder < $1.sortOrder }) {",
            "GeneratedSummary.duplicateHeadnoteDraft(from: entry, to: e, in: context)",
        ], file: "Collection.swift")
        // Since FRUS-Explorer#2029 (L29) the app's copy keeps every setting, the two export stamps and format 8's facts
        // among them, and each entry's date line and headnote default, as the server's does since S32b.
        NoteViewParityTests.expect(model, holds: [
            "copy.includeProjectProvenance = includeProjectProvenance copy.includeMethodAppendix = includeMethodAppendix",
            "copy.citationStyle = citationStyle copy.opening = opening copy.labelsJSON = labelsJSON copy.defaultIncludeRelatedDocuments = defaultIncludeRelatedDocuments",
            "copy.documentBreak = documentBreak copy.pageNumbersInWord = pageNumbersInWord context.insert(copy)",
            "e.titleOverride = entry.titleOverride e.dateLine = entry.dateLine e.headnoteDefault = entry.headnoteDefault e.level = entry.level",
        ], file: "Collection.swift")
        let summaries = try Self.app("Models/GeneratedSummary.swift")
        NoteViewParityTests.expect(summaries, holds: [
            "predicate: #Predicate { $0.id == sid && $0.isHeadnoteDraft }))) ?? [] for draft in drafts { context.delete(draft) }",
        ], file: "GeneratedSummary.swift")
        // A duplicate's headnote draft keeps its writer since FRUS-Explorer#2029, a format 8 field the server keeps since
        // S32b's migration 10.
        NoteViewParityTests.expect(summaries, holds: [
            "authorship: draft.authorship ?? .aiGenerated, isHeadnoteDraft: true, writerName: draft.writerName) context.insert(copyDraft) copyEntry.headnoteSummaryId = copyDraft.id",
        ], file: "GeneratedSummary.swift")
        // Step 1's seven, where 1.0 applied and matched a template's whole recipe (FRUS-Explorer#2058, L44; PLAN's S33a):
        // read as the export reads them, written through the effective footnote setters and nothing else, the stored
        // fields read and written back as they are, for Undo, and a template in force where its seven are the collection's;
        // and the server's mirrors, over the export's values.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionExporter+App.swift"), holds: [
            "CollectionDocumentSettings(composing: CollectionExport(self, entries: []))",
            "opening = (settings.opening == .volumeHeading ? CollectionDocumentPlan.Opening.volumeHeading : CollectionDocumentPlan.Opening.citation).rawValue defaultBodyDepth = settings.bodyDepth.rawValue effectiveIncludeFootnotes = settings.footnotes effectiveIncludeSourceNote = settings.sourceNote includeNotes = settings.notes applyHighlights = settings.highlights defaultIncludeHeadnote = settings.headnotes",
            "DocumentFields(opening: opening, defaultBodyDepth: defaultBodyDepth, footnoteStyle: footnoteStyle, includeFootnotes: includeFootnotes, includeSourceNote: includeSourceNote, includeNotes: includeNotes, applyHighlights: applyHighlights, defaultIncludeHeadnote: defaultIncludeHeadnote)",
            "opening = newValue.opening defaultBodyDepth = newValue.defaultBodyDepth footnoteStyle = newValue.footnoteStyle includeFootnotes = newValue.includeFootnotes includeSourceNote = newValue.includeSourceNote includeNotes = newValue.includeNotes applyHighlights = newValue.applyHighlights defaultIncludeHeadnote = newValue.defaultIncludeHeadnote",
            "func matches(_ collection: Collection) -> Bool { documents == collection.documentSettings }",
        ], file: "CollectionExporter+App.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "CollectionDocumentSettings(composing: collection)",
            "collection.opening = (settings.opening == .volumeHeading ? CollectionDocumentPlan.Opening.volumeHeading : CollectionDocumentPlan.Opening.citation).rawValue collection.defaultBodyDepth = settings.bodyDepth.rawValue",
            "writeFootnoteFlags(footnotes: settings.footnotes, sourceNote: effectiveIncludeSourceNote(collection), to: &collection) writeFootnoteFlags(footnotes: effectiveIncludeFootnotes(collection), sourceNote: settings.sourceNote, to: &collection)",
            "collection.includeNotes = settings.notes collection.applyHighlights = settings.highlights collection.defaultIncludeHeadnote = settings.headnotes",
            "collection.opening = fields.opening collection.defaultBodyDepth = fields.defaultBodyDepth collection.footnoteStyle = fields.footnoteStyle collection.includeFootnotes = fields.includeFootnotes collection.includeSourceNote = fields.includeSourceNote collection.includeNotes = fields.includeNotes collection.applyHighlights = fields.applyHighlights collection.defaultIncludeHeadnote = fields.defaultIncludeHeadnote",
            "preset.documents == documentSettings(collection)",
        ], file: "CollectionEditing.swift")
        // The effective setters, as `writeFootnoteFlags` mirrors them: each writes its flag beside the other's effective one.
        NoteViewParityTests.expect(model, holds: [
            "set { writeFootnoteFlags(footnotes: newValue, sourceNote: effectiveIncludeSourceNote) }",
            "set { writeFootnoteFlags(footnotes: effectiveIncludeFootnotes, sourceNote: newValue) }",
        ], file: "Collection.swift")
        let inspector = try Self.app("Collections/CollectionEntryInspector.swift")
        NoteViewParityTests.expect(inspector, holds: [
            // the selections
            "if Set(selected).isSuperset(of: allIds) { entry.selectedHighlightIds = [] } else if selected.isEmpty { entry.selectedHighlightIds = [] entry.applyHighlightsOverride = false } else { entry.selectedHighlightIds = selected }",
            "} else if let legacy = entry.researchNoteId { selected = [legacy] } else { selected = allIds } // Clear the legacy link once we start writing the array (single source of truth). entry.researchNoteId = nil",
            "if !entry.selectedNoteIds.isEmpty { return entry.selectedNoteIds.contains(id) } if let legacy = entry.researchNoteId { return legacy == id } return true",
            // the title override, the notes' rows, the highlights' order and the summary shown
            "set: { entry.titleOverride = $0.isEmpty ? nil : $0 }),",
            "let trimmed = note.bodyText.prefix(60).trimmingCharacters(in: .whitespacesAndNewlines)",
            ".sorted { ($0.lastModified ?? .distantPast) > ($1.lastModified ?? .distantPast) }",
            ".sorted { ($0.createdAt ?? .distantPast) < ($1.createdAt ?? .distantPast) }",
            ".filter { !$0.responseText.isEmpty && !$0.isHeadnoteDraft }",
            "let shown = collectionPromptId.flatMap { pid in summaries.first { $0.promptId == pid } } ?? summaries.first",
        ], file: "CollectionEntryInspector.swift")
        // A document's settings at Selected passages since FRUS-Explorer#2069 (L46), S33d's, where 1.0 read an empty
        // selection as every highlight: an empty selection chooses none while a collection file's passages print, and the
        // none-chosen mark is no highlight's. What a change stores at the depth is the kit's rule since #2217 (L134),
        // `CollectionSelectedPassages.selection(afterSetting:included:in:highlightIds:keepsFilePassages:)`, which both
        // call, so that unselecting the last returns the document to the passages of the file it came with, where it keeps
        // any, and otherwise to its heading only; none chosen, however it was stored, prints a file's passages
        // (`choosesNoHighlight(_:)`); and each passage the export leaves out is marked, a file's only while they print
        // (#2090, L113). The server's mirrors are over the export's values, the depth through the kit's cascade.
        NoteViewParityTests.expect(inspector, holds: [
            "private var isAtPassagesDepth: Bool { !isHeading && effectiveBodyDepth == .selectedPassages }",
            "isAtPassagesDepth && !importedPassages.isEmpty && CollectionSelectedPassages.choosesNoHighlight(entry.selectedHighlightIds)",
            "if entry.selectedHighlightIds.isEmpty { return !importedPassagesPrint } return entry.selectedHighlightIds.contains(id)",
            "if isAtPassagesDepth { entry.selectedHighlightIds = CollectionSelectedPassages.selection( afterSetting: id, included: include, in: entry.selectedHighlightIds, highlightIds: allIds, keepsFilePassages: !importedPassages.isEmpty) return }",
            "let current = entry.selectedHighlightIds.isEmpty ? allIds : entry.selectedHighlightIds var selected = current.filter { $0 != CollectionSelectedPassages.noneChosen }",
            "Text(importedPassages.isEmpty ? String(localized: \"collection.inspector.highlight.passagesCaption\",",
            "isAtPassagesDepth && highlightIncluded(choice.id) && passagesResolution?.leavesOut(choice.passage) == true",
            "if importedPassagesPrint, passagesResolution?.leavesOut(passage) == true { leftOutMark }",
        ], file: "CollectionEntryInspector.swift")
        // 1.0's two, which S32a retired to S33d: gone from the app since #2069, as from the server.
        let passagesGone = [
            "var selected = entry.selectedHighlightIds.isEmpty ? allIds : entry.selectedHighlightIds",
            "entry.selectedHighlightIds.isEmpty || entry.selectedHighlightIds.contains(id)",
        ]
        NoteViewParityTests.expect(inspector, gone: passagesGone, file: "CollectionEntryInspector.swift")
        NoteViewParityTests.expect(editing, gone: passagesGone, file: "CollectionEditing.swift")
        NoteViewParityTests.expect(editing, holds: [
            "isAtPassagesDepth && !importedPassages(of: entry).isEmpty && CollectionSelectedPassages.choosesNoHighlight(entry.selectedHighlightIds ?? [])",
            "if held.isEmpty { return !importedPassagesPrint(entry, atPassagesDepth: isAtPassagesDepth) } return held.contains(id)",
            "if isAtPassagesDepth { entry.selectedHighlightIds = CollectionSelectedPassages.selection( afterSetting: id, included: include, in: held, highlightIds: allIds, keepsFilePassages: !importedPassages(of: entry).isEmpty) return }",
            "var selected = (held.isEmpty ? allIds : held).filter { $0 != CollectionSelectedPassages.noneChosen }",
            "collection.entries[index].entryKind == .document && bodyDepths(of: collection)[index] == .selectedPassages",
            "CollectionBodyDepth.resolve(entryOverride: outline[index].bodyDepthOverride, sectionOverride: sections[index], collectionDefault: collectionDefault)",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.web("collections/EntryInspector.tsx"), holds: [
            "{data.passages.fromFile.length > 0 ? words.passagesCaptionFileKept : words.passagesCaption}",
        ], file: "EntryInspector.tsx")
        // The provenance's source note, asked for as the export asks for it (L173): none for a volume that prints none, nor
        // for a mark of the book's own.
        NoteViewParityTests.expect(inspector, holds: ["sourceNote = SourceNoteParser.sourceNote(stored, inVolume: vid)"],
                                   file: "CollectionEntryInspector.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEntries.swift"), holds: [
            "sourceNote: SourceNoteParser.sourceNote(facts?.sourceNote, inVolume: entry.volumeId),",
            "leftOut: atPassagesDepth && included && resolution?.leavesOut(CollectionSelectedPassages.Passage(passage)) == true)",
            "leftOut: importedPassagesPrint && resolution.leavesOut(passage))",
        ], file: "CollectionEntries.swift")
        // What a document at Selected passages prints, which the row's chip and the settings' sentence say, read as the app
        // reads it (`CollectionSelectedPassages.resolution(of:appState:in:)`, L46): the passages its export offers, those of
        // a document whose every passage was made against the indexed text printed with nothing parsed, else placed in its
        // parse, a file's held to the indexed text; and the words, the app's and the server's.
        let passages = try Self.app("Collections/CollectionSelectedPassages+App.swift")
        let read = [
            "guard !passages.isEmpty else {",
            "!revision.bodyHash.isEmpty, passages.allSatisfy({ $0.renderingVersion == revision.bodyHash }) {",
            "var converter = ASTToRenderNodeConverter(volumeId: vid) model = converter.convert(ast) }",
            "body = try? await pipeline.fetchDocumentBodyText(volumeId: vid, documentId: did) }",
        ]
        NoteViewParityTests.expect(passages, holds: read + [
            "Resolution(origin: origin, offered: 0, printed: 0, notFound: 0, placed: true)",
            "if origin != .collectionFile, let pipeline = appState.indexingPipeline, let revision = try? await pipeline.documentRevision(volumeId: vid, documentId: did),",
            "return Resolution(origin: origin, offered: passages.count, printed: passages.count, notFound: 0, placed: true)",
            "if origin == .collectionFile, let pipeline = appState.indexingPipeline {",
            "return resolve(highlights: highlights, selectedHighlightIds: entry.selectedHighlightIds, imported: imported, model: model, bodyText: body).resolution",
        ], file: "CollectionSelectedPassages+App.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionContent.swift"), holds: read + [
            "CollectionSelectedPassages.Resolution(origin: origin, offered: 0, printed: 0, notFound: 0, placed: true)",
            "if origin != .collectionFile, let pipeline = served?.pipeline, let revision = try? await pipeline.documentRevision(volumeId: vid, documentId: did),",
            "return CollectionSelectedPassages.Resolution(origin: origin, offered: passages.count, printed: passages.count, notFound: 0, placed: true)",
            "if origin == .collectionFile, let pipeline = served?.pipeline {",
            "return CollectionSelectedPassages.resolve(highlights: highlights, selectedHighlightIds: selected, imported: imported, model: model, bodyText: body).resolution",
        ], file: "CollectionContent.swift")
        let chipCases = ["if resolution.offered == 0 {", "if resolution.placed, resolution.printed == 0 {", "if resolution.notFound > 0 {"]
        NoteViewParityTests.expect(passages, holds: chipCases, file: "CollectionSelectedPassages+App.swift")
        NoteViewParityTests.expect(editing, holds: chipCases, file: "CollectionEditing.swift")
        for (key, value) in [
            ("collection.entry.chip.passages.none", "No passages"), ("collection.entry.chip.passages.noneFound", "No passage found"),
            ("collection.entry.chip.passages.leftOut.one", "%@ passage left out"), ("collection.entry.chip.passages.leftOut.many", "%@ passages left out"),
            ("collection.entry.chip.passages.one", "%@ passage"), ("collection.entry.chip.passages.many", "%@ passages"),
            ("collection.passages.sentence.none", "No passage of this document is chosen, so it prints its heading only."),
            ("collection.passages.sentence.noneFound",
             "None of this document’s passages is found in its text as it now reads, so it prints its heading only."),
            ("collection.passages.sentence.leftOut.one",
             "%@ passage is left out: its words are not found in the document’s text as it now reads."),
            ("collection.passages.sentence.leftOut.many",
             "%@ passages are left out: their words are not found in the document’s text as it now reads."),
            ("collection.passages.sentence.one", "%@ passage prints, under the document’s heading and dateline."),
            ("collection.passages.sentence.many", "%@ passages print, under the document’s heading and dateline."),
        ] {
            #expect(NoteViewParityTests.writes(passages, key, value), "CollectionSelectedPassages+App writes \(key) as \(value)")
            #expect(editing.contains("appWords(\"\(key)\", \"\(value)\")"), "CollectionEditing.swift writes \(key) as \(value)")
        }
        // The defaults 1.0 gave a document, a section's own or else the collection's, and the title override's placeholder
        // as 1.0 wrote it, which the section's sheet (FRUS-Explorer#2058) and the citation's style (#2053) and plain text
        // (#2084) replaced, and S33c with them.
        NoteViewParityTests.expect(inspector, gone: [
            "highlights: section { $0.applyHighlightsOverride } ?? collection.applyHighlights,",
            "sourceNote: section { $0.includeSourceNoteOverride } ?? collection.effectiveIncludeSourceNote,",
            "related: section { $0.includeRelatedDocuments } ?? false,",
            "headnote: collection.defaultIncludeHeadnote",
            #"return "\(vol) — \(entry.documentId)""#,
        ], file: "CollectionEntryInspector.swift")
        // Since S33c: the headnote card where the headnote resolves on, the document's own choice, else what it follows,
        // its section's headnote default (L43) before the collection's; the date line, stored as typed; the title
        // override's placeholder, the citation in plain text (#2084, L109), else the volume and the document's id; and a
        // note's or a passage's opening words, which its checkbox is named by (#2006), a passage with no words stored by
        // its colour. And the server's mirrors.
        let entries = try Self.server("Sources/FRUSLightAPI/CollectionEntries.swift")
        let placeholder = #"if !citation.isEmpty { return CitationPlainText.plain(citation) } let volume = volumeTitle.isEmpty ? volumeId : volumeTitle return "\(volume) — \(documentId)""#
        let opening = #"let words = text.split(whereSeparator: { $0.isWhitespace || $0.isNewline }) let opening = words.prefix(8).joined(separator: " ") return words.count > 8 ? opening + "…" : opening"#
        NoteViewParityTests.expect(inspector, holds: [
            "if entry.includeHeadnote ?? (CollectionOwnSettings.followed(.headnotes, by: entry).value as? Bool) ?? false { headnoteCard }",
            "set: { entry.dateLine = $0.isEmpty ? nil : $0 }),",
            placeholder, opening,
            "Self.openingWords(choice.preview)))",
            #"String(format: String(localized: "collection.inspector.highlight.include %@", defaultValue: "Include the passage “%@”"), Self.openingWords($0.text)) } ?? String(format: String(localized: "collection.inspector.highlight.includeColour %@", defaultValue: "Include the %@ highlight"), choice.color.displayName))"#,
        ], file: "CollectionEntryInspector.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionExcerpts.swift"), holds: [
            "guard !highlight.selectedText.isEmpty else { return nil }",
        ], file: "CollectionExcerpts.swift")
        NoteViewParityTests.expect(entries, holds: [
            "followsHeadnote: CollectionEditing.followed(.headnotes, of: index, in: collection).value as? Bool ?? false,",
            placeholder, opening,
            "return .init(id: id.uuidString, preview: preview, opening: openingWords(preview),",
            "let text = highlight.selectedText.isEmpty ? nil : highlight.selectedText",
            "return .init(id: id.uuidString, colorTag: highlight.colorTag, text: text, opening: text.map(openingWords),",
        ], file: "CollectionEntries.swift")
        // What a section or a document sets for itself, and what it follows where it sets nothing (L44,
        // `CollectionOwnSettings`), and the server's mirror over the export's values: a heading's headnote setting is its
        // section's default; the nearest section around a row that sets one, else the collection's own value, a field the
        // export leaves out at the model's initial value; a choice's first item in the kit's words; step 1's lists of the
        // rows that set their own, each named as both editors name it, with their value and their count; and Clear.
        let ownRules = [
            "case .headnotes: return isHeading ? entry.headnoteDefault : entry.includeHeadnote",
            "outline.filter { ownValue(setting, of: $0) != nil }",
            #"case let value as Bool: return CollectionSetting.onOff(value) case let raw as String: return CollectionBodyDepth(rawValue: raw)?.displayName ?? raw case let id as UUID: return promptName(id) default: return """#,
            "row.entryKind == .heading && position != index ? ownValue(setting, of: row) : nil",
            "return (collectionValue(setting, of: collection), false)",
            "case let value as Bool: words = CollectionSetting.onOff(value) case let raw as String: words = (CollectionBodyDepth(rawValue: raw) ?? .full).displayName case let id as UUID: words = promptName(id)",
            "return CollectionSetting.follows(words, fromSection: followed.fromSection)",
            #"let text = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" return text.isEmpty ? CollectionEditorNaming.untitledSection : text } if let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty { return title } return headers["\(entry.volumeId)/\(entry.documentId)"] ?? "\(entry.volumeId) \(entry.documentId)""#,
        ]
        NoteViewParityTests.expect(try Self.app("Collections/CollectionOutline+App.swift"), holds: ownRules + [
            "setting != .opening",
            "let ordered = (collection.documentEntries ?? []).filter { !$0.isDeleted }.sorted { $0.sortOrder < $1.sortOrder }",
            "if let value = CollectionOutline.sectionOverrideValues(ordered.map(CollectionOutline.StructuralRef.init), headingValues: values)[index] { return (value, true) }",
            "case .bodyDepth: return collection.defaultBodyDepth case",
            "case .headnotes: return collection.defaultIncludeHeadnote }",
            #"default: words = String(localized: "collection.inspector.override.prompt.none", defaultValue: "None")"#,
            // A prompt that's gone (L174), which read "None", as if none had been chosen.
            #"static var promptNotFound: String { String(localized: "collection.setting.prompt.notFound", defaultValue: "Prompt not found") }"#,
            #"one: String(localized: "collection.setting.ownCount.one", defaultValue: "%@ sets its own"), many: String(localized: "collection.setting.ownCount.many", defaultValue: "%@ set their own"))"#,
            "case .headnotes: if entry.entryKind == .heading { entry.headnoteDefault = nil } else { entry.includeHeadnote = nil }",
        ], file: "CollectionOutline+App.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionCompositionRows.swift"), holds: [
            "let rows = CollectionOwnSettings.rows(setting: setting, in: CollectionApparatusRows.liveOutline(of: collection)) if !rows.isEmpty { let phrase = CollectionOwnSettings.countPhrase(rows.count)",
            "Text(CollectionOwnSettings.valueName(setting, of: entry, promptName: promptName))",
            "CollectionOwnSettings.clear(setting, of: rows.filter { chosen.contains($0.id) })",
            "allPrompts.first { $0.id == id }?.name ?? CollectionOwnSettings.promptNotFound",
        ], file: "CollectionCompositionRows.swift")
        for file in ["Collections/CollectionEntryInspector.swift", "Collections/CollectionSameSettingsSheet.swift"] {
            NoteViewParityTests.expect(try Self.app(file), holds: ["?.name ?? CollectionOwnSettings.promptNotFound"], file: file)
        }
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEditorView.swift"), holds: [
            "name: { CollectionOwnSettings.rowName($0, headers: documentHeaders) },",
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: ownRules + [
            "static let cascadingSettings = CollectionSetting.allCases.filter { $0 != .opening }",
            "if let value = CollectionOutline.sectionOverrideValues(ordered.map(ref), headingValues: values)[index] { return (value, true) }",
            "case .bodyDepth: return collection.defaultBodyDepth ?? CollectionBodyDepth.full.rawValue",
            "case .headnotes: return collection.defaultIncludeHeadnote ?? false",
            "default: words = promptNone",
            #"static let promptNone = appWords("collection.inspector.override.prompt.none", "None")"#,
            #"static let promptNotFound = appWords("collection.setting.prompt.notFound", "Prompt not found")"#,
            #"one: appWords("collection.setting.ownCount.one", "%@ sets its own"), many: appWords("collection.setting.ownCount.many", "%@ set their own"),"#,
            "case .headnotes: if outline[index].entryKind == .heading { outline[index].headnoteDefault = nil } else { outline[index].includeHeadnote = nil }",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "let rows = CollectionEditing.rows(setting: setting, in: entries) guard !rows.isEmpty else { return nil }",
            "return .init(setting: setting.rawValue, count: CollectionEditing.countPhrase(rows.count), rows: rows.map { row in .init(entryId: row.id.uuidString, name: CollectionEditing.rowName(row, headers: headers), value: CollectionEditing.valueName(setting, of: row) { prompts[$0.uuidString] ?? CollectionEditing.promptNotFound })",
        ], file: "Collections.swift")
        for file in ["CollectionEntries.swift", "CollectionSameSettings.swift"] {
            NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/\(file)"), holds: ["?? CollectionEditing.promptNotFound"], file: file)
        }
        NoteViewParityTests.expect(entries, holds: [
            "CollectionEditing.clear(setting, of: ids, in: &collection.entries)",
        ], file: "CollectionEntries.swift")
        NoteViewParityTests.expect(try Self.app("Citation/ZoteroJSONExporter+App.swift"), holds: ["return (tags: tagNames.sorted(), notes: noteBodies)"],
                                   file: "ZoteroJSONExporter+App.swift")
        NoteViewParityTests.expect(try Self.app("DocumentView/ResearchRailView.swift"), holds: [
            #"$0.volumeId == volumeId && $0.documentId == documentId && $0.kind == "document""#,
            "return CollectionEditorNaming.sortedByListName(result)",
        ], file: "ResearchRailView.swift")
        NoteViewParityTests.expect(try Self.app("Models/Collection.swift"), holds: [
            "let order = listOrder($0.name, $1.name) return order != .orderedSame ? order == .orderedAscending : $0.id.uuidString < $1.id.uuidString",
        ], file: "Collection.swift")
        // The kit's rules the server calls, which a pin move could change under it.
        let kit = try Self.kit("FRUSCoreKit/Collections/CollectionExporter.swift")
        NoteViewParityTests.expect(kit, holds: [
            "summariesAvailable ? allCases : allCases.filter { $0 != .summaryOnly }",
        ], file: "CollectionExporter.swift")
        // L44 (FRUS-Explorer#2058) gave each template its documents and a suggested apparatus, and renamed three: the
        // server's step 1 writes the documents (S33a's), and step 2's Suggested for… and the one tap the apparatus (S33b's).
        #expect(CollectionPreset.allCases.filter { $0.documents.bodyDepth == .summaryOnly } == [.summaries],
                "Summaries is the one template that composes summaries, which the server offers only where some are stored")
        #expect(CollectionRoutes.offeredPresets(summariesAvailable: false)
                == [.fullTextAsPrinted, .fullTextWithAnnotations, .citationsWithNotes, .citationsWithSourceNotes, .fullTextWithEverything])
        #expect(CollectionRoutes.offeredPresets(summariesAvailable: true) == CollectionPreset.allCases)
    }

    /// The browser app's mirrors of the app's view rules, each held by the lines the app's source
    /// writes them in and the lines of collectionRules.ts that mirror them.
    @Test func theWebsMirrorsAreTheApps() throws {
        let rules = try Self.web("collections/collectionRules.ts")
        let model = try Self.app("Models/Collection.swift")
        NoteViewParityTests.expect(model, holds: [
            "static let managerDefaultShowAllCollections = true",
            "guard let projectId = activeProjectId, !showAll else { return all } return all.filter { $0.projectIds.contains(projectId) }",
        ], file: "Collection.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionListView.swift"), holds: [
            "return allCollections.filter { !$0.projectIds.contains(projectId) }.count",
            "@Query(sort: \\Collection.lastModified, order: .reverse) private var allCollections: [Collection]",
            // A row's menu (#1831, FRUS-Explorer#2049): Export… first since L35, which opens the export sheet for that
            // collection (PLAN's S33f); then Rename, its field holding the name as saved, then Duplicate; Word Cloud,
            // which the web leaves out until it has a word cloud (S24i); Create Static Snapshot, a smart collection's;
            // and Delete last, which asks.
            #"Button { exporting = collection } label: { Label(String(localized: "collection.editor.actions.export", defaultValue: "Export…"), systemImage: "square.and.arrow.up") } if separated { Divider() } Button { renameText = collection.name renaming = collection } label: {"#,
            #"Button { renameText = collection.name renaming = collection } label: { Label(String(localized: "common.rename", defaultValue: "Rename"), systemImage: "pencil") } Button { _ = collection.duplicate(in: modelContext) try? modelContext.save() } label: {"#,
            #"systemImage: "camera") } } if !forVoiceOver { Divider() Button(role: .destructive) { pendingDeletionId = collection.id } label: { Label(CollectionDeletion.action, systemImage: "trash") } }"#,
            // The question every delete asks: `CollectionDeletion`'s title, its Delete and Cancel, and its message.
            #"confirmationDialog(CollectionDeletion.title(for: collections), isPresented: isPresented, titleVisibility: .visible, presenting: collections) { doomed in Button(CollectionDeletion.action, role: .destructive) { onDelete(doomed) } Button(String(localized: "common.cancel", defaultValue: "Cancel"), role: .cancel) {} } message: { doomed in Text(CollectionDeletion.message(count: doomed.count)) }"#,
        ], file: "CollectionListView.swift")
        // The menu's tail as 1.0 drew it, which Export… from the lists (FRUS-Explorer#2049, L35) rearranged, and the web's
        // row followed in S33f: Export… leads it.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionListView.swift"), gone: [
            "Divider() Button { appState.openWordCloud(.collection(id: collection.id), from: sceneID) } label: {",
            #"systemImage: "camera") } } Divider() Button(role: .destructive) { pendingDeletionId = collection.id } label: { Label(CollectionDeletion.action, systemImage: "trash") } }"#,
        ], file: "CollectionListView.swift")
        NoteViewParityTests.expect(model, holds: [
            // The title names one collection as its row does, and the message is for one.
            "if collections.count == 1, let only = collections.first { let name = CollectionEditorNaming.listName(savedName: only.name)",
            "static func message(count: Int) -> String { count == 1",
        ], file: "Collection.swift")
        // The web's row: the menu's buttons in its order, Word Cloud aside; the alert's field holding the name as
        // saved; and the question for the one collection a row deletes, named by its row.
        let screen = try Self.web("collections/CollectionsScreen.tsx")
        let order = ["{copy.collections.export}", "{copy.collections.rename}", "{copy.collections.duplicate}", "{copy.collections.snapshot}",
                     "{copy.collections.delete}"]
            .map { screen.range(of: $0)?.lowerBound }
        #expect(order.allSatisfy { $0 != nil } && zip(order, order.dropFirst()).allSatisfy { $0! < $1! },
                "CollectionsScreen.tsx's row orders its buttons as the app's menu")
        NoteViewParityTests.expect(screen, holds: [
            "const [name, setName] = useState(collection.name);",
            "onRename={(name, version) => renameCollection(editor, renaming.id, name, version)}",
            "{copy.collections.deleteTitle(collection.listName)}",
            "<p id={messageId}>{whose(copy.collections.deleteMessage, copy.spaces.teams.collectionDelete)}</p>",
        ], file: "CollectionsScreen.tsx")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionOutline+App.swift"), holds: [
            "guard savedSearchId != nil else { return visibleRows(in: items, collapsedHeadingIds: collapsedHeadingIds) }",
            "return SmartCollectionRule.leavesOut(entry.entryKind, savedSearchId: savedSearchId) ? nil : VisibleRow(index: index, depth: 0, id: entry.id)",
        ], file: "CollectionOutline+App.swift")
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Collections/CollectionOutline.swift"), holds: [
            "let range = sectionRange(of: index, refs: refs) hidden.formUnion((range.lowerBound + 1) ..< range.upperBound)",
        ], file: "CollectionOutline.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEditorView.swift"), holds: [
            "let steps = sortedEntries[row.index].entryKind == .heading ? max(0, row.depth - 1) : row.depth",
            "guard pos > 0 else { return } moveVisibleRows(IndexSet(integer: pos), to: pos - 1, visible: rows.map(\\.index))",
            "let blockEnd = movedBlockEnd(of: rows[pos].index) return rows[(pos + 1)...].contains { $0.index >= blockEnd }",
            "guard let nextPos = visible.indices.first(where: { visible[$0] >= blockEnd }) else { return } moveVisibleRows(IndexSet(integer: pos), to: nextPos + 1, visible: visible)",
            "return CollectionOutline.sectionRange(of: fullIndex, in: items).upperBound } return fullIndex + 1",
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEntryRows.swift"), holds: [
            "if let raw = entry.bodyDepthOverride, let depth = CollectionBodyDepth(rawValue: raw) {",
            "if entry.includeNotesOverride == false {",
            "if !entry.selectedNoteIds.isEmpty { return entry.selectedNoteIds.count } if entry.researchNoteId != nil { return 1 } return availableNoteCount",
            "if entry.applyHighlightsOverride == false {", "if entry.includeRelatedDocuments == true {",
        ], file: "CollectionEntryRows.swift")
        // L46: at Selected passages, its own or followed, the chip of what the document prints (`EntryPassagesChip`): what
        // the entry offers until its document is read, as if each of its passages printed, then the read, which it keeps
        // while it reads again, read aloud as the sentence; and the server's mirrors, which say which rows and what each
        // offers, and the web's.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEntryRows.swift"), holds: [
            "if entry.entryKind == .document, CollectionSelectedPassages.depth(of: entry) == .selectedPassages { EntryPassagesChip(entry: entry) }",
            "if let resolution { return resolution }",
            ".task(id: signature) { resolution = await CollectionSelectedPassages.resolution(of: entry, appState: appState, in: modelContext) }",
            "return CollectionSelectedPassages.Resolution(origin: offered.origin, offered: offered.passages.count, printed: offered.passages.count, notFound: 0, placed: false)",
            "let text = CollectionSelectedPassages.chipText(shown) ?? CollectionBodyDepth.selectedPassages.chipLabel",
            ".accessibilityLabel(CollectionSelectedPassages.sentence(shown) ?? text)",
        ], file: "CollectionEntryRows.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "return CollectionSelectedPassages.Resolution(origin: offered.origin, offered: offered.passages.count, printed: offered.passages.count, notFound: 0, placed: false)",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEntries.swift"), holds: [
            "collection.entries[$0].entryKind == .document && depths[$0] == .selectedPassages",
        ], file: "CollectionEntries.swift")
        NoteViewParityTests.expect(try Self.web("collections/collectionRules.ts"), holds: [
            "if (entry.kind === 'document' && passages) chips.push({ kind: 'passages', ...passages });",
        ], file: "collectionRules.ts")
        NoteViewParityTests.expect(try Self.web("collections/EntryRows.tsx"), holds: [
            "{chip.kind === 'passages' ? <PassagesChipText entry={entry} offered={chip} collection={collection} /> : chipText(chip)}",
            "const read = useQuery({ ...collectionPassagesQuery(collection.id, passagesSignature(collection)), placeholderData: keepPreviousData });",
            "const shown = read.data?.entries.find((item) => item.entryId === entry.id)?.passages ?? offered;",
            "<span aria-hidden=\"true\">{shown.chip}</span> <span className=\"visually-hidden\">{shown.sentence}</span>",
        ], file: "EntryRows.tsx")
        // A row's headnote chip: the document's own choice, else its section's headnote default (L43; FRUS-Explorer#2053),
        // the nearest enclosing heading's, through the kit's cascade, else the collection's, where 1.0 read the
        // collection's alone; and the server's mirror, which answers each document's section default.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEntryRows.swift"), gone: [
            "entry.includeHeadnote ?? entry.collection?.defaultIncludeHeadnote ?? false",
        ], file: "CollectionEntryRows.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEntryRows.swift"), holds: [
            "if let own = entry.includeHeadnote { return own } return collectionEntrySectionHeadnoteDefault(entry) ?? entry.collection?.defaultIncludeHeadnote ?? false",
            "guard entries.contains(where: { $0.headnoteDefault != nil && $0.entryKind == .heading }) else { return nil }",
            "return CollectionOutline.sectionOverrideValues( ordered.map(CollectionOutline.StructuralRef.init), headingValues: ordered.map { $0.entryKind == .heading ? $0.headnoteDefault : nil })[index]",
        ], file: "CollectionEntryRows.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "guard outline.contains(where: { $0.headnoteDefault != nil && $0.entryKind == .heading }) else {",
            "return CollectionOutline.sectionOverrideValues( outline.map(ref), headingValues: outline.map { $0.entryKind == .heading ? $0.headnoteDefault : nil })",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "sectionHeadnoteDefault: kind == .document ? sectionHeadnoteDefaults[index] : nil,",
        ], file: "Collections.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionCompositionRows.swift"), holds: [
            "return available.contains(current) ? available : available + [current]",
            // The Summary prompt, shown too where only a section or a document prints a summary, and with an item for a
            // prompt that's gone (L174).
            "if CollectionOwnSettings.printsASummary(collection, outline: CollectionApparatusRows.liveOutline(of: collection)) {",
            "if let chosen = collection.summaryPromptId, !allPrompts.contains(where: { $0.id == chosen }) { Text(CollectionOwnSettings.promptNotFound).tag(UUID?.some(chosen)) }",
        ], file: "CollectionCompositionRows.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEntryInspector.swift"), holds: [
            "if let chosen = entry.summaryPromptIdOverride, !promptChoices.contains(where: { $0.id == chosen }) { Text(CollectionOwnSettings.promptNotFound).tag(UUID?.some(chosen)) }",
        ], file: "CollectionEntryInspector.swift")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionOutline+App.swift"), holds: [
            "let summary = CollectionBodyDepth.summaryOnly.rawValue return collection.defaultBodyDepth == summary || outline.contains { ($0.entryKind == .heading || $0.entryKind == .document) && $0.bodyDepthOverride == summary }",
        ], file: "CollectionOutline+App.swift")
        NoteViewParityTests.expect(try Self.web("collections/collectionRules.ts"), holds: [
            "return (collection.defaultBodyDepth === 'summaryOnly' || collection.entries.some((entry) => (entry.kind === 'heading' || entry.kind === 'document') && entry.bodyDepthOverride === 'summaryOnly'));",
        ], file: "collectionRules.ts")
        NoteViewParityTests.expect(try Self.web("collections/CollectionSettings.tsx"), holds: [
            "const summaries = printsASummary(detail);",
            "const promptGone = detail.summaryPromptId !== undefined && !detail.prompts.some((held) => held.id === detail.summaryPromptId);",
            "{promptGone && <option value={detail.summaryPromptId}>{words.promptNotFound}</option>}",
        ], file: "CollectionSettings.tsx")
        NoteViewParityTests.expect(try Self.web("collections/EntryInspector.tsx"), holds: [
            "const promptGone = prompt !== undefined && !detail.prompts.some((held) => held.id === prompt);",
            "{promptGone && <option value={prompt}>{settings.promptNotFound}</option>}",
        ], file: "EntryInspector.tsx")
        // Step 1 and Citations & wording (L43, L44; PLAN's S33a), each control's binding, and the lines of the server and
        // the browser app that mirror it: Highlights in body where the body depth prints the text (L46), where 1.0's asked
        // for the full text; the openings in the picker's order; See also; the style, History at State for none; Wording's
        // labels in the kit's order, each field's own word or empty, written into the stored map; the card read as Active
        // where its template is in force; the differences line only before a choice; and the row's summary.
        let composition = try Self.app("Collections/CollectionCompositionRows.swift")
        NoteViewParityTests.expect(composition, holds: [
            ".disabled(!bodyDepth.wrappedValue.printsText)",
            "Binding(get: { collection.opening == CollectionDocumentPlan.Opening.volumeHeading.rawValue ? .volumeHeading : .citation }, set: { collection.opening = $0.rawValue })",
            "ForEach([CollectionDocumentPlan.Opening.volumeHeading, .citation], id: \\.self) { Text(CollectionDocumentSettings.openingName($0)).tag($0) }",
            "Toggle(isOn: $collection.defaultIncludeRelatedDocuments) {",
            "selection: Binding(get: { collection.citationStyle.flatMap(CitationStyle.init(rawValue:)) ?? .historyAtState }, set: { collection.citationStyle = $0.rawValue })) { ForEach(CitationStyle.allCases) { Text($0.displayName).tag($0) } }",
            "ForEach(CollectionWording.Label.allCases, id: \\.self) { label in",
            #"Binding(get: { CollectionWording(json: collection.labelsJSON).ownWord(for: label) ?? "" }, set: { collection.labelsJSON = CollectionWording.updating(collection.labelsJSON, label: label, with: $0) })"#,
            "TextField(text: wording(label), prompt: Text(label.appWord)) {",
            #".accessibilityValue(isInForce ? String(localized: "composition.presets.active", defaultValue: "Active") : [subtitle, needs].compactMap { $0 }.joined(separator: ". "))"#,
            "self.init(title: preset.displayName, subtitle: preset.subtitle, needs: preset.needs, isInForce: isInForce,",
            "if lastChoice == nil, savedInForce.isEmpty, let line = state.differencesSentence(settings) {",
            // The cards two to a row on the Mac and the iPad, and a choice's line under the row of the card that made it.
            "stride(from: 0, to: items.count, by: columns).map { Array(items[$0..<min($0 + columns, items.count)]) }",
            "#else return 2 #endif",
            "if let lastChoice, case .preset(let preset) = lastChoice.template, row.contains(preset) { changeLine(lastChoice) }",
            "let documents = CollectionSavedTemplates.summary(of: collection.documentSettings, saved: CollectionTemplate.oneCopyEach(templateCopies).map(\\.savedTemplate))",
            #"stepRow(.documents, number: 1, title: CollectionSettingsSteps.documentsTitle, value: documents, identifier: "collection.settings.documents.row")"#,
            // Each control named by the kit's name for its setting.
            "Picker(CollectionSetting.opening.displayName, selection: opening) {", "Picker(CollectionSetting.bodyDepth.displayName, selection: bodyDepth) {",
            "Picker(CollectionSetting.summaryPrompt.displayName,", "Toggle(CollectionSetting.footnotes.displayName, isOn: Binding(",
            "Toggle(CollectionSetting.sourceNote.displayName, isOn: Binding(", "Text(CollectionSetting.seeAlso.displayName)",
            "Toggle(CollectionSetting.notes.displayName, isOn: $collection.includeNotes)",
            "Toggle(CollectionSetting.highlights.displayName, isOn: $collection.applyHighlights)",
            "Toggle(CollectionSetting.headnotes.displayName, isOn: $collection.defaultIncludeHeadnote)",
        ], file: "CollectionCompositionRows.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "bodyDepthsWithoutText: CollectionBodyDepth.allCases.filter { !$0.printsText }.map(\\.rawValue),",
            "documentsSummary: CollectionSavedTemplates.summary(of: settings, saved: saved),",
            "documentsDifferences: savedInForce.isEmpty ? CollectionDocumentsState(settings).differencesSentence(settings) : nil,",
            "opening: collection.opening == CollectionDocumentPlan.Opening.volumeHeading.rawValue ? CollectionDocumentPlan.Opening.volumeHeading.rawValue : CollectionDocumentPlan.Opening.citation.rawValue,",
            "defaultIncludeRelatedDocuments: collection.defaultIncludeRelatedDocuments ?? false,",
            "citationStyle: (collection.citationStyle.flatMap(CitationStyle.init(rawValue:)) ?? .historyAtState).rawValue,",
            "wording: CollectionWording.Label.allCases.map { label in .init(label: label.rawValue, appWord: label.appWord, ownWord: wording.ownWord(for: label)) },",
            "collection.labelsJSON = CollectionWording.updating(collection.labelsJSON, label: label, with: text)",
            "guard let opening = CollectionDocumentPlan.Opening(rawValue: name), opening != .title else {",
        ], file: "Collections.swift")
        let settingsSheet = try Self.web("collections/CollectionSettings.tsx")
        NoteViewParityTests.expect(settingsSheet, holds: [
            "const bodyPrintsText = !detail.bodyDepthsWithoutText.includes(detail.defaultBodyDepth);",
            "disabled={!bodyPrintsText}",
            "for (let start = 0; start < templates.length; start += 2) rows.push(templates.slice(start, start + 2));",
            "const line = index === lineRow ? lastChoice : null;",
            "const citationStyles: CitationStyleName[] = ['historyAtState', 'chicago', 'turabian'];",
            "return active ? words.presetActive : [template.subtitle, needs(id)].filter(Boolean).join('. ');",
            "aria-label={words.stepName(1, words.documents)}",
            "{detail.documentsSummary}",
            "{!lastChoice && detail.documentsDifferences && <p className=\"note\">{detail.documentsDifferences}</p>}",
            "{detail.wording.map((label) => (",
            "placeholder={label.appWord} aria-label={words.wordingField(label.appWord)}",
            "updateCollection(client, collectionId, { wording: { [label.label]: value } }, read)",
            "onChange={(on) => void change({ defaultIncludeRelatedDocuments: on })}",
        ], file: "CollectionSettings.tsx")
        // Your Templates in the browser (L47, PLAN's S33f): a saved card says Active where it is in force and its line
        // otherwise, with no line of what it needs; Save as Template… is not offered where a template has these seven,
        // with the kit's reason under it, else its hint; and a name is trimmed, and nothing empty is written.
        NoteViewParityTests.expect(composition, holds: [
            ".disabled(refusal != nil) .accessibilityHint(refusal ?? String(localized: \"collection.savedTemplate.saveAction.hint\", defaultValue: \"Keeps the seven settings below as a template you name.\"))",
            "if let refusal { Text(refusal)",
            ".disabled(CollectionSavedTemplates.validName(draftName) == nil)",
        ], file: "CollectionCompositionRows.swift")
        NoteViewParityTests.expect(settingsSheet, holds: [
            "{template.active ? words.presetActive : template.line}",
            "aria-disabled={refusal !== null || busy}",
            "{refusal !== null ? (",
            "{words.saveTemplateHint}",
            "const name = draft.trim();",
            "aria-disabled={name === '' || busy}",
        ], file: "CollectionSettings.tsx")
        // Same Settings for Others… on a document's row (L47, PLAN's S33f): offered only where the collection takes documents
        // by hand and holds another document; the sheet's Choose All where more than one can take them, Choose None once
        // every one is chosen, and Give not offered until one is.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEditorView.swift"), holds: [
            "guard takesHandAddedEntries, sortedEntries.contains(where: { $0.id != entry.id && $0.entryKind == .document }) else { return nil }",
        ], file: "CollectionEditorView.swift")
        NoteViewParityTests.expect(try Self.web("collections/CollectionEditorScreen.tsx"), holds: [
            "const documents = entries.filter((entry) => entry.kind === 'document');",
            "if (!hand || !documents.some((other) => other.id !== entry.id)) return undefined;",
        ], file: "CollectionEditorScreen.tsx")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionSameSettingsSheet.swift"), holds: [
            #"if targets.count > 1 { Button(chosen.count == targets.count ? String(localized: "collection.setting.own.chooseNone", defaultValue: "Choose None") : String(localized: "collection.setting.own.chooseAll", defaultValue: "Choose All")) { chosen = chosen.count == targets.count ? [] : Set(targets.map(\.id)) }"#,
            ".disabled(chosen.isEmpty)",
        ], file: "CollectionSameSettingsSheet.swift")
        NoteViewParityTests.expect(try Self.web("collections/SameSettingsSheet.tsx"), holds: [
            "const everyOne = targets.length > 0 && chosenTargets.length === targets.length;",
            "{targets.length > 1 && (",
            "setChosen(everyOne ? new Set() : new Set(targets.map((target) => target.entryId)))",
            "{everyOne ? words.chooseNone : words.chooseAll}",
            "aria-disabled={chosenTargets.length === 0 || busy}",
            "{chosenTargets.length === 0 ? words.giveNone : words.give(chosenTargets.length)}",
        ], file: "SameSettingsSheet.tsx")
        NoteViewParityTests.expect(try Self.web("api/collections.ts"), holds: [
            "export const openings = ['volumeHeading', 'citation'] as const;",
        ], file: "collections.ts")
        // The page (L48, PLAN's S33e), under Citations & wording: Between documents, Each format’s own for none, which a
        // value this build does not know reads as, with the kit's line under it for the choice; and Page numbers in Word,
        // off until turned on. The server's mirrors write each as its binding writes it, and the browser's controls send
        // them so.
        NoteViewParityTests.expect(composition, holds: [
            "CollectionPageRows(collection: collection)",
            "collection.documentBreak.flatMap(CollectionDocumentBreak.init(rawValue:))",
            "Picker(selection: Binding(get: { documentBreak }, set: { collection.documentBreak = $0?.rawValue })) {",
            "Text(CollectionDocumentBreak.formatDefaultName).tag(CollectionDocumentBreak?.none) ForEach(CollectionDocumentBreak.allCases) { choice in Text(choice.displayName).tag(CollectionDocumentBreak?.some(choice)) }",
            "Text(CollectionDocumentBreak.controlName) Text(CollectionDocumentBreak.sentence(for: documentBreak))",
            "Toggle(isOn: $collection.pageNumbersInWord) {",
        ], file: "CollectionCompositionRows.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "documentBreak: collection.documentBreak.flatMap(CollectionDocumentBreak.init(rawValue:))?.rawValue,",
            "pageNumbersInWord: collection.pageNumbersInWord ?? false,",
            "if let documentBreak { collection.documentBreak = documentBreak?.rawValue }",
            "if let flag = body.pageNumbersInWord { collection.pageNumbersInWord = flag }",
        ], file: "Collections.swift")
        NoteViewParityTests.expect(settingsSheet, holds: [
            "value={detail.documentBreak ?? ''}",
            "onChoose={(value) => void change({ documentBreak: documentBreaks.find((each) => each === value) ?? null })}",
            #"<option value="">{words.documentBreaks.formatDefault}</option>"#,
            "{words.documentBreakSentences[detail.documentBreak ?? 'formatDefault']}",
            "checked={detail.pageNumbersInWord}",
            "onChange={(on) => void change({ pageNumbersInWord: on })}",
        ], file: "CollectionSettings.tsx")
        NoteViewParityTests.expect(try Self.web("api/collections.ts"), holds: [
            "export const documentBreaks = ['newPage', 'runOn'] as const;",
        ], file: "collections.ts")
        #expect(CollectionDocumentBreak.allCases.map(\.rawValue) == ["newPage", "runOn"], "the web's documentBreaks are the kit's")
        #expect(CollectionPaperSize.allCases.map(\.rawValue) == ["letter", "a4"], "the web's paperSizes are the kit's")
        // What a new collection starts with (L43, decisions 159 and 160): the volume's heading leading, in the style chosen
        // in Settings ▸ Display, History at State where none is, from both editors' New Collection; and the server's
        // New Collection, which reads the user's synced style.
        NoteViewParityTests.expect(try Self.app("Models/Collection.swift"), holds: [
            "func applyNewCollectionDefaults(citationStyle: CitationStyle) { opening = CollectionDocumentPlan.Opening.volumeHeading.rawValue self.citationStyle = citationStyle.rawValue }",
        ], file: "Collection.swift")
        for file in ["Collections/MacCollectionManagerView.swift", "Collections/CollectionEditorView.swift"] {
            NoteViewParityTests.expect(try Self.app(file), holds: ["c.applyNewCollectionDefaults(citationStyle: .current)"], file: file)
        }
        NoteViewParityTests.expect(try Self.app("Citation/CitationStyle+Preference.swift"), holds: [
            "guard let raw = defaults.string(forKey: SettingsKeys.citationStyle), let style = CitationStyle(rawValue: raw) else { return .historyAtState } return style",
        ], file: "CitationStyle+Preference.swift")
        NoteViewParityTests.expect(try Self.app("Settings/SettingsSyncCoordinator.swift"), holds: [
            #"record.citationStyleRaw = store.string(forKey: SettingsKeys.citationStyle) ?? """#,
        ], file: "SettingsSyncCoordinator.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift"), holds: [
            "static func applyNewCollectionDefaults(citationStyle: CitationStyle, to collection: inout CollectionExport) { collection.opening = CollectionDocumentPlan.Opening.volumeHeading.rawValue collection.citationStyle = citationStyle.rawValue }",
            "guard let style = CitationStyle(rawValue: raw) else { return .historyAtState } return style",
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "let display = try await PreferenceRoutes.preferences(of: access.personID, in: store).citationStyle CollectionEditing.applyNewCollectionDefaults(citationStyle: CollectionEditing.currentCitationStyle(display), to: &made)",
        ], file: "Collections.swift")
        #expect(CitationStyle.allCases.map(\.rawValue) == ["historyAtState", "chicago", "turabian"], "the web's citationStyles are the kit's")
        #expect(CollectionWording.Label.allCases.count == 13, "Wording's thirteen labels (L43, L51 to L53), each a field")
        NoteViewParityTests.expect(try Self.app("Collections/CollectionPickerSheet.swift"), holds: [
            "if let at = place[id(item)] { known.append((at, item)) } else { new.append(item) }",
            "return new + known.sorted { $0.place < $1.place }.map(\\.item)", "takesEntries = !isSmart",
            "DispatchQueue.main.asyncAfter(deadline: .now() + result.pause) { dismiss() }",
        ], file: "CollectionPickerSheet.swift")
        // Its outcome since FRUS-Explorer#1941 (L19): Added, or Already here for a document the collection held, each said
        // aloud, and its pause before the picker closes; in the kit since Copy-6m (FRUS-Explorer#2202).
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Collections/CollectionPickerOutcome.swift"), holds: [
            "self = insertedCount == 0 ? .alreadyIn : .added", "public var pause: Double { self == .alreadyIn ? 0.8 : 0.6 }",
        ], file: "CollectionPickerOutcome.swift")
        NoteViewParityTests.expect(try Self.kit("FRUSCoreKit/Collections/CollectionEditorNaming.swift"), holds: [
            "listName(savedName: savedName).localizedCaseInsensitiveContains(searchText)",
        ], file: "CollectionEditorNaming.swift")
        NoteViewParityTests.expect(rules, holds: [
            "export const managerDefaultShowAllCollections = true;",
            "if (!activeProjectId || showAll) return [...all];",
            "if (collection.savedSearchId) { return entries.flatMap((entry, index) => (entry.leftOut ? [] : [{ index, depth: 0, entry }])); }",
            "for (let i = index + 1; i < (entry.sectionEnd ?? index + 1); i += 1) hidden.add(i);",
            "return row.entry.kind === 'heading' ? Math.max(0, row.depth - 1) : row.depth;",
            "return entry.kind === 'heading' ? (entry.sectionEnd ?? index + 1) : index + 1;",
            "return { from: row.index, to: newOffset >= rows.length ? count : rows[newOffset]!.index };",
            "return pos > 0 ? visibleMove(rows, pos, pos - 1, count) : null;",
            "return rows.slice(pos + 1).some((later) => later.index >= blockEnd);",
            "return nextPos < 0 ? null : visibleMove(rows, pos, nextPos + 1, entries.length);",
            "if (entry.includeNotesOverride === false) {",
            "const count = entry.selectedNoteIds.length > 0 ? entry.selectedNoteIds.length : entry.researchNoteId ? 1 : (entry.noteCount ?? 0);",
            "return entry.includeHeadnote ?? entry.sectionHeadnoteDefault ?? collection.defaultIncludeHeadnote;",
            "return current && !offered.includes(current) ? [...offered, current] : [...offered];",
            "return [...made, ...known.sort((a, b) => a.at - b.at).map((entry) => entry.item)];",
        ], file: "collectionRules.ts")
        let picker = try Self.web("collections/CollectionPicker.tsx")
        NoteViewParityTests.expect(picker, holds: ["export const addedPause = 600;", "export const heldPause = 800;"], file: "CollectionPicker.tsx")
    }

    /// A row's question before its delete takes the reader's work, since FRUS-Explorer#1941 (L19): what a row
    /// holds (`CollectionEntryDeletion.holding`), the server's mirror over the export's values and its answers
    /// kind by kind, a headnote draft as the store finds one; every route a row is deleted by asking first,
    /// a heading's Delete Heading Only among them, and the others at once; and the dialog's form, its words
    /// by what the row holds, its destructive action and its Cancel; each held by the lines the app's source
    /// writes it in and the lines of the server and the browser app that mirror it.
    @Test func aRowsDeleteAsksAsTheAppsDoes() throws {
        let rows = try Self.app("Collections/CollectionEntryRows.swift")
        NoteViewParityTests.expect(rows, holds: [
            #"let plain = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? """#,
            "return !plain.isEmpty || (entry.text == nil && entry.richText != nil) ? .noteBlockText : nil",
            "case .heading: return hasSectionDefaults(entry) ? .sectionDefaults : nil",
            "case .document: if hasHeadnoteDraft { return .documentHeadnote } return hasDocumentSettings(entry) ? .documentSettings : nil",
            "case .excerpt, .generated, .unrecognized: return nil",
            "entry.bodyDepthOverride != nil || entry.applyHighlightsOverride != nil || entry.includeNotesOverride != nil || entry.includeSourceNoteOverride != nil || entry.includeFootnotesOverride != nil || entry.summaryPromptIdOverride != nil || entry.includeRelatedDocuments != nil || entry.headnoteDefault != nil",
            #"let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" let dateLine = entry.dateLine?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" return !title.isEmpty || !dateLine.isEmpty || hasSectionDefaults(entry) || entry.includeHeadnote != nil || entry.headnoteSummaryId != nil || !entry.selectedNoteIds.isEmpty || entry.researchNoteId != nil || !entry.selectedHighlightIds.isEmpty"#,
            "let hasDraft = entry.entryKind == .document && GeneratedSummary.headnoteDraftExists(for: entry, in: context) return holding(entry, hasHeadnoteDraft: hasDraft)",
            // The dialog: the title by what the row holds, its destructive action, then Cancel, and the message.
            "content.confirmationDialog(CollectionEntryDeletion.title(for: pending?.holding ?? .noteBlockText), isPresented: isPresented, titleVisibility: .visible, presenting: pending) { deletion in Button(CollectionEntryDeletion.action(for: deletion.holding), role: .destructive) { delete(deletion.entryId) } Button(String(localized: \"common.cancel\", defaultValue: \"Cancel\"), role: .cancel) {} } message: { deletion in Text(CollectionEntryDeletion.message(for: deletion.holding)) }",
            "case .documentHeadnote, .documentSettings: String(localized: \"collection.entry.delete.confirm.title.document\", defaultValue: \"Remove Document?\")",
        ], file: "CollectionEntryRows.swift")
        // A document's settings as 1.0 counted them, which its date line joined (FRUS-Explorer#2053), and S33c with it.
        NoteViewParityTests.expect(rows, gone: [
            #"let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" return !title.isEmpty || hasSectionDefaults(entry)"#,
        ], file: "CollectionEntryRows.swift")
        NoteViewParityTests.expect(try Self.app("Models/GeneratedSummary.swift"), holds: [
            "guard let sid = entry.headnoteSummaryId else { return false } let count = (try? context.fetchCount(FetchDescriptor<GeneratedSummary>( predicate: #Predicate { $0.id == sid && $0.isHeadnoteDraft }))) ?? 0 return count > 0",
        ], file: "GeneratedSummary.swift")
        // Every route a row is deleted by asks first: its trash, a heading's Delete Heading Only, the swipe and Edit's delete.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEditorView.swift"), holds: [
            "private func requestDelete(at index: Int) { guard sortedEntries.indices.contains(index) else { return } let entry = sortedEntries[index] if let holding = CollectionEntryDeletion.holding(entry, in: modelContext) { pendingEntryDeletion = PendingEntryDeletion(entryId: entry.id, holding: holding) } else { removeEntry(at: index) finishOutlineMutation() } }",
            "private func deleteConfirmed(_ entryId: UUID) { guard let index = sortedEntries.firstIndex(where: { $0.id == entryId }) else { return } removeEntry(at: index) finishOutlineMutation() }",
            // One dialog at a time: a second row that holds work, which only Edit could pass, is neither asked of nor deleted.
            "if pendingEntryDeletion == nil { pendingEntryDeletion = PendingEntryDeletion(entryId: sortedEntries[i].id, holding: holding) }",
            "CollectionHeadingRow( entry: $sortedEntries[row.index], onDelete: { requestDelete(at: row.index) },",
            "Button { requestDelete(at: row.index) } label: {",
        ], file: "CollectionEditorView.swift")

        // The server's mirror, its store's drafts, and the entry's `holds`.
        let editing = try Self.server("Sources/FRUSLightAPI/CollectionEditing.swift")
        NoteViewParityTests.expect(editing, holds: [
            #"let plain = entry.text?.trimmingCharacters(in: .whitespacesAndNewlines) ?? """#,
            "return !plain.isEmpty || (entry.text == nil && entry.richText != nil) ? .noteBlockText : nil",
            "case .heading: return hasSectionDefaults(entry) ? .sectionDefaults : nil",
            "case .document: if hasHeadnoteDraft { return .documentHeadnote } return hasDocumentSettings(entry) ? .documentSettings : nil",
            "case .excerpt, .generated, .unrecognized: return nil",
            "entry.bodyDepthOverride != nil || entry.applyHighlightsOverride != nil || entry.includeNotesOverride != nil || entry.includeSourceNoteOverride != nil || entry.includeFootnotesOverride != nil || entry.summaryPromptIdOverride != nil || entry.includeRelatedDocuments != nil || entry.headnoteDefault != nil",
            // The export's highlight selection is optional where the model's is a list.
            #"let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" let dateLine = entry.dateLine?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" return !title.isEmpty || !dateLine.isEmpty || hasSectionDefaults(entry) || entry.includeHeadnote != nil || entry.headnoteSummaryId != nil || !entry.selectedNoteIds.isEmpty || entry.researchNoteId != nil || !(entry.selectedHighlightIds ?? []).isEmpty"#,
        ], file: "CollectionEditing.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/Collections.swift"), holds: [
            "holds: CollectionEditing.deletionHolding(entry, hasHeadnoteDraft: kind == .document && entry.headnoteSummaryId.map { drafts.contains($0.uuidString.uppercased()) } == true)?.rawValue,",
        ], file: "Collections.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightCore/UserCollections.swift"), holds: [
            #"try db.query("SELECT id FROM summaries WHERE user_id = ? AND is_headnote_draft = 1", [.text(user)])"#,
        ], file: "UserCollections.swift")
        /// An entry of `kind`, as the export reads one, set as `configure` sets it.
        func entry(_ kind: String, _ configure: (inout CollectionEntryExport) -> Void = { _ in }) -> CollectionEntryExport {
            var made = CollectionEditing.newEntry(documentId: "d1", volumeId: "frus1961-63v06", sortOrder: 0, at: Date(timeIntervalSince1970: 0))
            made.kind = kind
            configure(&made)
            return made
        }
        let holding = { (entry: CollectionEntryExport, draft: Bool) in CollectionEditing.deletionHolding(entry, hasHeadnoteDraft: draft) }
        #expect(holding(entry("prose"), false) == nil && holding(entry("prose") { $0.text = " \n\u{2028}" }, false) == nil)
        #expect(holding(entry("prose") { $0.text = "Read these together." }, false) == .noteBlockText)
        #expect(holding(entry("prose") { $0.richText = Data(#"{"spans":[]}"#.utf8) }, false) == .noteBlockText,
                "a body from before rich text, with no plain text, counts as text")
        #expect(holding(entry("prose") { $0.text = ""; $0.richText = Data("{}".utf8) }, false) == nil, "an empty text is no text")
        #expect(holding(entry("heading") { $0.text = "Europe" }, false) == nil)
        #expect(holding(entry("heading") { $0.includeFootnotesOverride = false }, false) == .sectionDefaults)
        #expect(holding(entry("heading") { $0.headnoteDefault = false }, false) == .sectionDefaults, "a section's headnote default is one of its defaults")
        #expect(holding(entry("heading") { $0.titleOverride = "A title"; $0.selectedNoteIds = [UUID()] }, false) == nil,
                "a heading's settings are its section defaults alone")
        #expect(holding(entry("document"), false) == nil && holding(entry("document") { $0.titleOverride = " \t" }, false) == nil
                && holding(entry("document") { $0.dateLine = " \n" }, false) == nil)
        #expect(holding(entry("document"), true) == .documentHeadnote)
        #expect(holding(entry("document") { $0.titleOverride = "The telegram" }, true) == .documentHeadnote, "the headnote names it first")
        for (configure, what) in [
            ({ (made: inout CollectionEntryExport) in made.titleOverride = "The telegram" }, "a title"),
            ({ (made: inout CollectionEntryExport) in made.dateLine = "Moscow, 22 February 1946" }, "a date line"),
            ({ (made: inout CollectionEntryExport) in made.bodyDepthOverride = "index" }, "a depth"),
            ({ (made: inout CollectionEntryExport) in made.includeHeadnote = false }, "a headnote setting"),
            ({ (made: inout CollectionEntryExport) in made.headnoteSummaryId = UUID() }, "a headnote's pick"),
            ({ (made: inout CollectionEntryExport) in made.selectedNoteIds = [UUID()] }, "notes chosen"),
            ({ (made: inout CollectionEntryExport) in made.researchNoteId = UUID() }, "the legacy note"),
            ({ (made: inout CollectionEntryExport) in made.selectedHighlightIds = [UUID()] }, "highlights chosen"),
        ] as [((inout CollectionEntryExport) -> Void, String)] {
            #expect(holding(entry("document", configure), false) == .documentSettings, "\(what) is a document's setting")
        }
        for kind in ["excerpt", "generated", "aKindANewerBuildWrote"] {
            #expect(holding(entry(kind) { $0.text = "Text"; $0.titleOverride = "A title"; $0.bodyDepthOverride = "index" }, true) == nil,
                    "\(kind) goes at once")
        }

        // The browser app: the row's delete waits for the collection's changes to be answered, then asks of what the
        // server says the entry holds, or of a note block's text as typed, and deletes once the question is answered,
        // else at once; a heading's Delete Heading Only takes the same route; and the dialog, Cancel first.
        let screen = try Self.web("collections/CollectionEditorScreen.tsx")
        NoteViewParityTests.expect(screen, holds: [
            "await whenAnswered(detail.id); const latest = client.getQueryData<CollectionDetail>(collectionQuery(detail.id).queryKey);",
            "const holding = deletionHolding(entry, typed); if (!holding) { await remove(editor, entryId); return; }",
            // One question at a time, the first asked, and none over a dialog opened while the answers came.
            "if (document.querySelector('dialog[open]')) return; setDeleting((current) => current ?? { entryId, holding });",
            "onRemove: unrecognized ? undefined : (typed) => void requestRemove(editor, id, typed),",
            "if (!confirmed) handBack(() => rowMenu(entryId)); else await remove(editor, entryId);",
            "{copy.collectionEditor.entryDeleteTitle[holding]}",
            // The app's words by what the row holds, but for a document's in a team's space (S39c).
            "const entryDeleteMessage: Record<EntryHolding, string> = { ...copy.collectionEditor.entryDeleteMessage,",
            "<p id={messageId}>{entryDeleteMessage[holding]}</p>",
        ], file: "CollectionEditorScreen.tsx")
        let cancel = try #require(screen.range(of: "{copy.collectionEditor.entryDeleteCancel}"))
        let action = try #require(screen.range(of: "{copy.collectionEditor.entryDeleteAction[holding]}"))
        #expect(cancel.lowerBound < action.lowerBound, "Cancel first, as the web's questions have it")
        // A document's row leads with a title of the author's, else the indexed header, else the raw id, with the
        // volume's heading under a title of the author's (FRUS-Explorer#2038, L34), as the web's row does.
        NoteViewParityTests.expect(rows, holds: [
            "private var primaryLine: String { titleOverride ?? documentHeader ?? entry.documentId }",
            #"let title = entry.titleOverride?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "" return title.isEmpty ? nil : title"#,
            "if titleOverride != nil, let header = documentHeader, !header.isEmpty {",
        ], file: "CollectionEntryRows.swift")
        NoteViewParityTests.expect(try Self.web("collections/EntryRows.tsx"), holds: [
            "const override = entry.titleOverride?.trim() || undefined; const title = override ?? entry.header ?? entry.documentId;",
            #"{override && entry.header && <p className="meta entry-heading">{entry.header}</p>}"#,
            "{ kind: 'item', label: copy.collectionEditor.deleteHeadingOnly, onSelect: () => actions.onRemove?.(), destructive: true },",
            "const pending = saver.pending; saver.flush(); onRemove(pending ? typed?.text : undefined);",
        ], file: "EntryRows.tsx")
        NoteViewParityTests.expect(try Self.web("collections/collectionRules.ts"), holds: [
            "if (entry.kind === 'prose' && typed !== undefined) return typed.replace(whitespacesAndNewlines, '') !== '' ? 'noteBlockText' : null; return entry.holds ?? null;",
        ], file: "collectionRules.ts")
        // The web's four holdings are the server's, which name the words copy.ts keeps for each.
        let holdings = ["noteBlockText", "sectionDefaults", "documentHeadnote", "documentSettings"]
        #expect(holdings.compactMap(CollectionEditing.DeletionHolding.init(rawValue:)).map(\.rawValue) == holdings)
        NoteViewParityTests.expect(try Self.web("api/collections.ts"), holds: [
            "export type EntryHolding = 'noteBlockText' | 'sectionDefaults' | 'documentHeadnote' | 'documentSettings';",
        ], file: "collections.ts")
    }

    /// Add Documents' Citations and Tags (PLAN's S25d): the app's sheet's tabs in their order, what Resolve and a tag
    /// opened choose at once, what a pass passes over, the counts over a paste's lines, Resolve's gate and a row's words,
    /// each held by the lines the app's source writes it in and the lines of the browser app that mirror it; and the kit's
    /// two calls the server makes as the sheet makes them, over the notes and assignments the app's queries give it.
    @Test func theAddDocumentsCitationsAndTagsAreTheApps() throws {
        let sheet = try Self.app("Collections/CollectionAddDocumentsSheet.swift")
        NoteViewParityTests.expect(sheet, holds: [
            // The tabs: the segmented control lists every case, in the enum's order.
            "ForEach(DiscoveryTab.allCases, id: \\.self) { t in Text(t.title).tag(t) }",
            // A pass that chooses at once passes over what the reader unchose; choosing one again forgets it.
            "select(picks.filter { !explicitlyDeselectedKeys.contains($0.key) })",
            "for pick in picks where !selectedKeys.contains(pick.key) { selection.append(pick) selectedKeys.insert(pick.key) explicitlyDeselectedKeys.remove(pick.key) }",
            "if selectedKeys.contains(pick.key) { selection.removeAll { $0.key == pick.key } selectedKeys.remove(pick.key) explicitlyDeselectedKeys.insert(pick.key) } else { selection.append(pick) selectedKeys.insert(pick.key) explicitlyDeselectedKeys.remove(pick.key) }",
            // Resolve: the kit's resolver over the parser and the matcher; the lines that resolved chosen, in line order.
            "let resolver = CollectionCitationLineResolver(parse: { parser.parse($0) }, match: { try await engine.match(input: $0) }) let results = await resolver.resolve(text: citationText)",
            "if case .resolved(let vol, let doc, _) = result.outcome { picks.append(citationPick(volumeId: vol, documentId: doc)) } } preselect(picks)",
            ".disabled(isResolvingCitations || citationText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)",
            // The counts over the lines, and the second only where a line is to review: the kit's sentences since Copy-6m,
            // which the server sends (`AddDocumentsCitations.tally`, `.toReview`) by the same rule.
            "if case .resolved = result.outcome { count += 1 }", "if case .ambiguous = result.outcome { count += 1 }",
            "Text(CollectionScreenCopy.citationsResolved(resolved, of: results.count))",
            "if ambiguous > 0 { Text(CollectionScreenCopy.citationsToReview(ambiguous))",
            // A row: a resolved line's note plain, an ambiguous line's a warning; the head or the id, then the id where the head
            // shows, with the volume's title or id; a citation's and a tag's documents with no date.
            "noteIsWarning: false) { toggle(pick) } case .ambiguous(let volumeId, let documentId, let note):",
            "noteIsWarning: true) { toggle(pick) } case .unresolved(let reason):",
            "Text(pick.header ?? pick.documentId)",
            "pick.header != nil ? pick.documentId : nil, pick.volumeTitle ?? pick.volumeId, pick.dateISO, ].compactMap(\\.self).joined(separator: \" · \"))",
            "header: citationHeaders[key], volumeTitle: volumeTitle(for: volumeId), dateISO: nil)",
            // A tag opened: the kit's union over the notes and the assignments, its documents chosen at once.
            "CollectionGeneratedBlocks.tagDocumentRefs(tagId: tagId, noteTags: notes.map { (volumeId: $0.volumeId, documentId: $0.documentId, tagIds: $0.userTagIds) }, assignments: assignments.map { (volumeId: $0.volumeId, documentId: $0.documentId, tagId: $0.tagId) })",
            "selectedTag = tag preselect(tagPicks)",
            "@Query private var tagAssignments: [DocumentTagAssignment]",
        ], file: "CollectionAddDocumentsSheet.swift")
        let enumStart = try #require(sheet.range(of: "private enum DiscoveryTab: Hashable, CaseIterable {"))
        let cases = ["case search", "case browse", "case citations", "case tags"]
            .map { sheet.range(of: $0, range: enumStart.upperBound..<sheet.endIndex)?.lowerBound }
        #expect(cases.allSatisfy { $0 != nil } && zip(cases, cases.dropFirst()).allSatisfy { $0! < $1! }, "the app's tabs, in their order")
        // The notes and tags the editors hand the sheet: newest note first, one copy of each; tags by name.
        NoteViewParityTests.expect(try Self.app("Collections/CollectionEditorView.swift"), holds: [
            "@Query(sort: \\ResearchNote.lastModified, order: .reverse) private var allNoteCopies: [ResearchNote] @Query(sort: \\UserTag.name) private var allTags: [UserTag]",
            "private var allNotes: [ResearchNote] { ResearchNote.oneCopyEach(allNoteCopies) }",
            "CollectionAddDocumentsSheet(allTags: allTags, allNotes: allNotes, existingDocumentKeys: existingDocumentKeys)",
        ], file: "CollectionEditorView.swift")

        // The server: the same resolver over the matcher Citation Lookup asks, a line at a time; the union over the
        // store's notes and its assignments in the order the store took them, a note with no document passed over.
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightAPI/AddDocuments.swift"), holds: [
            "CollectionCitationLineResolver(parse: { parser.parse($0) }, match: { try await engine.match(input: $0) })",
            "let matcher = CitationLookupRoutes.matcher(provider: provider, resources: resources)",
            "try Task.checkCancellation() results.append(CollectionCitationLineResolver.LineResult(line: line, outcome: await resolver.resolve(line: line)))",
            "noteTags = notes.filter { !$0.volumeId.isEmpty && !$0.documentId.isEmpty }.map { (volumeId: $0.volumeId, documentId: $0.documentId, tagIds: $0.userTagIds.compactMap(UUID.init(uuidString:))) }",
            "TagUnion(notes: try store.notes(for: space.id), assignments: try store.tagAssignments(of: space.id))",
            "CollectionGeneratedBlocks.tagDocumentRefs(tagId: tag, noteTags: own.notes, assignments: own.assignments)",
            // The tally over a paste's lines, the kit's sentences by the sheet's rule (Copy-6m, FRUS-Explorer#2202).
            #"let resolved = items.count(where: { $0.outcome == "resolved" }) let ambiguous = items.count(where: { $0.outcome == "ambiguous" })"#,
            "tally = CollectionScreenCopy.citationsResolved(resolved, of: total, locale: SearchItem.locale)",
            "toReview = ambiguous > 0 ? CollectionScreenCopy.citationsToReview(ambiguous, locale: SearchItem.locale) : nil",
        ], file: "AddDocuments.swift")
        NoteViewParityTests.expect(try Self.server("Sources/FRUSLightCore/UserTags.swift"), holds: [
            "SELECT id, volume_id, document_id, tag_id, created_at FROM tag_assignments WHERE user_id = ? ORDER BY rowid",
        ], file: "UserTags.swift")

        // The browser app's mirrors.
        NoteViewParityTests.expect(try Self.web("collections/addDocumentsRules.ts"), holds: [
            "if (unchosen.has(key) || keys.has(key)) continue; keys.add(key); added.push(pick);",
            "return lines.filter((line) => line.outcome === 'resolved' && line.volumeId !== undefined && line.documentId !== undefined);",
            "title: document.header ?? document.documentId,",
            "line: [document.header !== undefined ? document.documentId : undefined, document.volumeTitle ?? document.volumeId]",
            ".join(' · '),",
        ], file: "addDocumentsRules.ts")
        NoteViewParityTests.expect(try Self.web("collections/AddDocuments.tsx"), holds: [
            "['search', words.search], ['browse', words.browse], ['citations', words.citations], ['tags', words.tags],",
            "if (on) unchosen.current.delete(key); else unchosen.current.add(key);",
            "setPicks((held) => preselected(held, list, skipped));",
            "if (citations.resolving || text.trim() === '') return;",
            "preselect(resolvedDocuments(answer.items).map(",
            "const blank = state.text.trim() === '';", "aria-disabled={state.resolving || blank}",
            // The server's tally, and beside it the lines to review where it sends them.
            "const tally = [answer.tally, answer.toReview].filter(Boolean).join(' ');",
            "else if (state.lines) summary = state.tally;",
            "warning: line.outcome === 'ambiguous'",
            "if (gathered && gathered.id === tagId) preselect(gathered.items.filter((item) => item.catalogued).map(choice));",
        ], file: "AddDocuments.tsx")
    }
}
