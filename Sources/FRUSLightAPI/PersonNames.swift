// Whom a typed name finds (PLAN's S42a), for the three screens with a field for a person's name: Search's Filters, the
// People screen, and Person Analytics, whose add field and focus search ask alike. The kit finds them,
// `PersonMentionStore.peopleMatchingName(_:limit:)`: by any spelling a volume prints, the words in any order, without
// regard to letter case or accents, those whose name begins with what was typed first and then the most mentioned. Where a
// person's own name lacks the words, it says which spelling has them.
//
// The app's Search finds people so (FRUS-Explorer#2210). Its People window and its Person Analytics match a person's own
// name alone, accents and all (FRUS-Explorer#2350), so there "Chou En-lai" finds no one. Here all three find people alike,
// ahead of the app, by the owner's word of 27 December 2026.
//
// - GET /api/v1/people/matches?q= gives the first twenty and how many there are, each with what the app's Person filter
//   says of them (`PersonMatchRow`), for Search's field.
// - GET /api/v1/people/filter?q= gives everyone found by their number in the People list, for the screen that holds it.
// - GET /api/v1/analytics/people/search?q= (PersonAnalytics.swift) gives the first twenty with their documents.
//
// Each says `gathering` of an index whose volumes list people it has yet to gather, which is not the same as finding no one.

import FRUSCoreKit
import Foundation
import Hummingbird

/// The people a typed name finds, as the kit finds them.
struct PersonNames: Sendable {
    let people: [PersonNameMatch]
    /// How many people the name finds, those past the limit too.
    let total: Int
    /// Whether the index has yet to gather the people its volumes list (`PersonMentionError.noPeople`).
    let gathering: Bool

    /// The most characters a typed name may have.
    static let maximumLength = 200
    /// How many people a field is offered, the kit's own limit, which the app's Person filter takes.
    static let offered = 20

    /// The name a request gives as `q`, its only field, without the spaces around it. A blank one finds no one.
    static func typed(_ rawQuery: String?) throws -> String {
        let query = try FormQuery(rawQuery)
        try query.refuseUnknown(["q"])
        let name = (try query.single("q") ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard name.count <= maximumLength else {
            throw APIProblem.invalidParameter("q", "is longer than \(maximumLength) characters")
        }
        return name
    }

    /// The first `limit` people `name` finds among `people`.
    static func matching(_ name: String, limit: Int = offered, among people: PersonMentionStore) async throws -> PersonNames {
        do {
            let found = try await people.peopleMatchingName(name, limit: limit)
            return PersonNames(people: found.people, total: found.total, gathering: false)
        } catch PersonMentionError.noPeople {
            return PersonNames(people: [], total: 0, gathering: true)
        }
    }

    /// Whether the volumes list people the index has yet to gather. The kit says so where a name finds no one, as any does
    /// until then.
    static func isGathering(_ people: PersonMentionStore) async throws -> Bool {
        try await matching("a", limit: 1, among: people).gathering
    }
}

/// The people a typed name finds, for Search's Person field to offer.
struct PersonMatches: ResponseEncodable, Codable, Equatable, Sendable {
    /// One of them, with what tells them from anyone who shares their name.
    struct Person: Codable, Equatable, Sendable {
        /// Their number in the served index, by which a search is narrowed to them, beside their name.
        let rollupId: Int
        let name: String
        /// The spelling a volume prints that has the words typed, where their own name lacks them.
        let printedSpelling: String?
        /// Their role, as the volumes' lists of persons give it.
        let role: String?
        /// Their years in those lists and the documents that mention them, "1961–1963 · 245 documents".
        let yearsAndDocuments: String

        init(_ match: PersonNameMatch) {
            let entry = match.person.entry
            rollupId = match.person.rollupId ?? 0
            name = entry.name
            printedSpelling = match.printedSpelling
            role = entry.role ?? entry.description
            yearsAndDocuments = [entry.eraText, CountCopy.documents(match.person.mentionCount, locale: SearchItem.locale)]
                .compactMap { $0 }.joined(separator: " · ")
        }
    }

    let people: [Person]
    let total: Int
    let gathering: Bool

    init(_ names: PersonNames) {
        people = names.people.map(Person.init)
        total = names.total
        gathering = names.gathering
    }
}

/// Everyone in the People list a typed name finds.
struct PeopleFilter: ResponseEncodable, Codable, Equatable, Sendable {
    /// The list's own (`PeopleList.version`), of which the numbers are, and of no other.
    let version: String
    /// The numbers of the people found, in order.
    let rollupIds: [Int]
    /// By number, the spelling a volume prints that has the words typed, for those whose own name lacks them.
    let printedSpellings: [String: String]
    let gathering: Bool

    /// The people of `list` that `names` finds.
    ///
    /// The names are read from the file as it is now, and the list as it was when the served stack first asked for it. On a
    /// Standalone server a job that groups the people again numbers them afresh in between, until the stack is opened again as
    /// the job ends. Whoever has another number in the list is then found there by their name. One whose own name the job
    /// changed is not, and is shown once the stack is opened again.
    init(_ names: PersonNames, in list: ServedPeople.List) {
        lazy var numbersByName = Dictionary(grouping: list.entries, by: \.entry.name).mapValues { $0.compactMap(\.rollupId) }
        var found = Set<Int>()
        var spellings: [String: String] = [:]
        for match in names.people {
            let name = match.person.entry.name
            let numbers: [Int]
            if let number = match.person.rollupId, list.byRollup[number]?.entry.name == name {
                numbers = [number]
            } else {
                numbers = numbersByName[name] ?? []
            }
            found.formUnion(numbers)
            if let spelling = match.printedSpelling {
                for number in numbers { spellings[String(number)] = spelling }
            }
        }
        version = list.version
        rollupIds = found.sorted()
        printedSpellings = spellings
        gathering = names.gathering
    }
}
