// Migration 10 (PLAN's S32b), format 8's: a store at migration 9, with a collection, its entries and a headnote
// draft, reaches 10 on each store with every row it held, each at its `rowid` and so in its place, the nine new
// columns at what a row the store held takes, none, and false for the two `Bool`s, the rebuilt tables' indexes and
// foreign keys as they were, and the 24th model type's table, `collection_templates`, empty. On PostgreSQL each rebuilt
// table's identity goes on from the rows it kept.

@testable import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct CollectionFactsMigrationTests {
    static let collection = "C0000000-0000-4000-8000-000000000001"
    static let entries = ["E0000000-0000-4000-8000-000000000002", "E0000000-0000-4000-8000-000000000001"]
    static let drafts = ["D0000000-0000-4000-8000-000000000001", "D0000000-0000-4000-8000-000000000002"]

    /// The columns each rebuilt table had at migration 9, and those migration 10 adds with what a row it held takes.
    static let kept: [(table: String, columns: [String], added: [String: SQLiteValue])] = [
        ("collections", ["id", "name", "note", "include_colophon", "include_project_provenance", "include_method_appendix",
                         "project_ids", "default_body_depth", "footnote_style", "toc_style", "apply_highlights", "include_notes",
                         "include_word_cloud", "default_include_headnote", "summary_prompt_id", "created_at", "last_modified"],
         ["citation_style": .null, "opening": .null, "labels_json": .null, "default_include_related_documents": .integer(0),
          "document_break": .null, "page_numbers_in_word": .integer(0)]),
        ("collection_entries", ["id", "collection_id", "document_id", "volume_id", "title_override", "sort_order", "level",
                                "selected_note_ids", "selected_highlight_ids", "headnote_summary_id", "kind", "text",
                                "created_at", "last_modified"],
         ["date_line": .null, "headnote_default": .null]),
        ("summaries", ["id", "document_id", "volume_id", "prompt_id", "response_text", "response_format", "was_chunked",
                       "authorship", "is_headnote_draft", "created_at", "last_modified"],
         ["writer_name": .null]),
    ]

    /// A collection of a heading and a document written as a build at migration 9 wrote them, the document after the
    /// heading by its position though written first, and naming the second of two headnote drafts; and a reader's
    /// collection beside the owner's.
    static func writeAtNine(_ rows: UserStoreRows) throws {
        try rows.addUser("reader")
        for (user, id, name) in [("owner", collection, "Letters"), ("reader", "C0000000-0000-4000-8000-000000000009", "Theirs")] {
            try rows.run("""
                INSERT INTO collections (user_id, id, name, note, include_colophon, include_project_provenance, include_method_appendix,
                                         project_ids, default_body_depth, footnote_style, toc_style, apply_highlights, include_notes,
                                         include_word_cloud, default_include_headnote, created_at, last_modified)
                    VALUES (?, ?, ?, 'Read together.', 1, 1, 0, '[]', 'full', 'all', 'citation', 0, 1, 0, 1,
                            '2026-01-01T00:00:00.000Z', '2026-01-02T00:00:00.000Z')
                """, [.text(user), .text(id), .text(name)])
        }
        try rows.run("""
            INSERT INTO collection_entries (user_id, id, collection_id, document_id, volume_id, title_override, sort_order, level,
                                            selected_note_ids, selected_highlight_ids, headnote_summary_id, kind, created_at, last_modified)
                VALUES ('owner', ?, ?, 'd1', 'frus1961-63v06', 'The first letter', 7, 1, '[]', '[]', ?, 'document',
                        '2026-01-01T00:00:00.000Z', '2026-01-03T00:00:00.000Z')
            """, [.text(entries[0]), .text(collection), .text(drafts[1])])
        try rows.run("""
            INSERT INTO collection_entries (user_id, id, collection_id, document_id, volume_id, sort_order, level, selected_note_ids,
                                            selected_highlight_ids, kind, text)
                VALUES ('owner', ?, ?, '', '', 2, 1, '[]', '[]', 'heading', 'The letters')
            """, [.text(entries[1]), .text(collection)])
        for (place, draft) in drafts.enumerated() {
            try rows.addSummary(draft, responseText: "Headnote \(place + 1).", authorship: "userWritten", isHeadnoteDraft: true)
        }
    }

    /// Each rebuilt table's rows, the user's and every other's, as migration 9 left them: by `rowid`, each with it.
    static func rowsAtNine(_ rows: UserStoreRows) throws -> [String: [[SQLiteValue]]] {
        try Dictionary(uniqueKeysWithValues: kept.map { table in
            (table.table, try rows.stored("SELECT rowid, user_id, \(table.columns.joined(separator: ", ")) FROM \(table.table) ORDER BY rowid"))
        })
    }

    /// What migration 10 keeps of `before`, and what it adds, read through `rows` and the store's own reads.
    static func expectKept(_ before: [String: [[SQLiteValue]]], rows: UserStoreRows, store: some CollectionStore & ResearchExportStore) throws {
        for table in kept {
            let after = try rows.stored("SELECT rowid, user_id, \(table.columns.joined(separator: ", ")) FROM \(table.table) ORDER BY rowid")
            #expect(after == before[table.table], "\(table.table): every row, at its rowid, with what it held")
            let added = table.added.keys.sorted()
            for row in try rows.stored("SELECT \(added.joined(separator: ", ")) FROM \(table.table)") {
                #expect(row == added.map { table.added[$0]! }, "\(table.table): \(added) at what a row the store held takes")
            }
        }
        #expect(try rows.column("SELECT count(*) FROM collection_templates") == ["0"])
        let read = try #require(try store.collectionRows(collection, of: "owner"))
        #expect(read.collection.values["name"] == .text("Letters"))
        #expect(read.entries.map { $0.values["kind"] } == [.text("document"), .text("heading")], "in the store's order, as it was")
        #expect(read.entries.map { $0.values["sort_order"] } == [.integer(7), .integer(2)], "each at its position")
        #expect(read.entries.first?.values["headnote_summary_id"] == .text(drafts[1]))
        #expect(try store.researchRows(for: "owner", tables: ["summaries"])["summaries"].map { $0.values["id"]?.text } == drafts)
        #expect(try store.collectionRows(of: "reader").collections.map { $0.values["name"] } == [.text("Theirs")])
    }

    /// The done-when's migration on app.db: a store at migration 9 reaches 10 after a copy of itself, with what it held,
    /// the two indexes and each table's foreign key.
    @Test func aStoreAtMigrationNineReachesTenOnAppDB() async throws {
        let directory = try TemporaryDirectory()
        let url = directory.url.appendingPathComponent("app.db")
        let old = try await UserStoreTests.store(at: 9, in: directory)
        #expect(try old.schemaVersion() == 9)
        let before: [String: [[SQLiteValue]]]
        do {
            let rows = try UserStoreRows(url)
            defer { rows.closeConnections() }
            try Self.writeAtNine(rows)
            before = try Self.rowsAtNine(rows)
        }

        let store = try await UserStoreTests.open(directory)
        #expect(try store.schemaVersion() == UserStoreMigrations.all.count)
        let backup = try #require(store.migration?.backup)
        #expect(store.migration == UserStoreMigration(from: 9, to: UserStoreMigrations.all.count, backup: backup))
        #expect(backup.lastPathComponent == "app-20261024T000000Z-before-migration-10.db")
        let rows = try UserStoreRows(url)
        defer { rows.closeConnections() }
        try Self.expectKept(before, rows: rows, store: store)
        #expect(Set(try rows.column("SELECT name FROM sqlite_master WHERE type = 'index' AND name NOT LIKE 'sqlite_%'"))
            .isSuperset(of: ["collection_entries_by_collection", "summaries_by_document"]))
        for table in Self.kept.map(\.table) + ["collection_templates"] {
            #expect(try rows.stored("SELECT \"table\", \"from\", \"to\", on_delete FROM pragma_foreign_key_list('\(table)')")
                == [[.text("users"), .text("user_id"), .text("user_id"), .text("CASCADE")]], "\(table)'s user")
        }
        #expect(try store.enforcesForeignKeys())

        // A user's rows go with them, as before.
        try rows.run("PRAGMA foreign_keys = ON")
        try rows.run("DELETE FROM users WHERE user_id = 'reader'")
        #expect(try rows.column("SELECT count(*) FROM collections WHERE user_id = 'reader'") == ["0"])
    }
}

