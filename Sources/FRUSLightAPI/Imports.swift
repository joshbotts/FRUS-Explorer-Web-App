// POST /api/v1/me/import and GET /api/v1/me/import/{id} (PLAN's S16c): a Mac JSON export, sent as the
// request's body, imported into the user's store as a job, and its report. The file's format version
// is read at once, so a file that is not an export, or of a version the server does not read, is
// refused before it waits; the rest, its reading by the kit as an import reads it and the kit's plan of
// it against what the user holds (`MacImport`, since #1915's follow-up), is the job's.
// A user has one import at a time. What each job did is kept while the server runs, under an id of
// its own, so that after a restart an old id names no import rather than another. Since S20d the job
// is a row of the server's queue too, under the same id, in two steps, the file's reading and its
// writing, between which an admin may stop it; the row keeps the server's own sentences, never what
// the file holds, and outlives a restart, while the report stays the user's, and the process's.

import FRUSCoreKit
import FRUSLightCore
import Foundation
import Hummingbird
import NIOCore

/// An import of a Mac JSON export, and where it is.
public struct ImportStatus: Codable, Equatable, Sendable, ResponseEncodable {
    /// A UUID, new for each import.
    public var id: String
    /// `queued` behind another job, `running`, `succeeded` with its report, or `failed` with why, as
    /// when an admin stopped it (`IMPORT_CANCELLED`).
    public var state: State

    public enum State: String, Codable, Equatable, Sendable { case queued, running, succeeded, failed }
    /// The file's `formatVersion`, which was read before the job was queued.
    public var formatVersion: Int
    public var report: ResearchImportReport?
    /// Why the import failed, as a problem's `code` and `detail`.
    public var problem: ImportProblem?
    /// What an import into a team's space left out of the file (PLAN's S38c), once it has read it; none, and no key, for
    /// an import into one's own space.
    public var leftOut: ImportLeftOut?

    /// Each field, a report and a problem with none as null; what a team's import left out where it is one.
    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(state, forKey: .state)
        try container.encode(formatVersion, forKey: .formatVersion)
        try container.encode(report, forKey: .report)
        try container.encode(problem, forKey: .problem)
        try container.encodeIfPresent(leftOut, forKey: .leftOut)
    }
}

/// What an import into a team's space leaves out of a file (PLAN's S38c): what is each person's own, their history and
/// their preferences, and each saved search's last run, which a member keeps for themselves; and the corrections of the
/// index, which are the whole server's. Each count is of the file's records, and `detail` says it in a sentence.
public struct ImportLeftOut: Codable, Equatable, Sendable {
    /// The documents the file says were read, its searches and its exports.
    public var readingHistory: Int
    public var searchHistory: Int
    public var exportHistory: Int
    /// Its sets of synced preferences.
    public var preferences: Int
    /// The saved searches whose last run it carries.
    public var savedSearchRuns: Int
    /// Its corrections of a classification or of the people.
    public var corrections: Int
    public var detail: String

    init(_ envelope: ResearchDataEnvelope) {
        readingHistory = envelope.readingHistory.count
        searchHistory = envelope.searchHistory.count
        exportHistory = envelope.exportHistory.count
        preferences = envelope.syncedPreferences.count
        savedSearchRuns = envelope.savedSearches.filter {
            $0.lastRunAt != nil || $0.matchCountAtLastRun != nil || $0.indexedVolumeCountAtLastRun != nil
        }.count
        corrections = envelope.classificationOverrides.count + envelope.personClusterOverrides.count
        func count(_ n: Int, _ one: String, _ many: String) -> String? { n == 0 ? nil : n == 1 ? "1 \(one)" : "\(grouped(n)) \(many)" }
        let parts = [count(readingHistory, "document read", "documents read"), count(searchHistory, "search", "searches"),
                     count(exportHistory, "export", "exports"), preferences > 0 ? "the preferences" : nil,
                     count(savedSearchRuns, "saved search's last run", "saved searches' last runs"),
                     count(corrections, "correction of the index", "corrections of the index")].compactMap { $0 }
        let rule = "An import into a team's space takes the research in the file, and leaves out what is each person's own, the history, the preferences and each saved search's last run, and the corrections of the index, which are the whole server's."
        detail = parts.isEmpty ? rule + " This file held none of them."
            : rule + " From this file it left out " + Self.joined(parts) + "."
    }

    /// "a", "a and b", "a, b and c", as the web writes a list.
    static func joined(_ parts: [String]) -> String {
        parts.count < 2 ? parts.joined() : parts.dropLast().joined(separator: ", ") + " and " + parts[parts.count - 1]
    }
}

