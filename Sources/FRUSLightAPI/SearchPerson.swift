// The person a search is for, found as the index numbers people now. The index numbers everyone again each time a volume is
// added or removed, or people are merged or separated (`IndexingPipeline.consolidatePersonRollup`), so the number a search
// keeps comes to be someone else's. What it keeps beside the number does not move: the name it shows, and, in a search saved
// here, one of the person's own entries in a volume's list of persons. So each time a search for a person runs, they are
// found again by those, with the kit's `PersonMentionStore.person(rollupId:name:anchor:)`, and where no volume here names
// them the search finds nothing. The rule is the app's (FRUS-Explorer#2210): `PersonRollupRefresh.filterToRun(_:listed:of:using:)`
// as `SearchParameters.findingPerson(using:)` applies it, app code mirrored, which SearchSetParityTests holds to its source.
// Every search here goes through it: one that an address says in `SearchUsers.inside`, and a saved one wherever it is run,
// counted or recalled. So does everyone an address of Person Analytics keeps (`KeptPerson`, PLAN's S42a).

import FRUSCoreKit
import Foundation

/// Someone an address outside Search keeps: the number the index gave them when it was made, and their name. An address made
/// before they had names has the number alone, and is for whoever has it now.
struct KeptPerson: Hashable, Sendable {
    let rollupId: Int
    let name: String?

    /// The name in quotation marks, for a sentence, which has marks of its own: without the comma that a few of the volumes'
    /// lists leave at a name's end, as in “Rogers, William P. “Bill,””.
    var quotedName: String? {
        guard var name else { return nil }
        if name.hasSuffix(",”") {
            name.removeLast(2)
            name.append("”")
        } else if name.hasSuffix(",") {
            name.removeLast()
        }
        return "“\(name)”"
    }
}

/// A search with its person found among those the served index holds.
struct SearchPerson: Sendable {
    /// Whom the index holds for a search.
    enum Standing: Sendable {
        /// The search is for no one, or holds a volume's id that doesn't stand for one person here, by which it runs as it is.
        case noPerson
        /// The person, by the number they have now.
        case found
        /// No volume here names them.
        case notHere
        /// The volumes list people whom the index has yet to gather, as a new server's has until its first are indexed.
        case notGathered
    }

    /// The number a search runs with where the index finds no one for it (`PersonFilterBinding.personNotOnDevice`). No one
    /// has it, so the search finds nothing, where one without it would find everyone's documents under the person's name.
    static let nobody = -1

    /// The search to run.
    let parameters: SearchParameters
    let standing: Standing
    /// The person's own name as the index has it now, or nil where it finds no one.
    let name: String?

    init(_ parameters: SearchParameters, _ standing: Standing, name: String? = nil) {
        self.parameters = parameters
        self.standing = standing
        self.name = name
    }

    /// Whether `parameters` are for a person, by a number or by a volume's id.
    static func isNamed(in parameters: SearchParameters) -> Bool {
        parameters.personRollupId != nil || volumesId(in: parameters) != nil
    }

    /// `parameters` with their person found among `people`:
    ///
    /// - found, the search takes their number and the entry to find them by next time, its own where that is one of theirs.
    ///   It keeps the name it was given, unless it had an entry and they have another number now: then it takes the person's
    ///   own, since a merge can have changed it, as one given no name does;
    /// - not here, or not gathered yet, it keeps its name and its entry, and finds nothing;
    /// - by a volume's id in place of a number, as a search saved by FRUS Explorer 1.0 or 1.1 can hold one, it takes the
    ///   person the id stands for, where it stands for one. Where it stands for several, only the reader knows whom they
    ///   meant, and the search runs by the id, as it always has.
    ///
    /// The app runs a search by the number it holds where its index can't be read. Here such a read throws, since that number
    /// can be someone else's.
    static func find(_ parameters: SearchParameters, among people: PersonMentionStore) async throws -> SearchPerson {
        var found = parameters
        found.personRef = volumesId(in: parameters)
        guard let number = parameters.personRollupId else {
            guard let id = found.personRef else {
                // An entry alone is no one's filter.
                found.personAnchor = nil
                return SearchPerson(found, .noPerson)
            }
            let holders = try await people.people(withEntry: id, in: parameters.personAnchor?.volumeId, named: parameters.personLabel)
            guard holders.count == 1, let only = holders.first else { return SearchPerson(found, .noPerson) }
            found.personRef = nil
            found.personRollupId = only.person.rollupId
            found.personAnchor = only.anchor
            found.personLabel = only.person.entry.name
            return SearchPerson(found, .found, name: only.person.entry.name)
        }
        let match: PersonNameMatch?
        do {
            match = try await people.person(rollupId: number, name: parameters.personLabel, anchor: parameters.personAnchor)
        } catch PersonMentionError.noPeople {
            // The kit says this of volumes that list no one, too.
            found.personRollupId = nobody
            return SearchPerson(found, try await PersonNames.isGathering(people) ? .notGathered : .notHere)
        }
        guard let match, let current = match.person.rollupId else {
            found.personRollupId = nobody
            return SearchPerson(found, .notHere)
        }
        let name = match.person.entry.name
        found.personRollupId = current
        found.personAnchor = match.anchor
        if isNameless(parameters) || (parameters.personAnchor != nil && current != number) { found.personLabel = name }
        return SearchPerson(found, .found, name: name)
    }

