// A Standalone server's reset over an index that opens but is damaged inside, as a failing disk leaves one: the kit's
// wipe writes a new, empty index over it (FRUS-Explorer#2332), and the reset's pass indexes every volume again.
//
// The kit's own test of that wipe can't run here. It asks for SQLite's quick check of an index whose full-text table
// can't be opened, which the image's SQLite, 3.45.1, refuses to prepare, so `scripts/kit-tests-left-out` names it, and
// these hold the same ten tables through the server's reset.

import FRUSLightCore
import FRUSLightTestSupport
import FTS5Store
import Foundation
import Testing

@Suite(.timeLimit(.minutes(3))) struct IndexDamageTests {
    static let volumes = ["frus1958-60v01", "frus1958-60v02"]

    /// Writes a volume of two documents and two people, the first document naming an ambassador.
    static func write(_ volumeId: String, in folder: URL) throws {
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
                    <p>Nothing to report. <persName corresp="#p_DCD1">Dillon</persName></p></div>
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
        let db = try SQLiteConnection(FTS5Store.readOnlyURI(for: next.files.liveIndex), readOnly: true)
        defer { db.close() }
        #expect(try db.scalar("SELECT count(*) FROM frus_documents WHERE frus_documents MATCH 'ambassador'")?.integer == 2)
    }
}