/// Why an import failed.
public struct ImportProblem: Codable, Equatable, Sendable {
    public var code: String
    public var detail: String
}

/// Each import's status while the server runs, by its id, each the space's it imports into, and read by the person who
/// made it alone: in a team's space, what the import left out counts what was each person's own in its file (PLAN's S38c).
actor ResearchImports {
    private var imports: [String: (user: String, by: String, status: ImportStatus)] = [:]
    /// The ids in the order the imports began.
    private var order: [String] = []
    /// How many finished imports are kept, the oldest forgotten first.
    private let kept = 50
    /// The users whose research an admin is erasing (PLAN's S20d), whom no import begins for meanwhile.
    private var erasing: Set<String> = []

    /// A new import into the space `user`, queued; nil while another into it is queued or running, or while an admin
    /// erases its research or deletes its team: a team's imports are kept by the team's id (PLAN's S38c).
    func begin(for user: String, by person: String, formatVersion: Int) -> ImportStatus? {
        guard !erasing.contains(user), !isImporting(user) else { return nil }
        let status = ImportStatus(id: UUID().uuidString, state: .queued, formatVersion: formatVersion, report: nil, problem: nil)
        imports[status.id] = (user, person, status)
        order.append(status.id)
        let finished = order.filter { [.succeeded, .failed].contains(imports[$0]?.status.state) }
        for id in finished.dropLast(kept) { imports[id] = nil }
        order.removeAll { imports[$0] == nil }
        return status
    }

    private func isImporting(_ user: String) -> Bool {
        imports.values.contains { $0.user == user && [.queued, .running].contains($0.status.state) }
    }

    /// Holds off `user`'s imports while an admin erases their research: false, holding nothing, while an
    /// import of theirs is queued or running, or another erasure of theirs is under way.
    func beginErasure(of user: String) -> Bool {
        guard !erasing.contains(user), !isImporting(user) else { return false }
        erasing.insert(user)
        return true
    }

    func endErasure(of user: String) { erasing.remove(user) }

    func run(_ id: String) { imports[id]?.status.state = .running }

    func succeed(_ id: String, with report: ResearchImportReport) {
        imports[id]?.status.state = .succeeded
        imports[id]?.status.report = report
    }

    func leftOut(_ id: String, _ leftOut: ImportLeftOut) { imports[id]?.status.leftOut = leftOut }

    func fail(_ id: String, with problem: ImportProblem) {
        imports[id]?.status.state = .failed
        imports[id]?.status.problem = problem
    }

    /// The import, if it is into the space `user` and `person` made it; an id in any case names it.
    func status(_ id: String, of user: String, by person: String) -> ImportStatus? {
        guard let entry = imports[TagReferences.normalized(id) ?? id], entry.user == user, entry.by == person else { return nil }
        return entry.status
    }
}

