// Archival Analytics' and About the Series' routes (PLAN's S24h), over the synthetic export: what a request may ask and
// what is refused, the exports' attachments and the figures' plates, and the answers while no index is served, when
// every surface but Your Library still answers, from the bundled data; and, over values, what the fixtures cannot
// reach: the series kept once per bundle, the share's words at any size, and the administrations' labels. The series
// themselves are held to the kit's in `ArchivalAndSeriesParityTests`.

import FRUSCoreKit
import FRUSLightCore
import FRUSLightTestSupport
import Foundation
import Hummingbird
import HummingbirdTesting
import Logging
import Testing

@testable import FRUSLightAPI

@Suite struct ArchivalAndSeriesRouteTests {
    @Test func theRequestsAndRefusals() async throws {
        let fixture = try await UserDataFixture(indexed: true)
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            let context = try decode(ArchivalContext.self, try await client.execute(uri: "/api/v1/analytics/archives/context", method: .get))
            #expect(context.modes.map(\.title) == ["Collections", "Network", "Flows", "Your Library"])
            #expect(context.bands.count == 5 && context.defaultBand == "1" && context.bands[1].title == "1948–1960")
            #expect(context.thresholds.count == 12 && context.defaultThreshold == 0.25 && context.layers.count == 2)
            #expect(context.administrations.contains { $0.id == "kennedy" } && context.seriesVolumeIds.count == context.subseries.flatMap(\.volumes).count)
            #expect(context.networkUnavailable == nil && context.flowsUnavailable == nil)

            let collections = try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives", method: .get))
            #expect(collections.band == "1" && collections.lens == "namedCollections" && collections.weight == "documents" && collections.hidesUmbrella)
            #expect(collections.scope.label == "Whole corpus" && !collections.scope.isNarrowed && collections.ranking.rows.count == 12)
            #expect(collections.ranking.title == "Top collections by era" && collections.umbrella?.value == "Hidden")
            #expect(collections.denominator?.sentence
                    == "The volumes for 1948–1960 have 59,736 source notes. The 12 bars below account for 9.8% of them.")
            let kennedy = try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives?administration=kennedy&band=2", method: .get))
            #expect(kennedy.scope.label == "John F. Kennedy" && kennedy.scope.isNarrowed)
            #expect(kennedy.denominator?.sentence.hasPrefix("In “John F. Kennedy,” the volumes for 1961–1968 have ") == true, "\(kennedy.denominator?.sentence ?? "")")
            let classes = try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives?lens=centralFileClasses&band=0", method: .get))
            #expect(classes.umbrella == nil && classes.ranking.title == "Top central-file classes by era")
            let units = try decode(ArchivalUnitsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/units", method: .get))
            #expect(units.title == "All Collections" && units.rows.first?.rank == "1." && units.rows.count > 12)

            let network = try decode(ArchivalNetworkAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/network", method: .get))
            #expect(network.focus != nil && !network.nodes.isEmpty && network.layout?.width == 720 && network.threshold == 0.25)
            #expect(network.labels.first?.id == network.focus?.id && network.labels.first?.isFocus == true, "the focus's label is placed first")
            #expect(network.sectors.map(\.start) == [180, 270, 0, 90] && network.dock.title == "Select a circle or a square to see its link")
            let candidates = try decode(ArchivalFocusCandidates.self, try await client.execute(uri: "/api/v1/analytics/archives/network/candidates?q=lot", method: .get))
            #expect(!candidates.candidates.isEmpty && candidates.candidates.count <= 200 && candidates.title == "Focus Collection")
            if let partner = network.nodes.first, let focus = network.focus {
                let id = focus.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
                let shown = try decode(ArchivalNetworkAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/archives/network?focus=\(id)&selected=\(partner.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")",
                    method: .get))
                #expect(shown.dock.node?.id == partner.id)
                #expect(shown.dock.node?.detail.hasPrefix("Both this collection and \(focus.label) are cited in \(partner.sharedVolumes) volumes. ") == true, "\(shown.dock.node?.detail ?? "")")
                let group = try decode(ArchivalNetworkAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/archives/network?focus=\(id)&group=\(partner.category)&only=true", method: .get))
                #expect(group.dock.group?.onlyThisGroup == true && group.nodes.allSatisfy { $0.category == partner.category })
                #expect(group.dock.group?.rescaled?.hasPrefix("Only this group is drawn") == true)
            }

            let flows = try decode(ArchivalFlowsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/flows", method: .get))
            #expect(flows.focus == nil && flows.corpusWide?.pairs.count == 15 && flows.focusValue == "The whole series")
            #expect(flows.caveats.title == "Measured here" && flows.caveats.lines.count == 2)
            let unprinted = try decode(ArchivalFlowsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/flows?layer=toUnprinted", method: .get))
            #expect(unprinted.layer == "toUnprinted" && unprinted.intro.hasPrefix("FRUS editors often include references"))

            let library = try decode(ArchivalLibraryAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/library", method: .get))
            #expect(library.composition.title == "Where your documents come from" && library.empty?.title == "No Source Notes Yet")

            for (chart, query) in [("ranking", ""), ("units", "&band=0"), ("network", ""), ("flows", ""), ("composition", "")] {
                let csv = try await client.execute(uri: "/api/v1/analytics/archives/export?chart=\(chart)\(query)&timeZone=UTC", method: .get)
                if chart == "composition", library.empty != nil {
                    #expect(problemCode(csv) == "NOTHING_TO_EXPORT", "an empty library exports nothing")
                    continue
                }
                let text = String(buffer: csv.body)
                // Each line of the method in a cell of its own, and the volumes the figures don't come from on a server.
                #expect(csv.status == .ok && text.hasPrefix("#,\"FRUS Explorer — analytics export\"\n#\n#,\"Figure: "), "\(chart): \(text.prefix(200))")
                #expect(text.contains("not from the volumes this server has indexed.") && !text.contains("this device"), "\(chart)")
                #expect(csv.headers[.contentDisposition]?.hasPrefix("attachment; filename=\"FRUS-Analytics-") == true, "\(chart)")
            }
            let plate = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/analytics/archives/plate?chart=ranking", method: .get))
            // The kit's title for the ranking's export: the lens and the era.
            #expect(plate.lines.first?.role == "title" && plate.lines.first?.text == "Named collections by era — 1948–1960", "\(plate.lines.first?.text ?? "")")

            let about = try decode(SeriesContext.self, try await client.execute(uri: "/api/v1/about/context", method: .get))
            #expect(about.pages.map(\.title) == ["Production & Timeliness", "Geographic Emphasis", "Archival Sourcing", "Administration Profiles"])
            #expect(about.pages.map(\.defaultEnd) == [2026, 1993, 1993, 2026] && about.decades.first?.label == "1860s")
            let production = try decode(SeriesProductionAnswer.self, try await client.execute(uri: "/api/v1/about/production", method: .get))
            #expect(production.charts.map(\.id) == ["lag", "perYear", "cumulative"] && production.frame.scopeLabel == "Scope: Whole series")
            #expect(!production.frame.isCustomRange && production.charts[0].steps?.isEmpty == false)
            let narrowed = try decode(SeriesProductionAnswer.self, try await client.execute(uri: "/api/v1/about/production?from=1950&subseries=1961-63", method: .get))
            #expect(narrowed.frame.isCustomRange && narrowed.frame.scopeLabel == "Scope: 1961-63")
            #expect(narrowed.caveats.lines.first
                    == "These charts count only the volumes in your scope, “1961-63.” To see the rest, choose Whole series above.")
            // Volumes an address names without a scope's name are the chip's Selected volumes, never the whole series.
            let nameless = try decode(SeriesProductionAnswer.self, try await client.execute(uri: "/api/v1/about/production?volumes=frus1961-63v06&volumes=frus1894Nicaragua", method: .get))
            #expect(nameless.frame.scopeLabel == "Scope: Selected volumes" && nameless.frame.isNarrowed)
            let selected = try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives?band=2&volumes=frus1961-63v06", method: .get))
            #expect(selected.denominator?.sentence.hasPrefix("In “Selected volumes,” the 1 volume for 1961–1968 has ") == true, "\(selected.denominator?.sentence ?? "")")
            let geography = try decode(SeriesGeographyAnswer.self, try await client.execute(uri: "/api/v1/about/geography", method: .get))
            #expect(geography.charts.map(\.id) == ["trend", "totals", "countries"] && geography.empty == nil)
            let sourcing = try decode(SeriesSourcingAnswer.self, try await client.execute(uri: "/api/v1/about/sourcing?hidden=unrecognized", method: .get))
            #expect(sourcing.filter.label == "Categories: 10 shown" && sourcing.filter.categories.first { $0.value == "unrecognized" }?.shown == false)
            #expect(sourcing.caveats.lines.first?.hasPrefix("Some categories are hidden.") == true && !sourcing.topCollections.rows.isEmpty)
            let administrations = try decode(SeriesAdministrationsAnswer.self, try await client.execute(uri: "/api/v1/about/administrations?administration=wilson", method: .get))
            #expect(administrations.detail?.focus == "wilson" && administrations.detail?.president == "Woodrow Wilson")
            #expect(administrations.detail?.stats.first?.value == "1913–1921" && administrations.charts.count == 2)
            let none = try decode(SeriesAdministrationsAnswer.self, try await client.execute(uri: "/api/v1/about/administrations?from=1776&to=1800", method: .get))
            #expect(none.narrowedEmpty?.title == "No administrations in view" && none.charts.isEmpty && none.detail == nil)
            let seriesCSV = try await client.execute(uri: "/api/v1/about/export?dashboard=geography&chart=totals&timeZone=UTC", method: .get)
            #expect(seriesCSV.status == .ok && String(buffer: seriesCSV.body).hasPrefix("#,\"FRUS Explorer — analytics export\"\n#\n#,\"Figure: "))
            let seriesPlate = try decode(AnalyticsPlate.self, try await client.execute(uri: "/api/v1/about/plate?dashboard=administrations&chart=perYear", method: .get))
            #expect(seriesPlate.lines.first?.text == "Volumes per Year in Office")

            for (path, code) in [
                ("analytics/archives?band=7", "INVALID_PARAMETER"), ("analytics/archives?band=01", "INVALID_PARAMETER"),
                ("analytics/archives?lens=everything", "INVALID_PARAMETER"), ("analytics/archives?weight=pages", "INVALID_PARAMETER"),
                ("analytics/archives?umbrella=yes", "INVALID_PARAMETER"), ("analytics/archives?term=x", "UNKNOWN_PARAMETER"),
                ("analytics/archives?administration=washington", "INVALID_PARAMETER"),
                ("analytics/archives?administration=clinton", "INVALID_PARAMETER"),
                ("analytics/archives?subseries=1861&administration=kennedy", "INVALID_PARAMETER"),
                ("analytics/archives?volume=frus1800nowhere", "VOLUME_NOT_FOUND"),
                ("analytics/archives?volumes=frus1800nowhere", "VOLUME_NOT_FOUND"),
                ("analytics/archives?scopeLabel=Mine", "INVALID_PARAMETER"),
                ("analytics/archives/network?focus=nowhere", "COLLECTION_NOT_FOUND"),
                ("analytics/archives/network?threshold=0.33", "INVALID_PARAMETER"), ("analytics/archives/network?only=true", "INVALID_PARAMETER"),
                ("analytics/archives/network?group=everyone", "INVALID_PARAMETER"), ("analytics/archives/network?width=10", "INVALID_PARAMETER"),
                ("analytics/archives/flows?layer=sideways", "INVALID_PARAMETER"), ("analytics/archives/flows?focus=nowhere", "COLLECTION_NOT_FOUND"),
                ("analytics/archives/flows?band=1", "UNKNOWN_PARAMETER"),
                ("analytics/archives/library?band=1", "UNKNOWN_PARAMETER"),
                ("analytics/archives/export?chart=pie", "INVALID_PARAMETER"),
                ("analytics/archives/export?chart=flows&band=1", "UNKNOWN_PARAMETER"),
                ("analytics/archives/plate?chart=network", "NOTHING_TO_EXPORT"), ("analytics/archives/plate?chart=units", "NOTHING_TO_EXPORT"),
                ("about/production?to=2027", "INVALID_PARAMETER"), ("about/geography?to=2000", "INVALID_PARAMETER"),
                ("about/production?from=1950&to=1900", "INVALID_PARAMETER"), ("about/production?hidden=lotFile", "UNKNOWN_PARAMETER"),
                ("about/sourcing?hidden=everything", "INVALID_PARAMETER"),
                ("about/sourcing?" + SourceProvenanceCategory.ordered.map { "hidden=\($0.rawValue)" }.joined(separator: "&"), "INVALID_PARAMETER"),
                ("about/administrations?editorialNotes=maybe", "INVALID_PARAMETER"),
                ("about/production?volume=frus1961-63v06", "UNKNOWN_PARAMETER"),
                ("about/production?volumes=frus1800nowhere", "INVALID_PARAMETER"),
                ("about/production?subseries=1700", "INVALID_PARAMETER"),
                ("about/export?dashboard=production&chart=totals", "INVALID_PARAMETER"),
                ("about/export?dashboard=everything", "INVALID_PARAMETER"),
                ("about/export?dashboard=production&chart=lag&from=1990&to=1991&subseries=1861", "NOTHING_TO_EXPORT"),
            ] {
                #expect(problemCode(try await client.execute(uri: "/api/v1/\(path)", method: .get)) == code, "\(path)")
            }
        }
        // No index served yet: every surface from the bundled data answers, Your Library alone waits for an index.
        let waiting = try await UserDataFixture()
        defer { withExtendedLifetime(waiting) {} }
        try await waiting.app.test(.router) { client in
            for uri in ["/api/v1/analytics/archives/context", "/api/v1/analytics/archives", "/api/v1/analytics/archives/units",
                        "/api/v1/analytics/archives/network", "/api/v1/analytics/archives/flows", "/api/v1/about/context",
                        "/api/v1/about/production", "/api/v1/about/geography", "/api/v1/about/sourcing", "/api/v1/about/administrations",
                        "/api/v1/analytics/archives/export?chart=ranking&timeZone=UTC", "/api/v1/about/export?dashboard=sourcing&chart=mix"] {
                let response = try await client.execute(uri: uri, method: .get)
                #expect(response.status == .ok, "\(uri): \(response.status)")
            }
            let context = try decode(ArchivalContext.self, try await client.execute(uri: "/api/v1/analytics/archives/context", method: .get))
            #expect(context.indexedVolumeCount == 0)
            for uri in ["/api/v1/analytics/archives/library", "/api/v1/analytics/archives/export?chart=composition"] {
                let response = try await client.execute(uri: uri, method: .get)
                #expect(response.status == .serviceUnavailable && problemCode(response) == "INDEX_NOT_READY", "\(uri)")
            }
        }
    }

    /// An address kept from an earlier release can put in the focus a collection whose id an update changed (PLAN's S38a): the
    /// network, the flows and their files open on the record that took its place, and an id that leads to none is refused with
    /// what a reader can do, in the app's words for a collection it can't find.
    @Test func anAddressKeptFromBeforeAnUpdateKeepsItsFocus() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let authority = try #require(try TestResources.value().collectionAuthority)
        let retired = "lot:64D563FILESOFTHEPOLICYPLANNINGSTAFF"
        #expect(authority.record(id: retired) == nil && authority.record(id: "lot:64D563") != nil)
        try await fixture.app.test(.router) { client in
            let network = try decode(ArchivalNetworkAnswer.self, try await client.execute(
                uri: "/api/v1/analytics/archives/network?focus=\(retired)", method: .get))
            #expect(network.focus?.id == "lot:64D563" && network.focus?.name == "PPS Files, Lot 64 D 563")
            let flows = try decode(ArchivalFlowsAnswer.self, try await client.execute(
                uri: "/api/v1/analytics/archives/flows?focus=\(retired)", method: .get))
            #expect(flows.focus?.id == "lot:64D563" && flows.focusValue == "PPS Files, Lot 64 D 563")
            for chart in ["network", "flows"] {
                /// The file's lines, but for the minute it was made.
                func file(_ focus: String) async throws -> [Substring] {
                    String(buffer: try await client.execute(
                        uri: "/api/v1/analytics/archives/export?chart=\(chart)&focus=\(focus)&timeZone=UTC", method: .get).body)
                        .split(separator: "\n").filter { !$0.contains("Exported: ") }
                }
                let (kept, now) = (try await file(retired), try await file("lot:64D563"))
                #expect(kept.contains { $0.contains("PPS Files, Lot 64 D 563") } && kept == now, "\(chart)")
            }
            for path in ["network", "flows"] {
                let refused = try await client.execute(uri: "/api/v1/analytics/archives/\(path)?focus=lot:FILE66D329", method: .get)
                #expect(refused.status == .notFound && problemCode(refused) == "COLLECTION_NOT_FOUND")
                #expect(String(buffer: refused.body)
                    .contains("The app can’t find this collection. Its name may have changed in an update, so look for it under Focus."))
            }
        }
    }

    /// What the Collections page says of a ranking (PLAN's S38a): how many volumes an era has and how a volume gets its era, how
    /// many source notes they have and what the bars account for, where the other kind of unit reaches far more, and the Central
    /// Files left out, with the reason only where it holds. The full list opens under any chart with a bar.
    @Test func theRankingSaysItsCounts() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            func collections(_ query: String) async throws -> ArchivalCollectionsAnswer {
                try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives?\(query)", method: .get))
            }
            func units(_ query: String) async throws -> ArchivalUnitsAnswer {
                try decode(ArchivalUnitsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/units?\(query)", method: .get))
            }
            let toClasses = "Far more of these source notes name a central-file number than a collection. To rank those, set **Show** to **Central-file classes**."
            let toCollections = "Far more of these source notes name a collection than a central-file number. To rank those, set **Show** to **Named collections**."

            let fifties = try await collections("band=1")
            #expect(fifties.ranking.caption
                    == "The 122 volumes for 1948–1960 draw on 698 collections. Each volume counts in one era, by the middle year it covers. Bars are colored by who holds the records.")
            #expect(fifties.denominator?.pointer == toClasses && fifties.showAllUnits == "Show all 698 collections in this era")
            #expect(fifties.caveats == [
                "The ranking leaves out the Central Files cited without years, since a bar of 12,017 documents would flatten the scale. To include them, set **Central Files** to **Shown**."])
            let all = try await units("band=1")
            #expect(all.header == "698 collections · 1948–1960" && all.rows.count == 698)
            #expect(all.footer == "Ranked by documents, as in the chart. This list leaves out the Central Files cited without years, as the chart does.")
            // Shown, nothing is left out of either.
            let withThem = try await collections("band=1&umbrella=true"), allWithThem = try await units("band=1&umbrella=true")
            #expect(withThem.caveats.isEmpty && withThem.ranking.rows.first?.value == 12_017)
            #expect(allWithThem.footer == "Ranked by documents, as in the chart." && allWithThem.rows.count == 699)
            // 43 documents beside a bar of 7,398 would flatten nothing.
            let seventies = try await collections("band=3")
            #expect(seventies.caveats == [
                "The ranking leaves out the Central Files cited without years, which 43 documents name. To include them, set **Central Files** to **Shown**."])
            // The first era in a sentence, whose title can't stand there.
            let first = try await collections("band=0")
            #expect(first.denominator?.sentence == "The volumes for 1947 or earlier have 150,020 source notes. The 12 bars below account for 3.1% of them.")

            // One volume: four bars, whose list opens all the same.
            let one = "band=2&volumes=frus1961-63v06"
            let few = try await collections(one)
            #expect(few.ranking.rows.count == 4 && few.showAllUnits == "Show all 4 collections in this era")
            #expect(few.denominator == ArchivalCollectionsAnswer.Denominator(
                sentence: "In “Selected volumes,” the 1 volume for 1961–1968 has 117 source notes. The 4 bars below account for 91% of them.", pointer: nil))
            #expect(few.ranking.caption
                    == "The 1 volume for 1961–1968 draws on 4 collections. It counts in this era by the middle year it covers. Bars are colored by who holds the records.")
            let fewClasses = try await collections("\(one)&lens=centralFileClasses"), theirList = try await units("\(one)&lens=centralFileClasses")
            #expect(fewClasses.showAllUnits == "Show all 3 classes in this era" && fewClasses.denominator?.pointer == toCollections)
            #expect(theirList.title == "All Classes" && theirList.header == "3 classes · 1961–1968" && theirList.rows.count == 3)

            // Nothing to rank: the page says so, naming its own controls, and has no list to open.
            let none = try await collections("band=4&lens=centralFileClasses")
            #expect(none.ranking.empty == "There’s nothing to rank for these choices. Try another era, or change **Show** or **Count by**.")
            #expect(none.ranking.rows.isEmpty && none.showAllUnits == nil && none.drillInHint == nil && none.ranking.table == nil)
            #expect(none.denominator == ArchivalCollectionsAnswer.Denominator(
                sentence: "The volumes for 1977–1992 have 12,697 source notes.", pointer: toCollections))
        }
    }

    /// Why the Network has nothing to draw around a collection (PLAN's S38a), by what the app matched to it: no document at all,
    /// documents of which none is shared, or no other collection in two of its volumes. And what a group with no partner says,
    /// by whether the slider can go lower.
    @Test func anEmptyNetworkSaysWhy() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            func network(_ focus: String, _ query: String = "") async throws -> ArchivalNetworkAnswer {
                let id = focus.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
                return try decode(ArchivalNetworkAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/archives/network?focus=\(id)\(query)", method: .get))
            }
            // A focus the app matched no document to: 260 collections share its volumes, and none of them its documents.
            let unmatched = try await network("txt:department of state|inr-nie file", "&measure=sharedDocuments")
            #expect(unmatched.empty == ArchivalNetworkAnswer.Empty(
                title: "No Links to Show",
                detail: "The app matched no document to INR–NIE Files, so it has no shared documents to count. To see the 260 collections cited in two or more of the same volumes, set **Link strength** to **Shared volumes**."))
            #expect(unmatched.nodes.isEmpty && unmatched.layout == nil && unmatched.table == nil)
            let itsVolumes = try await network("txt:department of state|inr-nie file")
            #expect(itsVolumes.empty == nil && !itsVolumes.nodes.isEmpty)
            #expect(itsVolumes.dock.summary.contains(" In all, 260 collections share two or more volumes with this one. "), "\(itsVolumes.dock.summary)")

            // One the app did match documents to, none of them counted with its one partner's.
            let matched = try await network("lot:72D406", "&measure=sharedDocuments")
            #expect(matched.empty == ArchivalNetworkAnswer.Empty(
                title: "No Links to Show",
                detail: "The app counts no shared documents between Romanian Desk Files: Lot 72 D 406 and the 1 collection cited in two or more of the same volumes. To see it, set **Link strength** to **Shared volumes**."))
            let its = try await network("lot:72D406")
            #expect(its.empty == nil && its.nodes.map(\.name) == ["Central Files"])
            #expect(its.dock.summary
                    == "The graph draws the 1 partner whose link is strong enough to show. Distance from the center shows link strength: of all the volumes that cite either collection, the share that cite both. The dashed rings mark three quarters, one half, and one quarter of the strongest link here (1%). In all, 1 collection shares two or more volumes with this one. A link means that the same volumes cite both, not that the same documents do.")

            // One with no partner under either measure, which no choice of the menu would change.
            for query in ["", "&measure=sharedDocuments"] {
                let alone = try await network("lot:66D199", query)
                #expect(alone.empty == ArchivalNetworkAnswer.Empty(
                    title: "No Links to Show",
                    detail: "No other collection is cited in two or more of the same volumes as Lot 66 D 199."), "\(query)")
            }

            let holder = try await network("lot:72D406", "&group=stateDepartment").dock.group
            #expect(holder?.detail == "The full graph shows 1 partner, and it’s in this group: Central Files, with 2 shared volumes.")
            #expect(holder?.toggle == "Show Only This Group")
            let weaker = try await network("lot:72D406", "&group=presidentialLibrary").dock.group
            #expect(weaker?.detail == "No partner in this group has a link strong enough to show. Lower “Show links above” to look for weaker ones.")
            let lowest = try await network("lot:72D406", "&group=presidentialLibrary&threshold=0.05").dock.group
            #expect(lowest?.detail == "No partner in this group has a link strong enough to show.")
            #expect(weaker?.toggle == nil && lowest?.toggle == nil, "a group with no partner has nothing to show alone")
        }
    }

    /// Where a picker's list stops, said with how to reach the rest, and not said of a list that has all it found.
    @Test func thePickersSayWhereTheyStop() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            func candidates(_ path: String) async throws -> ArchivalFocusCandidates {
                try decode(ArchivalFocusCandidates.self, try await client.execute(uri: "/api/v1/analytics/archives/\(path)", method: .get))
            }
            let cited = "The list stops at 200 collections, the ones that the most volumes cite. To find another, search for its name."
            let pointed = "The list stops at 200 collections, the ones with the most references. To find another, search for its name."
            for (path, stops) in [("network/candidates", cited), ("network/candidates?q=lot", cited), ("flows/candidates", pointed),
                                  ("flows/candidates?layer=toUnprinted", pointed)] {
                let list = try await candidates(path)
                #expect(list.candidates.count == 200 && list.stops == stops, "\(path): \(list.stops ?? "")")
            }
            let network = try await candidates("network/candidates")
            #expect(network.candidates.first?.caption == "Department of State · cited by 157 volumes")
            for (path, count) in [("network/candidates?q=whitman", 5), ("flows/candidates?q=whitman", 1), ("flows/candidates?layer=toUnprinted&q=whitman", 2)] {
                let list = try await candidates(path)
                #expect(list.candidates.count == count && list.stops == nil, "\(path): \(list.candidates.map(\.name))")
            }
            let single = try await candidates("flows/candidates?layer=toUnprinted&q=vienna%20legation")
            #expect(single.candidates.map(\.caption) == ["Other institutions · 1 reference"])
        }
    }

    /// A diagram of one reference says one in each of its places, one of none says which way nothing runs, and the notes under
    /// them count the volumes the diagrams draw from.
    @Test func theFlowsOfOneAndOfNone() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            func flows(_ focus: String?, _ query: String = "") async throws -> ArchivalFlowsAnswer {
                let id = focus?.addingPercentEncoding(withAllowedCharacters: .alphanumerics).map { "focus=\($0)&" } ?? ""
                return try decode(ArchivalFlowsAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/archives/flows?\(id)\(query)", method: .get))
            }
            let vienna = "txt:|vienna legation file", tokyo = "txt:|tokyo post file"
            let out = try await flows(vienna, "layer=toUnprinted&selected=lot%3A54F57")
            #expect(out.diagram?.countLabel == "1 destination" && out.diagram?.focusTotal == "1 reference")
            #expect(out.diagram?.caption == "Footnotes on documents from this collection cite unprinted material in other collections once.")
            #expect(out.diagram?.endpoints.map(\.accessibilityValue) == ["1 reference"])
            #expect(out.card?.title == "Vienna Legation Files → Lot 54F57")
            #expect(out.card?.detail == "1 citation, the only one that footnotes on this collection’s documents make to others.")
            let into = try await flows(tokyo, "direction=incoming&selected=lot%3A54D423")
            #expect(into.diagram?.countLabel == "1 origin")
            #expect(into.diagram?.caption == "1 reference runs from other collections to this one. A further 3 stay inside the collection itself and are excluded.")
            #expect(into.card?.detail == "1 reference, the only one that runs from other collections to this one.")

            for (query, sentence) in [
                ("direction=outgoing", "No reference runs from Vienna Legation Files to another collection."),
                ("direction=incoming", "No reference runs from another collection to Vienna Legation Files."),
                ("direction=incoming&layer=toUnprinted", "No footnote on a document from another collection names unprinted material in Vienna Legation Files."),
            ] {
                let nothing = try await flows(vienna, query)
                #expect(nothing.none == ArchivalFlowsAnswer.None(title: "No References to Show", detail: sentence), "\(query)")
                #expect(nothing.diagram == nil && nothing.card == nil && nothing.table == nil, "\(query)")
            }

            let printed = try await flows(nil).caveats.lines
            #expect(printed.first?.hasPrefix("Of these references, 94.6% are footnotes. ") == true, "\(printed)")
            #expect(printed.last?.hasPrefix("Across the series, 317 of the 553 volumes have a reference from one collection to another. The central-file classes left out of the diagrams carry 28,092 references over 15,079 pairs. ") == true, "\(printed)")
            let unprinted = try await flows(nil, "layer=toUnprinted").caveats.lines
            #expect(unprinted.first?.hasPrefix("The app found 19,612 citations to lot files and to collections in the presidential libraries, and matched 18,967 of them to a collection it knows. Of the series’ 553 volumes, ") == true, "\(unprinted)")
            #expect(unprinted.last?.hasPrefix("Of these citations, 7.8% come from an “Ibid.” that the app follows back. ") == true, "\(unprinted)")
        }
    }

    /// Your Library's counts, over source notes put in the index: how many volumes have one of how many indexed, how many more
    /// the series has, and the notes its list of collections can't count.
    @Test func yourLibrarysCounts() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: """
            INSERT INTO document_sources (volume_id, document_id, repository, lot_file, lot_file_norm, series_name, citation_era, raw_text)
            VALUES ('frus1961-63v06', 'd1', 'Department of State', '66 D 204', '66D204', 'Presidential Correspondence', 'lot_file',
                    'Source: Department of State, Presidential Correspondence: Lot 66 D 204. Secret.'),
                   ('frus1961-63v06', 'd2', 'Department of State', NULL, NULL, '761.13/11-1060', 'decimal',
                    'Source: Department of State, Central Files, 761.13/11–1060. Secret.');
            """)
        defer { withExtendedLifetime(fixture) {} }
        let volumes = fixture.server.resources.manifest.count
        try await fixture.app.test(.router) { client in
            let library = try decode(ArchivalLibraryAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/library", method: .get))
            #expect(library.empty == nil && library.intro
                    == "These charts count **your** library: 2 source notes, in 1 of the 2 volumes this server has indexed. The series has \(volumes - 2) more volumes.")
            #expect(library.composition.items.map(\.accessibilityValue) == ["1 document, 50%", "1 document, 50%"])
            #expect(library.bands.items.map(\.band) == ["1961–1968", "1961–1968"])
            #expect(library.collections.rows.map(\.name) == ["Presidential Correspondence: Lot 66 D 204"] && library.collections.rows.map(\.count) == ["1 doc"])
            #expect(library.collections.caption
                    == "This is the 1 collection your source notes name. Not counted among them: 1 note that cites the central files, which are filing systems, not collections.")

            // The files say whose volumes they count, a server's.
            let csv = try await client.execute(uri: "/api/v1/analytics/archives/export?chart=collections&timeZone=UTC", method: .get)
            let text = String(buffer: csv.body)
            #expect(csv.status == .ok && text.contains("Corpus: counts cover only the 2 volumes indexed on this server, not the entire FRUS series."), "\(text.prefix(1_500))")
            #expect(text.contains("Scope: counted from what this server has indexed. That is 2 source notes in the 1 indexed volume that carries any, out of the \(volumes) volumes FRUS Explorer offers."))
            #expect(text.hasSuffix("\nPresidential Correspondence: Lot 66 D 204,Department of State,1\n") && !text.contains("this device"), "\(text.suffix(300))")
        }

        // Source notes, and none that names a collection the app knows: the card has its sentence and nothing to list.
        let unknown = try await UserDataFixture(indexed: true, edits: """
            INSERT INTO document_sources (volume_id, document_id, series_name, citation_era, raw_text)
            VALUES ('frus1961-63v06', 'd1', 'Papers of Nobody at All', 'named_series', 'Source: Papers of Nobody at All.');
            """)
        defer { withExtendedLifetime(unknown) {} }
        try await unknown.app.test(.router) { client in
            let library = try decode(ArchivalLibraryAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/library", method: .get))
            #expect(library.empty == nil && library.intro.hasPrefix("These charts count **your** library: 1 source note, in 1 of the 2 volumes this server has indexed."))
            #expect(library.collections.rows.isEmpty && library.collections.caption
                    == "None of your volumes’ source notes names a collection the app recognizes. Not counted: 1 note that names something the app doesn’t recognize.")
            let csv = try await client.execute(uri: "/api/v1/analytics/archives/export?chart=collections&timeZone=UTC", method: .get)
            #expect(problemCode(csv) == "NOTHING_TO_EXPORT")
        }
    }

    /// An index whose source notes can't be read (PLAN's S42b): the page and its files say so, and not that the volumes have no
    /// source notes. The failure isn't kept, so whoever asks next reads the index again.
    @Test func yourLibraryWhoseSourceNotesCannotBeRead() async throws {
        let fixture = try await UserDataFixture(indexed: true, edits: "ALTER TABLE document_sources RENAME TO document_sources_away;")
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            for uri in ["library"] + ["composition", "bands", "collections"].map({ "export?chart=\($0)&timeZone=UTC" }) {
                let refused = try problem(try await client.execute(uri: "/api/v1/analytics/archives/\(uri)", method: .get), .internalServerError)
                #expect(refused.code == "SOURCE_NOTES_UNREAD", "\(uri)")
                #expect(refused.detail == "This server couldn’t read the source notes in its index. Try again in a moment. If this keeps happening, tell the person who runs it.")
            }
        }
        let server = fixture.server
        let served = try await ServedIndexProvider(state: server.state, resources: server.resources,
                                                   volumesDirectory: server.reader.volumesDirectory).served()
        await #expect(throws: APIProblem.self) {
            try await ArchivalLibraryRoutes.profile(served: served, resources: server.resources, logger: Logger(label: "test"))
        }
        #expect(await served.archivalLibrary.count == 0)
    }

    /// What About the Series says of its charts by decade (PLAN's S38a): every decade the years touch is drawn, whole, which
    /// the line under the chart and its files say where the years cut one; one decade is a bar; and a last decade of few
    /// volumes is said to have them.
    @Test func theSeriesDecades() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        try await fixture.app.test(.router) { client in
            func get<Answer: Decodable>(_ type: Answer.Type, _ path: String) async throws -> Answer {
                try decode(type, try await client.execute(uri: "/api/v1/about/\(path)", method: .get))
            }
            // The whole series: the 1860s are drawn, though 1860 is before the years, and the 1990s have one volume.
            let trend = try await get(SeriesGeographyAnswer.self, "geography").charts[0]
            #expect(trend.id == "trend" && trend.notes == ["The 1990s have one volume so far."], "\(trend.notes)")
            #expect(trend.marks.first?.x == "1860" && trend.marks.last?.x == "1990" && trend.domain == [1860, 1993] && trend.onlyDecade == nil)
            // A row for every region in every decade, so that no band stops short; the table leaves the zeros out.
            let nineties = trend.marks.filter { $0.x == "1990" }
            #expect(nineties.map(\.series) == GeographicRegion.ordered.map(\.displayName) && nineties.map(\.y).filter { $0 > 0 } == [1])
            #expect(trend.table?.rows.filter { $0.first == "1990" }.count == 1, "\(trend.table?.rows.last ?? [])")
            let sourcing = try await get(SeriesSourcingAnswer.self, "sourcing").charts
            #expect(sourcing.map(\.notes) == [["The 1990s have one volume so far."], [], []])
            #expect(sourcing[0].domain == [1861, 1993] && sourcing[2].domain == [1855, 1995], "the bars stand inside the plot")
            #expect(sourcing[1].marks.contains { $0.x == "Libraries" && $0.series == "Presidential and Other Libraries" })

            // Years that cut a decade: the line on whole decades, which the reader's years alone bring.
            let cut = "By decade, this chart counts whole decades, so it includes years outside 1933–1945."
            let war = try await get(SeriesGeographyAnswer.self, "geography?from=1933&to=1945").charts
            #expect(war[0].notes == [cut] && Set(war[0].marks.map(\.x)) == ["1930", "1940"] && war[0].domain == [1930, 1945])
            #expect(war[1].notes.isEmpty && war[2].notes.isEmpty, "the charts over the whole span ask nothing of the years")
            let warNotes = try await get(SeriesSourcingAnswer.self, "sourcing?from=1933&to=1945").charts
            #expect(warNotes.map(\.notes) == [[cut], [], [cut]] && warNotes[2].domain == [1925, 1945])
            // One decade, whole or cut: a bar at its first year with half a decade on each side.
            let fifties = try await get(SeriesGeographyAnswer.self, "geography?from=1950&to=1959").charts[0]
            #expect(fifties.onlyDecade == 1950 && fifties.domain == [1945, 1955] && fifties.notes.isEmpty && !fifties.marks.isEmpty)
            let sixties = try await get(SeriesSourcingAnswer.self, "sourcing?from=1961&to=1963").charts
            #expect(sixties[0].onlyDecade == 1960 && sixties[2].onlyDecade == 1960 && sixties[2].domain == [1955, 1965])
            #expect(sixties[0].notes == ["By decade, this chart counts whole decades, so it includes years outside 1961–1963."])
            // A scope's last decade is the scope's, and "so far" is said of the series' newest alone.
            let one = try await get(SeriesGeographyAnswer.self, "geography?subseries=1989-92").charts[0]
            #expect(one.notes == ["In this scope, the 1990s have one volume."] && one.onlyDecade == 1990, "\(one.notes)")
            let oneNotes = try await get(SeriesSourcingAnswer.self, "sourcing?subseries=1989-92").charts[0]
            #expect(oneNotes.notes == ["In this scope, the 1990s have one volume with source notes."], "\(oneNotes.notes)")
            // The 1900s have four volumes with source notes, but the years, not the series, end there.
            let older = try await get(SeriesSourcingAnswer.self, "sourcing?to=1909").charts[0]
            #expect(older.onlyDecade == 1900 && older.notes.isEmpty, "\(older.notes)")

            // The files say both, and that the figures don't depend on which volumes the server has indexed.
            func csv(_ query: String) async throws -> String {
                String(buffer: try await client.execute(uri: "/api/v1/about/export?\(query)&timeZone=UTC", method: .get).body)
            }
            for (query, chart) in [("dashboard=geography", "trend"), ("dashboard=sourcing", "mix")] {
                let whole = try await csv("\(query)&chart=\(chart)")
                #expect(whole.contains("The 1990s have one volume so far.") && !whole.contains("counted in whole decades"), "\(whole.prefix(1_500))")
                #expect(whole.contains("which volumes this server has indexed."), "\(query)")
                let narrowed = try await csv("\(query)&chart=\(chart)&from=1933&to=1945")
                #expect(narrowed.contains("1933–1945, counted in whole decades (1930–1949)") && !narrowed.contains("so far"), "\(narrowed.prefix(1_500))")
                let plate = try await get(AnalyticsPlate.self, "plate?\(query)&chart=\(chart)&from=1933&to=1945&timeZone=UTC")
                #expect(plate.lines.contains { $0.text.contains("The figure counts whole decades, so it includes years outside 1933–1945.") },
                        "\(plate.lines.map(\.text))")
            }
            #expect(try await csv("dashboard=sourcing&chart=density&from=1933&to=1945").contains("counted in whole decades (1930–1949)"))
            for query in ["dashboard=production&chart=lag", "dashboard=administrations&chart=documents"] {
                #expect(try await csv(query).contains("which volumes this server has indexed."), "\(query)")
            }
        }
    }

    /// What it says of a scope and of its counts (PLAN's S38a): a scope is called one, whatever it is; the counts at the foot
    /// are the catalogue's, whatever the scope; a scope whose volumes print no source notes says so and keeps its menu; and
    /// each count has its one and many forms.
    @Test func theSeriesScopesAndCounts() async throws {
        let fixture = try await UserDataFixture()
        defer { withExtendedLifetime(fixture) {} }
        let volumes = fixture.server.resources.manifest.count
        try await fixture.app.test(.router) { client in
            func get<Answer: Decodable>(_ type: Answer.Type, _ path: String) async throws -> Answer {
                try decode(type, try await client.execute(uri: "/api/v1/about/\(path)", method: .get))
            }
            let line = "These charts count only the volumes in your scope, “1961-63.” To see the rest, choose Whole series above."
            let production = try await get(SeriesProductionAnswer.self, "production")
            #expect(production.charts[2].caption
                    == "The series has grown to the \(volumes) volumes in the app’s catalog. Each is counted from the year it was printed.")
            #expect(production.caveats.lines.count == 1 && production.caveats.lines[0].contains("These charts cover the \(volumes) volumes the app"))
            let scoped = try await get(SeriesProductionAnswer.self, "production?subseries=1961-63")
            #expect(scoped.charts[2].caption == "The 27 volumes in this scope, each counted from the year it was printed.")
            #expect(scoped.caveats.lines == [line] + production.caveats.lines, "the foot's count is the catalogue's")
            let single = try await get(SeriesProductionAnswer.self, "production?subseries=1989-92")
            #expect(single.charts[2].caption == "The 1 volume in this scope, counted from the year it was printed.")
            let geography = try await get(SeriesGeographyAnswer.self, "geography")
            let scopedGeography = try await get(SeriesGeographyAnswer.self, "geography?subseries=1961-63")
            #expect(geography.caveats.lines[0].contains(" of the \(volumes) cataloged volumes carry a place tag that maps to a region."))
            #expect(geography.caveats.lines[0].contains("100%.") && !geography.caveats.lines[0].contains("%%"), "a percent sign written once")
            #expect(scopedGeography.caveats.lines == [line] + geography.caveats.lines)
            // A name's own period or comma goes inside its closing mark, and one that has a period of its own gets no second.
            let named = try await get(SeriesProductionAnswer.self, "production?volumes=frus1961-63v06&scopeLabel=Relations%20with%20the%20U.S.S.R.")
            #expect(named.caveats.lines[0].hasPrefix("These charts count only the volumes in your scope, “Relations with the U.S.S.R.” To see"))

            // The volumes for 1906 and earlier print no source notes: the page says so under its menu and its years.
            let early = try await get(SeriesSourcingAnswer.self, "sourcing?subseries=1861")
            #expect(early.empty == nil && early.charts.isEmpty && early.supportsScope && early.frame.isNarrowed)
            #expect(early.scopeEmpty == SeriesCaveats(title: "No Source Notes in This Scope", lines: [
                "No volume in this scope prints source notes. The volumes for 1906 and earlier have none. Choose another scope above."]))
            let noted = try await get(SeriesSourcingAnswer.self, "sourcing?subseries=1961-63")
            #expect(noted.scopeEmpty == nil && noted.charts.count == 3)
            #expect(noted.caveats.lines.last?.contains("Coverage spans 27 of the \(volumes) cataloged volumes.") == true)

            // The list of collections: how many of how many, whose, and their share of the source notes.
            func footnotes(_ query: String) async throws -> [String] {
                try await get(SeriesSourcingAnswer.self, "sourcing\(query)").topCollections.footnotes
            }
            func holds(_ text: String?, _ start: String, _ end: String) -> Bool { text?.hasPrefix(start) == true && text?.hasSuffix(end) == true }
            let whole = try await footnotes("")
            #expect(holds(whole.first, "The list shows 12 of the ", "% of its source notes.") && whole.first?.contains(" collections that the whole series draws on. Together they account for ") == true, "\(whole)")
            let era = try await footnotes("?from=1948&to=1960")
            #expect(holds(era.first, "The list shows 12 of the ", "% of those volumes’ source notes.") && era.first?.contains(" collections that the volumes for 1948–1960 draw on. Together they account for ") == true, "\(era)")
            #expect(era.count == 2 && holds(era.last, "The ranking leaves out the Central Files cited without years, which ", ". To see both, open Archival Analytics."), "\(era)")
            #expect(try await footnotes("?subseries=1961-63").first?.contains(" that the volumes in this scope draw on.") == true)
            #expect(try await footnotes("?subseries=1989-92").first?.contains(" that the volume in this scope draws on.") == true)
            #expect(try await footnotes("?subseries=1961-63&from=1961&to=1968").first?.contains(" that this scope’s volumes for 1961–1968 draw on.") == true)

            // The administrations: a term whose every document in the scope is dated to a span has a bar, and no volume until
            // those documents count.
            let kennedy = try #require(try await get(SeriesAdministrationsAnswer.self, "administrations?subseries=1952-54&administration=kennedy").detail)
            #expect(kennedy.focus == "kennedy" && kennedy.volumes.isEmpty)
            #expect(kennedy.volumesEmpty
                    == "In this scope, this administration’s documents are all dated to a span of days. To list their volumes, turn on **Include documents dated to a span**.")
            let counted = try await get(SeriesAdministrationsAnswer.self, "administrations?subseries=1952-54&administration=kennedy&editorialNotes=true")
            #expect(counted.toggle.title == "Include documents dated to a span" && counted.toggle.isOn)
            #expect(counted.detail?.volumesEmpty == nil && counted.detail?.volumes.map(\.documents) == ["12 documents"])
            #expect(counted.detail?.stats.map(\.value).contains("12 (0 dated to one day, and 12 to a span)") == true, "\(counted.detail?.stats ?? [])")
            #expect(counted.caveats.lines.first
                    == "These charts count only the volumes in your scope, “1952-54.” An administration’s coverage span isn’t shown, because the app has it only for the whole series. To see the rest, choose Whole series above.")
            let lincoln = try await get(SeriesAdministrationsAnswer.self, "administrations?subseries=1865&administration=lincoln")
            #expect(lincoln.detail?.volumes.first { $0.id == "frus1865p4" }?.documents == "1 document", "\(lincoln.detail?.volumes ?? [])")
            #expect(lincoln.charts.map(\.title) == ["Documents per administration", "Volumes per Year in Office"])
        }
    }

    /// Each derivation is computed once for its scope and kept for the bundle, as the app's views keep what they loaded.
    @Test func theDerivationsAreKeptOncePerBundle() async throws {
        let resources = try TestResources.value().withOwnCatalogueOverlay()
        let bundle = resources.bundledAnalytics
        let whole = try await ArchivalAnalyticsRoutes.collections(.whole, resources: resources)
        let again = try await ArchivalAnalyticsRoutes.collections(.whole, resources: resources)
        #expect(await bundle.collections.count == 1 && whole.volumesPlaced == again.volumesPlaced)
        // A scope's volumes in another order are the same scope.
        _ = try await ArchivalAnalyticsRoutes.collections(ArchivalScope(volumeIds: ["frus1961-63v06", "frus1894Nicaragua"], label: "A"), resources: resources)
        _ = try await ArchivalAnalyticsRoutes.collections(ArchivalScope(volumeIds: ["frus1894Nicaragua", "frus1961-63v06"], label: "B"), resources: resources)
        #expect(await bundle.collections.count == 2)
        let scope = SeriesScopeAsk(volumeIds: ["frus1961-63v06"], label: "One")
        _ = try await AboutSeriesRoutes.production(scope, resources: resources)
        _ = try await AboutSeriesRoutes.production(scope, resources: resources)
        _ = try await AboutSeriesRoutes.production(.whole, resources: resources)
        #expect(await bundle.production.count == 2)
    }

    /// The words the views write around the kit's numbers, at the sizes the fixtures do not reach.
    @Test func theViewsWords() throws {
        #expect(ArchivalCounts.shareText(0.004, locale: SearchItem.locale) == "under 1%")
        #expect(ArchivalCounts.shareText(0.05, locale: SearchItem.locale) == "5.0%")
        #expect(ArchivalCounts.shareText(0.256, locale: SearchItem.locale) == "26%")
        #expect(ArchivalLibraryView.percentString(1, of: 0) == "0%")
        #expect(ArchivalLibraryView.percentString(1, of: 3) == "33.3%")
        #expect(ArchivalNetworkView.thresholds.first == 0.05 && ArchivalNetworkView.thresholds.last == 0.6 && ArchivalNetworkView.thresholds.count == 12)
        // The volumes of the series the index lacks, a volume of the reader's own being none of them.
        #expect(ArchivalLibraryView.seriesVolumesNotIndexed(["a", "mine"], scopableVolumeIds: ["a", "b"]) == 1)
        #expect(ArchivalLibraryView.seriesVolumesNotIndexed(["a", "b", "mine"], scopableVolumeIds: ["a", "b"]) == 0)
        #expect(ArchivalLibraryView.seriesVolumesNotIndexed(["a"], scopableVolumeIds: []) == nil, "with no catalogue there is no count")
        #expect(ArchivalFlowsView.seriesVolumes(1) == "the 1 volume" && ArchivalFlowsView.seriesVolumes(1_250) == "the 1,250 volumes")
        // A name whose last word is an abbreviation keeps its period inside a sentence, and the sentence's own is its last.
        let council = "National Security Council, Washington D.C."
        #expect(ArchivalFlowsView.noFlowsSentence(layer: .toUnprinted, direction: .outgoing, focus: council)
                == "No footnote on a document from National Security Council, Washington D.C. names unprinted material in another collection.")
        #expect(ArchivalFlowsView.noFlowsSentence(layer: .betweenPrinted, direction: .incoming, focus: council)
                == "No reference runs from another collection to National Security Council, Washington D.C.")
        // Two presidents of one name are told apart by their first years, on the axis and in the picker.
        let profiles = try #require(TestResources.value().administrationProfiles)
        let data = AdministrationProfilesData(index: profiles, includeEditorialNotes: false, scopeVolumeIds: nil)
        let labels = AdministrationProfilesView.axisLabels(for: data.profiles)
        #expect(labels["cleveland-1"] == "Cleveland 1885" && labels["cleveland-2"] == "Cleveland 1893" && labels["wilson"] == "Wilson")
        let resources = try TestResources.value()
        let ask = SeriesAsk(dashboard: .administrations, start: 1861, end: 2026, scope: .whole)
        let view = AdministrationProfilesView(ask: ask, data: data, resources: resources)
        let cleveland = try #require(data.profiles.first { $0.id == "cleveland-1" })
        #expect(view.pickerLabel(for: cleveland) == "Grover Cleveland (1885–1889)")
        if let open = data.profiles.first(where: { $0.end == nil }) {
            #expect(view.termText(open).hasSuffix("–present"))
        }
        // The scope bar's decades: each subseries under the decade its first year begins.
        let groups = SeriesScopeBar.decadeGroups(resources.manifest)
        #expect(groups.first?.label == "1860s" && groups.map(\.decade) == groups.map(\.decade).sorted())
        #expect(groups.flatMap(\.buckets).map(\.subseries).contains("1961-63"))
    }
}
