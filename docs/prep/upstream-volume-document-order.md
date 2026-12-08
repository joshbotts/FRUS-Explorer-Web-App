# Upstream: a volume's documents listed in their file's order (FRUS-Explorer#1978)

FRUS-Explorer#2019, merged as `bbe6686c`, at index version 76. The column: `document_cache.document_order`, a document's place in its volume from 0, which every store pass writes and the upsert sets; `documents(forVolume:)`, `document(forDocumentNumber:inVolume:)` and `documentRevisions(forVolumeId:)` order by it, then by rowid.

Index version 76 also stores, in the same re-index (plan of record row L26):
- the source note, dateline and source row of the 138 documents the TEI tags as editorial notes that print a source note of their own (#1854), through `IndexingPipeline.ownFieldNodes(of:)`, which the public `extractSourceNote(from:)` and `extractDateline(from:)` now read through, so a host hashing a document as the index stamps it reads the same strings; and `DocumentNoteExtractor` in `CollectionAuthorityGeneratorCore` yields those notes too;
- a new table, `term_mentions (volume_id, document_id, term_ref, parts)`, each document's linked terms with the parts of the document that link each, as flags OR'd together (text 1, heading 2, footnote 4, source note 8, `@ana` 16; decisions 172 and 188), read by `PersonMentionStore.termsLinked(inDocument:volumeId:)`, which returns `LinkedTerm`s (`entry: GlossEntry`, `parts: TermMentionParts`);
- a `terms` row for each spelling of a term-list item that lists two or more (`HAD or HD, Henry A. Dunlap` is two rows), each under its own id with the definition printed after the last (decision 189), in `FRUSDocumentParser`'s term-list delegate: 66,203 rows → 66,426 on a full index, and every `term_mentions` row now names a `terms` row;
- two columns on `cross_references`, `cited_page_id` and `page_resolution` (decision 190): on each edge the page passes resolve to a document, the `pg_N` cited and how the document was chosen (`one`, `range`, `number`, `day`, `first`), `NULL` on every other row; `PageSpanResolver.citedDocumentResolution(…)` returns the choice, and each `citedDocument(…)` forwards to it, so every document it returned is the one it returns;
- two more kinds of `external_citations` row (decision 191): a Subject-Numeric file of 1963–73 as a class row (`anchor` `centralFileClass`, its designator in `decimal_class`, which `CollectionKeying.isSubjectNumericClass` tells from a decimal number), where the footnote names the Central Files or its `Ibid.` inherits them, and a `centralForeignPolicyFile` row for the Department's file from 1973 (`repository` `Department of State`, `collection` `NULL`, its film number in `file_id`, labelled by `ExternalCitation.displayLabel`): 7,075 and 8,313 rows on a full index. The kit's verdict is `FootnoteIbidGapWalker.subjectNumericVerdict`; `IndexingPipeline` seeds each document's walk from its parsed source note. The Archives Visit packet leaves both out, as it leaves out the decimal classes, through `ExternalCitation.isInPacketChannel`, which `TripPacketBuilder` and `externalCitationSparsity()` read; `SourceExplorerResolution.packetPointers` is the rows a host's Add to Archives Visit counts; `SourceExplorerProvenance.unprintedPointerSource(for:)` gives a subject-numeric row the volumes' chip; and `ArchivalCollectionsData` folds a subject-numeric pointer key to its category and number. `external-citation-index.json` is regenerated with them, at schema 2;
- a new table, `division_start_pages (volume_id, division_id, division_order, page_number_type, page_number_int, page_number_raw)`, the page each division other than a document begins on (F7, decision 178), read by `IndexingPipeline.divisions(startingOn:inVolume:)`.

## The web's steps

1. **The pin move,** with the index version bump:
   - golden files from a fresh export at the new version;
   - the schema fixture, with the new column and the two new tables;
   - the server refuses an export of an older version, and a Standalone server indexes its volumes again once.
   - The server lists a volume through the kit's `documents(forVolume:)` (`Sources/FRUSLightAPI/Catalog.swift`, about :310), so Browse follows with no change.
2. **Check 2:** a library summary can gate `document_cache`'s order again.
   - Read the order by the new column in `IndexSchema`'s `document_cache` sequence, and drop its `upserted` exception.
   - `frus-parity compare-order` then reports the same order for every volume of a library upgraded at the new version; keep it as a report or retire it.
   - Run check 2 at full scale against a full export made at the new version.
3. **Records:** SPEC's "Check 2 at full scale" paragraph, and a DEVLOG entry above Session 25b's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 3, and step 2 but its run:
- Golden files from the owner's three-volume export at 78, from FRUS Explorer 1.1 (1864); the schema fixture `export-v78-schema.sql`, with the new column and the three tables versions 76 to 78 added; the server refusing an export below 78 (`Compatibility`); and a Standalone server indexing its volumes again once (`docs/INSTALL.md`). Browse follows through `documents(forVolume:)`, unchanged.
- `IndexSchema`'s `document_cache` sequence reads by `document_order`, then rowid (`readOrder`), and its `upserted` exception is gone; `frus-parity compare-order` (`LibraryOrder`) is retired, since a library summary now gates the order.
- SPEC's Check 2 at full scale says so. The run at full scale against a full export at 78 is still to come: the owner's full export is at 77, which a server at 78 refuses (COORDINATION §5).
