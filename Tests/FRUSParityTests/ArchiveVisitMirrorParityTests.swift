// What the server and the browser app mirror of the app's Archives Visits (PLAN's S30c), held to the app's source at the
// pin, line beside line. The derivation, its overlay and every write are the kit's (`ArchiveVisitDerivation`,
// `ArchiveVisitPlanWrites`), computed on the server and held to the kit by `ArchiveVisitParityTests`; what is mirrored is the
// app's view and its appliers: the Targets list's sections, their order, note and links, a row's lines, its two lists,
// eight of each until every one is asked for, the stored targets, their captions and their questions, the seeds' facts and
// switches, the four filters and their reset, the empty states, the menus, the list's order and line, the writes' one field
// each, and every word, the server's and copy.ts's, under the app's key, the kit's own among them (`ArchiveVisitCopy`), whose
// rules the browser writes again. Where the app speaks of a device, its sync or its index, the web speaks of this server, and
// both texts are held. A pin move that changes one fails here until the web follows it.

import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct ArchiveVisitMirrorParityTests {
    static let editor = "TripPacket/ArchiveVisitEditorView.swift"
    static let list = "TripPacket/ArchiveVisitListView.swift"
    static let appliers = "TripPacket/ArchiveVisitDerivation+App.swift"
    static let model = "Models/ArchiveVisitPlan.swift"
    static let sidebar = "Research/ResearchView.swift"
    static let exporter = "kit:FRUSCoreKit/TripPacket/TripPacketExporter.swift"
    /// The kit's sentences that follow a plan's state: its coverage, its lists' buttons, a stored target's name and question.
    static let words = "kit:FRUSCoreKit/TripPacket/ArchiveVisitCopy.swift"
    static let server = "Sources/FRUSLightAPI/ArchiveVisits.swift"
    static let rules = "web:visits/visitRules.ts"
    static let screen = "web:visits/VisitEditorScreen.tsx"
    static let listScreen = "web:visits/VisitsScreen.tsx"

    @Test func theSectionsAndTheirRowsAreTheViews() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // The sections, each repository, "Still at the Department of State", then "Confirm before you travel", by the kit's
            // rule the summary counts by.
            (Self.editor, #"ArchiveVisitCounts.sectionHeadings(of: derived.model.targets)"#,
             Self.server, #"sections = ArchiveVisitCounts.sectionHeadings(of: model.targets).map { heading in"#),
            (Self.editor, #"let members = visible.filter { sectionKey(for: $0) == heading }"#,
             Self.server, #"let members = model.targets.filter { ArchiveVisitCounts.sectionHeading(for: $0) == heading }"#),
            // Within a repository: tier groups in order, Unprioritized last, label-sorted within a group.
            (Self.editor, #"let l = derived.overlay.tierOrderIndex(for: $0.key) let r = derived.overlay.tierOrderIndex(for: $1.key) if l != r { return l < r } return $0.label < $1.label"#,
             Self.server, #"let l = overlay.tierOrderIndex(for: $0.key) let r = overlay.tierOrderIndex(for: $1.key) if l != r { return l < r } return $0.label < $1.label"#),
            // A section's header: its verified links, found by its exact name.
            (Self.editor, #"let row = RepositoryFactTable.current.row(forHeading: heading)"#,
             Self.server, #"let links = RepositoryFactTable.current.row(forHeading: heading)?.links.filter(\.isPrintable) ?? []"#),
            (Self.editor, #"ForEach(row.links.filter(\.isPrintable), id: \.url) { link in"#,
             Self.screen, #"{section.links.map((link) => ("#),
            // What the Department of State's group says of its records, once, under its heading.
            (Self.editor, #"if heading == ArchiveVisitCounts.stateDepartmentSectionHeading {"#,
             Self.server, #"note: heading == ArchiveVisitCounts.stateDepartmentSectionHeading ? ArchiveVisitCounts.stateDepartmentSectionNote : nil,"#),
            (Self.editor, #"Text(ArchiveVisitCounts.stateDepartmentSectionNote)"#, Self.screen, #"{section.note && <p className="note">{section.note}</p>}"#),
            // A target's row: its records line, its claims, its substitute, its access lines, its lots, its note, its exclusion.
            (Self.editor, #"if let line = target.recordsLine {"#, Self.server, #"recordsLine: target.recordsLine"#),
            (Self.editor, #"if target.drawnFrom.contains(where: { hasSubstitute($0, derived: derived) }) {"#,
             Self.server, #"substitute: target.drawnFrom.contains { hasSubstitute($0, in: model) },"#),
            (Self.editor, #"derived.model.substitutes.matchesByDocument[document.id] != nil"#,
             Self.server, #"model.substitutes.matchesByDocument[document.id] != nil"#),
            // The ⇄ is for the eye: VoiceOver reads the line without it, and a screen reader passes over it.
            (Self.editor, #".accessibilityLabel(ArchiveVisitCopy.spoken(line))"#, Self.screen, #"<span aria-hidden="true">⇄ </span>"#),
            (Self.editor, #"let n = target.footnoteCount"#,
             Self.rules, #"if (target.pointedAtCount > 0) parts.push(copy.visits.pointedAtCount(target.footnoteCount));"#),
            (Self.editor, #"let line = parts.joined(separator: " · ") return line.prefix(1).localizedUppercase + line.dropFirst()"#,
             Self.rules, #"const line = parts.join(' · '); return line.slice(0, 1).toUpperCase() + line.slice(1);"#),
            (Self.editor, #"ForEach(TripPacketExporter.restrictionLines(target.restriction), id: \.self) {"#,
             Self.server, #"accessLines: TripPacketExporter.restrictionLines(target.restriction)"#),
            (Self.editor, #"Text(String(format: String(localized: "archiveVisit.target.lot %@ %@", defaultValue: "Lot %1$@ — %2$@"), lot.lotAsPrinted, CountCopy.documents(lot.documentCount)))"#,
             Self.server, #"title: String(format: "Lot %1$@ — %2$@", lot.lotAsPrinted, CountCopy.documents(lot.documentCount, locale: locale))"#),
            (Self.editor, #"ForEach(TripPacketExporter.restrictionLines(lot.restriction), id: \.self) {"#,
             Self.server, #"accessLines: TripPacketExporter.restrictionLines(lot.restriction)"#),
            (Self.editor, #"if let note = derived.overlay.notes[target.key] {"#, Self.server, #"note: overlay.notes[target.key])"#),
            (Self.editor, #"let excluded = derived.overlay.excludedKeys.contains(target.key)"#,
             Self.server, #"excluded: overlay.excludedKeys.contains(target.key)"#),
            (Self.editor, #".strikethrough(excluded)"#, "web:styles/app.css", #".visit-target.excluded .visit-target-label { color: var(--text-secondary); text-decoration: line-through; }"#),
            (Self.editor, #"Text(derived.overlay.tier(for: key) .map { derived.overlay.displayName(for: $0) } ?? String(localized: "archiveVisit.target.setTier", defaultValue: "Set tier"))"#,
             Self.screen, #"label={tier ?? copy.visits.setTier}"#),
            (Self.editor, #"Text(derived.overlay.tier(for: key) .map { derived.overlay.displayName(for: $0) }"#,
             Self.server, #"tierId: overlay.tier(for: target.key)?.id.uuidString, excluded:"#),
            // The seedings, each claim's list opening on the packet's eight, which the plan's answer carries, until every one is
            // asked for, by the list; a document with a digitized copy says so; the footnote's line the packet's.
            (Self.editor, #"let limit = TripPacketExporter.seedingRowLimit"#, Self.server, #"let limit = TripPacketExporter.seedingRowLimit"#),
            (Self.exporter, #"public static let seedingRowLimit = 8"#, Self.rules, #"export const seedingRowLimit = 8;"#),
            (Self.editor, #"guard all.count > limit, !whole.contains(Self.key(kind, target)) else { return (all[...], false) } return (all.prefix(limit), true)"#,
             Self.rules, #"if (count <= seedingRowLimit) return { entries: first, hasMore: false }; return every ? { entries: every, hasMore: false } : { entries: first, hasMore: true };"#),
            (Self.editor, #"private static func key(_ kind: Kind, _ target: String) -> String { "\(kind.rawValue)|\(target)" }"#,
             Self.rules, #"return `${kind}|${target}`;"#),
            (Self.editor, #"mutating func showAll(_ kind: Kind, target: String) { whole.insert(Self.key(kind, target)) }"#,
             Self.screen, #"whole.add(seedingList(kind, target.key));"#),
            (Self.editor, #"let list = seedingLists.shown(of: target.drawnFrom, .documents, target: target.key) ForEach(list.entries, id: \.id) { doc in"#,
             Self.screen, #"const documents = shownSeedings(target.drawnFrom, target.drawnFromCount, everyDocument ? lists.data?.drawnFrom : undefined);"#),
            (Self.editor, #"let list = seedingLists.shown(of: target.pointedAt, .citations, target: target.key)"#,
             Self.screen, #"const citations = shownSeedings(target.pointedAt, target.pointedAtCount, everyCitation ? lists.data?.pointedAt : undefined);"#),
            (Self.editor, #"if list.hasMore { showAllButton(ArchiveVisitCopy.showAllDocuments(target.drawnFrom.count), .documents, target: target.key) }"#,
             Self.screen, #"{documents.hasMore && ( <HeldButton type="button" className="link-button small" off={asking} onClick={() => void showAll('documents')}> {copy.visits.showAllDocuments(target.drawnFromCount)}"#),
            (Self.editor, #"if list.hasMore { showAllButton(ArchiveVisitCopy.showAllCitations(target.pointedAt.count), .citations, target: target.key) }"#,
             Self.screen, #"{citations.hasMore && ( <HeldButton type="button" className="link-button small" off={asking} onClick={() => void showAll('citations')}> {copy.visits.showAllCitations(target.pointedAtCount)}"#),
            (Self.editor, #"if hasSubstitute(doc, derived: derived) { Text(ArchiveVisitCopy.digitized)"#,
             Self.screen, #"{document.digitized && <SubstituteLine line={copy.visits.digitized} />}"#),
            (Self.editor, #"if hasSubstitute(doc, derived: derived) {"#, Self.server, #"digitized: hasSubstitute($0, in: model))"#),
            (Self.editor, #"Text(CountCopy.phrase(target.drawnFrom.count,"#, Self.screen, #"<h3>{copy.visits.drawnFromHeader(target.drawnFromCount)}</h3>"#),
            (Self.editor, #"Text(CountCopy.phrase(target.footnoteCount,"#, Self.screen, #"<h3>{copy.visits.pointedAtHeader(target.footnoteCount)}</h3>"#),
            (Self.editor, #"Text(AttributedString(markdownBody: doc.citation)).font(.caption)"#, Self.screen, #"<Citation text={document.citation} />"#),
            (Self.editor, #"Text(quotedExcerpt(doc.sourceNote))"#, Self.screen, #"{copy.visits.quoted(document.sourceNote)}"#),
            (Self.editor, #"Text(AttributedString(markdownBody: TripPacketExporter.footnoteLine(for: seeding)))"#,
             Self.server, #"line: TripPacketExporter.footnoteLine(for: $0)"#),
            (Self.editor, #"if seeding.inherited {"#, Self.screen, #"{seeding.inherited && <p className="meta small">{copy.visits.inherited}</p>}"#),
            // The stored targets: the orphans, then the rows another is shown over, by their keys, each named by its key, with
            // its caption, whose comma goes inside the quotation marks, and its own question before it goes.
            (Self.editor, #"let superseded = derived.overlay.superseded.keys.sorted()"#, Self.server, #"for key in overlay.superseded.keys.sorted() {"#),
            (Self.editor, #"ForEach(derived.overlay.orphanKeys, id: \.self) { key in"#, Self.server, #"stored = overlay.orphanKeys.map { key in"#),
            (Self.editor, #"Text(ArchiveVisitCopy.storedTargetName(forKey: key))"#,
             Self.server, #"VisitPlanDetail.StoredTarget(key: key, label: ArchiveVisitCopy.storedTargetName(forKey: key), kind: "orphan","#),
            (Self.editor, #"derived?.model.targets.first { $0.key == key }?.label ?? ArchiveVisitCopy.storedTargetName(forKey: key)"#,
             Self.server, #"partOf: model.targets.first { $0.key == entry.targetKey }?.label ?? ArchiveVisitCopy.storedTargetName(forKey: entry.targetKey),"#),
            (Self.editor, #"Text(SemanticMapPlateScope.insideQuotes(String( format: String(localized: "archiveVisit.superseded.caption %@","#,
             Self.screen, #"insideQuotes(whose(copy.visits.supersededCaption(partOf), copy.spaces.teams.supersededCaption(partOf)))"#),
            (Self.editor, #"if entry.excluded {"#, Self.server, #"excludedWhenOwn: entry.excluded))"#),
            (Self.editor, #"ArchiveVisitCopy.removeStoredMessage(nowPartOf: derived?.overlay.superseded[key].map { targetName(forKey: $0.targetKey) })"#,
             Self.screen, #"partOf: stored.kind === 'superseded' ? (stored.partOf ?? stored.label) : null })"#),
            (Self.editor, #"} message: { Text(removeStoredMessage(forKey: key)) }"#, Self.screen, #"message={removeStoredMessage(dialog.partOf)}"#),
            (Self.words, #"public static func removeStoredMessage(nowPartOf name: String?) -> String { guard let name else {"#,
             Self.rules, #"return nowPartOf == null ? copy.visits.removeStoredMessage : copy.visits.removeSupersededMessage(nowPartOf);"#),
            (Self.editor, #"if let note = derived.overlay.notes[key] {"#, Self.server, #"note: overlay.notes[key], partOf: nil, excludedWhenOwn: false)"#),
            // The summary, and the coverage, a warning where this server lacks some of the documents, by the kit's three guards.
            (Self.editor, #"if let derived, !(plan.documents ?? []).isEmpty {"#,
             Self.server, #"if !plan.documents.isEmpty { summary = ArchiveVisitCounts.editorSummary(of: model) }"#),
            (Self.editor, #"Text(ArchiveVisitCounts.editorSummary(of: derived.model))"#, Self.screen, #"{plan.summary && <p className="meta">{plan.summary}</p>}"#),
            (Self.editor, #"if let coverage = ArchiveVisitCopy.coverage(indexed: derived.indexedDocumentCount, of: derived.seededDocumentCount) {"#,
             Self.screen, #"const coverage = planCoverage(plan.indexedDocumentCount, plan.documentCount);"#),
            (Self.editor, #"Text(coverage) .font(.caption) .foregroundStyle(FRUSTheme.warningText)"#,
             Self.screen, #"{coverage !== null && <p className="count warning">{coverage}</p>}"#),
            (Self.words, #"guard indexed < seeded else { return nil } guard indexed > 0 else {"#,
             Self.rules, #"if (indexed >= seeded) return null; if (indexed === 0) return copy.visits.coverageNone(seeded);"#),
            (Self.words, #"return "\(read) \(missing)""#,
             Self.rules, #"return `${copy.visits.coverageSome(indexed, seeded)} ${copy.visits.coverageMissing(seeded - indexed)}`;"#),
        ])
    }

    @Test func theFiltersAndTheEmptyStatesAreTheViews() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.editor, #"if let repositoryFilter, sectionKey(for: target) != repositoryFilter { return false }"#,
             Self.rules, #"if (filters.repository !== null && heading !== filters.repository) return false;"#),
            (Self.editor, #"if derived.overlay.tier(for: target.key) != nil { return false }"#, Self.rules, #"if (target.tierId != null) return false;"#),
            (Self.editor, #"if derived.overlay.tierAssignments[target.key] != id { return false }"#,
             Self.rules, #"if (target.tierId !== filters.tier.id) return false;"#),
            (Self.editor, #"case .drawnFrom: if target.drawnFrom.isEmpty { return false }"#, Self.rules, #"if (target.drawnFromCount === 0) return false;"#),
            (Self.editor, #"case .pointedAt: if target.pointedAt.isEmpty { return false }"#, Self.rules, #"if (target.pointedAtCount === 0) return false;"#),
            (Self.editor, #"if includedOnly, derived.overlay.excludedKeys.contains(target.key) { return false }"#,
             Self.rules, #"if (filters.includedOnly && target.excluded) return false;"#),
            (Self.editor, #"let sections = facilityHeadings(derived).filter { heading in visible.contains { sectionKey(for: $0) == heading } }"#,
             Self.rules, #".filter((section) => section.targets.length > 0);"#),
            (Self.editor, #"repositoryFilter != nil || tierFilter != .all || claimFilter != .all || includedOnly"#,
             Self.rules, #"filters.repository !== null || filters.tier.kind !== 'all' || filters.claim !== 'all' || filters.includedOnly"#),
            (Self.editor, #"repositoryFilter = nil tierFilter = .all claimFilter = .all includedOnly = false"#,
             Self.rules, #"export const noFilters: TargetFilters = { repository: null, tier: { kind: 'all' }, claim: 'all', includedOnly: false };"#),
            // The stale filters' reset after each answer.
            (Self.editor, #"!derived.overlay.tiers.contains(where: { $0.id == id }) {"#,
             Self.rules, #"if (!plan.tiers.some((tier) => tier.id === id)) fresh = { ...fresh, tier: { kind: 'all' } };"#),
            (Self.editor, #"if let repositoryFilter, !facilityHeadings(derived).contains(repositoryFilter) {"#,
             Self.rules, #"if (fresh.repository !== null && !plan.sections.some((section) => section.heading === fresh.repository)) {"#),
            // The tier filter's choices: All, each tier, Unprioritized last.
            (Self.editor, #"ForEach(derived.overlay.tiers) { tier in Text(derived.overlay.displayName(for: tier)) .tag(TierFilter.tier(tier.id)) }"#,
             Self.screen, #"{plan.tiers.map((tier) => ( <option key={tier.id} value={`tier:${tier.id}`}>"#),
            // The empty states, in the view's order.
            (Self.editor, #"if (plan.documents ?? []).isEmpty { Section { noSeedsView }"#, Self.screen, #"if (plan.documents.length === 0) return <NoSeeds takesMore={edits !== null} />;"#),
            (Self.editor, #"} else if derived.model.targets.isEmpty {"#, Self.screen, #"{plan.sections.length === 0 ? ("#),
            (Self.editor, #"} else if visibleTargets(derived).isEmpty {"#, Self.screen, #") : sections.length === 0 ? ("#),
            (Self.editor, #"let anyOn = seeds.contains { $0.includeSource || $0.includeExternalRefs }"#,
             Self.rules, #"const anyOn = plan.documents.some((seed) => seed.includeSource || seed.includeExternalRefs);"#),
        ])
    }

    @Test func theMenusTheSeedsAndTheListAreTheViews() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            // A target's menu: Edit Note…, and Include or Exclude; a stored row's Remove Stored Target in its place.
            (Self.editor, #"setIncluded(excluded, forKey: key)"#, Self.screen, #"onSelect: () => edits.onIncluded(target.excluded),"#),
            (Self.editor, #"Button(String(localized: "archiveVisit.tier.unprioritized", defaultValue: "Unprioritized")) { setTier(nil, forKey: key) }"#,
             Self.screen, #"{ kind: 'item', label: copy.visits.unprioritized, onSelect: () => onTier(null) },"#),
            (Self.editor, #"if let project = plan.owningProject(among: projects) {"#, Self.screen, #"...(plan.project ? ["#),
            (Self.model, #"guard let id = projectIds.first else { return nil } return projects.first { $0.id == id }"#,
             Self.server, #"let project = plan.projectIds.first.flatMap { id in projects.first { $0.id == id } }"#),
            (Self.editor, #"toast = String(localized: "archiveVisit.duplicate.toast", defaultValue: "Duplicated as “\(copy.displayName)”")"#,
             Self.screen, #"tell(copy.visits.duplicated(copied.displayName));"#),
            (Self.editor, #"plan.replaceInquiryTopic(with: pending.question)"#,
             Self.screen, #"onReplace={() => editVisit(editor, plan.id, { inquiryText: dialog.question })}"#),
            (Self.editor, #"let name = ArchiveVisitPlanWrites.name(fromDraft: nameDraft) if name == nil { nameDraft = plan.name }"#,
             Self.screen, #"needless: (draft) => draft.trim() === '',"#),
            // The tiers' sheet: each tier's members, the stored targets it holds.
            (Self.editor, #"let members = (plan.targets ?? []).filter { $0.tierId == tier.id }.count"#,
             Self.server, #"members: plan.targets.filter { $0.tierId == tier.id }.count)"#),
            // The seeds, by volume and number: their facts through the builder's two queries, whether their volume is indexed
            // among them, and each row's name and its two halves, each a switch or the sentence that says it has none.
            (Self.editor, #"let relevant = (citations[key] ?? []).filter(\.isInPacketChannel)"#,
             Self.server, #"let relevant = (citations[key] ?? []).filter(\.isInPacketChannel)"#),
            (Self.editor, #"hasSourceNote: noteKeys.contains(key), referenceCount: relevant.count, // A volume being indexed again keeps what its last pass stored, which is read all the same. isIndexed: appState.indexedVolumeIds.contains(seed.volumeId) || noteKeys.contains(key) || !relevant.isEmpty)"#,
             Self.server, #"hasSourceNote: noteKeys.contains(key), referenceCount: relevant.count, isIndexed: served.indexedVolumeIds.contains(seed.volumeId) || noteKeys.contains(key) || !relevant.isEmpty)"#),
            (Self.editor, #"DocumentPlace.sorted(plan.documents ?? [], byKey: \.documentKey)"#,
             Self.server, #"DocumentPlace.sorted(plan.documents, byKey: \.documentKey).map { seed in"#),
            (Self.editor, #"Text(facts?.header ?? Self.documentLabel(forKey: seed.documentKey))"#, Self.screen, #"const title = seed.header ?? seed.label;"#),
            (Self.editor, #"guard let tuple = ArchiveVisitDerivation.documentTuple(fromKey: key) else { return key } return CitableDocumentNumber.rowLabel(printed: nil, documentId: tuple.documentId)"#,
             Self.server, #"guard let tuple = ArchiveVisitDerivation.documentTuple(fromKey: key) else { return key } return CitableDocumentNumber.rowLabel(printed: nil, documentId: tuple.documentId)"#),
            (Self.editor, #"if seed.includeSource == false && seed.includeExternalRefs == false {"#,
             Self.screen, #"{!seed.includeSource && !seed.includeExternalRefs && <p className="count warning">{copy.visits.nothing}</p>}"#),
            (Self.editor, #"if let unread = facts?.unread { rowCaption(unread) }"#, Self.screen, #"{seed.indexed === false && <p className="meta">{copy.visits.notIndexed}</p>}"#),
            (Self.editor, #"half(facts?.source ?? .offered(SeedFacts.sourceLabel), isOn: seedBinding(seed, \.includeSource))"#,
             Self.screen, #"<Half half={halves.source} checked={seed.includeSource} onSwitch={edits && ((on) => void edits.onSwitch(seed.key, { includeSource: on }))} />"#),
            (Self.editor, #"half(facts?.references ?? .offered(SeedFacts.referencesLabel), isOn: seedBinding(seed, \.includeExternalRefs))"#,
             Self.screen, #"<Half half={halves.references} checked={seed.includeExternalRefs} onSwitch={edits && ((on) => void edits.onSwitch(seed.key, { includeExternalRefs: on }))} />"#),
            (Self.editor, #"isIndexed && !hasSourceNote ? .nothing("#,
             Self.rules, #"source: read && seed.hasSourceNote === false ? { nothing: copy.visits.noSource } : { offered: copy.visits.source },"#),
            (Self.editor, #"guard isIndexed else { return .offered(Self.referencesLabel) } guard referenceCount > 0 else { return .nothing("#,
             Self.rules, #"!read || seed.referenceCount == null ? { offered: copy.visits.refs } : seed.referenceCount > 0 ? { offered: copy.visits.refsCounted(seed.referenceCount) } : { nothing: copy.visits.noRefs },"#),
            (Self.editor, #"case .offered(let label): Toggle(label, isOn: isOn)"#, Self.screen, #"if ('nothing' in half) return <p className="meta">{half.nothing}</p>;"#),
            // The list: most recently changed first, a row's line the kit's count or its documents', and its coverage.
            (Self.list, #"@Query(sort: \ArchiveVisitPlan.lastModified, order: .reverse)"#, Self.server, #"return x != y ? x > y : a.offset < b.offset"#),
            (Self.list, #"guard summaries[key] == nil, !(plan.documents ?? []).isEmpty,"#, Self.server, #"if let served, !plan.documents.isEmpty {"#),
            (Self.list, #"summaries[key] = ArchiveVisitCounts.listSummary(of: derived.model)"#,
             Self.server, #"summary = ArchiveVisitCounts.listSummary(of: try await derivation(of: plan, served: served, resources: resources).derived.model)"#),
            (Self.list, #"parts.append(CountCopy.documents((plan.documents ?? []).count))"#,
             Self.listScreen, #"const parts = [plan.summary ?? copy.visits.documents(plan.documentCount)];"#),
            (Self.list, #"return parts.joined(separator: " · ")"#, Self.listScreen, #"return parts.join(' · ');"#),
            (Self.list, #"if indexed < seeds.count {"#, Self.listScreen, #"{plan.indexedDocumentCount < plan.documentCount && ("#),
            (Self.list, #"opened = copy"#, Self.listScreen, #"void navigate({ to: '/visits/$planId', params: { planId: copied.id } });"#),
            (Self.list, #"let plan = ArchiveVisitPlan.make(name: "", activeProjectId: appState.activeProjectId, in: modelContext)"#,
             Self.server, #"var plan = ArchiveVisitPlanWrites.newPlan(name: body.name ?? "", projectId: project?.id, researchQuestion: project?.researchQuestion, id: UUID(), now: time)"#),
            (Self.model, #"let record = ArchiveVisitPlanWrites.newPlan(name: name, projectId: activeProject?.id, researchQuestion: activeProject?.researchQuestion)"#,
             Self.server, #"researchQuestion: project?.researchQuestion, id: UUID(), now: time)"#),
        ])
    }

    /// The app's appliers write the one field each rule changes, and the server's write the same fields.
    @Test func theWritesSetTheFieldsTheAppsAppliersSet() throws {
        try ArchivalAndSeriesMirrorParityTests.expect([
            (Self.appliers, #"if addition.turnsOnSource { seed.includeSource = update.record.includeSource }"#,
             Self.server, #"if addition.turnsOnSource { plan.documents[update.index].includeSource = update.record.includeSource }"#),
            (Self.appliers, #"if addition.turnsOnExternalRefs { seed.includeExternalRefs = update.record.includeExternalRefs }"#,
             Self.server, #"if addition.turnsOnExternalRefs { plan.documents[update.index].includeExternalRefs = update.record.includeExternalRefs }"#),
            (Self.appliers, #"row(written, among: rows, in: context).tierId = written.record.tierId"#,
             Self.server, #"case .stored(let row): plan.targets[row.index].tierId = row.record.tierId"#),
            (Self.appliers, #"row(written, among: rows, in: context).included = written.record.included"#,
             Self.server, #"case .stored(let row): plan.targets[row.index].included = row.record.included"#),
            (Self.appliers, #"row(written, among: rows, in: context).userNote = written.record.userNote"#,
             Self.server, #"case .stored(let row): plan.targets[row.index].userNote = row.record.userNote"#),
            (Self.appliers, #"rows[cleared.index].tierId = cleared.record.tierId"#,
             Self.server, #"for cleared in removal.clearedTargets { plan.targets[cleared.index].tierId = cleared.record.tierId }"#),
            (Self.appliers, #"if case .filled(let question) = reseed.topic { inquiryText = question }"#,
             Self.server, #"if case .filled(let question) = reseed.topic { plan.inquiryText = question }"#),
            (Self.appliers, #"func replaceInquiryTopic(with question: String) { inquiryText = question }"#,
             Self.server, #"if let topic = body.inquiryText { plan.inquiryText = TripPacketTopicSentence.written(topic) }"#),
            (Self.editor, #"plan.setNote(fromDraft: noteDraft, forKey: key, resolvedBy: derived?.overlay, in: modelContext)"#,
             Self.server, #"ArchiveVisitPlanWrites.settingNote(fromDraft: draft, forKey: body.key, resolvedBy: overlay,"#),
        ])
    }

    @Test func theWordsAndThePlaceAreTheApps() throws {
        let sources = NoteViewParityTests.Sources()
        let editor = try sources.app(Self.editor)
        let list = try sources.app(Self.list)
        let sidebar = try sources.app(Self.sidebar)
        let writes = try SearchSetParityTests.kit("FRUSCoreKit/TripPacket/ArchiveVisitPlanWrites.swift")
        let kit = try SearchSetParityTests.kit("FRUSCoreKit/TripPacket/ArchiveVisitCopy.swift")
        let counts = try SearchSetParityTests.kit("FRUSCoreKit/Models/CountCopy.swift")
        let copy = try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts")
        let block = try NoteViewParityTests.block("visits", of: copy)

        // Archives Visits in the iPhone's Research sidebar after Project Home and before the guide, its caption under it;
        // in the web's Research rows, pinned above the categories, and in Research's screens after History.
        let order = ["research.sidebar.projectHome", "research.sidebar.archiveVisits\"", "research.sidebar.guide.caption"]
            .compactMap { sidebar.range(of: $0)?.lowerBound }
        #expect(order.count == 3 && order == order.sorted())
        #expect(NoteViewParityTests.writes(sidebar, "research.sidebar.archiveVisits", "Archives Visits"))
        #expect(NoteViewParityTests.writes(sidebar, "research.sidebar.archiveVisits.caption", "Plans for consulting the records behind your documents"))
        #expect(block.contains("caption: 'Plans for consulting the records behind your documents',"))
        let page = try SearchSetParityTests.web("research/ResearchScreen.tsx")
        let pinned = ["<Link to=\"/visits\" className=\"research-category\">", "{category('allAnnotated',"].compactMap { page.range(of: $0)?.lowerBound }
        #expect(pinned.count == 2 && pinned == pinned.sorted())
        let nav = try SearchSetParityTests.web("research/ResearchNav.tsx")
        let screens = ["to=\"/research/history\"", "to=\"/visits\""].compactMap { nav.range(of: $0)?.lowerBound }
        #expect(screens.count == 2 && screens == screens.sorted())

        for (source, key, words, line) in [
            (list, "archiveVisit.list.title", "Archives Visits", "title: 'Archives Visits',"),
            (list, "archiveVisit.empty.title", "No Archives Visits", "emptyTitle: 'No Archives Visits',"),
            (list, "archiveVisit.new", "New Archives Visit", "new: 'New Archives Visit',"),
            (writes, "archiveVisit.untitled.name", "Untitled Archives Visit", "untitled: 'Untitled Archives Visit',"),
            (list, "archiveVisit.rename.title", "Rename Archives Visit", "renameTitle: 'Rename Archives Visit',"),
            (list, "archiveVisit.rename.placeholder", "Name", "renamePlaceholder: 'Name',"),
            (list, "common.rename", "Rename", "rename: 'Rename',"),
            (list, "common.duplicate", "Duplicate", "duplicate: 'Duplicate',"),
            (list, "common.delete", "Delete", "delete: 'Delete',"),
            (list, "common.cancel", "Cancel", "cancel: 'Cancel',"),
            (list, "common.save", "Save", "save: 'Save',"),
            (list, "archiveVisit.delete.title", "Delete this Archives Visit?", "deleteTitle: 'Delete this Archives Visit?',"),
            (list, "archiveVisit.list.modified %@", "Modified %@", "modified: (date: string) => `Modified ${date}`,"),
            (editor, "archiveVisit.editor.title", "Archives Visit", "editorTitle: 'Archives Visit',"),
            (editor, "archiveVisit.editor.name.a11y", "Archives Visit name", "nameA11y: 'Archives Visit name',"),
            (editor, "archiveVisit.editor.tab", "View", "tab: 'View',"),
            (editor, "archiveVisit.editor.tab.targets", "Targets", "tabTargets: 'Targets',"),
            (editor, "archiveVisit.editor.tab.documents", "Documents", "tabDocuments: 'Documents',"),
            (editor, "archiveVisit.editor.deriving", "Deriving research targets from the plan’s documents…",
             "deriving: 'Deriving research targets from the plan’s documents…',"),
            (editor, "archiveVisit.editor.about", "About research targets", "about: 'About research targets',"),
            (editor, "archiveVisit.editor.about.help", "What a research target is, what its two counts mean, and why they are never added",
             "aboutHelp: 'What a research target is, what its two counts mean, and why they are never added',"),
            (editor, "archiveVisit.info.sparsity",
             "About one FRUS document in eight has a footnote that cites unprinted records the app can list as targets. Most of those documents are from 1946 or later, so a plan of earlier documents may show few.",
             "infoSparsity: 'About one FRUS document in eight has a footnote that cites unprinted records the app can list as targets. Most of those documents are from 1946 or later, so a plan of earlier documents may show few.',"),
            (editor, "archiveVisit.editor.more", "More", "more: 'More',"),
            (editor, "archiveVisit.editor.tiers", "Priority Tiers…", "tiers: 'Priority Tiers…',"),
            (editor, "archiveVisit.editor.reseed", "Re-seed from Project", "reseed: 'Re-seed from Project',"),
            (editor, "archiveVisit.editor.noSeeds.title", "No documents seeded", "noSeedsTitle: 'No documents seeded',"),
            (editor, "archiveVisit.editor.noSeeds.detail",
             "Seed this plan from Source Explorer, Archival Neighbors, or a collection. Each can add its documents to an Archives Visit. If the plan belongs to a project, choose Re-seed from Project in its menu.",
             "noSeedsDetail: 'Seed this plan from Source Explorer, Archival Neighbors, or a collection. Each can add its documents to an Archives Visit. If the plan belongs to a project, choose Re-seed from Project in its menu.',"),
            (list, "archiveVisit.empty.detail",
             "An Archives Visit uses information drawn from documents’ source notes and footnotes to generate a draft research-trip plan. Seed one from Source Explorer, Archival Neighbors, a collection, or a project — or start empty below.",
             "emptyDetail: 'An Archives Visit uses information drawn from documents’ source notes and footnotes to generate a draft research-trip plan. Seed one from Source Explorer, Archival Neighbors, a collection, or a project — or start empty below.',"),
            (editor, "archiveVisit.editor.allOff",
             "Every document’s contributions are switched off — turn a document’s archival source or unprinted references back on under Documents.",
             "allOff: 'Every document’s contributions are switched off — turn a document’s archival source or unprinted references back on under Documents.',"),
            (editor, "archiveVisit.editor.noMatches", "No targets match the current filters.", "noMatches: 'No targets match the current filters.',"),
            (editor, "archiveVisit.filter.clear", "Clear Filters", "clearFilters: 'Clear Filters',"),
            (editor, "archiveVisit.filter.repository", "Repository", "repository: 'Repository',"),
            (editor, "archiveVisit.filter.tier", "Tier", "tier: 'Tier',"),
            (editor, "archiveVisit.filter.claim", "Named In", "claim: 'Named In',"),
            (editor, "archiveVisit.filter.all", "All", "all: 'All',"),
            (editor, "archiveVisit.filter.includedOnly", "Included only", "includedOnly: 'Included only',"),
            (editor, "archiveVisit.claim.drawnFrom", "Source Notes", "drawnFrom: 'Source Notes',"),
            (editor, "archiveVisit.claim.pointedAt", "Footnotes", "pointedAt: 'Footnotes',"),
            (editor, "archiveVisit.tier.unprioritized", "Unprioritized", "unprioritized: 'Unprioritized',"),
            (editor, "archiveVisit.target.setTier", "Set tier", "setTier: 'Set tier',"),
            // The ⇄ of the next line, and of a document's further on, is the screen's, hidden from a screen reader.
            (editor, "archiveVisit.target.substitute",
             "⇄ Some of these records are digitized or on microfilm. NARA requires you to read those copies instead of the originals.",
             "substitute: 'Some of these records are digitized or on microfilm. NARA requires you to read those copies instead of the originals.',"),
            (editor, "archiveVisit.target.excluded", "Excluded from the exported packet", "excluded: 'Excluded from the exported packet',"),
            (editor, "archiveVisit.target.editNote", "Edit Note…", "editNote: 'Edit Note…',"),
            (editor, "archiveVisit.target.include", "Include in Packet", "include: 'Include in Packet',"),
            (editor, "archiveVisit.target.exclude", "Exclude from Packet", "exclude: 'Exclude from Packet',"),
            (editor, "archiveVisit.target.removeStored", "Remove Stored Target", "removeStored: 'Remove Stored Target',"),
            (editor, "archiveVisit.row.drawnFrom.one", "%@ document published from this file",
             "drawnFromCount: (count: number) => count === 1 ? '1 document published from this file' : `${count.toLocaleString('en-US')} documents published from this file`,"),
            (editor, "archiveVisit.row.drawnFrom.other", "%@ documents published from this file",
             "drawnFromCount: (count: number) => count === 1 ? '1 document published from this file' : `${count.toLocaleString('en-US')} documents published from this file`,"),
            (editor, "archiveVisit.row.pointedAt.one", "cited in %@ footnote",
             "pointedAtCount: (count: number) => (count === 1 ? 'cited in 1 footnote' : `cited in ${count.toLocaleString('en-US')} footnotes`),"),
            (editor, "archiveVisit.row.pointedAt.other", "cited in %@ footnotes",
             "pointedAtCount: (count: number) => (count === 1 ? 'cited in 1 footnote' : `cited in ${count.toLocaleString('en-US')} footnotes`),"),
            (editor, "archiveVisit.claim.drawnFrom.header.one", "Published from this file: %@ document",
             "drawnFromHeader: (count: number) => count === 1 ? 'Published from this file: 1 document' : `Published from this file: ${count.toLocaleString('en-US')} documents`,"),
            (editor, "archiveVisit.claim.drawnFrom.header.many", "Published from this file: %@ documents",
             "drawnFromHeader: (count: number) => count === 1 ? 'Published from this file: 1 document' : `Published from this file: ${count.toLocaleString('en-US')} documents`,"),
            (editor, "archiveVisit.claim.pointedAt.header.one", "Cited in %@ footnote, not printed",
             "pointedAtHeader: (count: number) => count === 1 ? 'Cited in 1 footnote, not printed' : `Cited in ${count.toLocaleString('en-US')} footnotes, not printed`,"),
            (editor, "archiveVisit.claim.pointedAt.header.many", "Cited in %@ footnotes, not printed",
             "pointedAtHeader: (count: number) => count === 1 ? 'Cited in 1 footnote, not printed' : `Cited in ${count.toLocaleString('en-US')} footnotes, not printed`,"),
            // The buttons are drawn past eight, so neither has a singular here.
            (kit, "archiveVisit.seedings.showAll %@", "Show all %@", "showAllDocuments: (count: number) => `Show all ${count.toLocaleString('en-US')} documents`,"),
            (kit, "archiveVisit.seedings.citations.many", "%@ citations", "showAllCitations: (count: number) => `Show all ${count.toLocaleString('en-US')} citations`,"),
            (kit, "archiveVisit.seeding.digitized", "⇄ Digitized or on microfilm", "digitized: 'Digitized or on microfilm',"),
            (editor, "archiveVisit.seeding.quoted %@", "“%@”", "quoted: (text: string) => `“${text}”`,"),
            (editor, "archiveVisit.seeding.inherited", "This footnote cites the file as “Ibid.,” which refers to the source cited before it.",
             "inherited: 'This footnote cites the file as “Ibid.,” which refers to the source cited before it.',"),
            (editor, "archiveVisit.orphans.header", "Stored targets", "storedHeader: 'Stored targets',"),
            (editor, "archiveVisit.superseded.caption %@",
             "This target is now part of “%@”, which shows its own tier, note, or exclusion. The app keeps the ones you gave this target until you remove it.",
             "`This target is now part of “${target}”, which shows its own tier, note, or exclusion. The app keeps the ones you gave this target until you remove it.`,"),
            (editor, "archiveVisit.superseded.excluded", "You excluded it from the packet when it was a target of its own.",
             "supersededExcluded: 'You excluded it from the packet when it was a target of its own.',"),
            (editor, "archiveVisit.orphan.remove.title", "Remove this stored target?", "removeStoredTitle: 'Remove this stored target?',"),
            (editor, "archiveVisit.note.title", "Target Note", "noteTitle: 'Target Note',"),
            (editor, "archiveVisit.note.placeholder", "Note", "notePlaceholder: 'Note',"),
            (editor, "archiveVisit.reseed.topic.title", "Replace the inquiry topic?", "topicTitle: 'Replace the inquiry topic?',"),
            (editor, "archiveVisit.reseed.topic.replace", "Replace Topic", "topicReplace: 'Replace Topic',"),
            (editor, "archiveVisit.reseed.topic.keep", "Keep Current Topic", "topicKeep: 'Keep Current Topic',"),
            (editor, "archiveVisit.reseed.topic.filled", "The inquiry topic now reads the project’s research question.",
             "topicFilled: 'The inquiry topic now reads the project’s research question.',"),
            (editor, "archiveVisit.reseed.topic.message",
             #"The project’s research question now reads:\n\n“\(pending.question)”\n\nThis plan’s inquiry drafts include:\n\n“\(pending.current)”\n\nReplace the topic with the question?"#,
             "topicNow: 'The project’s research question now reads:', topicDrafts: 'This plan’s inquiry drafts include:', topicAsk: 'Replace the topic with the question?',"),
            (editor, "archiveVisit.document.nothing", "Contributes nothing to this plan", "nothing: 'Contributes nothing to this plan',"),
            (editor, "archiveVisit.document.source", "Archival source", "source: 'Archival source',"),
            (editor, "archiveVisit.document.noSource", "This document carries no source note", "noSource: 'This document carries no source note',"),
            (editor, "archiveVisit.document.noRefs", "This document’s footnotes cite no unprinted records that the app can list as targets",
             "noRefs: 'This document’s footnotes cite no unprinted records that the app can list as targets',"),
            (editor, "archiveVisit.document.refs.counted %lld", "Unprinted references · %lld",
             "refsCounted: (count: number) => `Unprinted references · ${count.toLocaleString('en-US')}`,"),
            (editor, "archiveVisit.document.refs", "Unprinted references", "refs: 'Unprinted references',"),
            (editor, "archiveVisit.document.open", "Open Document", "open: 'Open Document',"),
            (editor, "archiveVisit.document.remove", "Remove", "remove: 'Remove',"),
            (editor, "archiveVisit.documents.footer",
             "Each document contributes through two kinds of annotation: its own source note and its footnotes’ citations to unprinted material. References beyond FRUS exist on only about 13% of documents, and the control discloses when only one annotation type can provide Archives Visits research targets.",
             "documentsFooter: 'Each document contributes through two kinds of annotation: its own source note and its footnotes’ citations to unprinted material. References beyond FRUS exist on only about 13% of documents, and the control discloses when only one annotation type can provide Archives Visits research targets.',"),
            (editor, "archiveVisit.tiers.title", "Priority Tiers", "tiersTitle: 'Priority Tiers',"),
            (editor, "archiveVisit.tiers.add", "Add a priority tier", "addTier: 'Add a priority tier',"),
            (editor, "archiveVisit.tiers.footer", "Targets without a tier stay in Unprioritized, always listed last. An unlabeled tier reads “Priority 1.”",
             "tiersFooter: 'Targets without a tier stay in Unprioritized, always listed last. An unlabeled tier reads “Priority 1.”',"),
            (editor, "archiveVisit.tiers.members.one", "%@ target",
             "members: (count: number) => (count === 1 ? '1 target' : `${count.toLocaleString('en-US')} targets`),"),
            (editor, "archiveVisit.tiers.members.many", "%@ targets",
             "members: (count: number) => (count === 1 ? '1 target' : `${count.toLocaleString('en-US')} targets`),"),
            (editor, "archiveVisit.tiers.rename.title", "Rename Tier", "renameTier: 'Rename Tier',"),
            (editor, "archiveVisit.tiers.rename.placeholder", "Label", "tierLabel: 'Label',"),
            (editor, "archiveVisit.tiers.delete.confirm", "Delete Tier", "deleteTier: 'Delete Tier',"),
            (editor, "archiveVisit.tiers.delete.title %@", "Delete “%@”?", "deleteTierTitle: (tier: string) => `Delete “${tier}”?`,"),
            (editor, "archiveVisit.tiers.delete.message.none", "It has no targets. Nothing is removed from the plan.",
             "deleteTierMessage: (count: number) => count === 0 ? 'It has no targets. Nothing is removed from the plan.' : count === 1"),
            (editor, "archiveVisit.tiers.delete.message.one", "Its %@ target moves to Unprioritized. Nothing is removed from the plan.",
             ": count === 1 ? 'Its 1 target moves to Unprioritized. Nothing is removed from the plan.' :"),
            (editor, "archiveVisit.tiers.delete.message.many", "Its %@ targets move to Unprioritized. Nothing is removed from the plan.",
             ": `Its ${count.toLocaleString('en-US')} targets move to Unprioritized. Nothing is removed from the plan.`,"),
            (editor, "common.done", "Done", "done: 'Done',"),
            // The two halves of a plan's coverage that speak of no device.
            (kit, "archiveVisit.editor.coverage.missing.one", "Targets from the other document may be missing.",
             "coverageMissing: (missing: number) => missing === 1 ? 'Targets from the other document may be missing.' : `Targets from the other ${missing.toLocaleString('en-US')} may be missing.`,"),
            (kit, "archiveVisit.editor.coverage.missing.many", "Targets from the other %@ may be missing.",
             "coverageMissing: (missing: number) => missing === 1 ? 'Targets from the other document may be missing.' : `Targets from the other ${missing.toLocaleString('en-US')} may be missing.`,"),
            (counts, "count.documents.one", "%@ document",
             "documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),"),
            (counts, "count.documents.many", "%@ documents",
             "documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),"),
        ] {
            #expect(NoteViewParityTests.writes(source, key, words), "the app writes \(key)")
            #expect(block.contains(NoteViewParityTests.flattened(line)), "copy.ts holds \(line)")
        }

        // The app's words of a device, its sync and its index, which the web says of this server: both held.
        for (source, key, words, line) in [
            (list, "archiveVisit.list.footer",
             "An Archives Visit is an initial draft of a plan for consulting the records behind these documents — what to see, in what order, at which repository. The whole plan syncs to your other devices.",
             "footer: 'An Archives Visit is an initial draft of a plan for consulting the records behind these documents — what to see, in what order, at which repository. The whole plan is kept on this server.',"),
            (list, "archiveVisit.delete.message",
             "This deletes the plan, its priority tiers, and its per-target notes — from your other devices too, after sync. Documents and volumes are untouched.",
             "deleteMessage: 'This deletes the plan, its priority tiers, and its per-target notes. Documents and volumes are untouched.',"),
            (list, "archiveVisit.coverage.v3", #"\(indexed.formatted()) of \(CountCopy.documents(seeds.count)) indexed on this device"#,
             "coverage: (indexed: number, documents: string) => `${indexed.toLocaleString('en-US')} of ${documents} indexed on this server`,"),
            (kit, "archiveVisit.editor.coverage.none.one",
             "The one document this plan is built from isn’t indexed on this device, so its targets may be missing.",
             "coverageNone: (seeded: number) => seeded === 1 ? 'The one document this plan is built from isn’t indexed on this server, so its targets may be missing.' :"),
            (kit, "archiveVisit.editor.coverage.none.many",
             "None of the %@ documents this plan is built from are indexed on this device, so their targets may be missing.",
             ": `None of the ${seeded.toLocaleString('en-US')} documents this plan is built from are indexed on this server, so their targets may be missing.`,"),
            (kit, "archiveVisit.editor.coverage.some.one", "Of the %2$@ documents this plan is built from, %1$@ is indexed on this device.",
             "`Of the ${seeded.toLocaleString('en-US')} documents this plan is built from, ${indexed.toLocaleString('en-US')} ${indexed === 1 ? 'is' : 'are'} indexed on this server.`,"),
            (kit, "archiveVisit.editor.coverage.some.many", "Of the %2$@ documents this plan is built from, %1$@ are indexed on this device.",
             "`Of the ${seeded.toLocaleString('en-US')} documents this plan is built from, ${indexed.toLocaleString('en-US')} ${indexed === 1 ? 'is' : 'are'} indexed on this server.`,"),
            (editor, "archiveVisit.info.body",
             "A target is one archival unit, such as a lot file or a central-file class. “Published from this file” counts the documents whose own source notes name it. “Cited in footnotes” counts the footnotes that cite something there that FRUS doesn’t print. A target can have either or both, and the two counts are never added, because they answer different questions. One document can seed several targets, each prioritized on its own. A row is stored only once you give it a tier, a note, or an exclusion — the rest derives from the document seeds each time, so it always reflects the current app index.",
             "infoBody: 'A target is one archival unit, such as a lot file or a central-file class. “Published from this file” counts the documents whose own source notes name it. “Cited in footnotes” counts the footnotes that cite something there that FRUS doesn’t print. A target can have either or both, and the two counts are never added, because they answer different questions. One document can seed several targets, each prioritized on its own. A row is stored only once you give it a tier, a note, or an exclusion — the rest derives from the document seeds each time, so it always reflects the index this server serves.',"),
            (editor, "archiveVisit.info.sparsity.measured.v2.one", "On this device: %1$@ of %2$@ carries such references.",
             "${withReferences === 1 ? 'carries' : 'carry'} such references.`,"),
            (editor, "archiveVisit.info.sparsity.measured.v2.many", "On this device: %1$@ of %2$@ carry such references.",
             "`On this server: ${withReferences.toLocaleString('en-US')} of ${indexed.toLocaleString('en-US')} indexed ${indexed === 1 ? 'document' : 'documents'} ${withReferences === 1 ? 'carries' : 'carry'} such references.`,"),
            (editor, "archiveVisit.info.sparsity.indexed.one", "%@ indexed document",
             "of ${indexed.toLocaleString('en-US')} indexed ${indexed === 1 ? 'document' : 'documents'} ${withReferences"),
            (editor, "archiveVisit.info.sparsity.indexed.many", "%@ indexed documents",
             "of ${indexed.toLocaleString('en-US')} indexed ${indexed === 1 ? 'document' : 'documents'} ${withReferences"),
            (editor, "archiveVisit.editor.noTargets",
             "The app finds no targets for these documents. Their volumes may not be indexed on this device, or what’s switched on for them may name no records. Look under Documents to see what each one offers.",
             "noTargets: 'The app finds no targets for these documents. Their volumes may not be indexed on this server, or what’s switched on for them may name no records. Look under Documents to see what each one offers.',"),
            (editor, "archiveVisit.orphan.caption",
             "None of this plan’s documents leads to this target on this device. A volume may not be indexed here, or you may have removed or switched off the document it came from. The app keeps your tier, note, or exclusion until you remove it.",
             "orphanCaption: 'None of this plan’s documents leads to this target on this server. A volume may not be indexed here, or you may have removed or switched off the document it came from. The app keeps your tier, note, or exclusion until you remove it.',"),
            (editor, "archiveVisit.document.notIndexed",
             "This volume isn’t indexed on this device, so the app can’t read this document’s notes",
             "notIndexed: 'This volume isn’t indexed on this server, so the app can’t read this document’s notes',"),
            // A server's plan goes to no other device, so a stored target removed here is gone.
            (kit, "archiveVisit.orphan.remove.message",
             "This deletes its tier, note, or exclusion, from your other devices too, after sync. If the plan still leads to this target on another device, it stays there without them.",
             "removeStoredMessage: 'This deletes its tier, note, or exclusion.',"),
            (kit, "archiveVisit.superseded.remove.message %@",
             "This deletes its tier, note, or exclusion, from your other devices too, after sync. “%@” keeps its own.",
             "removeSupersededMessage: (target: string) => `This deletes its tier, note, or exclusion. “${target}” keeps its own.`,"),
        ] {
            #expect(NoteViewParityTests.writes(source, key, words), "the app writes \(key)")
            #expect(block.contains(NoteViewParityTests.flattened(line)), "copy.ts holds \(line)")
        }
    }
}