/// The PostgreSQL store's half of migration 10.
@Suite(.enabled(if: TestPostgreSQL.isConfigured, "the PostgreSQL store's own tests need a database: FRUS_TEST_POSTGRES_URL, as scripts/swift --postgres sets"))
struct PostgreSQLCollectionFactsMigrationTests {
    /// A store at migration 9 reaches 10 with what it held, each rebuilt table's key, foreign key, sequence and index
    /// under the names the old one's had, and each identity going on from the rows it kept.
    @Test func aStoreAtMigrationNineReachesTen() async throws {
        try await PostgreSQLUserStoreTests.inSchema { configuration, directory in
            let old = try await PostgreSQLUserStoreTests.open(configuration, in: directory,
                                                               migrations: Array(PostgreSQLMigrations.all.prefix(9)))
            #expect(try old.schemaVersion() == 9)
            old.close()
            let copy = directory.url.appendingPathComponent("user-search.db")
            let before: [String: [[SQLiteValue]]]
            do {
                let rows = try UserStoreRows(postgreSQL: configuration, searchCopy: copy)
                defer { rows.closeConnections() }
                try CollectionFactsMigrationTests.writeAtNine(rows)
                before = try CollectionFactsMigrationTests.rowsAtNine(rows)
            }

            let store = try await PostgreSQLUserStoreTests.open(configuration, in: directory)
            defer { store.close() }
            #expect(store.migration == UserStoreMigration(from: 9, to: PostgreSQLMigrations.all.count, backup: nil))
            #expect(try store.schemaVersion() == PostgreSQLMigrations.all.count)
            let rows = try UserStoreRows(postgreSQL: configuration, searchCopy: copy)
            defer { rows.closeConnections() }
            try CollectionFactsMigrationTests.expectKept(before, rows: rows, store: store)

            let tables = CollectionFactsMigrationTests.kept.map(\.table)
            for table in tables + ["collection_templates"] {
                #expect(try rows.column("""
                    SELECT conname FROM pg_constraint WHERE conrelid = to_regclass('\(table)') AND contype IN ('p', 'f') ORDER BY conname
                    """) == ["\(table)_pkey", "\(table)_user_id_fkey"], "\(table)'s key and foreign key")
                // From PostgreSQL 18 a NOT NULL column's constraint has a name too, which the rebuild's table gave it: each
                // is the one the table's own column would have.
                #expect(try rows.column("""
                    SELECT count(*) FROM pg_constraint c JOIN pg_attribute a ON a.attrelid = c.conrelid AND a.attnum = c.conkey[1]
                        WHERE c.conrelid = to_regclass('\(table)') AND c.contype = 'n' AND c.conname <> '\(table)_' || a.attname || '_not_null'
                    """) == ["0"], "\(table)'s NOT NULL constraints under its own name")
                #expect(try rows.column("SELECT pg_get_serial_sequence('\(table)', 'rowid')").first?.hasSuffix("\(table)_rowid_seq") == true,
                        "\(table)'s identity")
            }
            #expect(Set(try rows.column("SELECT indexname FROM pg_indexes WHERE schemaname = current_schema()"))
                .isSuperset(of: ["collection_entries_by_collection", "summaries_by_document"]))
            #expect(try rows.column("SELECT count(*) FROM pg_class WHERE relname LIKE '%\\_10%' ESCAPE '\\' AND relnamespace = to_regnamespace(current_schema())")
                == ["0"], "nothing left under a name of the rebuild's")
            #expect(try rows.column("SELECT count(*) FROM pg_constraint WHERE conname LIKE '%\\_10\\_%' ESCAPE '\\' AND connamespace = to_regnamespace(current_schema())")
                == ["0"], "no constraint either")

            // Each identity goes on from the rows it kept: a row added now takes the next rowid.
            for table in tables {
                let highest = try rows.column("SELECT max(rowid) FROM \(table)").first.flatMap { Int($0) } ?? 0
                #expect(try rows.column("SELECT nextval(pg_get_serial_sequence('\(table)', 'rowid'))") == ["\(highest + 1)"], "\(table)")
            }
            try rows.run("DELETE FROM users WHERE user_id = 'reader'")
            #expect(try rows.column("SELECT count(*) FROM collections WHERE user_id = 'reader'") == ["0"])
        }
    }
}
