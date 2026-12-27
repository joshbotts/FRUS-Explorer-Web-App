// The app's words and the few lines of its view code that the browser app's notes and summaries
// take (PLAN's S15d, and PLAN's rule for view code: "mirrored with a parity test that reads the
// app's source at the pin"), read from the app's source and from web/src at once: the words of the
// selection bar's Note, the rail's Notes and Summary, the note editor, its formatting bar and link
// popover, All Notes and the Markdown export, and from S16c the import's names of the records its
// report counts, the export sheet's, each in the copy.ts block the browser app reads it from, and
// its format strings as functions; from S16d the sheet's Contents, its rows' order and counts, its
// switch and its JSON row; All Notes' rows, filters and count, which
// web/src/research/notesRules.ts mirrors, the kit's since S17b's FRUS-Explorer#1805 and read here
// from the kit's file, since the browser app applies them to the notes it holds; the rail's note rows,
// its summary preview and history control, and its sections' open states; the editor's rules
// for a summary inserted, a tag made, the formatting bar's toggles and its link; and, since
// FRUS-Explorer#1941, its questions before work is lost, Discard Changes? and Delete Note?, and when
// each is asked (web/src/research/noteEditorRules.ts), and from S36d the browser's ways out, which ask
// by the same rule, and a new note's project, the one the user works in. A pin move that changes one
// fails here until the web follows it. The server's mirrors of the app's model code are NotesAndSummariesParityTests'.