    /// The person `kept` is for, found as a search for them finds them.
    static func find(_ kept: KeptPerson, among people: PersonMentionStore) async throws -> SearchPerson {
        var parameters = SearchParameters()
        parameters.personRollupId = kept.rollupId
        parameters.personLabel = kept.name
        return try await find(parameters, among: people)
    }

    /// What `run` gives for `parameters` with their person found among `people`. A Standalone server can number everyone
    /// again while a search runs, between the number's being found and the documents' being read, so the person is found once
    /// more after it, and the search is run again wherever their number moved: what is kept of a search, a count or a set of
    /// documents, is never someone else's.
    static func running<Answer>(_ parameters: SearchParameters, among people: PersonMentionStore,
                                _ run: (SearchPerson) async throws -> Answer) async throws -> Answer {
        var person = try await find(parameters, among: people)
        while true {
            let answer = try await run(person)
            let now = try await find(parameters, among: people)
            if now.parameters.personRollupId == person.parameters.personRollupId { return answer }
            person = now
        }
    }

    /// What `run` gives for whom `find` finds, and over again for as long as `find` finds them otherwise once `run` is done,
    /// for a screen of people that is no search: as with a search (`running(_:among:_:)`), one person's documents would
    /// otherwise be shown under another's name.
    static func settled<Found: Equatable, Answer>(_ find: () async throws -> Found,
                                                  _ run: (Found) async throws -> Answer) async throws -> Answer {
        var found = try await find()
        while true {
            let answer = try await run(found)
            let now = try await find()
            if now == found { return answer }
            found = now
        }
    }

    /// `parameters` as a search saved now keeps them: with their person's number and name as the index has them, and an entry
    /// of theirs, which tells them from anyone who shares their name; and as they are where it finds no one, or can't be read.
    ///
    /// The entry is the one most documents name them by, where the app keeps the first of them in order of volume. A curator
    /// can separate an entry that isn't the person's, and it can keep their name: a search that held that one would go with
    /// it, since the kit reads the entry before the number.
    static func saving(_ parameters: SearchParameters, among people: PersonMentionStore?) async -> SearchParameters {
        guard isNamed(in: parameters), let people else { return parameters }
        let kept = try? await running(parameters, among: people) { person -> SearchParameters in
            guard person.standing == .found, let number = person.parameters.personRollupId else { return parameters }
            var kept = person.parameters
            if kept.personAnchor != parameters.personAnchor, let entry = try await mainEntry(of: number, among: people) {
                kept.personAnchor = entry
            }
            return kept
        }
        return kept ?? parameters
    }

    /// The entry most documents name the person numbered `number` by: of those that as many do, the first in order of volume.
    private static func mainEntry(of number: Int, among people: PersonMentionStore) async throws -> PersonRollupAnchor? {
        var main: (entry: PersonRollupAnchor, documents: Int)?
        let entries = try await people.members(forRollupId: number).map { PersonRollupAnchor(volumeId: $0.volumeId, ref: $0.entry.ref) }
        for entry in entries.sorted(by: { ($0.volumeId, $0.ref) < ($1.volumeId, $1.ref) }) {
            let documents = try await people.documentCount(volumeId: entry.volumeId, ref: entry.ref)
            if documents > main?.documents ?? -1 { main = (entry, documents) }
        }
        return main?.entry
    }

    /// `parameters` as an address says them, which gives a person's number and name and has no field for their entry: their
    /// number now, and a name that finds them by itself, their own where the one kept doesn't, as after a correction to the
    /// volume it came from. Where the index finds no one, or none is served, the number and the name are those kept, for the
    /// search to look for them again; one kept with an entry and no name says no one's number, since by the kept number alone
    /// it would find whoever has it.
    static func recalling(_ parameters: SearchParameters, among people: PersonMentionStore?) async -> SearchParameters {
        var said = parameters
        said.personRef = volumesId(in: parameters)
        guard isNamed(in: said) else { return said }
        if let people, let person = try? await find(said, among: people), person.standing == .found,
           let number = person.parameters.personRollupId {
            said = person.parameters
            let named = try? await people.person(rollupId: number, name: said.personLabel, anchor: nil)
            if named?.person.rollupId != number { said.personLabel = person.name }
        } else if said.personRollupId != nil, said.personAnchor != nil, isNameless(said) {
            said.personRollupId = nobody
        }
        return said
    }

    /// Whether `parameters` give their person no name, or one with nothing in it but spaces, which the kit reads as none.
    private static func isNameless(_ parameters: SearchParameters) -> Bool {
        (parameters.personLabel ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The volume's id for a person that `parameters` hold, without the spaces around it, or nil for one with nothing in it.
    private static func volumesId(in parameters: SearchParameters) -> String? {
        let id = (parameters.personRef ?? "").trimmingCharacters(in: .whitespaces)
        return id.isEmpty ? nil : id
    }
}
