// What the server and the browser app mirror of the app's working corpora made from others (PLAN's S34a; the app's L66
// and L94, FRUS-Explorer#2100 and #2151), held to the app's source at the pin, line beside line, where the kit does not
// hold it. The kit makes each corpus (`WorkingCorpusDerivation`), and `CorpusDerivationTests` holds the server's answers
// to the kit's own. Mirrored here: the record the kit reads each corpus from (`WorkingCorpusSource.init(_:)`, with
// `CorporaAxis.displayName`), the volumes a part's description names (`volumeNames(ofKeys:in:)`), the save of what the
// kit captured (`WorkingCorpusCapture.save(in:indexedVolumeCount:name:)`), the question's message in the kit's words
// with this server where the app says this device; and in the browser, the actions the app's menus offer on the counts
// they need, which corpus a subtraction keeps, a volume's whole run chosen at once, and every word in the app's words.

import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct CorpusDerivationParityTests {
    static let actions = "Settings/WorkingCorpusActions.swift"
    static let browse = "Browser/CorpusBrowseView.swift"
    static let sheet = "Search/SaveWorkingCorpusSheet.swift"
    /// The selection bar's words, in the kit since Copy-6m (FRUS-Explorer#2202). The browser keeps them: it counts the
    /// selection as the reader makes it, with no request.
    static let selection = "kit:FRUSCoreKit/Search/ResultSelectionCopy.swift"
    static let resolver = "kit:FRUSCoreKit/Models/WorkingCorpusResolver.swift"
    static let server = "Sources/FRUSLightAPI/WorkingCorpora.swift"
    static let screen = "web:browse/CorporaScreen.tsx"
    static let derivation = "web:browse/CorpusDerivation.tsx"

    /// The server's reading of the records and its save, the app's lines beside its own.
    @Test func theServerReadsAndSavesAsTheAppDoes() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // Each corpus as the kit's rule reads it: its record's fields, and its name as the lists show it.
            (Self.actions, #"self.init(id: corpus.id, name: CorporaAxis.displayName(corpus), documentKeys: corpus.documentKeys, capturedAt: corpus.capturedAt, sourceQuery: corpus.sourceQuery, sourceDescription: corpus.sourceDescription, truncation: corpus.truncationAtCapture)"#,
             Self.server, #"WorkingCorpusSource(id: corpus.id, name: displayName(corpus), documentKeys: corpus.documentKeys, capturedAt: corpus.capturedAt, sourceQuery: corpus.sourceQuery, sourceDescription: corpus.sourceDescription, truncation: CorpusCaptureTruncation(wasTruncated: corpus.wasTruncatedAtCapture, totalMatchCount: corpus.totalMatchCountAtCapture))"#),
            (Self.browse, #"corpus.name.isEmpty ? String(localized: "browser.corpora.untitled", defaultValue: "Untitled Corpus") : corpus.name"#,
             Self.server, #"corpus.name.isEmpty ? appWords("browser.corpora.untitled", "Untitled Corpus") : corpus.name"#),
            // L94 (D9): a part's volumes named as a reader cites them, each the catalogue holds once.
            (Self.actions, #"for key in keys { guard let volumeId = key.split(separator: "/", maxSplits: 1).first.map(String.init), names[volumeId] == nil, let entry = manifest.entry(forVolumeId: volumeId) else { continue } names[volumeId] = volumeName(entry) }"#,
             Self.server, #"for key in keys { guard let volumeId = key.split(separator: "/", maxSplits: 1).first.map(String.init), names[volumeId] == nil, let entry = resources.volume(volumeId) else { continue } names[volumeId] = WorkingCorpusDerivation.volumeName(entry) }"#),
            (Self.actions, #"derive(WorkingCorpusDerivation.part( of: WorkingCorpusSource(corpus), chosenKeys: chosen, kept: kept, stamp: stamp, volumeNames: WorkingCorpusDerivation.volumeNames(ofKeys: chosen, in: appState.manifestStore)))"#,
             Self.server, #"return WorkingCorpusDerivation.part(of: sources[0], chosenKeys: Set(chosen), kept: kept, stamp: stamp, volumeNames: volumeNames(ofKeys: chosen, resources: resources),"#),
            // Which corpus a subtraction keeps: the first of the pair asked for, as the question's two choices pass it.
            (Self.actions, #"derive(WorkingCorpusDerivation.subtract(WorkingCorpusSource(second), from: WorkingCorpusSource(first), stamp: stamp))"#,
             Self.server, #"return WorkingCorpusDerivation.subtract(sources[1], from: sources[0], stamp: stamp, locale: locale, timeZone: timeZone)"#),
            (Self.actions, #"private var stamp: String { WorkingCorpusCapture.stamp(for: Date()) }"#,
             Self.server, #"let stamp = WorkingCorpusCapture.stamp(for: time, locale: SearchItem.locale, timeZone: timeZone)"#),
            // The save: the name typed, or the capture's own where the field was left empty; no query; the two truncation
            // fields as the capture records them.
            (Self.sheet, #"let trimmed = chosenName?.trimmingCharacters(in: .whitespacesAndNewlines) ?? """#,
             Self.server, #"let typed = try CollectionRoutes.checked(body.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "", "name")"#),
            (Self.sheet, #"name: trimmed.isEmpty ? name : trimmed, documentKeys: documentKeys,"#,
             Self.server, #"name: typed.isEmpty ? capture.name : typed, documentKeys: capture.documentKeys,"#),
            (Self.sheet, #"sourceQuery: nil, sourceDescription: sourceDescription, indexedVolumeCountAtCapture: indexedVolumeCount, wasTruncatedAtCapture: recordedWasTruncated, totalMatchCountAtCapture: recordedTotalMatchCount)"#,
             Self.server, #"sourceQuery: nil, sourceDescription: capture.sourceDescription, indexedVolumeCountAtCapture: served?.indexedVolumeIds.count ?? 0, wasTruncatedAtCapture: capture.recordedWasTruncated, totalMatchCountAtCapture: capture.recordedTotalMatchCount,"#),
            // The question's message: the kit's statement over what is indexed, by the resolver a corpus searches by.
            (Self.sheet, #"Text(verbatim: request.capture.statement(coverage: coverage(of: request.capture), notes: request.notes))"#,
             Self.server, #"return capture.statement(coverage: coverage, notes: notes, locale: SearchItem.locale)"#),
            (Self.sheet, #"WorkingCorpusResolver(indexedVolumeIds: appState.indexedVolumeIds).resolve(documentKeys: capture.documentKeys)"#,
             Self.server, #"let coverage = WorkingCorpusResolver(indexedVolumeIds: served?.indexedVolumeIds ?? []).resolve(documentKeys: capture.documentKeys)"#),
            (Self.sheet, #"outcome = WorkingCorpusCapture.outcome(savedName: corpus.name)"#,
             Self.derivation, #"onSaved(words.saved(corpus.name));"#),
        ])
        // The kit's coverage says "on this device"; the server's question says "on this server", the one change it makes.
        let kit = try ArchivalAndSeriesMirrorParityTests.source(Self.resolver)
        #expect(kit.contains(#"defaultValue: "%2$@ of %1$@ documents indexed on this device")"#))
        let server = try ArchivalAndSeriesMirrorParityTests.source(Self.server)
        #expect(server.contains(#".replacingOccurrences(of: " indexed on this device", with: " indexed on this server")"#))
    }

    /// The browser's actions on the counts the app's menus need, its questions, and its choosing.
    @Test func theBrowserOffersTheAppsActions() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.actions, #"Label(WorkingCorpusActionCopy.combine, systemImage: "square.on.square") Text(WorkingCorpusActionCopy.combineHelp) } .disabled(chosen.count < 2)"#,
             Self.screen, #"label: copy.corpora.combine, hint: copy.corpora.combineHelp, disabled: chosen.length < 2,"#),
            (Self.actions, #"Label(WorkingCorpusActionCopy.inCommon, systemImage: "square.on.square.intersection.dashed") Text(WorkingCorpusActionCopy.inCommonHelp) } .disabled(chosen.count < 2)"#,
             Self.screen, #"label: copy.corpora.inCommon, hint: copy.corpora.inCommonHelp, disabled: chosen.length < 2,"#),
            (Self.actions, #"Label(WorkingCorpusActionCopy.subtract, systemImage: "minus.square") Text(WorkingCorpusActionCopy.subtractHelp) } .disabled(chosen.count != 2)"#,
             Self.screen, #"label: copy.corpora.subtract, hint: copy.corpora.subtractHelp, disabled: chosen.length !== 2,"#),
            // The corpora chosen, in the list's order.
            (Self.browse, #"corpora.filter { selection.contains($0.id) }"#,
             Self.screen, #"const chosen = (items ?? []).filter((corpus) => choosing.chosen.has(corpus.id));"#),
            // The bar counts what its screen has chosen: on the list, the corpora chosen that it still shows; on a corpus's
            // screen, its documents chosen.
            (Self.actions, #"Text(ResultSelectionCopy.selected(count))"#,
             Self.derivation, #"{words.selected(count)}"#),
            (Self.browse, #"WorkingCorpusSelectionBar(count: chosen.count, done: endSelecting) {"#,
             Self.screen, #"<SelectionBar choosing={choosing} count={chosen.length} entries={entries} />"#),
            (Self.browse, #"WorkingCorpusSelectionBar(count: chosen.count, done: endSelecting) {"#,
             Self.screen, #"{choosing.selecting && <SelectionBar choosing={choosing} count={choosing.chosen.size} entries={entries} />}"#),
            (Self.actions, #"Button(WorkingCorpusActionCopy.subtractChoice(keeping: CorporaAxis.displayName(first), removing: CorporaAxis.displayName(second))) {"#,
             Self.derivation, #"<button ref={keepFirst} type="button" onClick={() => keep(first, second)}> {words.subtractChoice(corpusName(first), corpusName(second))}"#),
            (Self.actions, #"Button(WorkingCorpusActionCopy.subtractChoice(keeping: CorporaAxis.displayName(second), removing: CorporaAxis.displayName(first))) {"#,
             Self.derivation, #"<button type="button" onClick={() => keep(second, first)}> {words.subtractChoice(corpusName(second), corpusName(first))}"#),
            // Choosing ends as a new corpus is asked for, before its question.
            (Self.actions, #"private func derive(_ derivation: WorkingCorpusDerivation.Outcome) { request = nil onFinished()"#,
             Self.derivation, #"choosing.end(); try { const derivation = await previewDerivation(client, request);"#),
            (Self.actions, #"default: outcome = derivation.refusal()"#,
             Self.derivation, #"if (derivation.refusal !== undefined) setOutcome(derivation.refusal);"#),
            (Self.sheet, #"Binding(get: { typedNames[request.id] ?? request.capture.name },"#,
             Self.derivation, #"const [name, setName] = useState(asking.derivation.name ?? '');"#),
            // A field left empty saves the name the question showed, the capture's own.
            (Self.sheet, #"name: trimmed.isEmpty ? name : trimmed,"#,
             Self.derivation, #"const corpus = await saveDerivedCorpus(client, asking.request, name.trim() === '' ? (asking.derivation.name ?? '') : name);"#),
            // A corpus's screen: the two saves, and a volume's whole run chosen at once.
            (Self.browse, #"request = WorkingCorpusListRequest(action: .part(corpus, chosen: chosen, kept: .chosen)) } label: { Label(WorkingCorpusActionCopy.saveChosen, systemImage: "checkmark.circle") } .disabled(chosen.isEmpty)"#,
             Self.screen, #"label: copy.corpora.saveChosen, disabled: chosenKeys.length === 0,"#),
            (Self.browse, #".disabled(chosen.isEmpty || chosen.isSuperset(of: corpus.documentKeys))"#,
             Self.screen, #"disabled: chosenKeys.length === 0 || chosenKeys.length === (corpus?.documentCount ?? keys.length),"#),
            (Self.browse, #"let allChosen = chosen.isSuperset(of: keys) return Button { if allChosen { chosen.subtract(keys) } else { chosen.formUnion(keys) } } label: { Text(allChosen ? WorkingCorpusActionCopy.unchooseVolume : WorkingCorpusActionCopy.chooseVolume) }"#,
             Self.screen, #"{allChosen ? copy.corpora.unchooseVolume : copy.corpora.chooseVolume}"#),
            (Self.browse, #"if appState.indexedVolumeIds.contains(ref.volumeId) { Text(DocumentDisplayTitle.text(headers[ref.key], documentId: ref.documentId))"#,
             Self.screen, #"{section.indexed ? ( <span className="choice-text"> <span>{document.displayTitle ?? document.documentId}</span>"#),
            (Self.browse, #"Text("\(ref.volumeId) · \(ref.documentId)")"#,
             Self.screen, #"<span className="choice-text not-indexed"> {document.volumeId} · {document.documentId} </span>"#),
            // The corpus's word cloud, offered while some of it is indexed.
            (Self.browse, #"isEnabled: WorkingCorpusCloudChoice(corpus, indexedVolumeIds: appState.indexedVolumeIds).isEnabled,"#,
             Self.screen, #"const cloudable = (corpus?.coverage?.indexedCount ?? 0) > 0;"#),
            (Self.browse, #"appState.openWordCloud(.workingCorpus(id: corpusId), from: sceneID)"#,
             Self.screen, #"<Link to="/cloud" search={{ scope: `workingcorpus:${corpus.id}` }} title={copy.corpora.wordCloudHelp}>"#),
        ])
    }

    /// Each word the browser takes from the app, where the app's source writes it under its key, and in copy.ts's
    /// corpora block; the Word Cloud's help says this server where the app's says this device.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let corpora = try NoteViewParityTests.block("corpora", of: copy)
        let (a, b, s, r) = (Self.actions, Self.browse, Self.sheet, Self.selection)
        let words: [(file: String, key: String, value: String, web: String)] = [
            (r, "search.selection.toggle", "Select", "select"),
            (r, "search.selection.done", "Done", "selectionDone"),
            (r, "search.selection.actions", "Actions", "actions"),
            (a, "corpora.action.combine", "Combine…", "combine"),
            (a, "corpora.action.combine.help", "A new corpus of every document the chosen corpora hold, each once", "combineHelp"),
            (a, "corpora.action.inCommon", "Documents in Common…", "inCommon"),
            (a, "corpora.action.inCommon.help", "A new corpus of the documents every chosen corpus holds", "inCommonHelp"),
            (a, "corpora.action.subtract", "Subtract…", "subtract"),
            (a, "corpora.action.subtract.help", "Choose two: a new corpus of one’s documents that the other does not hold.", "subtractHelp"),
            (a, "corpora.subtract.title", "Subtract Which?", "subtractTitle"),
            (a, "corpora.subtract.message", "The new corpus holds the documents of the first that the second does not hold. Both seeds stay as they are.", "subtractMessage"),
            (a, "corpora.part.saveChosen", "Save the Chosen as a Corpus…", "saveChosen"),
            (a, "corpora.part.saveRest", "Save the Rest as a Corpus…", "saveRest"),
            (a, "corpora.part.chooseVolume", "Choose All", "chooseVolume"),
            (a, "corpora.part.unchooseVolume", "Choose None", "unchooseVolume"),
            (s, "workingCorpus.capture.confirm.title", "Save as Working Corpus?", "deriveTitle"),
            (s, "workingCorpus.capture.confirm.name", "Name", "deriveName"),
            (b, "corpora.wordCloud", "Word Cloud", "wordCloud"),
        ]
        var read: [String: String] = [:]
        for word in words {
            let app = try read[word.file] ?? ArchivalAndSeriesMirrorParityTests.source(word.file)
            read[word.file] = app
            #expect(NoteViewParityTests.writes(app, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(corpora.contains("\(word.web): '\(word.value)'"), "copy.ts's corpora block has \(word.web): \(word.value)")
        }
        let actions = try ArchivalAndSeriesMirrorParityTests.source(a)
        let browse = try ArchivalAndSeriesMirrorParityTests.source(b)
        let selection = try ArchivalAndSeriesMirrorParityTests.source(r)
        let kit = try ArchivalAndSeriesMirrorParityTests.source(Self.resolver)
        #expect(NoteViewParityTests.writes(selection, "search.selection.count %@", "%@ selected")
                && corpora.contains("selected: (count: number) => `${count.toLocaleString('en-US')} selected`"))
        #expect(actions.contains(#"String(localized: "corpora.subtract.choice %@ %@", defaultValue: "“%1$@” without “%2$@”")"#)
                && corpora.contains("subtractChoice: (kept: string, removed: string) => `“${kept}” without “${removed}”`"))
        #expect(kit.contains(#"String(localized: "workingCorpus.capture.saved %@", defaultValue: "Saved as the working corpus “%@”")"#)
                && corpora.contains("saved: (name: string) => `Saved as the working corpus “${name}”`"))
        #expect(NoteViewParityTests.writes(kit, "workingCorpus.capture.failed", "The working corpus could not be saved.")
                && corpora.contains("saveFailed: 'The working corpus could not be saved.'"))
        #expect(browse.contains(#"String(localized: "corpora.wordCloud.help", defaultValue: "Open a word cloud of this corpus’s documents indexed on this device")"#)
                && corpora.contains("wordCloudHelp: 'Open a word cloud of this corpus’s documents indexed on this server'"))
        // The list's footer takes the app's second sentence after the web's own first.
        #expect(browse.contains("Select corpora to build a new one from your existing captures; each seed corpus stays as it was.")
                && corpora.contains("Select corpora to build a new one from your existing captures; each seed corpus stays as it was.'"))
    }
}
