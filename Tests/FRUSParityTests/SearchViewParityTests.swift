// The app's words and the few lines of its view code that the browser app's search takes for the
// researcher's own writing (PLAN's S17d, and PLAN's rule for view code: "mirrored with a parity test
// that reads the app's source at the pin"), read from the app's source and from web/src at once: the
// Mac's Search in row (`ScopeChip`, `SearchSheet.scopeRow`) and its refusal with every scope off; the
// filter's My Tags section, its summary, its counts' sentence and their spoken words; the Tags token's
// field and value (`tagFilterLabel`), and what a search by a tag that is gone says; the filter's Person
// field (`SearchFilterView.personSection`, PLAN's S42a), its words, when it looks a name up and what a row of it
// says; and a result row's ◆ chips, the first three of `UserTag.chips(for:among:)`, which
// web/src/search/tagRules.ts mirrors. A pin move that changes one fails here until the web follows it.

@testable import FRUSCoreKit
import FRUSLightTestSupport
import Foundation
import Testing

@Suite struct SearchViewParityTests {
    /// The app's source at `path`, flattened.
    static func app(_ path: String) throws -> String {
        NoteViewParityTests.flattened(try NoteViewParityTests.read(NoteViewParityTests.app, path))
    }

    static func web(_ path: String) throws -> String {
        NoteViewParityTests.flattened(try NoteViewParityTests.read(NoteViewParityTests.web, path))
    }