enum ImportRoutes {
    static func add(to me: RouterGroup<APIRequestContext>, services: UserDataServices, leads: ProjectLeadsQueue,
                    indexer: LibraryIndexer? = nil) {
        let store = services.store
        let imports = services.imports
        let jobs = services.jobs
        let limit = services.importLimit

        me.post("import") { request, context -> EditedResponse<ImportStatus> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let data = try await body(of: request, limit: limit)
            // Read off the cooperative pool, as the parse reads the whole file.
            let version: Int
            do {
                version = try await Blocking.run { try MacImport.formatVersion(of: data) }
            } catch let error as MacImportError {
                throw error.problem
            }
            guard let status = await imports.begin(for: access.space.id, by: access.person.id, formatVersion: version) else {
                throw APIProblem(.conflict, code: "IMPORT_IN_PROGRESS",
                                 detail: access.isOwn ? "An import of yours is under way: its report comes before another can start."
                                     : "An import into the team's research is under way: its report comes before another can start.")
            }
            // An instance's corrections change the index every user shares: a curator imports them, into their own space.
            let curator = access.person.roles.contains(.curator) && access.isOwn
            let (space, inTeam, importer) = (access.space.id, !access.isOwn, access.person.id)
            do {
                _ = try await jobs.submit(.researchImport, subject: "A Mac JSON export, format \(version)", requestedBy: access.person.id,
                                          id: status.id, onCancel: {
                    await imports.fail(status.id, with: ImportProblem(code: "IMPORT_CANCELLED", detail: cancelledDetail))
                }) { job in
                    await imports.run(status.id)
                    do {
                        try await job.step("Reading the export")
                        var file = try await Blocking.run { try MacImport.file(of: data, formatVersion: version) }
                        // Into a team's space, the research alone (PLAN's S38c), and the status says what was left out.
                        if inTeam {
                            await imports.leftOut(status.id, ImportLeftOut(file.envelope))
                            file = try MacImport.teamsPart(of: file)
                        }
                        // One transaction writes it all, so from here it runs to its end.
                        try await job.commit()
                        await job.progress("Writing its records into \(space)'s research")
                        let imported = file
                        // Each record it makes or replaces names the person who imported it (S38d).
                        let edit = RecordEdit(by: importer, at: services.now())
                        let report = try await Blocking.run {
                            try MacImport.run(imported, into: store, for: space, includingInstanceWide: curator, by: edit)
                        }
                        await imports.succeed(status.id, with: report)
                        // Suggested Next from what came in (PLAN's S23d): each project's, queued behind this job.
                        await leads.refreshAfterImport(of: space)
                        // The Mac's corrections a curator brought, given to a Standalone server's index (PLAN's S21g).
                        if curator, report.types.contains(where: {
                            ["PersonClusterOverride", "DocumentClassificationOverride"].contains($0.type) && $0.added + $0.replaced > 0
                        }) {
                            if let indexer, FileManager.default.fileExists(atPath: await indexer.liveIndex.path) {
                                _ = try? await indexer.applyCorrections(requestedBy: access.person.id, all: true)
                            }
                        }
                        return jobLine(report, for: space)
                    } catch is JobCancelled {
                        await imports.fail(status.id, with: ImportProblem(code: "IMPORT_CANCELLED", detail: cancelledDetail))
                        throw JobCancelled()
                    } catch {
                        await imports.fail(status.id, with: problem(error))
                        throw JobFailed(jobMessage(error))
                    }
                }
            } catch {
                await imports.fail(status.id, with: problem(error))
                throw APIProblem(.serviceUnavailable, code: "IMPORT_NOT_QUEUED",
                                 detail: "The import could not be queued, since the server could not keep its job: try again in a moment.")
            }
            let location = access.location("import/\(status.id)", context)
            return EditedResponse(status: .accepted, headers: [.location: location, .cacheControl: "no-store"], response: status)
        }

        me.get("import/:importId") { request, context -> EditedResponse<ImportStatus> in
            try FormQuery(request.uri.query).refuseUnknown([])
            let access = try context.requireAccess()
            let id = try context.parameters.require("importId")
            guard let status = await imports.status(id, of: access.space.id, by: access.person.id) else {
                throw APIProblem(.notFound, code: "IMPORT_NOT_FOUND", detail: "You have no import with the id \(id).")
            }
            return EditedResponse(headers: [.cacheControl: "no-store"], response: status)
        }
    }

    /// The request's body, the export, of `limit` bytes at most.
    private static func body(of request: Request, limit: Int) async throws -> Data {
        do {
            return Data(buffer: try await request.body.collect(upTo: limit))
        } catch is NIOTooManyBytesError {
            throw JSONBody.tooLarge(limit)
        } catch let error as HTTPError where error.status == .contentTooLarge {
            throw JSONBody.tooLarge(limit)
        }
    }

    /// What the user's status says of an import an admin stopped.
    static let cancelledDetail = "An admin stopped this import before it wrote anything, and nothing of it was kept. Import the file again to bring it in."

    /// The line a finished import's job ends with, in the admin's Jobs list: how many records came in
    /// and how many replaced an older copy, which says nothing of what they hold.
    static func jobLine(_ report: ResearchImportReport, for user: String) -> String {
        let added = report.types.reduce(0) { $0 + $1.added }
        let replaced = report.types.reduce(0) { $0 + $1.replaced }
        func records(_ count: Int) -> String { count == 1 ? "1 record" : "\(grouped(count)) records" }
        return "Imported into \(user)'s research: \(records(added)) came in, and \(records(replaced)) replaced an older copy"
    }

    /// The `error` a failed import's job keeps: the problem's code and the server's sentence for it,
    /// never a decoder's or the store's words, which may quote what the file holds.
    static func jobMessage(_ error: any Error) -> String {
        switch error {
        case MacImportError.unsupportedVersion(let version):
            "UNSUPPORTED_FORMAT_VERSION: the export is format version \(version), which this server does not read."
        case is MacImportError:
            "INVALID_EXPORT: the export's records could not be read, and nothing of it was kept."
        default:
            "IMPORT_FAILED: the import could not be written, and nothing of it was kept."
        }
    }

    /// A failed job's problem, as an answer would give it.
    static func problem(_ error: any Error) -> ImportProblem {
        let problem = (error as? MacImportError)?.problem
            ?? APIProblem(.internalServerError, code: "IMPORT_FAILED",
                          detail: "The import could not be written, and nothing of it was kept: \(error)")
        return ImportProblem(code: problem.code, detail: problem.detail)
    }
}
