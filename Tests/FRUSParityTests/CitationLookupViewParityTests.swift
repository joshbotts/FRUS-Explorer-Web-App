// The app's words and the few lines of its Citation Lookup view that the browser app takes (PLAN's
// S19a, and PLAN's rule for view code: "mirrored with a parity test that reads the app's source at
// the pin"), read from the app's source, the kit's and web/src at once: the window's words, Search's
// Find by Citation and the kit's names for the modes, each in copy.ts's `lookup` block; its format
// strings as functions; and, in web/src/lookup, the modes' order, each result's colour, symbol,
// headline and action, a Batch row's label, colour and symbol, the row a tap opens, and Needs work
// first's order; and, in the server, what a row names its document by. A pin move that changes one
// fails here until the web follows it. Every label of a match and every count is the kit's, which the
// server sends: CitationLookupAPIParityTests holds those.

import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct CitationLookupViewParityTests {
    static let view = "Citation/CitationLookupView.swift"

    /// The app's words the browser app takes, each where the app's source writes it, under its key,
    /// and in copy.ts's `lookup` block under the key the UI reads.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.block("lookup", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let words: [(file: String, key: String, value: String, web: String)] = [
            (Self.view, "citation.lookup.title", "Citation Lookup", "title"),
            (Self.view, "citation.mode.label", "Input mode", "mode"),
            (Self.view, "citation.paste.header", "Citation Text", "pasteHeader"),
            (Self.view, "citation.paste.placeholder", "Paste a FRUS citation…", "pastePlaceholder"),
            (Self.view, "citation.batch.header", "Footnotes", "batchHeader"),
            (Self.view, "citation.batch.footer",
             "Paste a chapter’s footnotes. Numbered notes are split on their numbers, and a note wrapped across lines is rejoined; an unnumbered list is one citation per line.",
             "batchFooter"),
            (Self.view, "citation.fields.header", "Parsed Fields", "fieldsHeader"),
            (Self.view, "citation.fields.footer", "Provide at least a document number, page number, or volume to search.", "fieldsFooter"),
            (Self.view, "citation.field.subseries", "Subseries", "subseries"),
            (Self.view, "citation.field.subseries.placeholder", "e.g. 1969-76", "subseriesPlaceholder"),
            (Self.view, "citation.field.volume", "Volume", "volume"),
            (Self.view, "citation.field.volume.placeholder", "e.g. I or 1", "volumePlaceholder"),
            (Self.view, "citation.field.part", "Part", "part"),
            (Self.view, "citation.field.part.placeholder", "e.g. 1 or I", "partPlaceholder"),
            (Self.view, "citation.field.document", "Document no.", "document"),
            (Self.view, "citation.field.document.placeholder", "e.g. 15", "documentPlaceholder"),
            (Self.view, "citation.field.page", "Page", "page"),
            (Self.view, "citation.field.page.placeholder", "e.g. 47", "pagePlaceholder"),
            (Self.view, "citation.lookup.button", "Look Up", "lookUp"),
            (Self.view, "citation.lookup.button.help", "Resolve the citation to matching FRUS documents", "lookUpHelp"),
            (Self.view, "citation.lookup.searching", "Looking up…", "searching"),
            (Self.view, "citation.error.title", "Lookup Error", "errorTitle"),
            (Self.view, "citation.noMatch.title", "No Matches Found", "noMatchTitle"),
            (Self.view, "citation.noMatch.detail",
             "No FRUS documents matched the provided citation. Check the subseries and volume, then try again.", "noMatchDetail"),
            (Self.view, "citation.result.view", "View Document", "viewDocument"),
            (Self.view, "citation.result.view.help", "Open this document", "viewDocumentHelp"),
            (Self.view, "citation.batch.empty.title", "Nothing to Triage", "batchEmptyTitle"),
            (Self.view, "citation.batch.empty.detail", "No citations were found in that text.", "batchEmptyDetail"),
            (Self.view, "citation.batch.sort", "Needs work first", "needsWorkFirst"),
            (Self.view, "citation.batch.missing", "No match", "noMatch"),
            ("App/SearchSheet.swift", "search.citationLookup.button", "Find by Citation", "findByCitation"),
            ("App/SearchSheet.swift", "search.citationLookup.help",
             "Resolve a pasted or manually entered FRUS citation to a specific document", "findByCitationHelp"),
        ]
        let sources = NoteViewParityTests.Sources()
        for word in words {
            #expect(NoteViewParityTests.writes(try sources.app(word.file), word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(copy.contains("\(word.web): '\(word.value)'"), "copy.lookup.\(word.web) is \(word.value)")
        }
        // The modes are named by the kit, `CitationLookupMode.label`.
        let models = NoteViewParityTests.flattened(try String(contentsOf: Self.kit("Citation/CitationModels.swift"), encoding: .utf8))
        for (key, value, web) in [("citation.mode.paste", "Paste Citation", "paste"), ("citation.mode.structured", "Structured Entry", "structured"),
                                  ("citation.mode.batch", "Batch", "batch")] {
            #expect(NoteViewParityTests.writes(models, key, value), "CitationModels.swift writes \(key) as \(value)")
            #expect(copy.contains("\(web): '\(value)'"), "copy.lookup.modes.\(web) is \(value)")
        }
    }

    /// The window's format strings, each a function in copy.ts that writes what the format writes: in the
    /// singular at one, as `CountCopy.phrase` picks it, and a count ungrouped, since a lookup finds ten
    /// documents at most.
    @Test func theAppsFormatsAreTheWebs() throws {
        let copy = try NoteViewParityTests.block("lookup", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let formats: [(words: [(key: String, value: String)], web: String)] = [
            ([("citation.results.header", #"Results (\(matches.count) found)"#)], "results: (count: number) => `Results (${count} found)`,"),
            ([("citation.results.count.a11y.one", "%@ match found"), ("citation.results.count.a11y.many", "%@ matches found")],
             "matchesFound: (count: number) => (count === 1 ? '1 match found' : `${count} matches found`),"),
            ([("citation.batch.resolved %@", "Resolved — %@")], "resolved: (title: string) => `Resolved — ${title}`,"),
            ([("citation.batch.ambiguous.one", "%@ possible document"), ("citation.batch.ambiguous.many", "%@ possible documents")],
             "possibleDocuments: (count: number) => (count === 1 ? '1 possible document' : `${count} possible documents`),"),
        ]
        let view = try NoteViewParityTests.Sources().app(Self.view)
        for format in formats {
            for word in format.words {
                #expect(NoteViewParityTests.writes(view, word.key, word.value), "\(Self.view) writes \(word.key) as \(word.value)")
            }
            #expect(copy.contains(NoteViewParityTests.flattened(format.web)), "copy.lookup holds \(format.web)")
        }
        #expect(view.contains(#"announcement = CountCopy.phrase(matches.count, one: String(localized: "citation.results.count.a11y.one", defaultValue: "%@ match found"), many:"#))
        // A resolved row names the document it found by its heading, as a result does.
        #expect(view.contains(#"let found = row.primaryMatch.map { name(of: $0) }"#) && view.contains(#"defaultValue: "Resolved — %@"), found?.title ?? "")"#))
        NoteViewParityTests.expect(try NoteViewParityTests.Sources().web("lookup/lookupRules.ts"), holds: [
            "const found = row.matches[0] && matchName(row.matches[0]);",
            "copy.lookup.resolved(found?.title ?? '')",
        ], file: "lookupRules.ts")
    }

    /// How a row names the document it found, the app's `CitationMatchName` (L173): its heading without the number it
    /// opens with, or its id; and its number, then its volume's title, or its id where the catalogue has none, on the
    /// line below, the number left out where the id is the title already. The server reads what the index holds of each
    /// document once for the whole answer and names it by the rule a Research row's name follows, and the browser app
    /// joins the two lines. The app reads the headings before it draws a row, so none shows its id first, and so does the
    /// server, which answers with them; and the app opens the document under its whole heading, which the web's reader
    /// takes from the document itself.
    @Test func aRowNamesItsDocumentAsTheAppsDoes() throws {
        let sources = NoteViewParityTests.Sources()
        NoteViewParityTests.expect(try sources.app(Self.view), holds: [
            "let naming = ResearchDocumentRowText.parts(facts: facts, documentId: documentId) title = naming.title // An id that spells no number is the title already. detail = [naming.label == naming.title ? nil : naming.label, volumeTitle ?? volumeId] .compactMap(\\.self).joined(separator: \" · \")",
            #"CitationMatchName(volumeId: match.volumeId, documentId: match.documentId, facts: documentFacts["\(match.volumeId)/\(match.documentId)"], volumeTitle: appState.manifestStore.entry(forVolumeId: match.volumeId)?.displayTitle)"#,
            #"let keys = matches.filter { !$0.documentId.isEmpty }.map { "\($0.volumeId)/\($0.documentId)" } guard let facts = await ResearchRowHeads.facts(for: keys, from: appState.crossReferenceStore) else { return }"#,
            "await readHeadings(of: matches) isSearching = false",
            "await readHeadings(of: Array(row.matches.prefix(1))) batchRows.append(row)",
        ], file: Self.view)
        NoteViewParityTests.expect(try SearchSetParityTests.server("Sources/FRUSLightAPI/CitationLookup.swift"), holds: [
            "guard !match.documentId.isEmpty else { return } let naming = ResearchDocumentRowText.parts(facts: facts, documentId: match.documentId) numberLabel = naming.label == naming.title ? nil : naming.label rowTitle = naming.title self.volumeTitle = volumeTitle",
            #"CitationLookupMatch(match, facts: facts["\(match.volumeId)/\(match.documentId)"], volumeTitle: resources.volume(match.volumeId)?.displayTitle)"#,
            "facts = await ResearchRoutes.titleFacts(matches.filter { !$0.documentId.isEmpty }.map { (volumeId: $0.volumeId, documentId: $0.documentId) }, provider: provider)",
            "let matches = try await engine.match(input: input) let names = await CitationMatchNames(matches, provider: provider, resources: resources) return matches.map(names.row)",
            "return CitationBatch(rows, names: await CitationMatchNames(rows.flatMap(\\.matches), provider: provider, resources: resources))",
        ], file: "CitationLookup.swift")
        NoteViewParityTests.expect(try sources.web("lookup/lookupRules.ts"), holds: [
            "title: plainTitle(match.rowTitle ?? match.documentId), detail: [match.numberLabel, plainTitle(match.volumeTitle ?? match.volumeId)].filter((part) => part !== null).join(' · '),",
        ], file: "lookupRules.ts")
    }

    /// Each result as the app's result row draws it, and the triage table as the app's lays it out, in
    /// web/src/lookup: every strategy's colour and symbol; the volume's title and id for a row naming
    /// a volume, else the document's name; a volume to download's own action, else View Document for a
    /// document, else none; each outcome's label, colour and symbol, a lone candidate's own label in
    /// place of a count, a resolved note's document on two lines, which the web cuts no more than a
    /// result's; the row a tap opens; Needs work first, on at first, by the kit's triage order and the
    /// paste's within one; the modes in the kit's order; and Parsed Fields shown in every mode but Batch.
    /// The app's warning color, which it keeps readable in each appearance, is the web's orange tone.
    @Test func theResultRowAndTheTableAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let view = try sources.app(Self.view)
        let rules = try sources.web("lookup/lookupRules.ts")

        // The app's two switches over a match's strategy, read case by case.
        func cases(of function: String) throws -> [String: String] {
            let start = try #require(view.range(of: "private var \(function):"), "\(function) is in \(Self.view)")
            let body = view[start.upperBound...].prefix { $0 != "}" }
            var found: [String: String] = [:]
            for part in body.components(separatedBy: "case .").dropFirst() {
                let pieces = part.components(separatedBy: ": return ")
                guard pieces.count == 2 else { continue }
                found[pieces[0]] = pieces[1].trimmingCharacters(in: .whitespaces)
                    .trimmingCharacters(in: CharacterSet(charactersIn: ".\""))
                    .components(separatedBy: CharacterSet(charactersIn: "\" ")).first
            }
            return found
        }
        let colours = try cases(of: "confidenceLabelColor")
        let symbols = try cases(of: "confidenceLabelIcon")
        let strategies = ["exactDocumentNumber", "pageRange", "sharedPage", "superimposedDocumentNumber", "titleFragmentMatch", "manifestOnly", "bestGuess"]
        #expect(Set(colours.keys) == Set(strategies) && Set(symbols.keys) == Set(strategies), "\(colours) \(symbols)")
        for strategy in strategies {
            let line = "\(strategy): { tone: '\(colours[strategy] ?? "")', symbol: '\(symbols[strategy] ?? "")' },"
            #expect(rules.contains(line), "lookupRules.ts holds \(line)")
        }

        NoteViewParityTests.expect(view, holds: [
            // The volume as its citation names it since L119 (FRUS-Explorer#2188), which the server sends as `displayTitle`.
            "if let entry = match.volumeManifestEntry { // Manifest-only result Text(entry.displayTitle)",
            "Text(entry.volumeId) .font(.caption)",
            "} else { // Neither is cut: there are ten results at most, and these are what the reader // checks the citation against. Text(name.title) .font(.headline) Text(name.detail)",
            "if let note = match.correctionNote {",
            "if match.requiresDownload { Button { onDownload() }",
            "} else if !match.documentId.isEmpty { Button { onNavigate() }",
            #"let found = row.primaryMatch.map { name(of: $0) } Label { VStack(alignment: .leading, spacing: 2) { Text(String(format: String(localized: "citation.batch.resolved %@", defaultValue: "Resolved — %@"), found?.title ?? "")) .foregroundStyle(Color.green.mix(with: .primary, by: 0.45)) if let found { Text(found.detail) .foregroundStyle(.secondary) } } .lineLimit(2) } icon: { Image(systemName: "checkmark.circle.fill") .foregroundStyle(.green) } .font(.caption)"#,
            #"case .ambiguous(let count): // A lone candidate the engine does not vouch for says what it is (#1474). Label(row.loneCandidateLabel ?? CountCopy.phrase(count, one: String(localized: "citation.batch.ambiguous.one", defaultValue: "%@ possible document"), many: String(localized: "citation.batch.ambiguous.many", defaultValue: "%@ possible documents")), systemImage: "questionmark.circle.fill") .font(.caption).foregroundStyle(FRUSTheme.warningText)"#,
            #"Label(row.loneCandidateLabel ?? "", systemImage: "lightbulb") .font(.caption).foregroundStyle(FRUSTheme.warningText)"#,
            #"case .missing: Label(String(localized: "citation.batch.missing", defaultValue: "No match"), systemImage: "minus.circle") .font(.caption).foregroundStyle(.secondary)"#,
            #"Label(reason, systemImage: "exclamationmark.triangle.fill") .font(.caption).foregroundStyle(.red)"#,
            "Text(verbatim: row.entry.marker ?? \"\\(row.entry.index)\")",
            "if let match = row.primaryMatch { openMatch(match) }",
            "guard !match.documentId.isEmpty else { return }",
            "@State private var batchTriageSort: Bool = true",
            "$0.element.outcome.triageOrder == $1.element.outcome.triageOrder ? $0.offset < $1.offset : $0.element.outcome.triageOrder < $1.element.outcome.triageOrder",
            "if mode.showsParsedFields { parsedFieldsSection }",
        ], file: Self.view)
        NoteViewParityTests.expect(rules, holds: [
            "if (match.requiresDownload) return 'volume'; return match.documentId !== '' ? 'document' : null;",
            "return primary && primary.documentId !== '' ? primary : undefined;",
            "return { label: copy.lookup.resolved(found?.title ?? ''), detail: found?.detail, tone: 'green', symbol: 'checkmark.circle.fill' };",
            "return { label: row.loneCandidateLabel ?? copy.lookup.possibleDocuments(row.count ?? 0), tone: 'orange', symbol: 'questionmark.circle.fill' };",
            "return { label: row.loneCandidateLabel ?? '', tone: 'orange', symbol: 'lightbulb' };",
            "return { label: copy.lookup.noMatch, tone: 'secondary', symbol: 'minus.circle' };",
            "return { label: row.reason ?? '', tone: 'red', symbol: 'exclamationmark.triangle.fill' };",
            "if (!needsWorkFirst) return [...rows];",
            ".sort((a, b) => (a.row.triageOrder === b.row.triageOrder ? a.offset - b.offset : a.row.triageOrder - b.row.triageOrder))",
        ], file: "lookupRules.ts")
        NoteViewParityTests.expect(try sources.web("lookup/LookupScreen.tsx"), holds: [
            "const modes: CitationLookupMode[] = ['paste', 'structured', 'batch'];",
            "const title = entry ? plainTitle(match.displayTitle ?? entry.title) : name.title;",
            "const detail = entry ? entry.volumeId : name.detail;",
            "<h3>{title}</h3> <p className=\"meta\">{detail}</p>",
            "{outcome.detail && <p className=\"meta batch-found\">{outcome.detail}</p>}",
            "{match.correctionNote && <p className=\"match-note\">{match.correctionNote}</p>}",
            "<span className=\"batch-marker\">{row.marker ?? row.index}</span>",
            "{form.mode !== 'batch' && <ParsedFields fields={shownFields(form)} />}",
        ], file: "LookupScreen.tsx")
        #expect(try sources.web("lookup/lookupState.ts").contains("needsWorkFirst: true };"))
        NoteViewParityTests.expect(try SearchSetParityTests.server("Sources/FRUSLightAPI/CitationLookup.swift"), holds: [
            "displayTitle = match.volumeManifestEntry?.displayTitle",
        ], file: "CitationLookup.swift")

        // The kit's order of the modes, and the rule that Batch alone shows no Parsed Fields.
        let models = NoteViewParityTests.flattened(try String(contentsOf: Self.kit("Citation/CitationModels.swift"), encoding: .utf8))
        #expect(models.contains("public enum CitationLookupMode: Sendable, CaseIterable, Equatable { case paste case structured /// A pasted block of footnotes, triaged as a table (#263). case batch"))
        #expect(models.contains("public var showsParsedFields: Bool { self != .batch }"))
    }

    /// When the Parsed Fields are derived again, which web/src/lookup/lookupState.ts mirrors: the kit's
    /// rule (`CitationLookupFields.refreshed(forPaste:mode:parser:)`), in Paste alone and only for a
    /// text other than the one they came from, asked by the app's view on two events, a change of the
    /// paste field's text, which only Paste shows, and a change of mode. In the web, a change of the
    /// text in Paste derives every field again and drops the edits, and entering Paste does when Batch
    /// changed the text since; the fields are empty until the server answers.
    @Test func theFieldsAreDerivedAgainWhenTheAppDerivesThem() throws {
        let sources = NoteViewParityTests.Sources()
        let fields = NoteViewParityTests.flattened(try String(contentsOf: Self.kit("Citation/CitationLookupFields.swift"), encoding: .utf8))
        #expect(fields.contains("guard mode == .paste, text != derivedFrom else { return self } return .derived(fromPaste: text, parser: parser)"))
        let view = try sources.app(Self.view)
        let paste = try #require(view.range(of: "} else if mode == .paste {"))
        let onPaste = try #require(view.range(of: ".onChange(of: pasteText) { _, new in"))
        let shown = try #require(view.range(of: "if mode.showsParsedFields {"))
        #expect(paste.upperBound < onPaste.lowerBound && onPaste.upperBound < shown.lowerBound, "only the paste field derives on a change of text")
        NoteViewParityTests.expect(view, holds: [
            "fields = fields.refreshed(forPaste: new, mode: mode, parser: parser)",
            ".onChange(of: mode) { _, newMode in",
            "fields = fields.refreshed(forPaste: pasteText, mode: newMode, parser: parser)",
        ], file: Self.view)
        NoteViewParityTests.expect(try sources.web("lookup/lookupState.ts"), holds: [
            "const derive = state.mode === 'paste'; update({ ...state, text, ...(derive ? { derivedFrom: text, derived: emptyFields, edits: {} } : {}) });",
            "const derive = mode === 'paste' && state.text !== state.derivedFrom; update({ ...state, mode, ...(derive ? { derivedFrom: state.text, derived: emptyFields, edits: {} } : {}) });",
        ], file: "lookupState.ts")
    }

    /// The Parsed Fields' keyboards, the app's on iOS: Document no. takes the number as the volume prints it, letters and
    /// dashes too (`1190b`, `GT–6`), on the numbers-and-punctuation keyboard since FRUS-Explorer#2035, which the browser
    /// app gives the full keyboard, HTML having no keyboard that opens on numbers and punctuation; Page alone keeps the
    /// number pad, which the browser app asks for as `inputMode="numeric"`; and no other field names a keyboard. S32a's
    /// pin move gave the Document field the full keyboard (#1977's hand-over); PLAN's S35a holds both fields to the app's.
    /// And Volume and Part capitalize what is typed, `autoCapitalize="characters"` in the browser app, as PLAN's S35b
    /// holds them: the two fields of the app's that do, every other one capitalizing nothing.
    @Test func theFieldsKeyboardsAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let view = try sources.app(Self.view)
        NoteViewParityTests.expect(view, holds: [
            "text: $fields.document) .focused($focusedField, equals: .document) #if os(iOS) .submitLabel(.search) #endif #if os(iOS) .keyboardType(.numbersAndPunctuation) .textInputAutocapitalization(.never) #endif",
            "text: $fields.page) .focused($focusedField, equals: .page) #if os(iOS) .submitLabel(.search) #endif #if os(iOS) .keyboardType(.numberPad) #endif",
        ], file: Self.view)
        #expect(view.components(separatedBy: ".keyboardType(").count == 3, "the app's view names two keyboards")
        let screen = try sources.web("lookup/LookupScreen.tsx")
        NoteViewParityTests.expect(screen, holds: [
            "documentNumber: { label: copy.lookup.document, placeholder: copy.lookup.documentPlaceholder },",
            "pageNumber: { label: copy.lookup.page, placeholder: copy.lookup.pagePlaceholder, numeric: true },",
            "inputMode={fieldLabels[name].numeric ? 'numeric' : undefined}",
        ], file: "LookupScreen.tsx")
        #expect(screen.components(separatedBy: "numeric: true").count == 2, "LookupScreen.tsx gives one field the number pad")
        NoteViewParityTests.expect(view, holds: [
            "text: $fields.volume) .focused($focusedField, equals: .volume) #if os(iOS) .submitLabel(.search) #endif #if os(iOS) .textInputAutocapitalization(.characters) #endif",
            "text: $fields.part) .focused($focusedField, equals: .part) #if os(iOS) .submitLabel(.search) #endif #if os(iOS) .textInputAutocapitalization(.characters) #endif",
        ], file: Self.view)
        #expect(view.components(separatedBy: ".textInputAutocapitalization(.characters)").count == 3, "the app's view capitalizes two fields")
        NoteViewParityTests.expect(screen, holds: [
            "volumeNumber: { label: copy.lookup.volume, placeholder: copy.lookup.volumePlaceholder, capitals: true },",
            "partNumber: { label: copy.lookup.part, placeholder: copy.lookup.partPlaceholder, capitals: true },",
            "autoCapitalize={fieldLabels[name].capitals ? 'characters' : 'off'}",
        ], file: "LookupScreen.tsx")
        #expect(screen.components(separatedBy: "capitals: true").count == 3, "LookupScreen.tsx capitalizes two fields")
    }

    /// A file of the kit's, from the submodule.
    static func kit(_ path: String) -> URL {
        RepositoryFiles.root.appendingPathComponent("upstream/FRUS-Explorer/FRUSCoreKit").appendingPathComponent(path)
    }
}