    /// Each word the web takes, where the app's source writes it under its key, and in copy.ts's search
    /// block where the screen reads it.
    @Test func theAppsWordsAreTheWebs() throws {
        let copy = try NoteViewParityTests.block("search", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let sheet = try Self.app("App/SearchSheet.swift")
        let model = try Self.app("App/MacSearchViewModel.swift")
        let filter = try Self.app("Search/SearchFilterView.swift")
        let tokens = try Self.app("App/SearchFilterTokens.swift")
        let words: [(source: String, file: String, key: String, value: String, web: String)] = [
            (sheet, "SearchSheet", "search.scope.searchIn", "Search in", "searchIn: 'Search in'"),
            (sheet, "SearchSheet", "search.scope.documents.label", "Documents", "documents: 'Documents'"),
            (sheet, "SearchSheet", "search.scope.notes.label", "Notes", "notes: 'Notes'"),
            (sheet, "SearchSheet", "search.scope.summaries.label", "Summaries", "summaries: 'Summaries'"),
            (filter, "SearchFilterView", "search.section.usertags", "My Tags", "myTags: 'My Tags'"),
            (filter, "SearchFilterView", "search.scope.any", "Any", "(count === 0 ? 'Any' :"),
            (filter, "SearchFilterView", "search.usertags.countFooter", "Counts are documents in your current results carrying that tag.",
             "myTagsCountFooter: 'Counts are documents in your current results carrying that tag.'"),
            (tokens, "SearchFilterTokens", "search.token.field.tags", "Tags", "tags: 'Tags'"),
            (model, "MacSearchViewModel", "search.filter.tags.unresolved", "1 tag", "unresolved: '1 tag'"),
        ]
        for word in words {
            #expect(NoteViewParityTests.writes(word.source, word.key, word.value), "\(word.file) writes \(word.key) as \(word.value)")
            #expect(copy.contains(word.web), "copy.ts's search block holds \(word.web)")
        }
        // The help on each chip, which the app writes across lines; Summaries' is the web's own, since
        // the web keeps the summaries a researcher writes as well as those generated.
        for (key, value, web) in [
            ("search.scope.documents.help", "Search the full text of FRUS documents (header, dateline, source note, body)",
             "documents: 'Search the full text of FRUS documents (header, dateline, source note, body)'"),
            ("search.scope.notes.help", "Search the body text of your research notes", "notes: 'Search the body text of your research notes'"),
            ("search.scope.summaries.help", "Search the text of generated AI summaries",
             "summaries: 'Search the text of generated AI summaries and your own'"),
        ] {
            #expect(sheet.contains(#"localized: "\#(key)", defaultValue: "\#(value)""#), "SearchSheet writes \(key)")
            #expect(copy.contains(web), "copy.ts holds \(web)")
        }
        // The refusal with every scope off, written across lines too.
        #expect(model.contains(#"localized: "search.error.emptyScope", defaultValue: "Enable at least one of Documents, Notes, or Summaries to search.""#))
        #expect(copy.contains("emptyScope: 'Enable at least one of Documents, Notes, or Summaries to search.'"))
        // The words with a count in them, as functions of it.
        #expect(filter.contains(#"String(localized: "search.scope.selectedCount %lld", defaultValue: "%lld selected"), Int64(count))"#))
        #expect(copy.contains("`${count.toLocaleString('en-US')} selected`"))
        // Several tags by how many; one is named, so the web's function has no singular.
        #expect(model.contains(#"guard parameters.userTagIds.count == 1 else { return CountCopy.phrase(parameters.userTagIds.count, one: String(localized: "search.filter.tags.count.one", defaultValue: "%@ tag"), many: String(localized: "search.filter.tags.count.many", defaultValue: "%@ tags"))"#))
        #expect(copy.contains("count: (count: number) => `${count.toLocaleString('en-US')} tags`"))
        #expect(filter.contains(#"return CountCopy.phrase(count, one: String(localized: "search.usertags.a11y.one", defaultValue: "%2$@: %1$@ document in your current results"), many: String(localized: "search.usertags.a11y.many", defaultValue: "%2$@: %1$@ documents in your current results"), then: [tag.name])"#))
        #expect(copy.contains("myTagCount: (name: string, count: number) => `${name}: ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} in your current results`"))
        // What a narrowing made of the match, the kit's since Copy-6m (FRUS-Explorer#2202), after the web's own count of the
        // match: the web draws the clause's middle dot between the two, as it draws it between every part of the line.
        let count = try SearchSetParityTests.kit("FRUSCoreKit/Search/SearchScreenCopy.swift")
        #expect(count.contains(#"String(localized: "search.narrowedFrom", defaultValue: "· narrowed from \(count.formatted(.number.locale(locale)))")"#))
        #expect(copy.contains("narrowedFrom: (total: number) => `narrowed from ${total.toLocaleString('en-US')}`"))
        #expect(try Self.web("search/SearchScreen.tsx").contains("{narrowedFrom !== undefined && <> · {copy.search.narrowedFrom(narrowedFrom)}</>}"))
    }

    /// The Person field of the Filters (FRUS-Explorer#2210): its words, where "your volumes" are this server's and "the app
    /// finishes indexing" is the server's too; the wait after a letter before a name is looked up; and what a row says of its
    /// person, whose role, years and documents the server joins (PersonNames.swift). Which of the app's rows it has no use for:
    /// the people a search saved by 1.0 or 1.1 with a volume's id could stand for, which the app lists for the reader to choose
    /// from, and which is no part of S42a.
    @Test func thePersonFieldIsTheApps() throws {
        let block = try NoteViewParityTests.block("search", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let people = try NoteViewParityTests.block("people", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let filter = try Self.app("Search/SearchFilterView.swift")
        for (key, value, web) in [
            ("search.section.personref", "Person", "person: 'Person'"),
            ("search.personref.placeholder", "Search by person name…", "placeholder: 'Search by person name…'"),
            ("search.personref.help", "Type a person’s name to filter results to documents that mention them.",
             "help: 'Type a person’s name to filter results to documents that mention them.'"),
            ("search.personref.matches.notYet", "People appear here once the app finishes indexing your volumes.",
             "gathering: 'People appear here once this server finishes indexing its volumes.'"),
            ("search.personref.matches.none", "No name in your volumes’ lists of persons matches “\\(name)”.",
             "none: (name: string) => `No name in the lists of persons in this server’s volumes matches “${name}”.`"),
            ("search.personref.matches.cut",
             "These are \\(matches.people.count.formatted()) of the \\(CountCopy.people(matches.total)) whose names match. Type more of the name to see the others.",
             "cut: (shown: number, total: number) => `These are ${shown.toLocaleString('en-US')} of the ${total.toLocaleString('en-US')} people whose names match. Type more of the name to see the others.`"),
        ] {
            #expect(NoteViewParityTests.writes(filter, key, value), "SearchFilterView writes \(key) as \(value)")
            #expect(block.contains(web), "copy.ts's search block holds \(web)")
        }
        #expect(CountCopy.people(1_204, locale: Locale(identifier: "en_US")) == "1,204 people")
        #expect(NoteViewParityTests.writes(filter, "search.personref.match.printed", "Also printed as “\\($0)”"))
        #expect(people.contains("alsoPrinted: (spelling: string) => `Also printed as “${spelling}”`"))
        // The name goes inside the quotation marks with the sentence's own period, by the app's rule (`insideQuotes`).
        #expect(filter.contains(#"return SemanticMapPlateScope.insideQuotes(String(localized: "search.personref.matches.none","#))
        let field = try Self.web("search/PersonField.tsx")
        #expect(field.contains("if (found.people.length === 0) return insideQuotes(words.none(found.typed));"))
        // A name is looked up once the reader pauses, without the spaces around it, and none is once the field is empty.
        NoteViewParityTests.expect(filter, holds: [
            "let name = personSearchText.trimmingCharacters(in: .whitespacesAndNewlines) guard !name.isEmpty else { return foundPeople = nil } try? await Task.sleep(for: .milliseconds(150))",
            "let matches = try await store.peopleMatchingName(name)",
            "} catch PersonMentionError.noPeople {",
            // A row, in its order, and what VoiceOver says of it.
            "private var role: String? { match.person.entry.role ?? match.person.entry.description }",
            #"[match.person.entry.eraText, CountCopy.documents(match.person.mentionCount)] .compactMap(\.self).joined(separator: " · ")"#,
            "Text(match.person.entry.name) .font(.body) Group { if let spelling { Text(spelling) } if let role { Text(role).lineLimit(2) } Text(yearsAndDocuments) }",
            #".accessibilityLabel([match.person.entry.name, spelling, role, yearsAndDocuments] .compactMap(\.self).joined(separator: ", "))"#,
        ], file: "SearchFilterView.swift")
        NoteViewParityTests.expect(try Self.web("people/typedName.ts"), holds: [
            "export const nameDelay = 150;", "const typed = text.trim();", "const timer = setTimeout(() => setName(typed), nameDelay);",
        ], file: "typedName.ts")
        NoteViewParityTests.expect(field, holds: [
            "<span>{person.name}</span> {spelling && <span className=\"caption\">{spelling}</span>} {person.role && <span className=\"caption person-role\">{person.role}</span>} <span className=\"caption\">{person.yearsAndDocuments}</span>",
            "aria-label={[person.name, spelling, person.role, person.yearsAndDocuments].filter(Boolean).join(', ')}",
        ], file: "PersonField.tsx")
        NoteViewParityTests.expect(try SearchSetParityTests.server("Sources/FRUSLightAPI/PersonNames.swift"), holds: [
            "role = entry.role ?? entry.description",
            #"yearsAndDocuments = [entry.eraText, CountCopy.documents(match.person.mentionCount, locale: SearchItem.locale)] .compactMap { $0 }.joined(separator: " · ")"#,
        ], file: "PersonNames.swift")
        // A pick filters by the person's number and name, as a facet's does.
        #expect(try Self.web("search/SearchScreen.tsx").contains(
            "<PersonField onChoose={(person) => update({ personRollupId: String(person.rollupId), personLabel: person.name })} />"))
    }

    /// A search by a tag that is gone, which finds nothing (L174): the kit's words for a deleted tag (`DeletedTagCopy`), but
    /// "unknown" for its "deleted", and "or belongs to someone else" for its "here or on another device". The web shares one
    /// server among several people, a link one of them sends can name a tag of theirs, and the server refuses that tag as it
    /// refuses a deleted one. Over the results it has the app's button since S42a, Search Without It, which takes the tag from
    /// this run and leaves the saved search as it was; where a page has none, the web says the way on itself.
    @Test func aTagThatIsGoneIsSaidFirst() throws {
        let copy = try NoteViewParityTests.block("search", of: try NoteViewParityTests.read(NoteViewParityTests.web, "copy.ts"))
        let english = Locale(identifier: "en_US")
        for (chosen, unknown, template) in [
            (1, 1, "'Unknown tag'"), (2, 2, "`${unknown.toLocaleString('en-US')} unknown tags`"),
            (3, 1, "`${chosen.toLocaleString('en-US')} tags, ${unknown.toLocaleString('en-US')} unknown`"),
        ] {
            #expect(copy.contains(template), "copy.ts's search block holds \(template)")
            let kit = try #require(DeletedTagCopy.filterLabel(chosen: chosen, deleted: unknown, locale: english))
            let browsers = template.replacingOccurrences(of: "${chosen.toLocaleString('en-US')}", with: String(chosen))
                .replacingOccurrences(of: "${unknown.toLocaleString('en-US')}", with: String(unknown))
                .trimmingCharacters(in: CharacterSet(charactersIn: "`'"))
            #expect(browsers == kit.replacingOccurrences(of: "Deleted", with: "Unknown").replacingOccurrences(of: "deleted", with: "unknown"))
        }
        #expect(DeletedTagCopy.emptyResult(deleted: 1, locale: english)
                == "This search filters by a tag that has been deleted, here or on another device, so it finds nothing.")
        #expect(copy.contains("'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing.'"))
        #expect(DeletedTagCopy.emptyResult(deleted: 2, locale: english)
                == "This search filters by 2 tags that have been deleted, here or on another device, so it finds nothing.")
        #expect(copy.contains("`This search filters by ${count.toLocaleString('en-US')} tags that have been deleted or belong to someone else, so it finds nothing.`"))
        #expect(copy.contains("searchWithout: (count: number) => (count === 1 ? '\(DeletedTagCopy.searchWithout(deleted: 1))' : '\(DeletedTagCopy.searchWithout(deleted: 2))'),"))
        // In place of the zero-result line, which would lay it to the words or the filters, by either engine.
        #expect(try Self.app("App/SearchSheet.swift").contains(
            "!searchVM.deletedTagFilterIds.isEmpty { // L174: before both zero-states below, as on iPhone and iPad. The deleted tag is why nothing was found. DeletedTagZeroResultView(deleted: searchVM.deletedTagFilterIds.count) { searchVM.clearDeletedTagFilter() }"))
        NoteViewParityTests.expect(try Self.app("Search/QueryInspectorView.swift"), holds: [
            "Label(ZeroResultCopy.title, systemImage: \"tag.slash\")",
            "Text(DeletedTagCopy.emptyResult(deleted: deleted))",
            "Button(DeletedTagCopy.searchWithout(deleted: deleted), action: onSearchWithout)",
        ], file: "QueryInspectorView.swift")
        NoteViewParityTests.expect(try Self.web("search/UnknownTags.tsx"), holds: [
            "<h3>{copy.zeroResult.title}</h3> <p role=\"alert\">{copy.search.unknownTags(Math.max(1, count))}</p>",
            "<button type=\"button\" onClick={() => onSearchWithout(gone)}> {copy.search.searchWithout(count)} </button>",
        ], file: "UnknownTags.tsx")
        // The tags that are gone leave this run, and the search whose results it is inside, and every other filter stays.
        #expect(try Self.app("App/MacSearchViewModel.swift").contains(
            "parameters.userTagIds.removeAll { UUID(uuidString: $0).map(deleted.contains) ?? false }"))
        NoteViewParityTests.expect(try Self.web("search/SearchScreen.tsx"), holds: [
            "const known = ids.filter((id) => !gone.has(id)); return known.length > 0 ? known : undefined;",
            "userTagIds: left(state.userTagIds),",
            "(refusedForTag(error) ? ( <UnknownTagsRefusal tagIds={tagIdsAsked} tags={userTags} onSearchWithout={onSearchWithout} /> ) : (",
        ], file: "SearchScreen.tsx")
        // With the way on, wherever else a search is refused for it: in the facet panel and as it is saved.
        #expect(try Self.web("search/tagRules.ts").contains(
            "return `${copy.search.unknownTags(count)} ${copy.search.clearUnknownTags(count)}`;"))
        #expect(copy.contains("count === 1 ? 'Clear the Tags filter to search without it.' : 'Clear the Tags filter to search without them.',"))
        for (page, call) in [("search/FacetPanel.tsx", "{copy.facets.failed} {searchFailure(query.error, state.userTagIds, userTags)}"),
                             ("search/SavedSearches.tsx", "setFailure(searchFailure(error, state.userTagIds, userTags));")] {
            #expect(try Self.web(page).contains(call), "\(page)")
        }
    }

    /// The chips' rule and the token's value, as the app's code says them and tagRules.ts mirrors them:
    /// a chip for each id the tag list names, each once, in the row's order, three drawn, each as ◆ and
    /// the name; and first a tag that is gone, then one tag's name, "1 tag" for one while the list is not known, and a
    /// count for several.
    @Test func theRowsChipsAndTheTokensValueAreTheMirrors() throws {
        let chips = try Self.app("Models/UserTag.swift")
        NoteViewParityTests.expect(chips, holds: [
            "static func chips(for tagIds: [String], among tags: [UserTag]) -> [UserTagChip] {",
            "for tag in tags { names[tag.id.uuidString] = tag.name }",
            "var seen: Set<String> = []",
            "return tagIds.compactMap { tagId in guard let name = names[tagId], seen.insert(tagId).inserted else { return nil }",
        ], file: "UserTag.swift")
        let sheet = try Self.app("App/SearchSheet.swift")
        NoteViewParityTests.expect(sheet, holds: [
            "let chips = UserTag.chips(for: result.userTagIds, among: userTags) if !chips.isEmpty {",
            #"ForEach(chips.prefix(3)) { chip in Text("◆ \(chip.name)")"#,
        ], file: "SearchSheet.swift")
        let model = try Self.app("App/MacSearchViewModel.swift")
        NoteViewParityTests.expect(model, holds: [
            #"guard !parameters.userTagIds.isEmpty else { return nil } // A deleted tag is said first: until L174 it read "1 tag", over a list with nothing in it. if let deleted = DeletedTagCopy.filterLabel(chosen: parameters.userTagIds.count, deleted: deletedTagFilterIds.count) { return deleted } guard parameters.userTagIds.count == 1 else {"#,
            "if let name = filterVM?.availableUserTags.first(where: { $0.id.uuidString == id })?.name { return name }",
        ], file: "MacSearchViewModel.swift")
        let rules = try Self.web("search/tagRules.ts")
        NoteViewParityTests.expect(rules, holds: [
            "if (tag === undefined || seen.has(key)) continue;",
            "export const rowChipLimit = 3;",
            "if (unknown > 0) return copy.search.tagsToken.unknown(unknown, tagIds.length); const [only] = tagIds; if (tagIds.length !== 1 || only === undefined) return copy.search.tagsToken.count(tagIds.length);",
            "return tags?.find((tag) => caseFolded(tag.id) === key)?.name ?? copy.search.tagsToken.unresolved;",
        ], file: "tagRules.ts")
        let screen = try Self.web("search/SearchScreen.tsx")
        NoteViewParityTests.expect(screen, holds: [
            "const chips = tags ? tagChips(tagIds, tags).slice(0, rowChipLimit) : [];",
            #"<span aria-hidden="true">◆ </span>"#,
        ], file: "SearchScreen.tsx")
    }
}
