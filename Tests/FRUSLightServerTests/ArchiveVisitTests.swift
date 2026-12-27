// Archives Visits through the router (PLAN's S30c), over the synthetic export, whose documents carry no source note, so
// that no target derives and each write is the plan's own: New under the active project with its research question, the
// list's order and words, Rename's draft, Duplicate under the copy's derived ids with its tiers kept, Delete's cascade,
// Re-seed from Project with its topic filled, unchanged or asked about, a seed's two switches and its Remove, the tiers'
// sheet, each row stamped as the app's save stamps it; the refusals; and two users' plans apart. With source notes and
// citations added to the export (PLAN's S38a): a plan whose choices were stored under the keys an older index gave its
// notes' files, a target's documents and citations whole, and the order of a plan's documents. The derivation and a
// target's writes over the targets the fixtures derive are `ArchiveVisitParityTests`', over the kit's fixture index.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Synchronization
import Testing

@testable import FRUSLightAPI

@Suite struct ArchiveVisitTests {
    static let volume = UserHalfSearchTests.volume
    static let now = UserStoreDate.text(UserDataFixture.now)
    static let earlier = Date(timeIntervalSince1970: 1_790_000_000)

    static func json(_ object: [String: Any?]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: object.mapValues { $0 ?? NSNull() }), as: UTF8.self)
    }

    static func detail(_ response: TestResponse, _ status: HTTPResponse.Status = .ok,
                       sourceLocation: SourceLocation = #_sourceLocation) throws -> VisitPlanDetail {
        #expect(response.status == status, "\(response.status.code) \(String(buffer: response.body))", sourceLocation: sourceLocation)
        return try decode(VisitPlanDetail.self, response)
    }

    static func created(_ browser: Browser, _ fields: [String: Any?] = [:]) async throws -> VisitPlanDetail {
        try detail(try await browser.send(.post, "/api/v1/me/visits", try json(fields)), .created)
    }

    static func project(_ browser: Browser, _ name: String, question: String?) async throws -> String {
        let response = try await browser.send(.post, "/api/v1/me/projects", try json(["name": name, "researchQuestion": question]))
        #expect(response.status == .created, "\(String(buffer: response.body))")
        return try decode(FRUSLightAPI.Project.self, response).id
    }

    static func note(_ browser: Browser, on document: String, project: String) async throws {
        let response = try await browser.send(.post, "/api/v1/me/volumes/\(volume)/documents/\(document)/notes", try json([
            "bodyText": "A note on \(document)", "runs": String?.none, "userTagIds": [String](), "projectIds": [project],
            "selectedSummaryIds": [String](),
        ]))
        #expect(response.status == .created, "\(String(buffer: response.body))")
    }

    /// A plan written straight to the store as the import writes a Mac's, with its seeds and stored targets.
    static func stored(_ fixture: UserDataFixture, _ plan: ArchiveVisitPlanExport, for user: String = "owner") throws {
        try fixture.store.addVisitPlan(VisitPlanChange(plan: MacImport.plan(plan).values,
                                                       documents: plan.documents.map { MacImport.seed($0, of: plan.id).values },
                                                       targets: plan.targets.map { MacImport.target($0, of: plan.id).values }), for: user)
    }

    /// A Mac plan of two seeds, two tiers and two stored targets, made `earlier`.
    static func macPlan(id: UUID = UUID()) -> ArchiveVisitPlanExport {
        let first = ArchiveVisitTier(id: UUID(), label: "First morning", order: 0)
        let second = ArchiveVisitTier(id: UUID(), order: 1)
        let seeds = ["\(volume)/d1", "\(volume)/d2"].map {
            ArchiveVisitDocumentExport(id: ArchiveVisitPlanWrites.derivedChildId(planId: id, key: $0), documentKey: $0, includeSource: true,
                                       includeExternalRefs: $0.hasSuffix("d1"), createdAt: earlier, lastModified: earlier)
        }
        let targets = ["lot|66D204", "decimal|737.00/1-161"].map {
            ArchiveVisitTargetExport(id: ArchiveVisitPlanWrites.derivedChildId(planId: id, key: $0), targetKey: $0,
                                     tierId: $0.hasPrefix("lot") ? first.id : second.id, included: $0.hasPrefix("lot"),
                                     userNote: $0.hasPrefix("lot") ? "Box 4" : nil, createdAt: earlier, lastModified: earlier)
        }
        return ArchiveVisitPlanExport(id: id, name: "College Park", inquiryText: "The letters", projectIds: [], tiers: [first, second],
                                      deliverables: ArchiveVisitDeliverables(includeCitationCrib: true), documents: seeds, targets: targets,
                                      createdAt: earlier, lastModified: earlier)
    }

    /// The plan as the store holds it, read as the export reads one.
    static func held(_ fixture: UserDataFixture, _ id: String, for user: String = "owner") throws -> ArchiveVisitPlanExport? {
        try fixture.store.visitPlanRows(id, of: user).map(ArchiveVisitRoutes.record)
    }

    /// The SQL that gives a document of `volume` the source note `note`, a file number of the Department's central files, as
    /// an index stores one.
    static func fileNote(_ document: String, _ note: String) -> String {
        """
        INSERT INTO document_sources (volume_id, document_id, repository, record_group, series_name, citation_era, raw_text)
        VALUES ('\(volume)', '\(document)', 'Department of State', '59', '\(note.split(separator: ":").first ?? "")', 'decimal', '\(note)');

        """
    }

    /// Each of the plan's targets, by its key.
    static func targets(_ plan: VisitPlanDetail) -> [String: VisitPlanDetail.Target] {
        Dictionary(uniqueKeysWithValues: plan.sections.flatMap(\.targets).map { ($0.key, $0) })
    }

    /// New Archives Visit: under the active project, its research question the topic, untitled; in the Global Context,
    /// neither; listed most recently changed first, a plan with no seeds counting its documents.
    @Test func aNewPlanBelongsToTheActiveProjectAndCopiesItsQuestion() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let project = try await Self.project(owner, "Berlin", question: "What did Khrushchev want?")
            let response = try await owner.send(.post, "/api/v1/me/visits", "{}")
            let plan = try Self.detail(response, .created)
            #expect(response.headers[.location] == "/api/v1/me/visits/\(plan.id)")
            #expect(UUID(uuidString: plan.id)?.uuidString == plan.id, "an uppercase uuidString, as the Mac's ids are")
            #expect(plan.name == "" && plan.displayName == "Untitled Archives Visit")
            #expect(plan.inquiryText == "What did Khrushchev want?" && plan.projectIds == [project])
            #expect(plan.project == .init(id: project, name: "Berlin"), "Re-seed from Project is offered")
            #expect(plan.tiers.isEmpty && plan.documents.isEmpty && plan.storedTargets.isEmpty && plan.sections.isEmpty)
            #expect(plan.served && plan.summary == nil && plan.documentCount == 0)
            #expect(plan.deliverables == .init(includeLinks: true, includeTargets: true, includeInquiry: true, includeCitationCrib: false))
            #expect(plan.createdAt == Self.now && plan.lastModified == Self.now)

            // The Global Context: no project, no topic.
            #expect(try await owner.send(.put, "/api/v1/me/active-project", #"{"projectId": null}"#).status == .ok)
            let global = try await Self.created(owner, ["name": "Abilene"])
            #expect(global.name == "Abilene" && global.projectIds.isEmpty && global.inquiryText == nil && global.project == nil)

            try Self.stored(fixture, Self.macPlan())
            let list = try await UserHalfSearchTests.answer(VisitPlanList.self, owner, "/api/v1/me/visits")
            #expect(list.total == 3)
            #expect(list.items.map(\.displayName) == ["Untitled Archives Visit", "Abilene", "College Park"],
                    "the most recently changed first, a tie in the store's order")
            #expect(list.items[0].summary == nil && list.items[0].documentCount == 0)
            // The synthetic export holds both seeds' volume and derives nothing from them.
            #expect(list.items[2].documentCount == 2 && list.items[2].indexedDocumentCount == 2)
            #expect(list.items[2].summary == "0 targets", "no repository is counted where no target is at one")
        }
    }

    /// Rename from the reader's draft: trimmed, and an empty one writes nothing, its date included; the topic as written,
    /// a blank one as none.
    @Test func renameReadsTheDraftAsTheKitsRuleDoes() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        try Self.stored(fixture, plan)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let path = "/api/v1/me/visits/\(plan.id.uuidString.lowercased())"
            let untouched = try Self.detail(try await owner.send(.patch, path, #"{"name": "  \n "}"#))
            #expect(untouched.name == "College Park" && untouched.lastModified == UserStoreDate.text(Self.earlier),
                    "an empty commit never clears a plan to Untitled, and stamps nothing")
            let renamed = try Self.detail(try await owner.send(.patch, path, #"{"name": "  Berlin trip \n"}"#))
            #expect(renamed.name == "Berlin trip" && renamed.displayName == "Berlin trip" && renamed.lastModified == Self.now)
            let topic = try Self.detail(try await owner.send(.patch, path, #"{"inquiryText": "Khrushchev's letters"}"#))
            #expect(topic.inquiryText == "Khrushchev's letters")
            #expect(try Self.detail(try await owner.send(.patch, path, #"{"inquiryText": "   "}"#)).inquiryText == nil)
            // A seed and a target are untouched by the plan's own writes.
            let held = try #require(try Self.held(fixture, plan.id.uuidString))
            #expect(held.documents.map(\.lastModified) == [UserStoreDate.rounded(Self.earlier), UserStoreDate.rounded(Self.earlier)])
            #expect(held.targets.map(\.lastModified) == [UserStoreDate.rounded(Self.earlier), UserStoreDate.rounded(Self.earlier)])
        }
    }

    /// While another index is put in place, a page that reads a plan is told to wait, and a change of one is answered as made,
    /// with nothing derived from the index. Told to wait as well, a field that saves itself would take what it sent for unsaved,
    /// and words put back in it for the record's, while the record has the others.
    @Test func aChangeWhileAnIndexIsPutInPlaceIsAnsweredAsMade() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        try Self.stored(fixture, plan)
        let vienna = Mutex("")
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let project = try await Self.project(owner, "Vienna", question: "Who asked for it?")
            try await Self.note(owner, on: "d1", project: project)
            vienna.withLock { $0 = project }
        }
        try fixture.server.putAnotherIndexInPlace()
        // Another app over the same store, which has opened no stack.
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            func waits(_ response: TestResponse, sourceLocation: SourceLocation = #_sourceLocation) throws {
                #expect(try problem(response, .serviceUnavailable, sourceLocation: sourceLocation).code == "INDEX_NOT_READY", sourceLocation: sourceLocation)
            }
            func made(_ response: TestResponse, _ status: HTTPResponse.Status = .ok, sourceLocation: SourceLocation = #_sourceLocation) throws -> VisitPlanDetail {
                let detail = try Self.detail(response, status, sourceLocation: sourceLocation)
                #expect(!detail.served && detail.sections.isEmpty, sourceLocation: sourceLocation)
                return detail
            }
            let id = plan.id.uuidString
            let path = "/api/v1/me/visits/\(id)"
            try waits(try await owner.get(path))

            #expect(try made(try await owner.send(.patch, path, #"{"name": "Berlin trip"}"#)).name == "Berlin trip")
            #expect(try made(try await owner.send(.post, "\(path)/duplicate"), .created).name == "Berlin trip copy")
            let seeds = try Self.json(["documents": [["volumeId": Self.volume, "documentId": "d3"]], "includeSource": true, "includeExternalRefs": false])
            #expect(try made(try await owner.send(.post, "\(path)/documents", seeds)).documents.count == 3)
            let off = try made(try await owner.send(.patch, "\(path)/documents", try Self.json(["key": "\(Self.volume)/d2", "includeSource": false])))
            #expect(off.documents.map(\.includeSource) == [true, false, true])
            #expect(try made(try await owner.send(.delete, "\(path)/documents?key=\(Self.volume)%2Fd3")).documents.count == 2)
            let tier = try #require(try made(try await owner.send(.post, "\(path)/tiers"), .created).tiers.last?.id)
            #expect(try made(try await owner.send(.patch, "\(path)/tiers/\(tier)", #"{"label": "If time allows"}"#)).tiers.last?.label == "If time allows")
            #expect(try made(try await owner.send(.post, "\(path)/tiers/\(tier)/move", #"{"by": -2}"#)).tiers.first?.id == tier)
            #expect(try made(try await owner.send(.delete, "\(path)/tiers/\(tier)")).tiers.map(\.label) == ["First morning", nil])

            // Plan a Visit makes a plan, Re-seed adds to it, and New Archives Visit makes another.
            let project = vienna.withLock { $0 }
            let planned = try await owner.send(.post, "/api/v1/me/projects/\(project)/visit")
            #expect(planned.status == .created, "\(String(buffer: planned.body))")
            let its = try decode(ProjectVisitAnswer.self, planned).plan
            #expect(its.name == "Vienna" && its.documents.count == 1 && !its.served)
            #expect(try made(try await owner.send(.delete, "/api/v1/me/visits/\(its.id)/documents?key=\(Self.volume)%2Fd1")).documents.isEmpty)
            let reseeded = try await owner.send(.post, "/api/v1/me/visits/\(its.id)/reseed")
            #expect(reseeded.status == .ok, "\(String(buffer: reseeded.body))")
            #expect(try decode(VisitReseedAnswer.self, reseeded).added == 1)
            #expect(try made(try await owner.send(.post, "/api/v1/me/visits", #"{"name": "Geneva"}"#), .created).name == "Geneva")

            // The store has what each answer said.
            let held = try #require(try Self.held(fixture, id))
            #expect(held.name == "Berlin trip" && held.documents.count == 2 && held.tiers.map(\.label) == ["First morning", nil])
            #expect(try Self.held(fixture, its.id)?.documents.count == 1)

            // What asks for the index before it writes, or only opens a plan, waits; and nothing of it is written.
            try waits(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "lot|66D204", "note": "Box 9"])))
            try waits(try await owner.send(.delete, "\(path)/targets?key=lot%7C66D204"))
            try waits(try await owner.send(.post, "/api/v1/me/projects/\(project)/visit"))
            #expect(try Self.held(fixture, id) == held)
            try waits(try await owner.get(path))
        }
    }

    /// Duplicate: "<name> copy", every seed and target under the copy's derived id, the plan and its seeds made now and its
    /// targets changed now, each with its creation date kept (FRUS-Explorer#1989), its tiers kept with their ids, so its
    /// targets keep their tiers; the source as it was.
    @Test func aDuplicateIsTheKitsCopyUnderItsOwnDerivedIds() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        try Self.stored(fixture, plan)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let response = try await owner.send(.post, "/api/v1/me/visits/\(plan.id.uuidString)/duplicate")
            let copy = try Self.detail(response, .created)
            #expect(response.headers[.location] == "/api/v1/me/visits/\(copy.id)")
            #expect(copy.name == "College Park copy" && copy.id != plan.id.uuidString)
            #expect(copy.tiers.map(\.id) == plan.tiers.map(\.id.uuidString) && copy.tiers.map(\.members) == [1, 1])
            let held = try #require(try Self.held(fixture, copy.id))
            let copyId = try #require(UUID(uuidString: copy.id))
            #expect(held == ArchiveVisitPlanWrites.duplicate(of: try #require(try Self.held(fixture, plan.id.uuidString)), id: copyId,
                                                             now: UserDataFixture.now),
                    "the kit's copy, row for row")
            #expect(held.documents.map(\.id) == held.documents.map { ArchiveVisitPlanWrites.derivedChildId(planId: copyId, key: $0.documentKey) })
            #expect(held.inquiryText == "The letters" && held.deliverables.includeCitationCrib)
            #expect(try Self.held(fixture, plan.id.uuidString)?.name == "College Park")
        }
    }

    /// A target two stored rows answer for, neither under its own key, shows the earlier created, and the duplicate's shows
    /// the same row (FRUS-Explorer#1989): the copy keeps each row's creation date, where it once made both now and left the
    /// choice to the ids it derives anew.
    @Test func aDuplicateShowsTheRowItsOriginalShows() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        var plan = Self.macPlan()
        // Two spellings of lot 66 D 204, neither the key `lot|66D204` the target derives under, the later created first.
        let later = Self.earlier.addingTimeInterval(3_600)
        plan.targets = [("lot|66 D204", later, "Box 9"), ("lot|66 D 204", Self.earlier, "Box 4")].map { key, created, note in
            ArchiveVisitTargetExport(id: ArchiveVisitPlanWrites.derivedChildId(planId: plan.id, key: key), targetKey: key, tierId: nil,
                                     included: true, userNote: note, createdAt: created, lastModified: created)
        }
        #expect(plan.targets.allSatisfy { ArchiveVisitTargetKeys.sameTarget(stored: $0.targetKey, derived: "lot|66D204") })
        try Self.stored(fixture, plan)
        let planId = plan.id.uuidString
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let copy = try Self.detail(try await owner.send(.post, "/api/v1/me/visits/\(planId)/duplicate"), .created)
            let original = try #require(try Self.held(fixture, planId))
            let held = try #require(try Self.held(fixture, copy.id))
            #expect(ArchiveVisitTargetKeys.shownRow(among: original.targets, answeringFor: "lot|66D204")?.userNote == "Box 4")
            #expect(ArchiveVisitTargetKeys.shownRow(among: held.targets, answeringFor: "lot|66D204")?.userNote == "Box 4",
                    "the copy shows the row its original shows")
            #expect(held.targets.compactMap(\.createdAt).sorted() == [UserStoreDate.rounded(Self.earlier), UserStoreDate.rounded(later)],
                    "each row's creation date kept")
        }
    }

    /// Delete: the plan with every seed and target that names it, in any letter case, as the kit's cascade lists them.
    @Test func deleteTakesEverySeedAndTargetWithThePlan() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        let kept = Self.macPlan()
        try Self.stored(fixture, plan)
        try Self.stored(fixture, kept)
        // A target that names the plan in lower case, as another writer may have.
        try fixture.rows.run("""
            INSERT INTO visit_targets (user_id, id, plan_id, target_key, included) VALUES ('owner', ?, ?, 'r|A note', 1)
            """, [.text(UUID().uuidString), .text(plan.id.uuidString.lowercased())])
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            #expect(try await owner.send(.delete, "/api/v1/me/visits/\(plan.id.uuidString)").status == .noContent)
            #expect(problemCode(try await owner.get("/api/v1/me/visits/\(plan.id.uuidString)")) == "VISIT_NOT_FOUND")
            let (plans, documents, targets) = try fixture.store.visitPlanRows(of: "owner")
            #expect(plans.count == 1 && documents.count == 2 && targets.count == 2, "the other plan's rows alone")
            #expect(problemCode(try await owner.send(.delete, "/api/v1/me/visits/\(plan.id.uuidString)")) == "VISIT_NOT_FOUND")
        }
    }

    /// Re-seed from Project: the project's seed, gathered as Suggested Next gathers it, added with both halves on, flags
    /// turned on and never off; its question written into an empty topic, left where the topic reads it, asked about where
    /// the topic says something else, which writes nothing; and nothing at all once the project is gone.
    @Test func reseedAddsTheProjectsSeedAndOffersItsQuestion() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let project = try await Self.project(owner, "Berlin", question: "What did Khrushchev want?")
            try await Self.note(owner, on: "d1", project: project)
            try await Self.note(owner, on: "d2", project: project)
            let plan = try await Self.created(owner)
            let path = "/api/v1/me/visits/\(plan.id)"
            let first = try decode(VisitReseedAnswer.self, try await owner.send(.post, "\(path)/reseed"))
            #expect(first.topic == "unchanged" && first.added == 2, "the topic reads the question already")
            #expect(first.plan.documents.map(\.key) == ["\(Self.volume)/d1", "\(Self.volume)/d2"])
            #expect(first.plan.documents.allSatisfy { $0.includeSource && $0.includeExternalRefs })
            let planId = try #require(UUID(uuidString: plan.id))
            #expect(try Self.held(fixture, plan.id)?.documents.map(\.id)
                    == ["d1", "d2"].map { ArchiveVisitPlanWrites.derivedChildId(planId: planId, key: "\(Self.volume)/\($0)") })

            // A switch turned off is turned on again: an add turns flags on, never off.
            _ = try Self.detail(try await owner.send(.patch, "\(path)/documents", try Self.json(["key": "\(Self.volume)/d1", "includeSource": false])))
            let again = try decode(VisitReseedAnswer.self, try await owner.send(.post, "\(path)/reseed"))
            #expect(again.added == 0 && again.plan.documents.first?.includeSource == true)

            // The project's question changed: asked about, and nothing written.
            #expect(try await owner.send(.patch, "/api/v1/me/projects/\(project)", #"{"researchQuestion": "Why Vienna?"}"#).status == .ok)
            let asked = try decode(VisitReseedAnswer.self, try await owner.send(.post, "\(path)/reseed"))
            #expect(asked.topic == "needsConfirmation" && asked.question == "Why Vienna?" && asked.current == "What did Khrushchev want?")
            #expect(asked.plan.inquiryText == "What did Khrushchev want?")
            // Replace Topic: the question written as the topic.
            #expect(try Self.detail(try await owner.send(.patch, path, #"{"inquiryText": "Why Vienna?"}"#)).inquiryText == "Why Vienna?")

            // An empty topic is filled.
            _ = try Self.detail(try await owner.send(.patch, path, #"{"inquiryText": ""}"#))
            let filled = try decode(VisitReseedAnswer.self, try await owner.send(.post, "\(path)/reseed"))
            #expect(filled.topic == "filled" && filled.question == "Why Vienna?" && filled.plan.inquiryText == "Why Vienna?")

            // The project deleted: Re-seed is not offered, and changes nothing.
            #expect(try await owner.send(.delete, "/api/v1/me/projects/\(project)").status == .noContent)
            let gone = try decode(VisitReseedAnswer.self, try await owner.send(.post, "\(path)/reseed"))
            #expect(gone.topic == "unchanged" && gone.added == 0 && gone.plan.project == nil)
            #expect(gone.plan.projectIds == [project], "the plan keeps the id, as a deleted project's records do")
        }
    }

    /// A seed's switches and its Remove are writes of its row alone, stamped; the plan is stamped when a seed leaves it.
    @Test func aSeedsSwitchesAndRemoveWriteItsRowAlone() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        try Self.stored(fixture, plan)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let path = "/api/v1/me/visits/\(plan.id.uuidString)"
            let off = try Self.detail(try await owner.send(.patch, "\(path)/documents",
                                                           try Self.json(["key": "\(Self.volume)/d2", "includeSource": false])))
            #expect(off.documents.map { [$0.includeSource, $0.includeExternalRefs] } == [[true, true], [false, false]])
            let held = try #require(try Self.held(fixture, plan.id.uuidString))
            #expect(held.documents.map(\.lastModified) == [UserStoreDate.rounded(Self.earlier), UserDataFixture.now])
            #expect(held.lastModified == UserStoreDate.rounded(Self.earlier), "a seed's own write leaves the plan's date")
            // The facts of each half over a served index: the synthetic export's documents carry neither.
            #expect(off.documents.allSatisfy { $0.hasSourceNote == false && $0.referenceCount == 0 })
            #expect(off.documents.first?.header == "1. Telegram From the Embassy in the Soviet Union")

            let removed = try Self.detail(try await owner.send(.delete, "\(path)/documents?key=\(Self.volume)%2Fd1"))
            #expect(removed.documents.map(\.key) == ["\(Self.volume)/d2"])
            #expect(try Self.held(fixture, plan.id.uuidString)?.lastModified == UserDataFixture.now, "a seed left the plan")
            #expect(problemCode(try await owner.send(.delete, "\(path)/documents?key=\(Self.volume)%2Fd9")) == "SEED_NOT_FOUND")
            #expect(problemCode(try await owner.send(.patch, "\(path)/documents", try Self.json(["key": "\(Self.volume)/d2"])))
                    == "INVALID_PARAMETER")
        }
    }

    /// The tiers' sheet: Add, an unlabeled tier at the end reading "Priority N"; Rename from the draft, an empty one
    /// clearing the label; a step's move; Delete, its members dropping to Unprioritized.
    @Test func theTiersSheetsWritesAreTheKitsRules() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        try Self.stored(fixture, plan)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let path = "/api/v1/me/visits/\(plan.id.uuidString)"
            let added = try Self.detail(try await owner.send(.post, "\(path)/tiers"), .created)
            #expect(added.tiers.map(\.displayName) == ["First morning", "Priority 2", "Priority 3"])
            #expect(added.tiers.map(\.order) == [0, 1, 2] && added.tiers.map(\.members) == [1, 1, 0])
            let third = try #require(added.tiers.last?.id)
            let labeled = try Self.detail(try await owner.send(.patch, "\(path)/tiers/\(third)", #"{"label": "  If time allows "}"#))
            #expect(labeled.tiers.last?.label == "If time allows")
            let up = try Self.detail(try await owner.send(.post, "\(path)/tiers/\(third)/move", #"{"by": -1}"#))
            #expect(up.tiers.map(\.displayName) == ["First morning", "If time allows", "Priority 3"], "a tier's place names an unlabeled one")
            let top = try Self.detail(try await owner.send(.post, "\(path)/tiers/\(third)/move", #"{"by": -5}"#))
            #expect(top.tiers.map(\.displayName) == ["If time allows", "First morning", "Priority 3"] && top.tiers.map(\.order) == [0, 1, 2])
            // A step past the list moves a tier to its end, however far: the kit's sum is never asked to overflow.
            let bottom = try Self.detail(try await owner.send(.post, "\(path)/tiers/\(third)/move", #"{"by": 9223372036854775807}"#))
            #expect(bottom.tiers.map(\.displayName) == ["First morning", "Priority 2", "If time allows"])
            let back = try Self.detail(try await owner.send(.post, "\(path)/tiers/\(third)/move", #"{"by": -9223372036854775808}"#))
            #expect(back.tiers.map(\.displayName) == ["If time allows", "First morning", "Priority 3"])
            let cleared = try Self.detail(try await owner.send(.patch, "\(path)/tiers/\(third)", #"{"label": ""}"#))
            #expect(cleared.tiers.first?.label == nil && cleared.tiers.first?.displayName == "Priority 1")

            let first = plan.tiers[0].id.uuidString
            let removed = try Self.detail(try await owner.send(.delete, "\(path)/tiers/\(first)"))
            #expect(removed.tiers.map(\.id) == [third, plan.tiers[1].id.uuidString] && removed.tiers.map(\.order) == [0, 1])
            let held = try #require(try Self.held(fixture, plan.id.uuidString))
            #expect(held.targets.first { $0.targetKey == "lot|66D204" }?.tierId == nil, "its member is Unprioritized")
            #expect(held.targets.first { $0.targetKey == "lot|66D204" }?.lastModified == UserDataFixture.now)
            #expect(held.targets.first { $0.targetKey == "lot|66D204" }?.userNote == "Box 4")
            for (method, tail) in [(HTTPRequest.Method.patch, "/tiers/\(first)"), (.delete, "/tiers/\(first)"), (.post, "/tiers/nonsense/move")] {
                let response = try await owner.send(method, path + tail, method == .delete ? nil : #"{"label": "x", "by": 1}"#)
                #expect(response.status == .notFound || response.status == .badRequest, "\(method) \(tail): \(response.status)")
            }
        }
    }

    /// The refusals: a plan the user does not have, a target the plan neither shows nor stores, a target's write that
    /// names more than one change, and fields the routes do not take.
    @Test func theRoutesRefuseWhatTheAppNeverOffers() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        let plan = Self.macPlan()
        try Self.stored(fixture, plan)
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let stranger = "/api/v1/me/visits/\(UUID().uuidString)"
            for (method, path) in [(HTTPRequest.Method.get, stranger), (.patch, stranger), (.delete, stranger), (.post, "\(stranger)/duplicate"),
                                   (.post, "\(stranger)/reseed"), (.post, "\(stranger)/tiers"),
                                   (.get, "\(stranger)/targets?key=lot%7C66D204")] {
                let response = method == .get ? try await owner.get(path) : try await owner.send(method, path, method == .patch ? "{}" : nil)
                #expect(problemCode(response) == "VISIT_NOT_FOUND", "\(method) \(path)")
            }
            let path = "/api/v1/me/visits/\(plan.id.uuidString)"
            // The synthetic export derives no target: the orphans are the stored rows.
            let read = try Self.detail(try await owner.get(path))
            #expect(read.sections.isEmpty && read.storedTargets.map(\.key) == ["decimal|737.00/1-161", "lot|66D204"])
            #expect(read.storedTargets.map(\.label) == ["737.00/1-161", "Lot 66 D 204"], "each by what its key names, not the key")
            #expect(read.storedTargets.allSatisfy { $0.kind == "orphan" })
            #expect(problemCode(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "lot|61D21", "note": "x"]))) == "TARGET_NOT_FOUND")
            #expect(problemCode(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "lot|66D204", "note": "x", "included": false])))
                    == "INVALID_PARAMETER")
            // An orphan's exclusion is not the reader's to set; its note and tier are.
            #expect(problemCode(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "lot|66D204", "included": false])))
                    == "TARGET_NOT_FOUND")
            let noted = try Self.detail(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "lot|66D204", "note": "  Box 5 "])))
            #expect(noted.storedTargets.last?.note == "Box 5")
            #expect(problemCode(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "lot|66D204", "tierId": UUID().uuidString])))
                    == "TIER_NOT_FOUND")
            let removed = try Self.detail(try await owner.send(.delete, "\(path)/targets?key=lot%7C66D204"))
            #expect(removed.storedTargets.map(\.key) == ["decimal|737.00/1-161"])
            #expect(problemCode(try await owner.send(.delete, "\(path)/targets")) == "INVALID_PARAMETER")
            #expect(problemCode(try await owner.send(.patch, path, #"{"title": "x"}"#)) == "UNKNOWN_FIELD")
        }
    }

    /// A plan kept from an older index, whose choices were stored under the keys it gave their files. FRUS prints a file with a
    /// mark after its class, `800.51 W 89/—`, which index version 80 and those before it cut to `800.51W`. A choice stored
    /// under the class as it was follows its note to the file the note is keyed on now, with its tier, its note and its
    /// exclusion, and a write finds its row, whose id and key stay as they were, so a Mac on either version reads it. A
    /// choice whose notes went to two files answers for neither, and one whose note gained its file's initials (index
    /// version 80) stays with the file it was set on: both are kept with all they hold, and named by their files. The notes
    /// are FRUS's own, as the kit's suite takes them from the corpus.
    @Test func aChoiceStoredUnderAnOlderIndexsKeyFollowsItsNote() async throws {
        let notes = [("d1", "800.51 W 89/—"), ("d2", "352.1153 St 2/–: Telegram"), ("d3", "462.00 R 294/39: Telegram"),
                     ("d4", "462.00 R 29/254: Telegram"), ("d5", "740.0011 EW39/31460½")]
        let fixture = try await UserDataFixture(indexed: true, edits: notes.map { Self.fileNote($0.0, $0.1) }.joined())
        defer { withExtendedLifetime(fixture) {} }
        var plan = Self.macPlan()
        let tier = plan.tiers[0].id
        plan.documents = notes.map { document, _ in
            let key = "\(Self.volume)/\(document)"
            return ArchiveVisitDocumentExport(id: ArchiveVisitPlanWrites.derivedChildId(planId: plan.id, key: key), documentKey: key,
                                              includeSource: true, includeExternalRefs: false, createdAt: Self.earlier,
                                              lastModified: Self.earlier)
        }
        let storedKeys = ["class|352.1153", "class|462.00R", "class|740.0011", "class|800.51W"]
        plan.targets = storedKeys.map { key in
            ArchiveVisitTargetExport(id: ArchiveVisitPlanWrites.derivedChildId(planId: plan.id, key: key), targetKey: key, tierId: tier,
                                     included: false, userNote: "Set on \(key)", createdAt: Self.earlier, lastModified: Self.earlier)
        }
        try Self.stored(fixture, plan)
        let path = "/api/v1/me/visits/\(plan.id.uuidString)"
        let planId = plan.id
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let read = try Self.detail(try await owner.get(path))
            let targets = Self.targets(read)
            #expect(targets.keys.sorted()
                == ["class|352.1153St2", "class|462.00R29", "class|462.00R294", "class|740.0011-EW", "class|800.51W89"])
            for (key, storedKey) in [("class|800.51W89", "class|800.51W"), ("class|352.1153St2", "class|352.1153")] {
                let target = try #require(targets[key])
                #expect(target.tierId == tier.uuidString && target.excluded && target.note == "Set on \(storedKey)", "\(key)")
            }
            for key in ["class|462.00R29", "class|462.00R294", "class|740.0011-EW"] {
                let target = try #require(targets[key])
                #expect(target.tierId == nil && !target.excluded && target.note == nil, "\(key) starts with no choice")
            }
            #expect(read.storedTargets.map(\.key) == ["class|462.00R", "class|740.0011"])
            #expect(read.storedTargets.map(\.label) == ["Central Decimal File 462.00R", "Central Decimal File 740.0011"])
            #expect(read.storedTargets.allSatisfy { $0.kind == "orphan" && $0.tierId == tier.uuidString && $0.note == "Set on \($0.key)" })
            #expect(read.tiers.first?.members == 4, "each still in its tier")

            // Under the key the target has now, a write lands on the row the reader set, and changes what it names alone.
            let noted = try Self.detail(try await owner.send(.patch, "\(path)/targets",
                                                             try Self.json(["key": "class|800.51W89", "note": "Box 4"])))
            #expect(Self.targets(noted)["class|800.51W89"]?.note == "Box 4" && Self.targets(noted)["class|800.51W89"]?.excluded == true)
            let included = try Self.detail(try await owner.send(.patch, "\(path)/targets",
                                                                try Self.json(["key": "class|352.1153St2", "included": true])))
            #expect(Self.targets(included)["class|352.1153St2"]?.excluded == false)
            let held = try #require(try Self.held(fixture, planId.uuidString))
            #expect(held.targets.map(\.targetKey).sorted() == storedKeys, "no row made, and none under a new key")
            for row in held.targets {
                #expect(row.id == ArchiveVisitPlanWrites.derivedChildId(planId: planId, key: row.targetKey) && row.tierId == tier)
                #expect(row.userNote == (row.targetKey == "class|800.51W" ? "Box 4" : "Set on \(row.targetKey)"), "\(row.targetKey)")
                #expect(row.included == (row.targetKey == "class|352.1153"), "\(row.targetKey)")
            }
            // A target that starts with no choice takes one of its own, and the stored one beside it stays.
            let own = try Self.detail(try await owner.send(.patch, "\(path)/targets", try Self.json(["key": "class|462.00R29", "note": "Box 9"])))
            #expect(Self.targets(own)["class|462.00R29"]?.note == "Box 9" && Self.targets(own)["class|462.00R294"]?.note == nil)
            #expect(own.storedTargets.map(\.key) == ["class|462.00R", "class|740.0011"])

            // The research export writes the rows under the keys they were stored with, which the Mac reads by the same rule.
            let export = try ResearchDataEnvelope.makeDecoder().decode(ResearchDataEnvelope.self,
                                                                       from: Data(buffer: try await owner.get("/api/v1/me/export").body))
            #expect(export.archiveVisits.first?.targets.map(\.targetKey).sorted() == (storedKeys + ["class|462.00R29"]).sorted())
        }
    }

    /// A plan lists its documents by volume, and in a volume by number, however they were added: `d10` after `d2`. Each says
    /// what it is called where the index holds no head for it, and whether the index holds its volume, without which its
    /// two halves say nothing.
    @Test func aPlansDocumentsAreListedByVolumeAndByNumber() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let elsewhere = "frus1969-76ve09p1"
            let documents: [[String: String]] = [(elsewhere, "d3"), (Self.volume, "d10"), (Self.volume, "d2"), (Self.volume, "d1")]
                .map { ["volumeId": $0.0, "documentId": $0.1] }
            let plan = try await Self.created(owner, [
                "name": "Berlin", "documents": documents, "includeSource": true, "includeExternalRefs": true,
            ])
            #expect(plan.documents.map(\.key) == ["\(Self.volume)/d1", "\(Self.volume)/d2", "\(Self.volume)/d10", "\(elsewhere)/d3"])
            #expect(plan.documents.map(\.header) == ["1. Telegram From the Embassy in the Soviet Union", "2. Memorandum of Conversation",
                                                     nil, nil])
            #expect(plan.documents.map(\.label) == ["Document 1", "Document 2", "Document 10", "Document 3"])
            #expect(plan.documents.map(\.indexed) == [true, true, true, false], "the synthetic export holds no \(elsewhere)")
            #expect(plan.documentCount == 4 && plan.indexedDocumentCount == 3)
        }
    }

    /// A target's row lists the first eight of its documents, by number, and the first eight citations of it, and says how
    /// many footnotes those are in; its own read, which Show all asks for, gives every one in the same order. It is refused
    /// for a key no target derives under, a stored target's among them, and while no index is served.
    @Test func aTargetsOwnReadGivesEveryDocumentAndCitation() async throws {
        let numbers = Array(1...12)
        let edits = numbers.map { number in
            """
            INSERT INTO document_sources (volume_id, document_id, repository, record_group, lot_file, lot_file_norm, citation_era, raw_text)
            VALUES ('\(Self.volume)', 'd\(number)', 'Department of State', '59', '66 D 204', '66D204', 'lot_file',
                    'Source: Department of State, Presidential Correspondence: Lot 66 D 204. No classification marking.');
            INSERT INTO external_citations (volume_id, document_id, note_ordinal, note_label, citation_index, anchor, repository, lot_file,
                                            lot_file_norm, raw_text)
            VALUES ('\(Self.volume)', 'd\(number)', 1, '2', 0, 'lotFile', 'Department of State', '77 D 163', '77D163',
                    'Department of State, Presidential Correspondence: Lot 77 D 163');

            """
        }.joined() + """
            INSERT INTO external_citations (volume_id, document_id, note_ordinal, note_label, citation_index, anchor, repository, lot_file,
                                            lot_file_norm, raw_text)
            VALUES ('\(Self.volume)', 'd1', 1, '2', 1, 'lotFile', 'Department of State', '77 D 163', '77D163', 'Ibid.: Lot 77 D 163');
            """
        let fixture = try await UserDataFixture(indexed: true, edits: edits)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let owner = Browser(client: client)
            let seeds: [[String: String]] = numbers.reversed().map { ["volumeId": Self.volume, "documentId": "d\($0)"] }
            let plan = try await Self.created(owner, [
                "name": "Vienna", "documents": seeds, "includeSource": true, "includeExternalRefs": true,
            ])
            let path = "/api/v1/me/visits/\(plan.id)/targets"
            let targets = Self.targets(plan)
            #expect(targets.keys.sorted() == ["lot|66D204", "lot|77D163"])

            let drawn = try #require(targets["lot|66D204"])
            #expect(drawn.drawnFrom.map(\.documentId) == numbers.prefix(8).map { "d\($0)" } && drawn.drawnFromCount == 12)
            let documents = try decode(VisitTargetSeedings.self, try await owner.get("\(path)?key=lot%7C66D204"))
            #expect(documents.key == "lot|66D204" && documents.pointedAt.isEmpty)
            #expect(documents.drawnFrom.map(\.documentId) == numbers.map { "d\($0)" }, "by number, d10 after d9")
            #expect(Array(documents.drawnFrom.prefix(8)) == drawn.drawnFrom, "the row's own, then the rest")

            let cited = try #require(targets["lot|77D163"])
            #expect(cited.pointedAt.count == 8 && cited.pointedAtCount == 13 && cited.footnoteCount == 12, "a footnote that cites it twice is one")
            let citations = try decode(VisitTargetSeedings.self, try await owner.get("\(path)?key=lot%7C77D163"))
            #expect(citations.drawnFrom.isEmpty)
            #expect(citations.pointedAt.map(\.documentId) == ["d1"] + numbers.map { "d\($0)" })
            #expect(Array(citations.pointedAt.prefix(8)) == cited.pointedAt)

            #expect(problemCode(try await owner.get(path)) == "INVALID_PARAMETER")
            #expect(problemCode(try await owner.get("\(path)?key=lot%7C54D423")) == "TARGET_NOT_FOUND")
            let mac = Self.macPlan()
            try Self.stored(fixture, mac)
            #expect(problemCode(try await owner.get("/api/v1/me/visits/\(mac.id.uuidString)/targets?key=decimal%7C737.00%2F1-161"))
                    == "TARGET_NOT_FOUND", "a stored target leads to no document")
        }
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            let owner = Browser(client: client)
            let plan = try await Self.created(owner, ["name": "Vienna"])
            let refused = try await owner.get("/api/v1/me/visits/\(plan.id)/targets?key=lot%7C66D204")
            #expect(refused.status == .serviceUnavailable && problemCode(refused) == "INDEX_NOT_READY")
        }
    }

    /// Two users' plans stay apart: one's are not listed, read, changed, copied, re-seeded or deleted by the other.
    @Test func eachUsersPlansAreTheirsAlone() async throws {
        let fixture = try await UserDataFixture(indexed: true, auth: .header, trustedProxies: SignInTests.loopback)
        defer { withExtendedLifetime(fixture) {} }
        // The bundled files the derivation reads, decoded before the live server starts, whose client waits 20 s.
        _ = try await Blocking.run { ArchiveVisitRoutes.packetIndexes(fixture.server.resources) }
        try await fixture.app.test(.live) { client in
            let alice = Browser(client: client, user: "alice")
            let bob = Browser(client: client, user: "bob")
            let hers = try await Self.created(alice, ["name": "Hers"])
            let his = try await Self.created(bob, ["name": "His"])
            #expect(try await UserHalfSearchTests.answer(VisitPlanList.self, alice, "/api/v1/me/visits").items.map(\.displayName) == ["Hers"])
            #expect(try await UserHalfSearchTests.answer(VisitPlanList.self, bob, "/api/v1/me/visits").items.map(\.displayName) == ["His"])
            let path = "/api/v1/me/visits/\(hers.id)"
            for (method, tail) in [(HTTPRequest.Method.get, ""), (.get, "/targets?key=lot%7C66D204"), (.patch, ""), (.post, "/duplicate"),
                                   (.post, "/reseed"), (.post, "/tiers"), (.delete, "")] {
                // A live client sends a POST with no body in chunks, which the guard reads as a body to be JSON.
                let response = method == .get ? try await bob.get(path + tail)
                    : try await bob.send(method, path + tail, method == .delete ? nil : #"{}"#)
                #expect(problemCode(response) == "VISIT_NOT_FOUND", "\(method) \(tail)")
            }
            #expect(try Self.detail(try await alice.get(path)).name == "Hers")
            #expect(try Self.detail(try await bob.get("/api/v1/me/visits/\(his.id)")).name == "His")
        }
    }
}
