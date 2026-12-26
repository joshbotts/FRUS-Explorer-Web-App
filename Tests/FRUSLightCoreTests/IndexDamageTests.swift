// A Standalone server's reset over an index that opens but is damaged inside, as a failing disk leaves one: the kit's
// wipe writes a new, empty index over it (FRUS-Explorer#2332), and the reset's pass indexes every volume again.
//
// The kit's own test of that wipe can't pass here. In one of its ten cases it asks for SQLite's quick check of an index
// whose full-text table can't be opened, which the image's SQLite, 3.45.1, refuses to prepare, so
// `scripts/kit-tests-left-out` names it, and these hold through the server's reset what it holds of the wipe: the same ten
// tables; a sound index, with every volume in it again; and what no volume's file can give back kept, the documents an
// update changed with the reviews made of them, and the names of the tags.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import FTS5Store
import Foundation
import Testing

@Suite(.timeLimit(.minutes(3))) struct IndexDamageTests {
    static let volumes = ["frus1958-60v01", "frus1958-60v02"]

    /// Writes a volume of two documents and two people, the first document naming an ambassador, the second saying `words`.
    static func write(_ volumeId: String, saying words: String = "Nothing to report.", in folder: URL) throws {
        let xml = """
            <?xml version="1.0" encoding="UTF-8"?>
            <TEI xmlns="http://www.tei-c.org/ns/1.0">
              <teiHeader><fileDesc><titleStmt><title>\(volumeId)</title></titleStmt>
              <publicationStmt><date>1990</date></publicationStmt>
              <sourceDesc><p>Test fixture</p></sourceDesc></fileDesc></teiHeader>
              <text>
                <front><div type="section" subtype="index" xml:id="persons"><head>Persons</head><list>
                  <item><persName xml:id="p_HCA1">Herter, Christian A.</persName>, Secretary of State</item>
                  <item><persName xml:id="p_DCD1">Dillon, C. Douglas</persName>, Under Secretary of State</item>
                </list></div></front>
                <body><div type="compilation" xml:id="comp1">
                  <div type="document" xml:id="d1" n="1"><head>1. Telegram</head>
                    <p><persName corresp="#p_HCA1">Herter</persName> saw the ambassador. See <ref target="#d2">Document 2</ref>.</p></div>
                  <div type="document" xml:id="d2" n="2"><head>2. Letter</head>
                    <p>\(words) <persName corresp="#p_DCD1">Dillon</persName></p></div>
                </div></body>
              </text>
            </TEI>
            """
        try Data(xml.utf8).write(to: folder.appendingPathComponent("\(volumeId).xml"))
    }

    /// Writes over the first page of `table` in the index at `index`, which nothing may be reading.
    static func ruin(_ table: String, of index: URL) throws {
        let page: Int64, size: Int64
        do {
            let db = try SQLiteConnection(index.path, readOnly: false)
            defer { db.close() }
            // What is still in the log goes into the file first.
            try #require(try db.scalar("PRAGMA wal_checkpoint(TRUNCATE)")?.integer == 0, "something is reading the index")
            page = try #require(try db.scalar("SELECT rootpage FROM sqlite_master WHERE name = '\(table)'")?.integer, "no \(table)")
            size = try #require(try db.scalar("PRAGMA page_size")?.integer)
        }
        let file = try FileHandle(forWritingTo: index)
        defer { try? file.close() }
        try file.seek(toOffset: UInt64((page - 1) * size))
        try file.write(contentsOf: Data(repeating: 0xA5, count: Int(size)))
    }

    /// What SQLite's full check finds, or what stops it, which the check of a text index it can't open does here.
    static func check(_ index: URL) throws -> String {
        let db = try SQLiteConnection(FTS5Store.readOnlyURI(for: index), readOnly: true)
        defer { db.close() }
        do { return try db.scalar("PRAGMA integrity_check")?.text ?? "nothing" } catch { return "\(error)" }
    }

    /// The rows of `sql` over the index at `index`, each value as text.
    static func rows(_ sql: String, of index: URL) throws -> [[String?]] {
        let db = try SQLiteConnection(FTS5Store.readOnlyURI(for: index), readOnly: true)
        defer { db.close() }
        return try db.query(sql).map { $0.map(\.text) }
    }

    /// The index's record of the document an update changed.
    static let changed = """
        SELECT change_kind, reviewed_at, changed_at, content_hash, body_hash FROM document_revisions
        WHERE volume_id = 'frus1958-60v01' AND document_id = 'd2'
        """

    /// The tables the kit's test ruins: those the wipe empties, a page of each text index among them, and the four it
    /// leaves alone.
    @Test(arguments: ["document_cache", "cross_references", "persons", "volume_structures", "frus_documents_data",
                      "user_content_idx", "document_revisions", "user_tags", "person_rollup", "person_rollup_member"])
    func aResetMendsAnIndexDamagedInside(ruined table: String) async throws {
        let first = try await LibraryIndexingTests.open(volumes: [])
        defer { withExtendedLifetime(first.directory) {} }
        for volume in Self.volumes { try Self.write(volume, in: first.volumes) }
        let job = try #require(await first.indexer.resumeAtStart())
        #expect(try await first.finished(job).state == .succeeded)
        try #require(try first.indexed() == ["frus1958-60v01": 2, "frus1958-60v02": 2])

        // An update changes a document, and every reader whose research is on it reviews the change, which the server records
        // in the index as it records any (`recordReviews`); and an index seeded from an export has the names of its tags.
        first.indexer.oweReindex(Self.volumes[0])
        try Self.write(Self.volumes[0], saying: "Much to report.", in: first.volumes)
        #expect(try await first.finished(try await first.indexer.index(.asked([Self.volumes[0]]), requestedBy: nil)).state == .succeeded)
        let before = try #require(try Self.rows(Self.changed, of: first.files.liveIndex).first)
        try #require(before[0] == "body" && before[1] == nil, "\(before)")
        let review = AnnotationReviewData(annotationType: AnnotationReviewLedger.documentKind, volumeId: Self.volumes[0], documentId: "d2",
                                          contentHash: try #require(before[3]), changeKind: "body")
        let recorded = try await first.finished(try await first.indexer.recordReviews(requestedBy: nil) { [review] })
        #expect(recorded.state == .succeeded)
        let reviewed = try #require(try Self.rows(Self.changed, of: first.files.liveIndex).first)
        try #require(reviewed[1] != nil, "\(recorded)")
        do {
            let db = try SQLiteConnection(first.files.liveIndex.path, readOnly: false)
            defer { db.close() }
            try db.execute("INSERT INTO user_tags (tag_id, name) VALUES ('t1', 'Escalation'), ('t2', 'Back channels')")
        }

        // The server stops, the disk ruins a page, and the server starts over what is left.
        try Self.ruin(table, of: first.files.liveIndex)
        try #require(try Self.check(first.files.liveIndex) != "ok", "the page isn't ruined")
        let (next, _) = try await IndexUpgradeTests.start(after: first)
        await next.queue.waitUntilIdle()

        let reset = try await next.finished(try await next.indexer.reset(requestedBy: nil))
        // An index is served as it was found unless it can't say which version it is at, which its record of each document's
        // revisions says: the kit's wipe empties the one, and the other's file goes.
        #expect(reset.state == .succeeded, "\(reset)")
        #expect(reset.progress?.hasPrefix(table == "document_revisions" ? "Removed the index the server did not serve"
                                              : "Emptied the index of 4 documents from 2 volumes") == true, "\(reset)")
        #expect(try Self.check(next.files.liveIndex) == "ok", "the reset left the index damaged")
        #expect(try next.indexed() == ["frus1958-60v01": 2, "frus1958-60v02": 2], "not every volume was indexed again")
        #expect(try next.unfinished().isEmpty)
        #expect(await next.state.index?.summary.documents == 4, "the server serves what it indexed")
        let index = next.files.liveIndex
        #expect(try Self.rows("SELECT count(*) FROM frus_documents WHERE frus_documents MATCH 'ambassador'", of: index) == [["2"]])
        #expect(try Self.rows("SELECT count(*) FROM person_rollup_member", of: index) == [["4"]], "the people weren't grouped again")

        // Kept, but for a table that can't be read, which starts over, and for both where the whole file went.
        let kept = try #require(try Self.rows(Self.changed, of: index).first)
        if table == "document_revisions" {
            #expect(kept[0] == nil && kept[1] == nil, "\(kept)")
        } else {
            #expect(kept == reviewed, "a change, or the review made of it, was lost")
        }
        #expect(try Self.rows("SELECT name FROM user_tags ORDER BY name", of: index)
                == (["user_tags", "document_revisions"].contains(table) ? [] : [["Back channels"], ["Escalation"]]))
    }
}