@testable import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct NoteViewParityTests {
    static let upstream = RepositoryFiles.root.appendingPathComponent("upstream/FRUS-Explorer")
    static let app = upstream.appendingPathComponent("FRUSExplorer")
    static let web = RepositoryFiles.root.appendingPathComponent("web/src")

    static func read(_ base: URL, _ path: String) throws -> String {
        try String(contentsOf: base.appendingPathComponent(path), encoding: .utf8)
    }

    /// Text with each run of white space read as one space, and none just inside a parenthesis, for
    /// source split across lines.
    static func flattened(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .replacingOccurrences(of: "( ", with: "(")
            .replacingOccurrences(of: " )", with: ")")
    }

    /// copy.ts's block `name`, flattened: where each word is the web's under the key the UI reads.
    static func block(_ name: String, of copy: String) throws -> String {
        let start = try #require(copy.range(of: "\n  \(name): {"), "copy.ts has a \(name) block")
        let end = try #require(copy.range(of: "\n  },", range: start.upperBound..<copy.endIndex))
        return flattened(String(copy[start.lowerBound..<end.upperBound]))
    }

    /// Whether the app's source writes `key` with `value` as its default.
    static func writes(_ source: String, _ key: String, _ value: String) -> Bool {
        source.contains("String(localized: \"\(key)\", defaultValue: \"\(value)\")")
    }

    /// The flattened sources, read once each.
    final class Sources {
        private var read: [String: String] = [:]

        /// The app's source at `path` in its folder, or, for a path under `FRUSCoreKit/`, the app's
        /// code that moved into the kit.
        func app(_ path: String) throws -> String {
            try source(path.hasPrefix("FRUSCoreKit/") ? NoteViewParityTests.upstream : NoteViewParityTests.app, path)
        }
        func web(_ path: String) throws -> String { try source(NoteViewParityTests.web, path) }

        private func source(_ base: URL, _ path: String) throws -> String {
            let key = "\(base.path)/\(path)"
            if let source = read[key] { return source }
            let source = NoteViewParityTests.flattened(try NoteViewParityTests.read(base, path))
            read[key] = source
            return source
        }
    }

    /// Expects `source` to hold each of `lines`, each flattened.
    static func expect(_ source: String, holds lines: [String], file: String) {
        for line in lines {
            #expect(source.contains(flattened(line)), "\(file) holds \(line)")
        }
    }

    /// The rows of PLAN's phase 5 after S32a's pin move, S32b's format 8, S33a's step 1, S33b's step 2, S33c's
    /// document's and section's settings, S33d's selected passages, S33e's page and PDF, S33f's templates and lists and
    /// S34e's Cross-References, each of which takes app changes the web follows later.
    static let laterRows: Set<String> = [
        "S33g", "S34a", "S34b", "S34c", "S34d", "S34f",
        "S35a", "S35b", "S37a",
    ]

    /// A line of the app's that the web mirrors as the app wrote it before S32a's pin, which the app at the pin no longer
    /// holds, since its change is one a later row of PLAN's phase 5 follows: the web keeps 1.0's behaviour or words until
    /// `row` takes `change`, and that row deletes the entry and holds the app's new lines.
    struct Retired: Sendable {
        /// The row that follows the change.
        let row: String
        /// The app's pull request, or its row, that made it.
        let change: String
        /// The line as the app wrote it before, as it was held.
        let line: String
    }

    /// Expects `source` no longer to hold each of `retired`, so that a line the app keeps again goes back among the
    /// holds, and each to name a row that follows.
    static func expect(_ source: String, retired lines: [Retired], file: String) {
        for retired in lines {
            #expect(laterRows.contains(retired.row), "\(file): \(retired.row) is not a row after S32b")
            #expect(!source.contains(flattened(retired.line)),
                    "\(file) holds \(retired.line) again: hold it rather than retire it to \(retired.row)")
        }
    }

    /// Expects `source` to hold none of `lines`: a line the app no longer writes and the web followed it in leaving, once
    /// the row it was retired to took the app's change, so that one written again is held again rather than passed by.
    static func expect(_ source: String, gone lines: [String], file: String) {
        for line in lines {
            #expect(!source.contains(flattened(line)), "\(file) holds \(line) again: hold it among the lines it mirrors")
        }
    }

    /// The app's words the browser app takes, each where the app's source writes it, under its key,
    /// and in copy.ts's block under the key the UI reads.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try Self.read(Self.web, "copy.ts")
        let words: [(file: String, key: String, value: String, block: String, web: String)] = [
            ("DocumentView/FloatingSelectionBar.swift", "selectionBar.note", "Note", "notes", "note"),
            ("DocumentView/ResearchRailView.swift", "panel.notes.title", "Notes", "notes", "title"),
            ("DocumentView/ResearchRailView.swift", "panel.notes.emptyNote", "Empty note", "notes", "emptyNote"),
            ("DocumentView/ResearchRailView.swift", "panel.notes.addToHighlight", "Add Note to Highlight", "notes", "addToHighlight"),
            ("DocumentView/ResearchRailView.swift", "panel.notes.add", "Add Note", "notes", "add"),
            ("App/MainTabView.swift", "tab.research", "Research", "app", "research"),
            ("DocumentView/ResearchRailView.swift", "panel.summary.title", "Summary", "summary", "title"),
            ("App/SupportingViews.swift", "summary.block.label", "AI summary", "summary", "label"),
            // The app's source spells the middle dot as an escape, and copy.ts spells it the same way.
            ("Collections/CollectionEntryInspector.swift", "collection.inspector.headnote.chip.aiEdited", #"AI \u{00B7} edited"#, "summary", "aiEdited"),
            ("Collections/CollectionEntryInspector.swift", "collection.inspector.headnote.chip.user", "Yours", "summary", "userWritten"),
            ("App/SupportingViews.swift", "summary.history.older.help", "Show older summary", "summary", "olderHelp"),
            ("App/SupportingViews.swift", "summary.history.older.a11y", "Older summary", "summary", "older"),
            ("App/SupportingViews.swift", "summary.history.newer.help", "Show newer summary", "summary", "newerHelp"),
            ("App/SupportingViews.swift", "summary.history.newer.a11y", "Newer summary", "summary", "newer"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.title.new", "New Research Note", "noteEditor", "titleNew"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.title.edit", "Edit Note", "noteEditor", "titleEdit"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.toolbar.delete", "Delete", "noteEditor", "delete"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.toolbar.discard", "Discard", "noteEditor", "discard"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.toolbar.save", "Save", "noteEditor", "save"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.body.header", "Note", "noteEditor", "body"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.body.a11y", "Research note body", "noteEditor", "bodyLabel"),
            // The switch's visible word; its hidden "Formatted text" (note.editor.body.rich.a11y) would not match what it shows.
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.body.rich", "Formatting", "noteEditor", "formatting"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.userTags.header", "Tags", "noteEditor", "tags"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.userTags.empty", "No tags yet — add one below.", "noteEditor", "tagsEmpty"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.newTag.placeholder", "New tag name", "noteEditor", "newTag"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.newTag.add", "Add", "noteEditor", "addTag"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.projects.header", "Projects", "noteEditor", "projects"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.projects.empty", "No projects yet.", "noteEditor", "projectsEmpty"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.summaries.header", "Generated Summaries", "noteEditor", "summaries"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.summary.insert", "Insert into note", "noteEditor", "insert"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.summary.remove", "Remove from note", "noteEditor", "remove"),
            // Discard Changes?, since FRUS-Explorer#1941 (L19), and Delete Note?, which the editor and All Notes both ask, in the
            // words the editor's file writes for both since L173.
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.discard.title", "Discard Changes?", "noteEditor", "discardTitle"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.discard.confirm", "Discard Changes", "noteEditor", "discardConfirm"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.discard.keepEditing", "Keep Editing", "noteEditor", "keepEditing"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.discard.message.new", "This note has not been saved.", "noteEditor",
             "discardMessageNew"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.discard.message.edit", "Your changes to this note have not been saved.",
             "noteEditor", "discardMessageEdit"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "settings.notes.delete.title", "Delete Note?", "allNotes", "deleteTitle"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "settings.notes.delete.message", "This note will be permanently deleted.", "allNotes",
             "deleteMessage"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "settings.notes.delete.confirm", "Delete", "allNotes", "deleteConfirm"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "settings.notes.delete.cancel", "Cancel", "allNotes", "deleteCancel"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.bold.help", "Bold", "richText", "bold"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.italic.help", "Italic", "richText", "italic"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.underline.help", "Underline", "richText", "underline"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.color.help", "Text Color", "richText", "color"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.link.help", "Link selected text to a URL", "richText", "link"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.link.title", "Link selection to URL", "richText", "linkTitle"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.link.placeholder", "https://…", "richText", "linkPlaceholder"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.link.remove", "Remove Link", "richText", "linkRemove"),
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.link.apply", "Apply", "richText", "linkApply"),
            // The iPhone's link alert's.
            ("Collections/CollectionRichTextEditor.swift", "collection.richtext.link.cancel", "Cancel", "richText", "linkCancel"),
            ("Research/AllNotesScreen.swift", "settings.notes.all.title", "All Notes", "allNotes", "title"),
            ("Research/AllNotesScreen.swift", "settings.notes.filter.project", "Project", "allNotes", "project"),
            ("Research/AllNotesScreen.swift", "settings.notes.filter.project.all", "All projects", "allNotes", "allProjects"),
            ("Research/AllNotesScreen.swift", "settings.notes.filter.project.unfiled", "Not in a project", "allNotes", "unfiled"),
            ("Research/AllNotesScreen.swift", "settings.notes.filter.tag", "Tag", "allNotes", "tag"),
            ("Research/AllNotesScreen.swift", "settings.notes.filter.tag.all", "All tags", "allNotes", "allTags"),
            ("Research/AllNotesScreen.swift", "settings.notes.filter.search", "Search notes…", "allNotes", "search"),
            ("FRUSCoreKit/Models/NotesPaneSnapshot.swift", "settings.notes.emptyNote", "Empty note", "allNotes", "emptyNote"),
            ("Research/AllNotesScreen.swift", "settings.notes.none.title", "No Notes", "allNotes", "noneTitle"),
            ("Research/AllNotesScreen.swift", "settings.notes.empty", "No notes yet. Notes you write from a document appear here.", "allNotes", "empty"),
            ("Research/AllNotesScreen.swift", "settings.notes.none.filtered", "No notes match the selected filters.", "allNotes", "noneFiltered"),
            ("Export/ResearchDataExportView.swift", "settings.export.preparing", "Preparing export…", "dataSettings", "preparing"),
            ("Export/ResearchDataExportView.swift", "settings.export.markdown.empty", "No research notes to export.", "dataSettings", "empty"),
            ("Export/ResearchDataExportView.swift", "settings.export.markdown.footer",
             "One Markdown file per research note, with a citation and link back to the source document. Compatible with Obsidian and similar note-taking tools.",
             "dataSettings", "footer"),
            // S16c: an import's report names the records as the export sheet's Contents does.
            ("Export/ResearchDataExportView.swift", "settings.export.notes", "Research Notes", "dataSettings", "ResearchNote"),
            ("Export/ResearchDataExportView.swift", "settings.export.highlights", "Highlights", "dataSettings", "DocumentHighlight"),
            ("Export/ResearchDataExportView.swift", "settings.export.collections", "Collections", "dataSettings", "Collection"),
            ("Export/ResearchDataExportView.swift", "settings.export.prompts", "Custom Prompts", "dataSettings", "SummarizationPrompt"),
            ("Export/ResearchDataExportView.swift", "settings.export.projects", "Projects", "dataSettings", "Project"),
            ("Export/ResearchDataExportView.swift", "settings.export.archiveVisits", "Archives Visits", "dataSettings", "ArchiveVisitPlan"),
            ("Export/ResearchDataExportView.swift", "settings.export.savedSearches", "Saved Searches", "dataSettings", "SavedSearch"),
            ("Export/ResearchDataExportView.swift", "settings.export.workingCorpora", "Working Corpora", "dataSettings", "WorkingCorpus"),
            ("Export/ResearchDataExportView.swift", "settings.export.volumeScopes", "Volume Scopes", "dataSettings", "CustomVolumeScope"),
            ("Export/ResearchDataExportView.swift", "settings.export.classificationCorrections", "Classification Corrections",
             "dataSettings", "DocumentClassificationOverride"),
            ("Export/ResearchDataExportView.swift", "settings.export.personCorrections", "Person Corrections", "dataSettings",
             "PersonClusterOverride"),
            ("Export/ResearchDataExportView.swift", "settings.export.reviewedChanges", "Reviewed Changes", "dataSettings", "AnnotationReview"),
            ("Export/ResearchDataExportView.swift", "settings.export.suggestedNext", "Suggested Next Leads", "dataSettings", "ProjectLeadEntry"),
            ("Export/ResearchDataExportView.swift", "settings.export.syncedSettings", "Synced Settings", "dataSettings", "SyncedPreferences"),
            ("Export/ResearchDataExportView.swift", "settings.export.readingHistory", "Documents Visited", "dataSettings", "ReadingHistoryEntry"),
            ("Export/ResearchDataExportView.swift", "settings.export.searchHistory", "Searches Executed", "dataSettings", "SearchHistoryEntry"),
            ("Export/ResearchDataExportView.swift", "settings.export.exportHistory", "Collections Exported", "dataSettings", "ExportHistoryEntry"),
            ("ResearchNoteEditor/ResearchNoteEditorView.swift", "note.editor.summaries.header", "Generated Summaries", "dataSettings",
             "GeneratedSummary"),
            // Since L44 (FRUS-Explorer#2058) the list shows the error a smart collection's snapshot throws, the kit's.
            ("FRUSCoreKit/Collections/CollectionContentAssembly.swift", "export.smart.missingSearch",
             "The linked saved search could not be found. It may have been deleted.", "dataSettings", "missingSearch"),
            ("Models/Collection.swift", "collection.untitled.name", "Untitled Collection", "dataSettings", "untitledCollection"),
            // S16d: the export sheet's Contents, its switch and its JSON row.
            ("Export/ResearchDataExportView.swift", "settings.export.section.contents", "Contents", "dataSettings", "contents"),
            ("Export/ResearchDataExportView.swift", "settings.export.tags", "Tags & Assignments", "dataSettings", "tagsAndAssignments"),
            ("Export/ResearchDataExportView.swift", "settings.export.includeSummaries", "Include AI-Generated Summaries", "dataSettings",
             "includeSummaries"),
            ("Export/ResearchDataExportView.swift", "settings.export.json.action", "Export as JSON", "dataSettings", "exportJSON"),
        ]
        let sources = Sources()
        for word in words {
            #expect(Self.writes(try sources.app(word.file), word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(try Self.block(word.block, of: copy).contains("\(word.web): '\(word.value)'"), "copy.\(word.block).\(word.web) is \(word.value)")
        }
        // The JSON row's footer since format 8 (`…json.footer.templates`, L47, FRUS-Explorer#2092), which names the
        // collection templates the web's file carries since S32b.
        let footer = "One JSON file with your notes, tags, highlights, collections, collection templates, custom prompts, projects, Archives Visits, saved searches, working corpora, volume scopes, corrections, reviewed changes, Suggested Next leads, and synced settings. It also holds the research trail the app recorded: the documents you opened, the searches you ran and how many documents each one found, and the collections you exported."
        #expect(Self.writes(try sources.app("Export/ResearchDataExportView.swift"), "settings.export.json.footer.templates", footer))
        #expect(try Self.block("dataSettings", of: copy).contains("jsonFooter: '\(footer)'"), "copy.dataSettings.jsonFooter is \(footer)")
    }

    /// The app's format strings, each a function in copy.ts that writes what the format writes: a
    /// `%lld` ungrouped, as `String(format:)` prints it, and a count's `%@` grouped where the app's
    /// `CountCopy` groups it, in web/src/research/notesRules.ts; and `CountCopy`'s rule itself, the
    /// one form at exactly one and the number grouped, which the kit's code is run for.
    @Test func theAppsFormatsAreTheWebs() throws {
        let copy = try Self.read(Self.web, "copy.ts")
        let formats: [(file: String, key: String, value: String, block: String, web: String)] = [
            ("App/SupportingViews.swift", "summary.block.prompt %@", "· %@", "summary", "prompt: (name: string) => `· ${name}`,"),
            ("App/SupportingViews.swift", "summary.history.position %lld %lld", "%lld/%lld", "summary",
             "position: (index: number, count: number) => `${index}/${count}`,"),
            ("App/SupportingViews.swift", "summary.history.position.a11y %lld %lld", "Summary %lld of %lld", "summary",
             "positionLabel: (index: number, count: number) => `Summary ${index} of ${count}`,"),
            ("FRUSCoreKit/Models/NotesPaneSnapshot.swift", "settings.notes.showing %lld %@", "Showing %lld of %@", "allNotes",
             "showing: (shown: number, total: string) => `Showing ${shown} of ${total}`,"),
            ("FRUSCoreKit/Models/ResearchItemCounts.swift", "settings.list.count.note.one", "%@ note", "allNotes",
             "noteOne: (count: string) => `${count} note`,"),
            ("FRUSCoreKit/Models/ResearchItemCounts.swift", "settings.list.count.note.many", "%@ notes", "allNotes",
             "noteMany: (count: string) => `${count} notes`,"),
            // The app interpolates the count, which a localized string groups.
            ("Export/ResearchDataExportView.swift", "settings.export.markdown.action", #"Export Notes as Markdown (\(markdownExportURLs.count))"#, "dataSettings",
             "exportMarkdown: (count: number) => `Export Notes as Markdown (${count.toLocaleString('en-US')})`,"),
            ("Export/ResearchDataExportView.swift", "settings.export.json.error",
             #"Couldn’t prepare the export: \(error.localizedDescription)"#, "dataSettings",
             "jsonError: (detail: string) => `Couldn’t prepare the export: ${detail}`,"),
            // `summariesFooter(_:)` (#2229, L139): a sentence of its own for none, one, and more than one.
            ("Export/ResearchDataExportView.swift", "settings.export.includeSummaries.footer.none", "You have no generated summaries to add yet.",
             "dataSettings", "includeSummariesFooter: (count: number) => count === 0 ? 'You have no generated summaries to add yet.'"),
            ("Export/ResearchDataExportView.swift", "settings.export.includeSummaries.footer.one",
             "Adds %@ generated summary to the JSON export. Off by default since AI output can be large.", "dataSettings",
             ": count === 1 ? 'Adds 1 generated summary to the JSON export. Off by default since AI output can be large.'"),
            ("Export/ResearchDataExportView.swift", "settings.export.includeSummaries.footer.many",
             "Adds all %@ generated summaries to the JSON export. Off by default since AI output can be large.", "dataSettings",
             ": `Adds all ${count.toLocaleString('en-US')} generated summaries to the JSON export. Off by default since AI output can be large.`,"),
        ]
        let sources = Sources()
        for format in formats {
            #expect(Self.writes(try sources.app(format.file), format.key, format.value), "\(format.file) writes \(format.key) as \(format.value)")
            #expect(try Self.block(format.block, of: copy).contains(Self.flattened(format.web)), "copy.\(format.block) holds \(format.web)")
        }
        #expect(try sources.app("FRUSCoreKit/Models/ResearchItemCounts.swift").contains("CountCopy.phrase(count,"))
        // The values web/src/research/notesRules.test.ts expects of noteCount.
        let english = Locale(identifier: "en_US")
        #expect([1, 0, 1_204].map { CountCopy.phrase($0, one: "%@ note", many: "%@ notes", locale: english) }
                == ["1 note", "0 notes", "1,204 notes"])
        Self.expect(try sources.web("research/notesRules.ts"), holds: [
            "const grouped = count.toLocaleString('en-US');",
            "return count === 1 ? copy.allNotes.noteOne(grouped) : copy.allNotes.noteMany(grouped);",
        ], file: "notesRules.ts")
    }

    /// The export sheet's Contents (S16d), as `DataExportSections` lists it, in its order, each row
    /// counting what the web's row counts, and `ExportSection.tsx`'s rows in the same order: the
    /// researcher's own prompts, as the export carries them; tags with their assignments in one row;
    /// the trail's three, the eight of version 7 and version 8's templates by the counts the sheet takes from its read,
    /// the templates' row the web's too since S32b. Since
    /// #1792 each counts distinct ids (`DuplicateCopies.count`), the records the file writes, as the
    /// web counts the store's rows, one for each id.
    @Test func theExportSheetsContentsAreTheWebs() throws {
        let sources = Sources()
        let sheet = try sources.app("Export/ResearchDataExportView.swift")
        let start = try #require(sheet.range(of: #"Section(String(localized: "settings.export.section.contents""#))
        let end = try #require(sheet.range(of: "Section { Toggle(", range: start.upperBound..<sheet.endIndex))
        let contents = String(sheet[start.upperBound..<end.lowerBound])
        let rows = contents.matches(of: /LabeledContent\(String\(localized: "settings\.export\.(\w+)", defaultValue: "[^"]*"\), value: (.*?)\.formatted\(\)\)/)
            .map { (String($0.1), String($0.2)) }
        let expected: [(key: String, count: String, types: [String])] = [
            ("notes", #"DuplicateCopies.count(notes, id: \.id)"#, ["ResearchNote"]),
            ("tags", #"(DuplicateCopies.count(tags, id: \.id) + DuplicateCopies.count(tagAssignments, id: \.id))"#,
             ["UserTag", "DocumentTagAssignment"]),
            ("highlights", #"DuplicateCopies.count(highlights, id: \.id)"#, ["DocumentHighlight"]),
            ("collections", #"DuplicateCopies.count(collections, id: \.id)"#, ["Collection"]),
            ("prompts", "userPromptCount", ["SummarizationPrompt"]), ("projects", #"DuplicateCopies.count(projects, id: \.id)"#, ["Project"]),
            ("archiveVisits", #"DuplicateCopies.count(archiveVisits, id: \.id)"#, ["ArchiveVisitPlan"]),
            ("savedSearches", "inventoryCounts.savedSearches", ["SavedSearch"]),
            ("workingCorpora", "inventoryCounts.workingCorpora", ["WorkingCorpus"]),
            ("volumeScopes", "inventoryCounts.volumeScopes", ["CustomVolumeScope"]),
            ("classificationCorrections", "inventoryCounts.classificationCorrections", ["DocumentClassificationOverride"]),
            ("personCorrections", "inventoryCounts.personCorrections", ["PersonClusterOverride"]),
            ("reviewedChanges", "inventoryCounts.reviewedChanges", ["AnnotationReview"]),
            ("suggestedNext", "inventoryCounts.suggestedLeads", ["ProjectLeadEntry"]),
            ("syncedSettings", "inventoryCounts.syncedSettings", ["SyncedPreferences"]),
            ("collectionTemplates", "inventoryCounts.collectionTemplates", ["CollectionTemplate"]),
            ("readingHistory", "trailCounts.visits", ["ReadingHistoryEntry"]), ("searchHistory", "trailCounts.searches", ["SearchHistoryEntry"]),
            ("exportHistory", "trailCounts.exports", ["ExportHistoryEntry"]),
        ]
        #expect(rows.map(\.0) == expected.map(\.key) && rows.map(\.1) == expected.map(\.count), "\(rows)")
        #expect(sheet.contains(#"private var userPromptCount: Int { DuplicateCopies.count(prompts.filter { !$0.isStandard }, id: \.id) }"#))
        let web = try sources.web("settings/ExportSection.tsx")
        let webRows = web.matches(of: /\{ types: \[('[^\]]*)\]/).map { match in
            match.1.split(separator: ",").map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "' ")) }
        }
        #expect(webRows == expected.map(\.types), "\(webRows)")
        #expect(web.contains("{ types: ['UserTag', 'DocumentTagAssignment'], label: words.tagsAndAssignments },"))
        // Each count with its commas, as the sheet's `.formatted()` writes it (#2229, L139).
        #expect(web.contains("<td>{row.types.reduce((sum, type) => sum + countOf(contents.data, type), 0).toLocaleString('en-US')}</td>"))
    }

    /// All Notes' rows, as the kit's `NotesPaneSnapshot` builds them, and its filters and count, as it
    /// and `AllNotesScreen` apply them, in web/src/research/notesRules.ts: the first line with anything
    /// in it by Foundation's newlines, trimmed of its whitespaces, cut at 90 characters; where the
    /// note is, then its projects' names and its tags' in its order, the gone ones left out; the day
    /// it changed; Not in a project as no project at all; the search's text trimmed of its whitespaces
    /// only, in the note, its volume's id or its document's; and the count of every note, one row for
    /// each id, as the app's fetch reads one copy of each since #1792 and the store keeps one.
    @Test func allNotesRowsAndFiltersAreTheApps() throws {
        let sources = Sources()
        Self.expect(try sources.app("FRUSCoreKit/Models/NotesPaneSnapshot.swift"), holds: [
            "static let titleLimit = 90",
            #".components(separatedBy: .newlines) .lazy .map { $0.trimmingCharacters(in: .whitespaces) } .first { !$0.isEmpty } ?? """#,
            "guard firstLine.count > Self.titleLimit else { return firstLine }",
            #"return firstLine.prefix(Self.titleLimit).trimmingCharacters(in: .whitespaces) + "…""#,
            #"var parts = ["\(volumeId) / \(documentId)"] parts.append(contentsOf: projectNames) parts.append(contentsOf: tagNames) return parts.joined(separator: " · ")"#,
            "projectNames: note.projectIds.compactMap { projectNamesById[$0] }, tagNames: note.userTagIds.compactMap { tagNamesById[$0] },",
            "case .any: matchesProject = true case .unfiled: matchesProject = row.projectIds.isEmpty case .id(let projectId): matchesProject = row.projectIds.contains(projectId)",
            "let matchesTag = tagId.map { row.userTagIds.contains($0) } ?? true",
            "let trimmed = query.trimmingCharacters(in: .whitespaces)",
            "$0.bodyText.localizedCaseInsensitiveContains(trimmed) || $0.volumeId.localizedCaseInsensitiveContains(trimmed) || $0.documentId.localizedCaseInsensitiveContains(trimmed)",
            "guard shown < total else { return noteCount(total) }",
        ], file: "NotesPaneSnapshot.swift")
        Self.expect(try sources.app("Models/NotesPaneSnapshot+App.swift"), holds: [
            #"let notes = ResearchNote.oneCopyEach((try? context.fetch(FetchDescriptor<ResearchNote>(sortBy: [SortDescriptor(\.lastModified, order: .reverse)]))) ?? [])"#,
        ], file: "NotesPaneSnapshot+App.swift")
        Self.expect(try sources.app("Research/AllNotesScreen.swift"), holds: [
            "current.filtered(project: projectFilter, tagId: tagFilter, query: query)",
            "$0.formatted(date: .abbreviated, time: .omitted)",
            "NotesPaneSnapshot.showingCount(shown: filtered.count, of: current.total)",
            // A row's Delete, which asks the editor's Delete Note? (L173), as `DeleteNote` asks it on both of the web's pages.
            "Label(NoteEditorDialogCopy.deleteAction, systemImage: \"trash\")",
            ".modifier(DeleteNoteConfirmation(isPresented: $isAsking, delete: delete))",
        ], file: "AllNotesScreen.swift")
        Self.expect(try sources.web("research/AllNotesScreen.tsx"), holds: [
            "{deleting && editor && (<DeleteNote editor={editor} note={deleting.note} version={deleting.note.version?.number}",
        ], file: "AllNotesScreen.tsx")
        Self.expect(try sources.web("research/notesRules.ts"), holds: [
            "export const titleLimit = 90;",
            #"const newlines = /\r\n|[\n\v\f\r\u{0085}\u{2028}\u{2029}]/u;"#,
            #"const whitespaces = /^[\t\p{Zs}]+|[\t\p{Zs}]+$/gu;"#,
            ".split(newlines) .map((line) => line.replace(whitespaces, '')) .find((line) => line !== '') ?? '';",
            "if (characters.length <= titleLimit) return firstLine;",
            "return characters.slice(0, titleLimit).join('').replace(whitespaces, '') + '…';",
            "return [`${note.volumeId} / ${note.documentId}`, ...named(note.projectIds, projectNames), ...named(note.userTagIds, tagNames)].join(' · ');",
            "(project === 'UNFILED' ? note.projectIds.length === 0 : note.projectIds.some((id) => id.toUpperCase() === project));",
            "const tagged = tag === undefined || note.userTagIds.some((id) => id.toUpperCase() === tag);",
            // `localizedCaseInsensitiveContains` is a search without `.literal`, which takes a composed
            // character and its decomposed sequence alike.
            "const fold = (text: string) => text.normalize('NFC').toLocaleLowerCase('en-US');",
            "const query = fold((filter.query ?? '').replace(whitespaces, ''));",
            "const holds = (text: string) => fold(text).includes(query);",
            "const found = query === '' || holds(note.bodyText) || holds(note.volumeId) || holds(note.documentId);",
            "new Intl.DateTimeFormat('en-US', { month: 'short', day: 'numeric', year: 'numeric' })",
            "return shown < total ? copy.allNotes.showing(shown, noteCount(total)) : noteCount(total);",
        ], file: "notesRules.ts")
        #expect(try sources.web("research/AllNotesScreen.tsx").contains("{countLine(shown.length, all.length)}"))
    }

    /// The rail's Summary and Notes, as `ResearchRailView` and the Mac's `SummaryBlockView` draw them:
    /// both open until closed; a closed Summary previews its summary, trimmed, at 80 characters; at
    /// most the 20 newest, drafts left out, the newest first, the history control only for more than
    /// one, older first and disabled at the oldest; a note's text untrimmed, or Empty note, with the
    /// time since it changed, now when it has none; Add Note to Highlight while a highlight is
    /// pending, which choosing it, or another document, ends; and the order of the sections, Summary,
    /// Notes then Tags, and of the Notes section's actions, Add Note to Highlight above Add Note.
    @Test func theRailsSummaryAndNotesAreTheApps() throws {
        let sources = Sources()
        // The web's own order is NotesSection.test.tsx's and ReaderScreen.test.tsx's to check.
        let rail = try sources.app("DocumentView/ResearchRailView.swift")
        #expect(rail.contains("summaryAccordion Divider() notesAccordion Divider() tagsAccordion"),
                "ResearchRailView.swift orders its sections Summary, Notes, Tags")
        let pending = try #require(rail.range(of: "if let link = pendingHighlightLink {"))
        let add = try #require(rail.range(of: #"String(localized: "panel.notes.add", defaultValue: "Add Note")"#))
        #expect(pending.lowerBound < add.lowerBound, "ResearchRailView.swift offers Add Note to Highlight above Add Note")
        Self.expect(try sources.app("DocumentView/ResearchRailView.swift"), holds: [
            #"@AppStorage("frus.document.researchPanel.summary") private var summaryExpanded = true"#,
            #"@AppStorage("frus.document.researchPanel.notes") private var notesExpanded = true"#,
            // A structured summary's fields on one line since #1824, which the server gives as its reading's line.
            #"String($0.plainReaderText(separator: " ").trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))"#,
            #"Text(preview + "…")"#,
            #"Text(note.bodyText.isEmpty ? String(localized: "panel.notes.emptyNote", defaultValue: "Empty note") : note.bodyText)"#,
            "Text(note.lastModified ?? .now, style: .relative)",
            #"sort: \.lastModified, order: .reverse)"#,
            "if let link = pendingHighlightLink {",
        ], file: "ResearchRailView.swift")
        Self.expect(try sources.app("DocumentView/DocumentViewModel.swift"), holds: [
            "s.documentId == docId && s.volumeId == volId && !s.isHeadnoteDraft",
            "descriptor.fetchLimit = 20",
        ], file: "DocumentViewModel.swift")
        Self.expect(try sources.app("App/SupportingViews.swift"), holds: [
            "if vm.activeSummaryIndex < vm.summaries.count - 1 { vm.activeSummaryIndex += 1 }",
            ".disabled(vm.activeSummaryIndex >= vm.summaries.count - 1)",
            ".disabled(vm.activeSummaryIndex <= 0)",
            "if vm.summaries.count > 1 { summaryHistoryNav }",
            "Int64(vm.activeSummaryIndex + 1), Int64(vm.summaries.count)",
            "pendingHighlightLink = nil",
        ], file: "SupportingViews.swift")
        Self.expect(try sources.app("App/MacDocumentView.swift"), holds: [
            "highlightCoordinator.pendingHighlightLink = highlight.id",
            "openNoteComposer(linkedHighlightId: highlightId) highlightCoordinator.pendingHighlightLink = nil",
        ], file: "MacDocumentView.swift")
        Self.expect(try sources.web("settings/preferences.ts"), holds: [
            "usePreference<'open' | 'closed'>('frus.research.summary', ['open', 'closed'], 'open')",
            "usePreference<'open' | 'closed'>('frus.research.notes', ['open', 'closed'], 'open')",
        ], file: "preferences.ts")
        Self.expect(try sources.web("research/notesRules.ts"), holds: [
            #"const whitespacesAndNewlines = /^[\t\n\v\f\r\u{0085}\u{2028}\u{2029}\p{Zs}]+|[\t\n\v\f\r\u{0085}\u{2028}\u{2029}\p{Zs}]+$/gu;"#,
            "return graphemes(responseText.replace(whitespacesAndNewlines, '')).slice(0, 80).join('') + '…';",
            "return bodyText === '' ? copy.notes.emptyNote : bodyText;",
            "const then = lastModified ? new Date(lastModified).getTime() : now;",
        ], file: "notesRules.ts")
        #expect(try sources.web("research/ResearchRail.tsx").contains("summaryPreview(shownSummary.reading.line)"))
        Self.expect(try sources.web("research/SummarySection.tsx"), holds: [
            "export const shownSummaries = 20;",
            "{summaries.length > 1 && (",
            "aria-disabled={position >= summaries.length - 1}",
            "onClick={() => position < summaries.length - 1 && show(position + 1, summaries.length)}",
            "function show(next: number, count: number) { onIndex(next);",
            "aria-disabled={position <= 0}",
            "copy.summary.position(position + 1, summaries.length)",
        ], file: "SummarySection.tsx")
        Self.expect(try sources.web("research/NotesSection.tsx"), holds: [
            "{pendingHighlightId && (",
            "setComposing({ linkedHighlightId: pendingHighlightId }); onPendingUsed?.();",
        ], file: "NotesSection.tsx")
        Self.expect(try sources.web("reader/ReaderScreen.tsx"), holds: [
            "setPendingHighlight(null);",
            "onHighlightMade: (made) => setPendingHighlight({ documentKey: `${made.volumeId}/${made.documentId}`, id: made.id }),",
            "pendingHighlightId={pendingHighlight?.documentKey === documentKey ? pendingHighlight.id : null}",
        ], file: "ReaderScreen.tsx")
    }

    /// Since #1822 and #1824 the app's readers draw a summary's `readerText`, the kit's fields of a
    /// structured summary one to a line, each label bold with its colon, then a space and the text, and
    /// any other's text as stored: the reader's summary block, the note editor's Generated Summaries and
    /// the collection inspector's headnote card and AI summary row. The browser app draws the server's
    /// reading of each with `SummaryReadingText`, as the app's `StructuredSummaryDisplay.text` builds it.
    @Test func aSummaryShowsAsTheAppsReadersDrawIt() throws {
        let sources = Sources()
        Self.expect(try sources.app("Summarization/StructuredSummaryText.swift"), holds: [
            "guard let fields = fields(responseText: responseText, format: format) else { return AttributedString(responseText) }",
            #"if index > 0 { text += AttributedString("\n") }"#,
            #"var label = AttributedString(field.label + ":") label.inlinePresentationIntent = .stronglyEmphasized text += label"#,
            #"text += AttributedString(" " + field.text)"#,
            "var readerText: AttributedString { StructuredSummaryDisplay.text(responseText: responseText, format: responseFormat) }",
        ], file: "StructuredSummaryText.swift")
        Self.expect(try sources.web("research/SummaryReadingText.tsx"), holds: [
            "if (!reading.fields) return <>{reading.text}</>;",
            "{index > 0 && <br />}",
            "<strong>{field.label}:</strong>",
            "{` ${field.text}`}",
        ], file: "SummaryReadingText.tsx")
        #expect(try sources.app("App/SupportingViews.swift").contains("Text(summary.readerText)"), "the Mac's summary block")
        #expect(try sources.app("DocumentView/DocumentView.swift").contains("Text(summary.readerText)"), "the iPhone's summary strip")
        #expect(try sources.web("research/SummarySection.tsx").contains("<SummaryReadingText reading={shown.reading} />"))
        #expect(try sources.app("ResearchNoteEditor/ResearchNoteEditorView.swift").contains("Text(summary.readerText) .font(.caption)"))
        #expect(try sources.web("research/NoteEditor.tsx").contains("<SummaryReadingText reading={summary.reading} />"))
        Self.expect(try sources.app("Collections/CollectionEntryInspector.swift"), holds: [
            "summaryPreview = shown?.readerText",
            "if let summary, !summary.responseText.isEmpty { Text(summary.readerText).font(.callout).italic() }",
        ], file: "CollectionEntryInspector.swift")
        Self.expect(try sources.web("collections/EntryInspector.tsx"), holds: [
            "<SummaryReadingText reading={data.summary.reading} />",
            #"<p className="headnote-text"> <SummaryReadingText reading={headnote.reading} /> </p>"#,
            // Edit opens on the summary's text as the reader reads it, and Write Your Own blank (L83, S33c).
            "setDraft(blank ? '' : (headnote?.reading.text ?? ''));",
        ], file: "EntryInspector.tsx")
    }

    /// The editor's rules, as the app's view model and formatting bar have them: the Formatting
    /// switch on until it is turned off, under the app's key; a summary inserted once, after a blank
    /// line unless the note is empty, and Remove from note unticking it alone; a tag made from its
    /// trimmed name at once; Bold, Italic and Underline by the selection's start; Link offered over a
    /// selection, its field the link at the start, trimmed, an empty one removing it; and the bar's
    /// Note a new note on the document, the selection let go.
    @Test func theEditorsRulesAreTheApps() throws {
        let sources = Sources()
        #expect(try sources.app("Settings/SettingsView.swift").contains(#"static let noteEditorRichText = "frus.notes.editor.richText""#))
        #expect(try sources.app("ResearchNoteEditor/ResearchNoteEditorView.swift").contains("@AppStorage(SettingsKeys.noteEditorRichText) private var richTextEnabled = true"))
        #expect(try sources.web("settings/preferences.ts").contains("usePreference<'true' | 'false'>('frus.notes.editor.richText', ['true', 'false'], 'true')"))
        Self.expect(try sources.app("ResearchNoteEditor/ResearchNoteEditorViewModel.swift"), holds: [
            "guard !selectedSummaryIds.contains(summary.id) else { return }",
            // The summary's plain text, a structured one's fields as Label: text paragraphs since #1824.
            #"let text = summary.plainReaderText() replaceBody(with: bodyText.isEmpty ? text : bodyText + "\n\n" + text)"#,
            "selectedSummaryIds.removeAll { $0 == summaryId }",
            "let trimmed = newTagName.trimmingCharacters(in: .whitespacesAndNewlines) guard !trimmed.isEmpty else { return } let tag = UserTag(name: trimmed) context.insert(tag)",
        ], file: "ResearchNoteEditorViewModel.swift")
        Self.expect(try sources.web("research/NoteEditor.tsx"), holds: [
            "if (!draft || draft.selectedSummaryIds.some((id) => upper(id) === upper(summary.id))) return;",
            "const inserted = summary.reading.text;",
            #"setBody({ text: text === '' ? inserted : `${text}\n\n${inserted}`, runs: null, edited: true });"#,
            "selectedSummaryIds: draft.selectedSummaryIds.filter((id) => upper(id) !== upper(summary.id))",
            "const name = newTag.trim(); if (!name || making) return;",
            "const tag = await createTag(client, name);",
        ], file: "NoteEditor.tsx")
        Self.expect(try sources.app("Collections/CollectionRichTextEditor.swift"), holds: [
            "attrs = storage.attributes(at: range.location, effectiveRange: nil)",
            "let currentlyOn = (trait == .boldFontMask) ? isBold : isItalic",
            "let trimmed = urlString.trimmingCharacters(in: .whitespacesAndNewlines) if trimmed.isEmpty { storage.removeAttribute(.link, range: range) }",
            ".disabled(!controller.hasSelection)",
            "linkURLText = controller.selectionLink",
            "if !controller.selectionLink.isEmpty {",
            #"formatButton("link", active: !controller.selectionLink.isEmpty,"#,
        ], file: "CollectionRichTextEditor.swift")
        Self.expect(try sources.web("editor/noteExtensions.ts"), holds: [
            "if (selection.empty) return state.storedMarks ?? selection.$from.marks();",
            "return activeAtStart(editor.state, name) ? chain.unsetMark(name).run() : chain.setMark(name).run();",
        ], file: "noteExtensions.ts")
        Self.expect(try sources.web("editor/FormattingToolbar.tsx"), holds: [
            "aria-pressed={state.link !== null}",
            "aria-disabled={!state.hasSelection}",
        ], file: "FormattingToolbar.tsx")
        Self.expect(try sources.web("editor/LinkDialog.tsx"), holds: [
            "const [existing] = useState(() => linkAtStart(editor));",
            "const trimmed = url.trim(); if (trimmed === '') { remove(); return; }",
            "{existing !== null && (",
        ], file: "LinkDialog.tsx")
        #expect(try sources.app("App/MacDocumentView.swift").contains("onNote: { openNoteComposer() selectionBar.hideNow() }"))
        Self.expect(try sources.web("reader/useReaderHighlights.tsx"), holds: [
            "forget(); post({ kind: 'collapseSelection' }); onNote?.();",
            "target.closest('dialog[open]') !== null",
        ], file: "useReaderHighlights.tsx")
    }

    /// The editor's questions before work is lost, since FRUS-Explorer#1941 (L19): what the editor opened
    /// with, recorded once, and `hasChanges` over it, the text, the three sets of ids and, while there is
    /// text, the formatting Save would write; Discard, which Escape is, asking Discard Changes? while it
    /// holds changes and leaving at once otherwise; Delete asking All Notes' Delete Note? always; Save
    /// asking nothing; and each question's buttons, their roles and what each answer does; each held by
    /// the lines the app's source writes it in and the lines of the browser app that mirror it.
    @Test func theEditorsQuestionsAreTheApps() throws {
        let sources = Sources()
        Self.expect(try sources.app("ResearchNoteEditor/ResearchNoteEditorViewModel.swift"), holds: [
            "let opening: Snapshot",
            "Snapshot(bodyText: bodyText, richText: richText, projectIds: Set(projectIds), userTagIds: Set(userTagIds), selectedSummaryIds: Set(selectedSummaryIds))",
            "var hasChanges: Bool { let now = current guard now.bodyText == opening.bodyText, now.projectIds == opening.projectIds, now.userTagIds == opening.userTagIds, now.selectedSummaryIds == opening.selectedSummaryIds else { return true } return !now.bodyText.isEmpty && now.richText != opening.richText }",
            "func setPlainBody(_ text: String) { bodyText = text richText = nil }",
            // A new note starts under the project the user works in, in what it opened with as in its draft (S36d).
            "let startingProjects = note?.projectIds ?? activeProjectId.map { [$0] } ?? []",
            "projectIds: Set(startingProjects),",
            "} else if let pid = activeProjectId { projectIds = [pid] }",
        ], file: "ResearchNoteEditorViewModel.swift")
        let view = try sources.app("ResearchNoteEditor/ResearchNoteEditorView.swift")
        Self.expect(view, holds: [
            "private var guardsChanges: Bool { vm.hasChanges && !isClosing }",
            "private func requestDiscard() { if guardsChanges { confirmingDiscard = true } else { dismiss() } }",
            // Discard is the Mac's Escape.
            #"Button(String(localized: "note.editor.toolbar.discard", defaultValue: "Discard")) { requestDiscard() } .keyboardShortcut(.cancelAction)"#,
            #"Button(String(localized: "note.editor.toolbar.delete", defaultValue: "Delete"), role: .destructive) { confirmingDelete = true }"#,
            ".modifier(DeleteNoteConfirmation(isPresented: $confirmingDelete, delete: deleteNote))",
            ".modifier(DiscardChangesConfirmation(isPresented: $confirmingDiscard, isNewNote: vm.noteToEdit == nil, discard: close))",
            "content.confirmationDialog(NoteEditorDialogCopy.discardTitle, isPresented: $isPresented, titleVisibility: .visible) { Button(NoteEditorDialogCopy.discardAction, role: .destructive, action: discard) Button(NoteEditorDialogCopy.keepEditing, role: .cancel) {} } message: { Text(NoteEditorDialogCopy.discardMessage(isNewNote: isNewNote)) }",
            "content.confirmationDialog(NoteEditorDialogCopy.deleteTitle, isPresented: $isPresented, titleVisibility: .visible) { Button(NoteEditorDialogCopy.deleteAction, role: .destructive, action: delete) Button(NoteEditorDialogCopy.deleteCancel, role: .cancel) {} } message: { Text(NoteEditorDialogCopy.deleteMessage) }",
            #"isNewNote ? String(localized: "note.editor.discard.message.new", defaultValue: "This note has not been saved.") : String(localized: "note.editor.discard.message.edit", defaultValue: "Your changes to this note have not been saved.")"#,
            "private func deleteNote() { vm.delete(context: modelContext) try? modelContext.save() pushNoteToFTS5() close() }",
            // Save asks nothing.
            "if let noteId = vm.save(context: modelContext) { linkNoteToHighlight(noteId: noteId) } try? modelContext.save() pushNoteToFTS5() close() }",
        ], file: "ResearchNoteEditorView.swift")
        Self.expect(try sources.web("research/noteEditorRules.ts"), holds: [
            "if (current.text !== opening.text || !sameIds(current.projectIds, opening.projectIds) || !sameIds(current.userTagIds, opening.userTagIds) || !sameIds(current.selectedSummaryIds, opening.selectedSummaryIds)) { return true; }",
            "return current.text !== '' && current.edited && (opening.formattingKept || !sameRuns(current.runs, opening.runs));",
            "const left = new Set(a.map((id) => id.toUpperCase()));",
        ], file: "noteEditorRules.ts")
        let editor = try sources.web("research/NoteEditor.tsx")
        Self.expect(editor, holds: [
            // Recorded once, from the editor's first read, as the app's `init` records it.
            "setDraft(first); setOpening(snapshot(first, formattingKept === true));",
            "const changed = draft !== null && opening !== null && holdsChanges(opening, snapshot(draft));",
            "function discard() { if (busy) return; if (changed) ask('discard'); else leave('discarded'); }",
            #"<Modal className="note-editor" labelledBy={headingId} onCancel={discard} onEscape={discard} onClose={closedByTheBrowser}>"#,
            "onClick={() => !busy && ask('delete')}",
            "<DiscardChanges key={question.key} isNewNote={!editing} onClose={answered} />",
            "function answered(discarded: boolean) { const move = held.current; held.current = null; move?.settle(!discarded); if (!discarded) keep(); else if (move && !move.samePage) { letGo(false); setQuestion(null); } else leave('discarded'); }",
            // The browser's ways out ask by the same rule, and go at once with nothing to lose; a new note starts under
            // the project the user works in, in its opening as in its draft (S36d).
            "if (held.current || busy || question?.kind === 'delete') return true; if (!changed) { letGo(samePage); return false; }",
            "const projectIds = activeProjectId ? [activeProjectId] : [];",
            "setDraft((earlier) => earlier && { ...earlier, projectIds }); setOpening((earlier) => earlier && { ...earlier, projectIds });",
            "<DeleteNote key={question.key} editor={client} note={note} version={base} onClose={(deleted) => (deleted ? leave('deleted') : keep())} />",
            "<p id={messageId}>{isNewNote ? copy.noteEditor.discardMessageNew : copy.noteEditor.discardMessageEdit}</p>",
            "closeAtOnce(() => leave('saved'));",
        ], file: "NoteEditor.tsx")
        // Keep Editing first, the role the app gives Cancel, and focused; Discard Changes after it.
        let keep = try #require(editor.range(of: "{copy.noteEditor.keepEditing}"))
        let discard = try #require(editor.range(of: "{copy.noteEditor.discardConfirm}"))
        #expect(keep.lowerBound < discard.lowerBound && editor.contains("initial={keepEditing}"))
        Self.expect(try sources.web("research/DeleteNote.tsx"), holds: [
            "{copy.allNotes.deleteTitle}", "<p id={messageId}>{copy.allNotes.deleteMessage}</p>", "initial={cancel}",
        ], file: "DeleteNote.tsx")
    }
}
