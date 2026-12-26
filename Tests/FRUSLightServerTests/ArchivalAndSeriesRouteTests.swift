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
            #expect(collections.denominator?.sentence.contains(" in 1948–1960. The 12 rows below account for ") == true, "\(collections.denominator?.sentence ?? "")")
            let kennedy = try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives?administration=kennedy&band=2", method: .get))
            #expect(kennedy.scope.label == "John F. Kennedy" && kennedy.scope.isNarrowed)
            #expect(kennedy.denominator?.sentence.contains("John F. Kennedy, 1961–1968.") == true, "\(kennedy.denominator?.sentence ?? "")")
            let classes = try decode(ArchivalCollectionsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives?lens=centralFileClasses&band=0", method: .get))
            #expect(classes.umbrella == nil && classes.ranking.title == "Top central-file classes by era")
            let units = try decode(ArchivalUnitsAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/units", method: .get))
            #expect(units.title == "Every Unit" && units.rows.first?.rank == "1." && units.rows.count > 12)

            let network = try decode(ArchivalNetworkAnswer.self, try await client.execute(uri: "/api/v1/analytics/archives/network", method: .get))
            #expect(network.focus != nil && !network.nodes.isEmpty && network.layout?.width == 720 && network.threshold == 0.25)
            #expect(network.labels.first?.id == network.focus?.id && network.labels.first?.isFocus == true, "the focus's label is placed first")
            #expect(network.sectors.map(\.start) == [180, 270, 0, 90] && network.dock.title == "Select a node to see the link")
            let candidates = try decode(ArchivalFocusCandidates.self, try await client.execute(uri: "/api/v1/analytics/archives/network/candidates?q=lot", method: .get))
            #expect(!candidates.candidates.isEmpty && candidates.candidates.count <= 200 && candidates.title == "Focus Collection")
            if let partner = network.nodes.first, let focus = network.focus {
                let id = focus.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""
                let shown = try decode(ArchivalNetworkAnswer.self, try await client.execute(
                    uri: "/api/v1/analytics/archives/network?focus=\(id)&selected=\(partner.id.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? "")",
                    method: .get))
                #expect(shown.dock.node?.id == partner.id && shown.dock.node?.detail.contains("cite both") == true)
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
            #expect(library.composition.title == "Where your documents come from" && library.footer.title == "Measured here")

            for (chart, query) in [("ranking", ""), ("units", "&band=0"), ("network", ""), ("flows", ""), ("composition", "")] {
                let csv = try await client.execute(uri: "/api/v1/analytics/archives/export?chart=\(chart)\(query)&timeZone=UTC", method: .get)
                if chart == "composition", library.empty != nil {
                    #expect(problemCode(csv) == "NOTHING_TO_EXPORT", "an empty library exports nothing")
                    continue
                }
                #expect(csv.status == .ok && String(buffer: csv.body).hasPrefix("# "), "\(chart)")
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
            #expect(selected.denominator?.sentence.contains(" in Selected volumes, 1961–1968.") == true, "\(selected.denominator?.sentence ?? "")")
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
            #expect(seriesCSV.status == .ok && String(buffer: seriesCSV.body).hasPrefix("# "))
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
        #expect(ArchivalAnalyticsView.shareText(0.004) == "under 1%")
        #expect(ArchivalAnalyticsView.shareText(0.05) == "5.0%")
        #expect(ArchivalAnalyticsView.shareText(0.256) == "26%")
        #expect(ArchivalLibraryView.percentString(1, of: 0) == "0%")
        #expect(ArchivalLibraryView.percentString(1, of: 3) == "33.3%")
        #expect(ArchivalNetworkView.thresholds.first == 0.05 && ArchivalNetworkView.thresholds.last == 0.6 && ArchivalNetworkView.thresholds.count == 12)
        #expect(ArchivalNetworkView.dockSummarySentence(drawn: 1, aboveThreshold: 1, strongest: "100%")
                == "1 of the 1 node above the current threshold drawn. Distance from the center shows link strength. The dashed rings mark three quarters, one half, and one quarter of the strongest link here (100%).")
        #expect(ArchivalNetworkView.dockSummarySentence(drawn: 24, aboveThreshold: 1_250, strongest: "1,234").hasPrefix("24 of the 1,250 nodes above"))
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
