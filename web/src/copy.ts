// Every string the app shows, in one place, for the string catalogue that check 10 will compare
// with the app's. Where the Mac app labels the same control, this uses its wording: Copy URL, Copy
// BibTeX, Copy RIS and Save as .bib (less its ellipsis, since a browser saves at once) from its
// Cite popover, Copy Citation from the reader, Document type and its choices from the search
// filters, Text Size, and Reading Width with its Narrow, Standard and Wide, from Settings; Browse's
// All Volumes, its filter's prompt, Partial, Planned and
// Documents (n), and the row of a section's own text, Read and the section's title over its
// sentence; the person, term and unresolved-reference sheets' titles, sentences and Done, the
// person sheet's In Indexed Documents and its count, and
// the titles of the app's alerts for a person or term it has no entry for, whose sentences, about
// re-indexing on the Mac, are replaced; the facet panel's titles, rows, controls and captions,
// with its filter tokens' field names, but for a sentence about the Mac's library; and the Query
// Inspector's strip, the search window's view of a search that found nothing, and its sort bar's
// label and tooltips, where "this device" and "you have indexed" become this server; the Reading
// picker and its tooltip, the timeline's Chart and List, its lines for loading, for no dated
// documents and for the undated, and its caption for a search kept in part, and the concordance's
// Align by, its count, its view of no aligned occurrences and its two notes of what it left out,
// with the singulars the Mac's count and notes lack; the line a
// volume's page shows when a page link opened it, where "isn't downloaded" becomes what this server
// lacks of the volume; and the Research rail's header, its Tags section and Add Tag, the tag
// picker's document mode, and Settings ▸ Tags with its pane's lines, the tag editor and Merge Tag,
// where Delete Tag's question takes the editor's own sentence of what deleting does, since the
// count it names comes later (PLAN's S17b); the four highlight colours, the selection bar's names
// for them, Highlight Yellow and the rest, the Remove Highlight
// question, and the review sheet's Highlights, Remove…, Highlighted passage and its two lines for a
// highlight made against an earlier version of the text; and from S15d the selection bar's Note,
// the Research tab's name, the rail's Notes section, its Empty note, Add Note to Highlight and Add
// Note, its Summary section with the Mac's summary block's AI summary, its prompt's name and its
// history control, and the headnote chips' AI · edited and Yours for the other authorships; the note
// editor's titles, sections, empty lines, new tag field, Insert into note and Remove from note,
// Delete, Discard and Save, and its Formatting switch by its visible word, since the switch's
// hidden "Formatted text" would not match what it shows; the formatting bar's Bold, Italic,
// Underline, Text Color and Link selected text to a URL, and its link popover with the iPhone's
// Cancel; All Notes with its filters, its rows' Empty note, its empty states, its count from the
// app's sheet and its Delete Note? question; and the Markdown export's action, its line while it
// is prepared, its line for no notes and its footer; from S19a Search's Find by Citation and
// Citation Lookup's window, its modes, fields, prompts, Look Up, its results, errors and empty states,
// View Document, and Batch's table with its sort and its rows' labels; and from S16c the names of the
// records an import's report counts, its export sheet's Contents, and its sentence for a smart
// collection whose saved search is gone; and from S19b the Research page's rows and sections, its lists'
// titles and empty states, and its rows' lines. The selection bar's name, Selection, the
// formatting bar's, Text formatting, its glyphs, Write a Summary, Edit… and Delete… for a summary
// of one's own and the question before it, the visible Delete… on All Notes' rows, the rail's times,
// Settings ▸ Data's title and the lines for an editor that could not load or a note, formatted or
// plain, it could not show are the web's own, and so is the import's every other word, S16e's
// mark of a note block or a summary from a research database, since the app imports none, and from
// S14e the header's line naming the user and the footer's saying what the operator can read. The rest,
// chiefly what only a server has (what it indexes, which TEI it holds), are the web's own until
// check 10 settles them.

/**
 * The one account of where the subject data comes from, the app's `SubjectDataCaption.text` (FRUS-Explorer#1930, the
 * app's decision 135), which each surface that explains the data carries, kept once here as the app keeps it: the
 * facet panel's alone, and after the person sheet's note.
 */
const subjectDataCaption =
  'Experimental subject data from the Office of the Historian, not published on history.state.gov. Subjects are matched to documents by name in the text; they are not editorial headings from the FRUS publication process, so some are wrong.';

// One block a screen, grouped by area under a line each (PLAN's S20a): a new screen's block goes beside its
// area's kin, never at the end.
export const copy = {
  // ─── The shell ────────────────────────────────────────────────────────────
  app: {
    name: 'FRUS Explorer for Teams',
    skipToContent: 'Skip to content',
    navigation: 'Main',
    browse: 'Browse',
    search: 'Search',
    /** The Research tab's name, the app's: the Research page since S19b. */
    research: 'Research',
    /** From S18d, between Research and Settings, as the app's tabs order them. */
    collections: 'Collections',
    /** From S24f, the Mac's Analytics menu, its items in the app's order. */
    analytics: 'Analytics',
    /** From S24g, the menu's second and third. */
    personAnalytics: 'Person Analytics',
    crossReferenceAnalytics: 'Cross-Reference Analytics',
    /** From S42d, the app's Cross-Reference Graph window, which its Window menu opens, after the analytics of the same references. */
    crossReferenceGraph: 'Cross-Reference Graph',
    /** From S24i, the Mac's menu's last, after Chronology, opening on the whole corpus. */
    wordCloud: 'Word Cloud',
    /** From S24h, the menu's fourth, and About the Series after Chronology, as the web has no Research Guide. */
    archivalAnalytics: 'Archival Analytics',
    aboutSeries: 'About the Series',
    /** From S28b, the menu's fifth, after Archival Analytics, as the Mac's menu has it; since S34d the app's Series Maps. */
    seriesMaps: 'Series Maps',
    corpusAnalytics: 'Corpus Analytics',
    chronology: 'Chronology',
    settings: 'Settings',
    /** Over a page with no index to read, where none is on its way: the packet's title for the same (`noIndex.ts`, S38a). */
    indexNotReady: 'The search index isn’t ready',
    /** The browser tab's title for a screen, in a team's space with the team's name (S39a). */
    title: (screen: string, team?: string) => (team ? `${screen} – ${team} – FRUS Explorer for Teams` : `${screen} – FRUS Explorer for Teams`),
    /** The footer's name, beside the header's, the app's name (S18e). */
    footerLabel: 'About this instance',
    footer:
      'FRUS Explorer for Teams is a self-hosted edition of FRUS Explorer, with documents published by the Office of the Historian. This instance is not an Office of the Historian service.',
    /** The footer's line after it (PLAN's S38e), since the name's Teams could be read as Microsoft's. */
    notTeamsApp: 'FRUS Explorer for Teams isn’t an app for Microsoft Teams.',
    /** Behind a proxy that signs people in (PLAN's S14e): who the proxy named. */
    signedInAs: (name: string) => `Signed in as ${name}`,
    /** And what SPEC's Privacy asks the app to say once someone has signed in, or is asked to (S20b). */
    operatorReads:
      'Whoever runs this instance can read everything it keeps for you, your tags, highlights, notes and summaries included.',
    /** With an account of the server's own (PLAN's S20b): ends the session, and shows the sign-in page. */
    signOut: 'Sign Out',
    signOutFailed: 'You are still signed in: the server could not be reached. Try Sign Out again.',
  },
  appearance: {
    label: 'Appearance',
    system: 'System',
    light: 'Light',
    dark: 'Dark',
  },
  readiness: {
    notReady: 'Search waits for an index.',
  },
  notFound: {
    title: 'Not found',
    body: 'Nothing is at this address.',
    toBrowse: 'Go to Browse',
  },
  /** A screen that failed as it was drawn (S36c), in the place of the router's own page. */
  screenFailed: {
    title: 'This screen could not be shown',
    body: 'Something went wrong in FRUS Explorer. Reload the page to try again. Nothing you have saved is affected.',
  },
  /**
   * The sign-in page of a server with accounts of its own (PLAN's S20b), shown in place of any page until
   * someone signs in: the web's own, since the app signs in to iCloud and to no server.
   */
  signIn: {
    title: 'Sign In',
    intro: 'This instance keeps each person’s research under an account of their own. Sign in with the name and password its admin gave you.',
    name: 'Name',
    password: 'Password',
    submit: 'Sign In',
    signingIn: 'Signing In…',
    help: 'An admin makes each account, and sets a new password for one whose password is forgotten.',
  },
  /**
   * What a page says once someone else has signed in at the browser it is open in (S39a's follow-up), and where whose page it is
   * could not be read. The web's own, since the app has one reader.
   */
  whosePage: {
    changed: (name: string) => `Someone else has signed in at this browser since ${name} opened this page.`,
    changedBody: 'Nothing on this page can be saved now. What was written here is still here, so copy what you want to keep before you reload it.',
    reload: 'Reload Page',
    /** What a request refused for it says, where the page shows its refusals. */
    refused: 'Someone else has signed in at this browser since this page was opened.',
    /** And of what was asked for on the page, and waited so long to be sent that they may have been there in the meantime. */
    neverSent: 'Someone else may have used this page before this could be sent, so it wasn’t. If you asked for it, try again.',
    /** Beside it, under a field that saves by itself. */
    keptTyped: 'What was typed here isn’t saved. Once you’re signed in, type in the field again to save it.',
    /** And over the screen, of such a field once its sheet is closed or its page is left (`wordsLeft`), which offers the words to no one. */
    goneTyped: 'What was typed there isn’t saved, since someone else may have used this page. If it was yours, go back to the field to save it.',
    unreadTitle: 'Your account could not be read',
    unreadBody: 'This tab kept something from before, such as a search or a citation, and shows it only to the person it belongs to. Try again, or open the page without it.',
    openWithout: 'Open Without It',
  },
  /**
   * The spaces a person works in, their own and their teams' (PLAN's S39a): the header's switcher, which someone in no team
   * never sees, and what a page says at the address of a team that isn't theirs, or is theirs no longer. The web's own, since
   * the app has one library, its reader's.
   */
  spaces: {
    own: 'Your Own Space',
    /** The switcher's button in a team's space, which says where the reader is on every page. */
    team: (name: string) => `Team: ${name}`,
    /** And at the address of a team the reader isn't in. */
    choose: 'Choose a Space',
    roles: { viewer: 'Viewer', editor: 'Editor', manager: 'Manager' },
    saving: 'Finishing what you started here before this page goes…',
    kept: 'Something you started isn’t saved or finished, so this page is still open. Choose the space again to leave without it.',
    toOwn: 'Go to Your Own Space',
    absentTitle: 'You aren’t in this team',
    /** The same for a team that doesn't exist, since the server says nothing of a team to someone outside it. */
    absentBody:
      'This page belongs to a team you aren’t a member of, or to one that no longer exists. If a teammate sent you the link, ask one of the team’s managers to add you.',
    unreadTitle: 'Your teams could not be read',
    tryAgain: 'Try Again',
    /** In the place of a team's page whose reader is in the team no longer (S39c), with the words they were writing on it. */
    goneTitle: (name: string) => `You’re no longer in ${name}`,
    goneBody: 'You left the team, you were removed from it, or it was deleted. This page can’t show you its research anymore.',
    /** The same for one who has just left it, here. */
    leftBody: 'You left the team. What you added to its research stays with the team.',
    goneWords: 'What You Were Writing',
    goneWordsBody: 'These words aren’t saved anywhere. Copy what you want to keep before you leave this page.',
    goneText: (number: number, of: number) => (of === 1 ? 'Your text' : `Text ${number} of ${of}`),
    copy: 'Copy',
    goneCopy: (name: string) => `Copy: ${name}`,
    goneCopyFailed: 'The browser did not allow copying. The text is selected: press ⌘C or Ctrl+C.',
    /** Before a sign-out that would take those words with it. */
    leaveWordsTitle: 'Sign out without copying what you were writing?',
    leaveWordsBody: 'These words aren’t saved anywhere, and signing out takes them away.',
    /** What a request refused for it says, where the page shows its refusals. */
    refused: (name?: string) =>
      name ? `You are no longer in ${name}, so this can’t be read or saved there.` : 'You aren’t in this team, so nothing of it can be read or saved.',
    /** And one refused because the reader's role in the team has changed since the page read it (S39c). */
    viewersOnly: (name = 'the team') =>
      `You can read the research in ${name}, but you can’t change it. Ask one of the team’s managers to make you an editor.`,
    managersOnly: (name = 'the team') => `Only a manager of ${name} can do this.`,
    /** Over the screen, once the role the reader has in the team changes while they are on it. */
    roleNow: {
      viewer: (name: string) => `You’re now a viewer in ${name}. You can read its research, but you can’t change it.`,
      editor: (name: string) => `You’re now an editor in ${name}. You can add, change, and delete its research.`,
      manager: (name: string) => `You’re now a manager of ${name}. You can also run the team, in Settings ▸ Members.`,
    },
    /** Under it, over what they had typed in a field that went before the server refused it for the role. */
    roleWords: 'What you were writing wasn’t saved. Copy what you want to keep before you go to another page.',
    /** Settings' second list in a team's space, under the team's own, which has the team's name. */
    ownSettings: 'Yours in Every Space',
    managersData: 'Only the team’s managers can export its research as JSON, import into it, or erase it.',
    /** Settings ▸ Data's erasure of all that a team keeps (S39c), its managers', in the words of Administration's erasure of a user's. */
    erase: 'Erase the Team’s Research',
    eraseLead: 'Erase everything the team keeps here, for every member. The team, its members, and their roles stay.',
    eraseAction: 'Erase Research…',
    eraseTitle: (name: string) => `Erase the research of ${name}?`,
    eraseMessage: 'All of it is erased, for every member, and can’t be brought back but from a backup. The team, its members, and their roles stay.',
    eraseChanged: 'What the team holds changed since it was counted, so nothing was erased. Here is what it holds now.',
    erased: (name: string, count: number) =>
      `Erased ${count.toLocaleString('en-US')} ${count === 1 ? 'record' : 'records'} of ${name}’s research.`,
    ownData: 'Your query log and your match feedback are yours, not the team’s.',
    toOwnData: 'Open Settings ▸ Data in Your Own Space',
    ownHistory: 'This is your own history, from every space you work in. The others in the team can’t see it.',
    /**
     * What a viewer of a team reads where an editor has a control, or words that tell of one (PLAN's S39c): a viewer is offered
     * nothing the server would refuse, and told of nothing they can't do.
     */
    viewer: {
      /** Beside the switcher, on every page of a team its reader only reads. */
      mark: 'View only',
      done: 'Done',
      /** The header's way to Settings ▸ Projects, where an editor manages them. */
      projects: 'All Projects',
      // A document's rail and its review.
      noTags: 'The team has no tags on this document.',
      noHighlights: 'The team has no highlights on this document.',
      noNotes: 'The team has no notes on this document.',
      noSummary: 'The team has no summary of this document.',
      formattingKept: 'This note’s formatting can’t be shown here.',
      /** `review.excerptsFooter`, but for its last sentence, which leads to an editor. */
      reviewExcerptsFooter:
        'A quotation is a copy, so a correction cannot change what it prints — what it can change is whether those words are still in the record it cites. This is the same check that runs when a collection is exported, and it reads the whole document, footnotes included. So a quotation can be affected by a correction described above as touching only the notes, and a quotation can fail this check for reasons older than any correction.',
      // The lists, each before it holds anything.
      noCollections: 'Collections the team makes appear here.',
      emptyCollection: 'This collection has no entries yet.',
      // Of the saved search a smart collection follows, each the app's words without what an editor can do about it.
      smartMissing: 'The linked saved search could not be found. It may have been deleted.',
      smartDeletedTag: 'This saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents.',
      noVisits:
        'An Archives Visit uses information drawn from documents’ source notes and footnotes to generate a draft research-trip plan. Those the team makes appear here.',
      noSavedSearches: 'Searches the team saves appear here.',
      noCorpora: 'A working corpus is a fixed set of documents captured from a result set. Those the team saves appear here.',
      corporaFooter: 'A corpus is captured from a result set, in Search results, and kept on this server for the team.',
      corporaFilterFooter: 'A working corpus is a fixed set of documents. Applying one searches only inside it.',
      noScopes: 'A scope is a set of volumes someone assembles. Those the team makes appear here.',
      /** The members of a scope that the server's catalog doesn't list, which an editor sees as they edit it. */
      unlisted: (ids: string[]) => `${ids.length === 1 ? 'Volume ID' : 'Volume IDs'}: ${ids.join(', ')}.`,
      scopesFilterFooter: 'Applying a scope fills the volume picker with its indexed members.',
      noTagsYet: 'No tags yet. Tags are labels for research notes and documents. Those the team makes appear here.',
      // An Archives Visit's targets, whose halves an editor switches, and its packet.
      switchedOff: (half: string) => `${half} (switched off)`,
      allOff: 'Every document’s contributions are switched off.',
      visitDocumentsFooter:
        'Each document contributes through two kinds of annotation: its own source note and its footnotes’ citations to unprinted material. References beyond FRUS exist on only about 13% of documents.',
      packetEmpty: 'This plan has no documents, so its packet has nothing to list.',
      // Analytics, where an editor can also save a working corpus.
      rangeMenuHelp: 'Search in the displayed date range, or build a word cloud from it',
      languageSource:
        'Every document placed by an AI model’s measurement of its meaning. Regions are named by the vocabulary that distinguishes them. Select a document to open it, draw a lasso to count a set, or pick two poles to see the series along an axis you set.',
      // Project Home, and Settings' Projects and Tags, whose order each reader sets for themselves.
      openVisit: 'Open the Archives Visit',
      noFocusTags: 'The project has no focus tags.',
      noFocusSubjects: 'The project has no focus subjects.',
      activeProjectFooter:
        'You choose this for yourself: each member of the team has an active project of their own. The header links to its Project Home, and Browse and Search show its research question.',
      projectsFooter: 'This order is yours alone. It’s also the order of the Active Project picker and the project switcher.',
      tagsOrderFooter: 'This order is yours alone. It’s also the order of the team’s tags in Search.',
    },
    /**
     * What the app's words call the reader's own, where a team's page has every member's (`shell/space.ts`'s `whose`): a list
     * named My or Your is the team's, and a sentence says the team where the app's says you, unless it is of what the reader
     * alone keeps or does. PLAN's S39c chose them.
     */
    teams: {
      // The names of lists, and of what they hold.
      tags: 'The Team’s Tags',
      rowTags: 'The team’s tags',
      corpora: 'The Team’s Working Corpora',
      scopes: 'The Team’s Volume Scopes',
      browseScopes: 'The Team’s Scopes',
      templates: 'The Team’s Templates',
      inspectorAnnotations: 'The Team’s Annotations',
      annotations: 'The team’s annotations',
      research: (kind: string) => `The Team’s Research: ${kind}`,
      userWritten: 'The team’s',
      // Search and Browse.
      searchNotes: 'Search the body text of the team’s research notes',
      searchSummaries: 'Search the text of generated AI summaries and the team’s own',
      savedSearchesHelp: 'Browse and re-run the team’s saved searches',
      savedSearchDeleteMessage: 'The saved search is deleted for everyone in the team. The documents it finds are not.',
      corpusDuplicate: 'The team already has a corpus with this name. Both will be kept.',
      corpusDeleteMessage:
        'The corpus is deleted. Its documents, and searches saved inside it, are not. Any corpora made from it stay as they are.',
      corporaFooter:
        'A corpus is captured from a result set, in Search results, and kept on this server for the team. Select corpora to build a new one from the team’s existing captures; each seed corpus stays as it was.',
      scopesCoverage: 'Volume sets the team assembles, most recently edited first. Scopes also narrow Search.',
      countScopeHelp: 'Count only the volumes you choose: a subseries, a volume, a subject, or one of the team’s volume scopes.',
      // A document's review, which is the team's record, made for every member.
      reviewFooter:
        'Marking the document reviewed clears it from “Changed by an update” for everyone in the team. Highlights stay flagged until someone confirms each one, and the next update re-opens the document if it changes again.',
      /** The server's sentence, in the app's words, for a document an update removed. */
      reviewVanished:
        'This document is no longer in the volume — either a volume update removed it, or a change to how the app reads the volume no longer finds it. Everything the team attached to it is kept until someone removes it.',
      reviewHighlightsFooter:
        'Confirm keeps a highlight exactly where it is and clears its warning for everyone in the team. Where the app can find the passage again it offers to move the highlight, showing you the words and what surrounds them — it never moves one on its own, and it never guesses when the words appear more than once.',
      // Research.
      loadingResearch: 'Loading the team’s research…',
      noNotes: 'No notes yet. Notes the team writes from a document appear here.',
      noneUpdated: 'No document the team has annotated has changed since it was indexed on this server.',
      noneAnnotated: 'Research notes, tags, highlights, and collections the team adds from the document view will appear here.',
      noneWithNotes:
        'Notes the team writes on a document will appear here. A document the team has only tagged, highlighted, or collected appears under All Research Documents instead.',
      // Project Home.
      focusTagsFooter: 'Documents the team has tagged with the chosen tags anchor this project’s Suggested Next.',
      /** Of what the team collected or annotated, and of nothing its members read, whose history is filed under no project of a team's. */
      focusSubjectsSuggested: 'Suggested from the project’s volumes',
      focusSubjectsSuggestedDetail: 'Subjects that recur across the volumes the team has collected or annotated in this project.',
      leadsPlaceholder:
        'As the team adds documents to this project’s collections, related documents it hasn’t gathered yet will surface here.',
      /** The team's notes alone: what its members read and search is each one's own history. */
      recentEmpty: 'No activity in this project yet. Notes the team adds to it appear here.',
      relatedOne: 'Related to 1 of the team’s documents',
      relatedMany: (count: number) => `Related to ${count.toLocaleString('en-US')} of the team’s documents`,
      reachVolume: (documents: number, seeds: number) =>
        `${documents.toLocaleString('en-US')} ${documents === 1 ? 'document' : 'documents'} · reached from ${seeds.toLocaleString('en-US')} of the team’s`,
      // Archives Visits.
      visitsCaption: 'Plans for consulting the records behind the team’s documents',
      loadingVisits: 'Loading the team’s Archives Visits…',
      visitInfoBody:
        'A target is one archival unit, such as a lot file or a central-file class. “Published from this file” counts the documents whose own source notes name it. “Cited in footnotes” counts the footnotes that cite something there that FRUS doesn’t print. A target can have either or both, and the two counts are never added, because they answer different questions. One document can seed several targets, each prioritized on its own. A row is stored only once someone in the team gives it a tier, a note, or an exclusion — the rest derives from the document seeds each time, so it always reflects the index this server serves.',
      storedCaption:
        'None of this plan’s documents leads to this target on this server. A volume may not be indexed here, or someone in the team may have removed or switched off the document it came from. The app keeps the target’s tier, note, or exclusion until someone removes it.',
      /** Read through `insideQuotes`, as `visits.supersededCaption` is. */
      supersededCaption: (target: string) =>
        `This target is now part of “${target}”, which shows its own tier, note, or exclusion. The app keeps the ones the team gave this target until someone removes it.`,
      supersededExcluded: 'The team excluded it from the packet when it was a target of its own.',
      packetBuilding: 'Reading the documents’ source notes…',
      packetTopicSeeded:
        'Seeded from the project’s research question — edit freely. The drafts include what you write here, never the stored note.',
      // Collections.
      collectionUnavailable: 'This collection was deleted, or is not the team’s.',
      collectionDelete:
        'Its section headings, note blocks and headnotes go with it. The documents in it, and the team’s notes and highlights on them, stay.',
      entryDeleteHeadnote:
        'Its headnote and its settings in this collection go with it. The document, and the team’s notes and highlights on it, stay.',
      entryDeleteSettings: 'Its settings in this collection go with it. The document, and the team’s notes and highlights on it, stay.',
      dateLineCaption: 'Prints under the team’s title, above the words As published: and the volume’s own heading and dateline.',
      dateLineWithoutTitle:
        'Not printed: a date line that the team sets prints only under a title of the team’s. Give the document a title to print it.',
      generatedNoteCaption:
        'Written from the team’s overrides on what the collection’s documents print: the team’s titles, dates and headnotes, and what is left out. Prints nothing where there is nothing to say.',
      noteOnTheTextLine:
        'This collection’s export adds the team’s own changes to what FRUS volumes printed: it adds the team’s titles or headnotes, or leaves something out. A Note on the Text would say so.',
      wordingSubtitle: 'The team’s own words for the labels an export prints. A word left empty prints the app’s default.',
      /** A team's export prints no query log, whose searches are each member's own. */
      methodAppendixDetail: 'A team’s collection prints no query log, since each member’s searches are their own.',
      fromFilePrints: 'These passages came with the collection file, and print until you select passages above.',
      fromFileKept: 'These passages came with the collection file. They are kept, and print again if no passage above is selected.',
      // Settings.
      tagsOrderFooter:
        'This order is yours alone. It’s also the order of the team’s tags in the note editor, the document tag picker, and Search.',
      projectsFooter:
        'This order is yours alone. It’s also the order of the Active Project picker, the project switcher, and the note editor’s project list.',
      activeProjectFooter:
        'You choose this for yourself: each member of the team has an active project of their own. The app files the notes, collections, Archives Visits, and summaries you add under it, but not your history. The team’s lists still show everything, whichever project is active. In Global Context, new work belongs to no project.',
      noProjects: 'No projects yet. A project gathers the notes, collections, Archives Visits, and summaries of one line of research.',
      projectManageFooterOnly:
        'Merging needs a second project to merge into. Deleting keeps the team’s notes and collections. It only unlinks them from this project.',
      projectManageFooter:
        'Merging moves everything filed here into the project you choose. Deleting keeps the team’s notes and collections. It only unlinks them from this project.',
      projectDeleteMessage:
        'Its research question and focus settings go with it. The team’s notes, collections, Archives Visits, and summaries stay, but they no longer belong to this project.',
      mergeExplanation: (name: string) =>
        `The app moves every note, collection, Archives Visit, and summary in “${name}” to the project you choose. Then it deletes “${name}”, with its research question and focus settings.`,
      importLead:
        'Import the file FRUS Explorer writes on the Mac with Settings ▸ Data & Recovery ▸ Export as JSON; turn on Include AI-Generated Summaries there to bring its summaries. Each record keeps its id from the Mac, and a record the team already has is replaced only by a newer copy. Nothing here is deleted.',
      reportKeptNote: 'Replaced: the team had an older copy here. Kept: the team had a copy as new or newer.',
      // What goes out: an export, and a send to Zotero.
      includeNotes: 'Include the team’s research notes',
      nativeHint:
        'Shares an editable copy of this collection: its documents, settings, sections, prose and headnotes, each headnote named by who wrote it. Recipients open it in FRUS Explorer and download any volumes they don’t have. The team’s research notes stay private unless you include them above.',
      zoteroDocument: 'Adds this document — with the team’s tags and research notes — straight to your Zotero library.',
      zoteroCollection: 'Over the Zotero web API — carries the team’s tags & research notes.',
      zoteroNoAccount:
        'Connect a Zotero account to send with the team’s tags & research notes. Without one this saves an RIS file for Zotero’s File → Import.',
    },
  },
  /**
   * Copies of a record (PLAN's S39b): *Copy to…*, into another of the reader's spaces, and *Send a Copy to…*, into a teammate's
   * inbox; what goes with one, and what became of the rest once it's made; and the inbox, where what teammates send waits. The
   * web's own, since the app has one library, its reader's. A sentence that quotes a name is read through `insideQuotes`, and
   * several names through `quotedNames`.
   */
  copies: {
    menu: 'Copy',
    menuOf: (name: string) => `Copy ${name}`,
    copyTo: 'Copy to…',
    sendTo: 'Send a Copy to…',
    /** In place of a note's menu's help, while what is written in it is still to be saved. */
    unsaved: 'Save the note to copy it.',
    // The dialog, before a copy is made.
    copyTitle: (what: string) => `Copy ${what} to Another Space`,
    sendTitle: (what: string) => `Send a Copy of ${what}`,
    /** In those titles, what has no name of its own. */
    unnamed: { note: 'the Note', highlight: 'the Highlight', summary: 'the Summary' } as Record<string, string>,
    space: 'Copy to',
    chooseSpace: 'Choose a space',
    person: 'Send to',
    choosePerson: 'Choose a teammate',
    takes: {
      note: 'The copy takes the note’s tags, the highlights linked to it, and the summaries attached to it, with their prompts.',
      highlight: 'The copy is the highlight alone. If a note is linked to the highlight, a copy of the note takes both.',
      tag: 'The copy goes on the same documents. If there is already a tag with this name there, the documents are added to that tag. Notes, saved searches, and projects that use the tag aren’t copied.',
      collection:
        'The copy takes the collection’s documents, headings, and settings, with the highlights, summaries, and prompts it uses. Where it prints all of a document’s tags, notes, or highlights, the copy prints those of the space it’s in.',
      collectionTemplate: 'The copy takes the template’s settings.',
      project:
        'The copy takes the project’s research question, dates, and focus tags. The notes, collections, and other records filed under the project aren’t copied.',
      savedSearch: 'The copy takes the search’s words, filters, and tags. It counts as a search that hasn’t been run.',
      workingCorpus: 'The copy has the same documents.',
      volumeScope: 'The copy has the same volumes.',
      visitPlan: 'The copy takes the plan’s documents and priority tiers, with each target’s tier, note, or exclusion.',
      summary: 'The copy takes the summary with its prompt.',
    },
    /** For a smart collection, in the place of `takes.collection`. */
    takesSmart:
      'The copy takes the collection’s saved search, its settings, and any prompt they name. Its documents are those the search finds, with the tags, notes, highlights, and summaries of the space it’s in.',
    apart: 'After that, a change to one doesn’t change the other.',
    waits: 'The copy waits in their inbox until they keep or dismiss it. You can’t take it back.',
    names: 'With the copy go the names of its tags and of the projects it’s filed under.',
    includeNotesDetail:
      'These are the notes the collection prints, and any others chosen for its documents. They stay here unless you include them. Without them, the copy prints its own space’s notes wherever this collection prints notes.',
    copy: 'Copy',
    copying: 'Copying…',
    send: 'Send',
    sending: 'Sending…',
    cancel: 'Cancel',
    loadingPeople: 'Reading who is in your teams…',
    noPeople: 'No one else is in your teams yet, so there is no one to send a copy to.',
    // Once it's made: where it went, and what became of all that its original holds or names, each on a line of its own.
    copied: (place: string) => `Copied to ${place}`,
    sent: (name: string) => `Sent to ${name}`,
    /** The reader's own space in the middle of a sentence. */
    own: 'your own space',
    joined: (tag: string, place: string) => `The copy joined the tag “${tag}”, which ${place} already had.`,
    /** How many documents a tag's copy is on, and how many of them had the tag that it joined. */
    onDocuments: (count: number, had: number) => {
      const documents = count === 1 ? 'the same document' : `the same ${count.toLocaleString('en-US')} documents`;
      if (had === 0) return `The tag is on ${documents}.`;
      return had === count ? `The tag was already on ${documents}.` : `The tag is on ${documents}, and was already on ${had.toLocaleString('en-US')} of them.`;
    },
    /** What goes with a copy, in this order. */
    what: {
      note: (count: number) => (count === 1 ? '1 research note' : `${count.toLocaleString('en-US')} research notes`),
      highlight: (count: number) => (count === 1 ? '1 highlight' : `${count.toLocaleString('en-US')} highlights`),
      summary: (count: number) => (count === 1 ? '1 summary' : `${count.toLocaleString('en-US')} summaries`),
      savedSearch: (count: number) => (count === 1 ? '1 saved search' : `${count.toLocaleString('en-US')} saved searches`),
      prompt: (count: number) => (count === 1 ? '1 prompt' : `${count.toLocaleString('en-US')} prompts`),
    },
    took: (what: string) => `The copy took ${what} with it.`,
    uses: (what: string, place: string) => `The copy uses ${what} that ${place} already had.`,
    tagsFound: (names: string, one: boolean, place: string) =>
      one ? `The tag ${names} was already in ${place}.` : `The tags ${names} were already in ${place}.`,
    tagsMade: (names: string, one: boolean, place: string) => (one ? `The tag ${names} is new in ${place}.` : `The tags ${names} are new in ${place}.`),
    projectsLeft: (names: string, one: boolean, place: string) =>
      `The copy isn’t filed under ${names}, ${one ? 'a project' : 'projects'} that ${place} doesn’t have.`,
    /** Of the notes that stayed: the one a highlight is linked to; and those a collection prints, or that were chosen for it. */
    noteLeft: 'The note linked to the highlight isn’t in the copy. A copy of the note takes both.',
    notesLeft: (count: number) =>
      count === 1
        ? 'The copy leaves out 1 research note that goes with the original.'
        : `The copy leaves out ${count.toLocaleString('en-US')} research notes that go with the original.`,
    /** Where a copy with no page of its own is listed. */
    listed: {
      collectionTemplate: 'The template is in the settings of every collection there.',
      savedSearch: 'The search is in Search, under Saved searches.',
    } as Record<string, string>,
    show: (place: string) => `Show in ${place}`,
    done: 'Done',
    // What a copy is refused for, where the server's own sentence knows a person or a space by an id alone.
    noTeammate: (name: string) => `${name} is no longer in a team with you, so the copy wasn’t sent.`,
    theirInboxFull: (name: string) => `${name}’s inbox is full, so the copy wasn’t sent. You can send it once they have kept or dismissed a copy that waits there.`,
    notInSpace: (name: string) => `You’re no longer in ${name}, so nothing was copied there.`,
    // The inbox.
    inbox: 'Inbox',
    /** On its button, for a screen reader, in the place of the number it shows. */
    waiting: (count: number) => `${count.toLocaleString('en-US')} waiting`,
    arrived: (count: number) => (count === 1 ? 'Your inbox has 1 new copy.' : `Your inbox has ${count.toLocaleString('en-US')} new copies.`),
    lead: 'Teammates sent you these copies. Keep one to add it to your own space, or dismiss it.',
    empty: 'Nothing is waiting for you. A copy that a teammate sends you waits here until you keep or dismiss it.',
    loading: 'Reading your inbox…',
    /** Each of the inbox's, by who sent it: what has a name, and what is on a document, by the document's title. */
    sentNamed: (who: string, what: string, name: string) => `${who} sent you ${what}, “${name}”.`,
    sentOn: (who: string, what: string, title: string) => `${who} sent you ${what} on “${title}”.`,
    /** One whose words can't be read, which can only be dismissed. */
    sentUnread: (who: string) => `${who} sent you a copy that this server can’t read. You can only dismiss it.`,
    someone: 'Someone who is no longer on this server',
    a: {
      note: 'a research note',
      highlight: 'a highlight',
      tag: 'a tag',
      collection: 'a collection',
      collectionTemplate: 'a collection template',
      project: 'a project',
      savedSearch: 'a saved search',
      workingCorpus: 'a working corpus',
      volumeScope: 'a volume scope',
      visitPlan: 'an Archives Visit',
      summary: 'a summary',
    },
    documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),
    volumes: (count: number) => (count === 1 ? '1 volume' : `${count.toLocaleString('en-US')} volumes`),
    tags: (names: string) => `Tags: ${names}`,
    fromTeam: (team: string) => `From ${team}`,
    keep: 'Keep',
    keeping: 'Keeping…',
    dismiss: 'Dismiss…',
    dismissing: 'Dismissing…',
    dismissTitle: 'Dismiss this copy?',
    dismissMessage: (who: string) => `The copy is deleted from your inbox. To have it after that, ask ${who} to send it again.`,
    /** The same for a sender the server no longer knows, whom nobody can ask. */
    dismissForGood: 'The copy is deleted from your inbox, and can’t be brought back.',
    dismissConfirm: 'Dismiss',
    dismissed: 'You dismissed the copy.',
    kept: (what: string) => `${what} is now in your own space`,
    /** In that, what has no name of its own. */
    the: { note: 'The note', highlight: 'The highlight', summary: 'The summary' } as Record<string, string>,
    showKept: 'Show It',
    gone: 'That copy is no longer in your inbox. You may have answered it in another window, or it went with the team it came from.',
  },
  /**
   * The project picker and the "Working on:" line (PLAN's S17f), in the app's words. The picker's
   * visible label, Project, is the History scope picker's; the app's menu has none.
   */
  projectPicker: {
    label: 'Project',
    global: 'Global Context',
    globalShort: 'Global',
    manage: 'Manage Projects',
    a11y: 'Switch project context',
    workingOn: 'Working on:',
    home: 'Project Home',
  },

  // ─── Browse and search ────────────────────────────────────────────────────
  search: {
    title: 'Search',
    label: 'Search the documents',
    submit: 'Search',
    syntax: 'Search syntax',
    syntaxBody:
      'Words are matched in any order, stemmed: treaty finds treaties. "Quoted words" are a phrase. AND, OR and NOT combine terms, and -word leaves a word out. Parentheses group. A trailing * matches a prefix. NEAR(word other, 10) finds words within 10 of each other. =word matches that exact word, unstemmed.',
    filters: 'Filters',
    documentType: 'Document type',
    documentTypes: { all: 'All', documentsOnly: 'Documents only', editorialNotesOnly: 'Editorial notes only' },
    dateFrom: 'From',
    dateTo: 'To',
    dateNote: 'A date range leaves out undated documents.',
    frontMatter: 'Include front matter',
    /** Search in, as the Mac's window offers it (`ScopeChip`): its lead-in, each chip and its help, and the refusal with all three off. */
    searchIn: 'Search in',
    scopes: { documents: 'Documents', notes: 'Notes', summaries: 'Summaries' },
    scopeHelp: {
      documents: 'Search the full text of FRUS documents (header, dateline, source note, body)',
      notes: 'Search the body text of your research notes',
      // The web's own: the Mac's "Search the text of generated AI summaries" is all a Mac holds, and
      // the web keeps the summaries a researcher writes too.
      summaries: 'Search the text of generated AI summaries and your own',
    },
    emptyScope: 'Enable at least one of Documents, Notes, or Summaries to search.',
    /** The Mac's My Tags, the filter's toggles of the user's tags, with each one's count over the results. */
    myTags: 'My Tags',
    /** What the closed filter says of its toggles, as the Mac's collapsed section does. */
    myTagsSummary: (count: number) => (count === 0 ? 'Any' : `${count.toLocaleString('en-US')} selected`),
    myTagsCountFooter: 'Counts are documents in your current results carrying that tag.',
    myTagCount: (name: string, count: number) =>
      `${name}: ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} in your current results`,
    /**
     * The Tags token's value, as the Mac's `tagFilterLabel` gives it, while the list is not known, or for several; and where
     * some of the search's tags are none of the user's, as the kit's `DeletedTagCopy.filterLabel` says it, but “unknown” for
     * its “deleted”: a link someone else sent can name a tag of theirs, which the server refuses as it refuses a deleted one.
     */
    tagsToken: {
      unresolved: '1 tag',
      count: (count: number) => `${count.toLocaleString('en-US')} tags`,
      unknown: (unknown: number, chosen: number) =>
        unknown < chosen
          ? `${chosen.toLocaleString('en-US')} tags, ${unknown.toLocaleString('en-US')} unknown`
          : unknown === 1
            ? 'Unknown tag'
            : `${unknown.toLocaleString('en-US')} unknown tags`,
    },
    /**
     * What such a search says in place of its results, as the kit's `DeletedTagCopy.emptyResult` does, and the button under
     * it, `searchWithout`, which leaves the tag out of this run alone (S42a). The web's own are the button where the page
     * can't tell which of several tags is gone, and the way on where a page has no button.
     */
    unknownTags: (count: number) =>
      count === 1
        ? 'This search filters by a tag that has been deleted or belongs to someone else, so it finds nothing.'
        : `This search filters by ${count.toLocaleString('en-US')} tags that have been deleted or belong to someone else, so it finds nothing.`,
    searchWithout: (count: number) => (count === 1 ? 'Search Without It' : 'Search Without Them'),
    searchWithoutTags: 'Search Without Tags',
    clearUnknownTags: (count: number) =>
      count === 1 ? 'Clear the Tags filter to search without it.' : 'Clear the Tags filter to search without them.',
    /** A row's tags, the web's name for the list of the Mac's ◆ chips. */
    rowTags: 'Your tags',
    /**
     * The Person field (S42a), in the words of the app's Filters (`SearchFilterView.personSection`), where "your volumes"
     * are this server's, and "the app finishes indexing" is the server's too. The list's name is the web's own.
     */
    person: {
      placeholder: 'Search by person name…',
      help: 'Type a person’s name to filter results to documents that mention them.',
      matches: 'Matching people',
      none: (name: string) => `No name in the lists of persons in this server’s volumes matches “${name}”.`,
      cut: (shown: number, total: number) =>
        `These are ${shown.toLocaleString('en-US')} of the ${total.toLocaleString('en-US')} people whose names match. Type more of the name to see the others.`,
      gathering: 'People appear here once this server finishes indexing its volumes.',
    },
    volumes: 'Volumes',
    removeVolume: (title: string) => `Remove ${title}`,
    /** A filter token's field, as the Mac's search window names it; a recalled search's phrase, prefix and excluded terms are the web's own. */
    filterFields: { years: 'Years', person: 'Person', tags: 'Tags', subject: 'Subject', phrase: 'Phrase', prefix: 'Prefix', excluding: 'Excluding' },
    /** Up to three years by name, as the Mac's Years token shows them. */
    years: (years: readonly string[]) =>
      years.length === 0 ? 'none' : years.length <= 3 ? years.join(', ') : `${years.length.toLocaleString('en-US')} years`,
    narrowedBy: 'Narrowed by',
    clearThisFilter: 'clear this filter',
    narrowedFrom: (total: number) => `narrowed from ${total.toLocaleString('en-US')}`,
    results: 'Results',
    count: (total: number, basis: 'exact' | 'atLeast') =>
      `${basis === 'atLeast' ? 'At least ' : ''}${total.toLocaleString('en-US')} ${total === 1 ? 'document matches' : 'documents match'}`,
    showing: (first: number, last: number) => `showing ${first.toLocaleString('en-US')}–${last.toLocaleString('en-US')}`,
    coverage: (indexed: number, manifest: number) =>
      `in ${indexed.toLocaleString('en-US')} of ${manifest.toLocaleString('en-US')} volumes indexed on this server`,
    none: 'No documents match.',
    pastEnd: 'This page is past the last result.',
    searching: 'Searching…',
    editorialNote: 'Editorial Note',
    frontMatterBadge: 'Front Matter',
    pages: 'Pages',
    previous: 'Previous',
    next: 'Next',
    page: (page: number, pages: number) => `Page ${page} of ${pages}`,
    pageCount: (pages: number) => `${pages.toLocaleString('en-US')} ${pages === 1 ? 'page' : 'pages'}`,
    pageSize: 'Per page',
    /** The notice above the results when a search keeps only part of its match, as the Mac's window gives it. */
    overCap: (loaded: number, total: number) => `Showing ${loaded.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} matches`,
    overCapGuidance: 'Narrow your search with a date range, volume filter, or more specific terms to load every match.',
    notReady: (detail: string) => `The server has no index to search yet. ${detail}`,
    /** The sort bar's label and each order's tooltip; the orders' own labels are the kit's, from the server. */
    sort: 'Sort',
    sortHelp: {
      relevance: 'Sort results by BM25 relevance — best matches first',
      dateAscending: 'Sort by document date, oldest first. Undated documents go to the end.',
      dateDescending: 'Sort by document date, most recent first. Undated documents go to the end.',
    } as Record<string, string>,
  },
  /**
   * Search by meaning (S27d), in the words of the Mac's Search by picker (`SearchMode`), its field's prompt, its tip
   * for Meaning mode (`SearchTipNote.meaningMode`) and a hit in a volume it has not downloaded
   * (`SemanticUndownloadedRow`), where the web speaks of a volume this server does not serve, with no download to offer,
   * as the model and the vectors are in the image. The header's count, the strip's sentences, the empty state's heading
   * and sentence, what a row's percentage means and a row's chip are the kit's, which the server gives
   * (`ResultSetScope.headerDescription` is the kit's since FRUS-Explorer#2202); the strip's landmark is the web's own.
   */
  meaningSearch: {
    searchBy: 'Search by',
    modes: { keywords: 'Keywords', meaning: 'Meaning' },
    placeholder: 'A question in your own words…',
    tip: 'These tips are for Keywords search. A Meaning search reads your words as a whole, so quotation marks, AND, OR, NOT, a minus sign, parentheses, *, NEAR and = have no special effect.',
    strip: 'About this Meaning search',
    beyondDocument: (documentId: string, volumeTitle: string) => `Document ${documentId} in ${volumeTitle}`,
    beyondNotServed: 'Volume not on this server — its documents are shown without titles.',
  },
  /**
   * Search Within These Results (S27e), in the words of the app's `SearchLayerDirection`, `SearchLayerBaseRow` and
   * `SearchLayerCopy`: the command that holds the list on screen, named by what it will do, with the Mac's toolbar help;
   * the field's prompt while a list is held; the held list's row, its Swap and its close button; what a screen reader
   * hears as a list is left; and Save this search's line while one is held. The sentences that count a list or a layer
   * are the kit's, from the server. `held` names the row while the server is asked: the web's own.
   */
  searchLayer: {
    start: { wordsInMatches: 'Find Words in These Matches', rankByMeaning: 'Rank These Results by a Question' },
    prompt: { wordsInMatches: 'Words to find in these matches…', rankByMeaning: 'A question to rank these results by…' },
    help: {
      wordsInMatches: 'Find words in these closest matches. They keep their order, and only those that contain your words stay listed.',
      rankByMeaning: 'Rank these results by a question. Every result stays listed, the closest first.',
      rankWholeMatch: (ceiling: number) =>
        `Rank every result of this search by a question, not only those loaded. The closest ${ceiling.toLocaleString('en-US')} are listed.`,
    },
    held: 'The list you are searching within',
    swap: 'Swap',
    swapLabel: 'Swap the two searches',
    leave: 'Stop searching within these results',
    leaveHelp: 'Show the list you were searching within again, as it was',
    left: 'Stopped searching within these results',
    saveSearchUnavailable: 'Save Search is off while you search within results. Save as Working Corpus keeps these results.',
  },
  /**
   * The Semantic matches (experimental) under a keyword search that found nothing (S27e), in the words of the app's
   * `SemanticSearchFallbackView`; the caption and the empty card's sentence are the kit's, from the server.
   */
  meaningFallback: {
    title: 'Semantic matches (experimental)',
    searching: 'Searching by meaning…',
    emptyTitle: 'No semantic matches yet',
    tooLong: 'This search is too long for the model. Try a shorter phrasing.',
    failed: 'Semantic search could not run. Try again.',
  },
  /**
   * Saved searches (S17e), in the words of the Mac's Save Search sheet (`SaveSearchSheet`), its toolbar's two
   * bookmark buttons and its Saved Searches sheet (`SavedSearchesView`), with the NEW capsule and "+N since last
   * run". The sheet's empty line, which names the Mac's bookmark button, and the line for what a Mac's saved
   * search sets that a recall here runs without, are the web's own. The question before one is deleted (S42a) is the
   * app's (`DeleteQuestion.savedSearch(named:smartCollections:)`), but for its first sentence: the app's says that the
   * reader's other devices lose the search too, once they sync, and here it's a team's other members (`spaces.teams`).
   */
  savedSearches: {
    save: 'Save this search',
    saveHelp: 'Save this search so you can quickly run it again',
    open: 'Saved searches',
    openHelp: 'Browse and re-run your saved searches',
    saveTitle: 'Save Search',
    nameLabel: 'Name',
    namePlaceholder: 'Name this search',
    queryLabel: 'Query',
    saveButton: 'Save',
    cancel: 'Cancel',
    title: 'Saved Searches',
    emptyTitle: 'No Saved Searches',
    emptyDetail: 'Use Save this search in Search to save a search for quick access later.',
    done: 'Done',
    rename: 'Rename',
    renameTitle: 'Rename',
    renamePlaceholder: 'Name',
    renameSave: 'Save',
    renameCancel: 'Cancel',
    delete: 'Delete',
    /** A search with no name, as a rename can leave one, isn't named. */
    deleteTitle: (name: string) => (name.trim() === '' ? 'Delete Saved Search?' : `Delete “${name.trim()}”?`),
    deleteMessage: 'The saved search is deleted. The documents it finds are not.',
    /** What it supplies, one smart collection by its name and several by how many. */
    deleteCollection: (name: string) =>
      `This search supplies the documents for the smart collection “${name}”, which will have none without it.`,
    deleteCollections: (count: number) =>
      `This search supplies the documents for ${count.toLocaleString('en-US')} smart collections, which will have none without it.`,
    /** The web's own, whose question can come before the collections are read. That there are none is said aloud alone, once they are. */
    deleteReading: 'Checking which smart collections this search supplies…',
    deleteSuppliesNone: 'This search supplies no smart collections.',
    deleteUnread: 'The app couldn’t check which smart collections this search supplies. Any it supplies will have no documents without it.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
    newBadge: 'NEW',
    fresh: (count: number) => `+${count.toLocaleString('en-US')} since last run`,
    notRecalled: (names: readonly string[]) => `Runs here without what only the Mac’s search sets: ${names.join(', ')}.`,
    notRecalledNames: {
      booleanMode: 'any of the words',
      personRef: 'a person in one volume',
      projectId: 'a project',
      subjectRef: 'a topic',
    } as Record<string, string>,
  },
  /**
   * Working corpora (S17e), in the words of the Mac's Save as Working Corpus (`SaveWorkingCorpusSheet`), the
   * banner over a search inside one, the filter's My Working Corpora, and Browse's Working Corpora
   * (`CorporaIndexView`, `CorpusDocumentsView`), where "this device" becomes this server; the lines that name the
   * semantic map, iCloud and Settings are the web's own, and so are Rename and Delete, which the Mac keeps in its
   * Settings.
   */
  corpora: {
    save: 'Save as Working Corpus…',
    saveHelp: 'Save these results as a named working corpus you can search inside later',
    saveTitle: 'Save Working Corpus',
    nameHeader: 'Name',
    namePlaceholder: 'Corpus name',
    duplicate: 'You already have a corpus with this name. Both will be kept.',
    captured: 'Captured',
    documents: 'Documents',
    from: 'From',
    narrowedBy: 'Narrowed by',
    indexedNow: 'Volumes indexed now',
    footer:
      'The set is fixed at capture. Re-running the query later may find different documents; this corpus will not change, which is what makes counts taken inside it reproducible.',
    cancel: 'Cancel',
    saveButton: 'Save',
    preparing: 'Counting what this search shows…',
    inside: (name: string) => `Inside “${name}”`,
    insideUnknown: 'Inside a working corpus',
    leaveHelp: 'Leave this working corpus and search the full scope again',
    leave: 'Leave this working corpus',
    filterTitle: 'My Working Corpora',
    filterFooter: 'A working corpus is a fixed set of documents. Applying one searches only inside it. Manage them in Browse.',
    clear: 'Clear working corpus',
    noneIndexed: (name: string) => `None of “${name}” is indexed on this server.`,
    coverage: (indexed: number, total: number) =>
      `${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'document' : 'documents'} indexed on this server`,
    title: 'Working Corpora',
    emptyTitle: 'No Working Corpora',
    emptyDetail: 'A working corpus is a fixed set of documents captured from a result set — use “Save as Working Corpus” on Search results.',
    /** The list's footer: the web's first sentence, and since S34a the app's second (`browser.corpora.footer`). */
    listFooter:
      'A corpus is captured from a result set, in Search results, and kept on this server for you. Select corpora to build a new one from your existing captures; each seed corpus stays as it was.',
    untitled: 'Untitled Corpus',
    rowCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,
    capturedFrom: (query: string) => `captured from “${query}”`,
    rowLabel: (name: string, count: number) => `${name}, ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,
    rowHelp: 'Browse this corpus’s documents, grouped by volume',
    unavailableTitle: 'Corpus Unavailable',
    unavailableDetail: 'This corpus no longer exists — it may have been deleted.',
    notIndexed: 'Not indexed on this server',
    rename: 'Rename Corpus',
    renameTitle: 'Rename Working Corpus',
    delete: 'Delete Corpus',
    /** The app's question, by the name the list shows; its message is the web's own, but for the last sentence. */
    deleteTitle: (name: string) => `Delete “${name}”?`,
    deleteMessage:
      'The corpus is deleted. Its documents, and searches saved inside it, are not. Any corpora you made from it stay as they are.',
    deleteConfirm: 'Delete',
    /**
     * A corpus made from others (S34a, L66 and L94), in the app's words (`WorkingCorpusActionCopy`, `ResultSelectionCopy`,
     * the save's question in `SaveWorkingCorpusSheet` and its outcome, `WorkingCorpusCapture.outcome(savedName:)`): Select
     * and its bar, the list's three actions with what each makes, which corpus a subtraction keeps, a corpus's own screen's
     * choice of documents, and the question before the save, whose message the server writes. The Word Cloud's help says
     * "this server" where the app's says "this device".
     */
    select: 'Select',
    selectionDone: 'Done',
    selected: (count: number) => `${count.toLocaleString('en-US')} selected`,
    actions: 'Actions',
    combine: 'Combine…',
    combineHelp: 'A new corpus of every document the chosen corpora hold, each once',
    inCommon: 'Documents in Common…',
    inCommonHelp: 'A new corpus of the documents every chosen corpus holds',
    subtract: 'Subtract…',
    subtractHelp: 'Choose two: a new corpus of one’s documents that the other does not hold.',
    subtractTitle: 'Subtract Which?',
    subtractMessage: 'The new corpus holds the documents of the first that the second does not hold. Both seeds stay as they are.',
    subtractChoice: (kept: string, removed: string) => `“${kept}” without “${removed}”`,
    saveChosen: 'Save the Chosen as a Corpus…',
    saveRest: 'Save the Rest as a Corpus…',
    chooseVolume: 'Choose All',
    unchooseVolume: 'Choose None',
    deriveTitle: 'Save as Working Corpus?',
    deriveName: 'Name',
    saved: (name: string) => `Saved as the working corpus “${name}”`,
    saveFailed: 'The working corpus could not be saved.',
    wordCloud: 'Word Cloud',
    wordCloudHelp: 'Open a word cloud of this corpus’s documents indexed on this server',
  },
  /**
   * Volume scopes (S17e), in the words of the Mac's filter's My Volume Scopes, Browse's My Scopes
   * (`ScopeIndexView`) and its scope editor (`ScopeEditorView`), where "this device" becomes this server; the
   * lines that name Save as Scope, iCloud and Settings are the web's own, and so is Delete Scope, which the Mac
   * keeps in its Settings.
   */
  scopes: {
    filterTitle: 'My Volume Scopes',
    filterFooter: 'Applying a scope fills the volume picker with its indexed members. Manage scopes in Browse.',
    indexedOf: (indexed: number, total: number) =>
      `${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'volume' : 'volumes'} indexed`,
    noneIndexedRow: 'No indexed volumes',
    applyHint: 'Fills the volume picker with this scope’s indexed volumes',
    noneIndexed: (name: string) => `No volumes of “${name}” are indexed on this server.`,
    title: 'My Scopes',
    emptyTitle: 'No Scopes Yet',
    emptyDetail: 'A scope is a set of volumes you assemble yourself. Create one here.',
    coverage: 'Volume sets you assemble yourself, most recently edited first. Scopes also narrow Search.',
    new: 'New Scope',
    newHelp: 'Create an empty scope and choose its volumes',
    untitled: 'Untitled Scope',
    rowEmpty: 'No volumes yet',
    rowCaption: (count: number, edited?: string) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'}${edited ? ` · edited ${edited}` : ''}`,
    rowLabel: (name: string, count: number) => `${name}, ${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'}`,
    edit: (name: string) => `Edit ${name}`,
    editHelp: 'Rename this scope or change its volumes',
    drillCaption: (count: number) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'} in this scope, by volume number.`,
    drillMissing: (count: number) => `Entries referencing volumes outside this server’s catalog: ${count.toLocaleString('en-US')}.`,
    editTitle: 'Edit Scope',
    nameHeader: 'Name',
    namePrompt: 'Scope name',
    clearName: 'Clear the scope name',
    volumesHeader: (count: number) => `Volumes (${count.toLocaleString('en-US')})`,
    addVolumes: 'Add Volumes…',
    addVolumesHelp: 'Choose volumes from the All Volumes catalog',
    editorFooter: 'Removing a volume never deletes it from this server.',
    remove: (volumeId: string) => `Remove ${volumeId} from this scope`,
    unresolved: 'Not in this server’s catalog',
    pickerTitle: 'Add Volumes',
    pickerDone: 'Done',
    pickerCancel: 'Cancel',
    done: 'Done',
    unavailableTitle: 'Scope Unavailable',
    unavailableDetail: 'This scope no longer exists — it may have been deleted.',
    delete: 'Delete Scope',
    deleteTitle: 'Delete Scope?',
    deleteMessage: 'The scope is deleted. Its volumes are not.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
  },
  /** Checklist Mode (S17e), the Mac's toolbar toggle, strip, row action and empty state (`ChecklistCopy`). */
  checklist: {
    toggle: 'Checklist',
    toggleName: 'Checklist Mode',
    onHelp: 'Checklist review mode — hide results as you review them',
    offHelp: 'Turn off Checklist Mode and show every result',
    hidden: (count: number) => `${count.toLocaleString('en-US')} reviewed hidden`,
    nothingHidden: 'Nothing hidden',
    markPage: 'Mark Page Reviewed',
    markPageHelp: 'Hide every result on this page as reviewed',
    undo: 'Undo',
    undoHelp: 'Bring back the results the last Mark Page Reviewed hid',
    marked: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'result' : 'results'} marked reviewed`,
    undone: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'result is' : 'results are'} back in the list`,
    markReviewed: 'Mark Reviewed',
    allReviewedTitle: 'All Results Reviewed',
    allReviewedDetail: 'You’ve reviewed every result. Turn off Checklist Mode to see them again.',
    // S17f: the strip's line while the history records nothing, which is what hides an opened result.
    loggingOff: 'Opening a result does not hide it while Log Research Sessions is off in Settings. Mark Reviewed still hides a result.',
  },
  /** Browse's axes, as the Mac's sidebar names the five the web has; the group's name is the web's own. */
  axes: {
    label: 'Browse by',
    volumes: 'All Volumes',
    clusters: 'Clusters',
    annotations: 'Editors’ Annotations',
    people: 'People',
    corpora: 'Working Corpora',
    scopes: 'My Scopes',
  },
  /**
   * Browse's Clusters (PLAN's S28d), in the words of the app's `ClustersIndexView` and `ClusterDocumentsView`, the kit's
   * caption over the list (`ClustersAxis.indexCaption`) with its counts grouped as the web groups numbers, where "this
   * device" becomes this server. Why there is no list or no cluster is the server's sentence. The line for a link that
   * names another layout's cluster is the web's own, since the app keeps no cluster's id past its window.
   */
  clusters: {
    title: 'Clusters',
    loading: 'Loading the cluster data…',
    unavailableTitle: 'Clusters Unavailable',
    caption: (clusters: number, unclustered: number, documents: number) =>
      `An AI model and a clustering algorithm grouped the series’ documents into ${clusters.toLocaleString('en-US')} ${clusters === 1 ? 'cluster' : 'clusters'} by meaning. Each cluster’s name is the most distinctive words in a sample of its documents, not a subject heading. The semantic map draws each cluster as a colored region. The bars count a cluster’s documents by the era each one’s volume covers, not by its own date. Another ${unclustered.toLocaleString('en-US')} ${unclustered === 1 ? 'document' : 'documents'} (${(documents > 0 ? (unclustered / documents) * 100 : 0).toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1 })}%) ${unclustered === 1 ? 'belongs to no cluster, so it isn’t in this list.' : 'belong to no cluster, so they aren’t in this list.'}`,
    rowCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,
    rowLabel: (label: string, count: number) => `${label}, ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,
    rowHelp: 'Browse this cluster’s documents, grouped by volume',
    otherLayout: 'This link names a cluster of another release of the semantic map, which this server no longer draws.',
    countLabel: 'Documents in the series',
    footer:
      'A cluster is a grouping detected by an AI model that the corpus fell into on its own. It is comprised of documents whose language reads alike to an AI model. It is detected mathematically by turning its text into numeric vectors and clustering documents measured as similar rather than chosen by an editor. Its label is automatically assigned from the most distinctive words in a sample of the cluster’s documents. It is not a subject heading. Era counts reflect each volume’s coverage era, not each document’s own date.',
    seeOnMap: 'See on the semantic map',
    saveCorpus: 'Save as Working Corpus',
    /** Read through `insideQuotes`, whose period goes inside the name's quotation marks. */
    saved: (name: string) => `Saved “${name}”.`,
    /** After `saved`, for a cluster of more documents than a corpus holds; read through `onePeriod`, as the map's is. */
    savedCutShort: (kept: number, total: number, stopsIn: string) =>
      `It has the first ${kept.toLocaleString('en-US')} of the cluster’s ${total.toLocaleString('en-US')} documents, in order by volume, so it stops in ${stopsIn}. A working corpus can hold no more.`,
    showMore: 'Show more',
    paging: (shown: number, total: number) =>
      `Showing the first ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'document' : 'documents'}, in volume order.`,
    notIndexed: 'Not indexed on this server',
  },
  /**
   * The People screen (PLAN's S21g), the app's People browser (`PersonIndexView`), its person sheet
   * (`PersonIndexDetailSheet`), its merge picker and its Corrections sheet (`PersonCorrectionsView`), in the
   * app's words. "Syncs across your devices" is "for everyone on this server", where one curator's correction
   * changes everyone's people; "your" corrections and those "you make in the People browser" are the ones made on
   * this server, where a curator undoes them (Corrections' help and its empty list), and the corrections "the app
   * kept apart" are the index's. The app that is "indexing your volumes" is this server, indexing its own. An empty
   * server's sentence, who made a correction, the lines for one kept or undone
   * for the next export or a job and for people rebuilt since a page was loaded, and the note on an Import server
   * are the web's own. S21g's follow-up adds the sheet's Subjects and Career and a chip's pivot, the app's
   * `VolumeSubjectVolumesSheet` opened from a person, in the app's words, its counts in the app's one and many as
   * the kit's `CountCopy` chooses them (browse/annotationRules.ts's `counted`); the pivot's line while its volumes
   * load is the web's own.
   */
  people: {
    title: 'People',
    loading: 'Loading people…',
    /** With no index served yet, over the server's own sentence. */
    preparing: 'Preparing your index…',
    /** A list with no one in it while a Standalone server indexes volumes, whose people it groups once it has finished. */
    gatheringTitle: 'Still Gathering People',
    gatheringDetail: 'This server is indexing its volumes. When it has finished, it lists the people in them here.',
    emptyTitle: 'No People Indexed',
    emptyDetail: 'The served index lists no people yet: they come with the volumes it holds.',
    searchPrompt: 'Search people',
    noResults: (query: string) => `No Results for “${query}”`,
    noResultsDetail: 'Check the spelling or try a new search.',
    corrections: 'Corrections',
    correctionsHelp: 'Review and undo the merge and separate corrections made on this server',
    /** A row's number, which counts a document once for each person it names. */
    mentionCountSpokenOne: (count: string) => `${count} document`,
    mentionCountSpokenMany: (count: string) => `${count} documents`,
    possibleDuplicate: 'Possible duplicate',
    /** The spelling a volume prints by which a name found someone whose own name lacks it (S42a), as the app's Person filter says it. */
    alsoPrinted: (spelling: string) => `Also printed as “${spelling}”`,
    candidateHelp: 'May be the same as another person — open to review',
    taggingCaption: (volumes: string) =>
      `People are tagged in ${volumes}, and only those volumes' people appear here. In the others, search for the names.`,
    taggingLink: 'Volumes that tag people',
    reconciled: 'Reconciled identity',
    reconciledHelp: 'Matched to the bundled name-authority data',
    mentions: 'Mentions',
    active: 'Active',
    subjectsHeader: 'Subjects',
    /** The app's note, then the subject data's caption (`SubjectDataCaption.trailing`). */
    subjectsNote: `Volume-level: subjects characteristic of the volumes where this person is mentioned — not per-document tags. ${subjectDataCaption}`,
    /** A chip's spoken value, its category and how many of the person's volumes carry it. */
    subjectChipValue: (category: string, volumes: string) => `${category}, in ${volumes} mentioning this person`,
    subjectChipVolumeOne: (count: string) => `${count} volume`,
    subjectChipVolumeMany: (count: string) => `${count} volumes`,
    subjectChipHint: 'Shows other volumes covering this subject',
    subjectChipHelp: 'Subject of volumes where this person is mentioned — click to see all volumes covering it',
    findMentions: 'Find all mentions',
    findMentionsHelp: 'Open Search filtered to documents that mention this person',
    noMentions: 'This person has no indexed document mentions to open — they appear only in a volume’s front-matter person list.',
    viaf: 'View on VIAF',
    viafHelp: 'Open this person’s VIAF authority record',
    wikidata: 'View on Wikidata',
    wikidataHelp: 'Open this person’s Wikidata item',
    careerHeader: 'Career',
    careerSource:
      'From the Department’s Principal Officers and Chiefs of Mission register. The register lists some older posts under a later title, and some countries under a later name. Check a title in the volumes before you cite it.',
    /** A chip's pivot: the volumes covering its subject, none excluded, as the app's sheet lists them from a person. */
    subjectVolumesOne: (count: string) => `${count} volume covers this subject`,
    subjectVolumesMany: (count: string) => `${count} volumes cover this subject`,
    subjectVolumeHint: 'Opens this volume in the browser',
    subjectVolumesEmptyTitle: 'No volumes',
    subjectVolumesEmptyDetail: 'No volume in the series carries documents on this subject.',
    subjectVolumesLoading: 'Loading volumes…',
    mergeManual: 'Merge with another person…',
    mergeManualHelp: 'Combine this identity with another person you choose',
    mergeManualFooter:
      'Use this when one person appears under different names and the index kept them apart. The change is for everyone on this server and can be undone from Corrections.',
    possiblySameHeader: 'Possibly the Same Person',
    possiblySameFooter: 'Merge if these records refer to the same person. The change is for everyone on this server.',
    merge: 'Merge',
    mergeSpoken: (name: string) => `Merge ${name} into this person`,
    recordsHeader: (count: number) => `Records in This Identity (${count})`,
    recordsFooter: 'Separate a record if it refers to a different person.',
    separate: 'Separate',
    separateSpoken: (name: string) => `Separate ${name} into its own identity`,
    done: 'Done',
    cancel: 'Cancel',
    mergeConfirmTitle: 'Merge these identities?',
    mergeConfirmAction: 'Merge',
    mergeConfirmMessage: (a: string, b: string) =>
      `“${a}” and “${b}” will become a single identity. Merging is transitive — if you later merge a third record with either one, all three become one identity. You can undo this from Corrections.`,
    mergeAuthorityWarning:
      'These records match different entries in the bundled name-authority data, so they may be distinct. Merge only if you’re sure.',
    inProgress: 'Applying correction…',
    mergeDone: (a: string, b: string) => `Merged ${a} into ${b}`,
    separateDone: (name: string) => `Separated ${name}`,
    pickerTitle: 'Merge With…',
    pickerHint: 'Merges this person into the current identity',
    pickerMore: (count: number) => `${count.toLocaleString('en-US')} more — type more of the name to find them.`,
    correctionsTitle: 'Corrections',
    correctionsEmptyTitle: 'No Corrections',
    correctionsEmptyDetail: 'Merges and separations made on this server’s People screen appear here, where a curator can undo them.',
    correctionsFooter: 'Undoing a correction rebuilds the affected identities for everyone on this server.',
    correctionMerged: (a: string, b: string) => `${a} and ${b} — merged`,
    correctionSeparated: (a: string) => `${a} — separated`,
    undo: 'Undo',
    undoSpoken: (title: string) => `Undo: ${title}`,
    undoInProgress: 'Undoing correction…',
    undoDone: 'Correction undone',
    madeBy: (when: string, who: string) => `${when}, by ${who}`,
    waitingExport: 'Applied when the next export is installed',
    waitingJob: 'Waiting to be applied',
    keptForExport: 'The correction is kept, and the next export this server installs is given it.',
    keptForJob: 'The correction is kept, and is applied once the jobs before it end.',
    undoneForExport: 'The next export this server installs is given the change.',
    undoneForJob: 'The index takes the change once the jobs before it end.',
    importNote:
      'This server serves an export made on the Mac: a correction made here is kept, and the next export installed is given it. Until then the people are the export’s.',
    peopleChanged: 'The people have been rebuilt since this page was loaded, so they have been loaded again: choose once more.',
  },
  /** The Reading picker, as the Mac's window titles it, and the set each reading covers, from its tooltip. */
  readings: {
    label: 'Reading',
    help: 'How to read these results. The concordance covers this page; the others cover the whole retained set.',
    /** Since S29f the Mac's four, Collocates among them, which S24i offered refused until the server's tagger. */
    titles: { list: 'List', timeline: 'Timeline', concordance: 'Concordance', collocates: 'Collocates' },
  },
  timeline: {
    /** The mode picker's name, which the Mac's segmented picker hides. */
    viewMode: 'View mode',
    modes: { chart: 'Chart', list: 'List' },
    loading: 'Loading timeline…',
    emptyTitle: 'No Dated Documents',
    emptyDetail: 'None of these documents have machine-readable dates.',
    undated: (count: number) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} without a reliable date excluded from the timeline.`,
    /** Above the chart when the search keeps only part of its match: the shape is a ranking's. */
    /** The kit's `ResultSetScope.timelineBiasCaption` for a keyword search (Copy-6m), held by a parity test: the
     * browser shows it by the Mac's rule over two answers, the timeline's and the search's count. */
    bias: 'These are the highest-scoring matches, not a sample across time, so the whole match may fall differently over the years.',
    /** The chart's axes, as the Mac's chart names them. */
    year: 'Year',
    documents: 'Documents',
    /** The chart's name for assistive technology, and the web's own words for its table. */
    chartLabel: (first: string, last: string, documents: number, years: number) =>
      first === last
        ? `Documents per year: ${documents.toLocaleString('en-US')} in ${first}`
        : `Documents per year, ${first} to ${last}: ${documents.toLocaleString('en-US')} in ${years.toLocaleString('en-US')} years`,
    table: 'Table of the counts',
    /** What the chart says of the bar under the pointer. */
    readout: (year: string, count: number) => `${year}: ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,
    failed: 'The timeline could not be computed.',
  },
  concordance: {
    alignBy: 'Align by',
    /** Unqualified on one page, where “on this page” says nothing. */
    count: (occurrences: number, documentsOnPage: number, singlePage: boolean) =>
      `${occurrences.toLocaleString('en-US')} ${occurrences === 1 ? 'occurrence' : 'occurrences'}${
        singlePage ? '' : ` in the ${documentsOnPage.toLocaleString('en-US')} ${documentsOnPage === 1 ? 'document' : 'documents'} on this page`
      }`,
    emptyTitle: 'No Aligned Occurrences',
    emptyDetail:
      'These results matched, but none of their text could be aligned on your search term. Phrase, wildcard and proximity searches match in ways a concordance cannot center on a single word.',
    omitted: (count: number, limit: number) =>
      count === 1
        ? `1 further occurrence isn’t shown — each document contributes at most ${limit.toLocaleString('en-US')} lines.`
        : `${count.toLocaleString('en-US')} further occurrences aren’t shown — each document contributes at most ${limit.toLocaleString('en-US')} lines.`,
    unaligned: (count: number) =>
      count === 1
        ? '1 matching document contributed no line — its match isn’t a whole word this view can center on.'
        : `${count.toLocaleString('en-US')} matching documents contributed no line — their match isn’t a whole word this view can center on.`,
    /** The lines' name for assistive technology, the web's own. */
    lines: 'Occurrences',
    loading: 'Building the concordance…',
    failed: 'The concordance could not be built.',
  },
  /**
   * Collocates (S29f), the Mac's `CollocationView`: its controls and its loading line, the app's, and the number at the end of
   * each neighbour's row, the multiple whole from ten and to one place below. The list's notes and a row's own numbers are
   * the kit's sentences, from the server. The list's name and a failure are the web's own.
   */
  collocates: {
    within: 'Within',
    /** The Within picker's choices and Rank by's, the app's (`search.collocation.window.many`, `CollocationOrder.pickerLabel`). */
    window: (size: number) => `±${size.toLocaleString('en-US')} ${size === 1 ? 'word' : 'words'}`,
    orders: { evidence: 'Evidence', effect: 'Concentration' },
    rankBy: 'Rank by',
    loading: 'Reading the words around your matches…',
    list: 'Words near your matches',
    failed: 'The collocates could not be read.',
    /** The row's multiple, as the app's `formatted(.number.precision(.fractionLength(_:)))` gives it. */
    multiple: (fold: number) =>
      fold >= 10
        ? fold.toLocaleString('en-US', { maximumFractionDigits: 0, roundingMode: 'halfEven' })
        : fold.toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1, roundingMode: 'halfEven' }),
    /** The number the list is ordered on: G² to one place under Evidence, the multiple under Concentration. */
    evidence: (logLikelihood: number) =>
      logLikelihood.toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1, roundingMode: 'halfEven' }),
    concentration: (multiple: string) => `${multiple}×`,
    /** The web's own: a neighbour opens a search for itself, as a word of the Word Cloud does (`Search for this term`). */
    searchHint: 'Search for this term',
  },
  inspector: {
    /** The strip's name for assistive technology; the Mac's strip shows no title. */
    label: 'Query Inspector',
    matchTag: 'MATCH',
    showDetail: 'Show term detail',
    hideDetail: 'Hide term detail',
    /** The strip's sentences are the kit's (`QueryInspectorCopy`, FRUS-Explorer#2202), which the server sends. */
    excludedTag: 'EXCLUDED',
    exactTag: 'EXACT',
    structuredTag: 'ADVANCED',
    notAppliedTag: 'NOT APPLIED',
    countInScope: 'Count each term in scope…',
    counting: 'Counting…',
  },
  /** The search window's view of a search that found nothing: its sentences are the kit's, which the server sends. */
  zeroResult: {
    title: 'No Results',
    // The web's own: the server could not count the search's terms one at a time, which the Mac's view never fails to.
    failed: 'The terms of this search could not be counted one at a time.',
  },
  facets: {
    toggle: 'Facets',
    toggleHelp: 'Break your results down by year, volume, person, document type, archival provenance, and subject',
    hideHelp: 'Hide the result-set facets',
    panel: 'Result-set facets',
    /** The kit's `FacetPanelCopy.preambleHeadline` for a keyword search, which the browser keeps: the count is the search's. */
    describing: (count: number) =>
      count === 1 ? 'Describing the 1 match' : `Describing all ${count.toLocaleString('en-US')} matches`,
    /** The kit's `FacetPanelCopy.preambleDetail` for a keyword search. */
    wholeMatch: 'These counts cover every result your search found, including any the list doesn’t show.',
    sections: {
      years: 'Years',
      volumes: 'Volumes',
      people: 'People',
      documentType: 'Document type',
      provenance: 'Archival provenance',
      subjects: 'Subjects',
    },
    counting: 'Counting…',
    none: 'Nothing to break down here.',
    failed: 'This breakdown could not be computed.',
    sortOrder: 'Sort order',
    rowsPerPage: 'Rows per page',
    filterRows: (count: number) => `Filter ${count.toLocaleString('en-US')} rows`,
    clearRowFilter: 'Clear filter',
    previousPage: 'Previous page',
    nextPage: 'Next page',
    pageIndicator: (page: number, pages: number) => `${page} / ${pages}`,
    rowStates: { neutral: 'Not selected', included: 'Included', excluded: 'Excluded' },
    stagedHint: 'Cycles between included, excluded, and not selected. Choose rows, then Apply.',
    included: (count: number) => `${count.toLocaleString('en-US')} included`,
    excluded: (count: number) => `${count.toLocaleString('en-US')} excluded`,
    clear: 'Clear',
    apply: 'Apply',
    sectionChanged: 'These rows have changed since they were counted, so they are counted again. Choose again, then Apply.',
    narrowTo: (label: string) => `Narrow the search to ${label}`,
    /** The kit keys a document-type row 0 for documents and 1 for editorial notes. */
    documentTypes: { '0': 'Documents', '1': 'Editorial notes' } as Record<string, string>,
    /** The subject data's caption alone, as the app's panel shows it (`SubjectDataCaption.text`). */
    subjectsSource: subjectDataCaption,
  },
  browse: {
    title: 'All Volumes',
    breadcrumb: 'Breadcrumb',
    filter: 'Title or volume number',
    subseries: 'Subseries',
    allSubseries: 'All subseries',
    indexedOnly: 'Indexed on this server',
    showing: (shown: number, total: number) =>
      `Showing ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} volumes`,
    coverage: (indexed: number, withTEI: number) =>
      `${indexed.toLocaleString('en-US')} indexed on this server · ${withTEI.toLocaleString('en-US')} with their TEI on this server`,
    noMatches: 'No Matching Volumes',
    noMatchesDetail: 'No volume title or number matches this search.',
    /** Under the same heading where a subseries is chosen too, the app's sentence for a subseries's page. */
    noMatchesFilters: 'No volumes match the current filters.',
    /** Under it where the checkbox alone hides every volume, the app's sentence for its downloaded-only filter, with a server's word for it. */
    noneIndexed: 'This list shows indexed volumes only, and none of these is indexed on this server.',
    partial: 'Partial',
    planned: 'Planned',
    indexed: 'Indexed',
    teiHere: 'TEI on this server',
    published: (date: string) => `Published ${date}`,
    generalEditor: (name: string) => `General Editor: ${name}`,
    partiallyPublished: 'Partially Published',
    documentCoverage: (indexed: number, total: number) =>
      `${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} ${total === 1 ? 'document' : 'documents'} indexed on this server`,
    noTEI: 'Its TEI isn’t on this server, so its documents can’t be read here.',
    /** The line the page shows when a page link opened it, as the app's FollowedPageLink.notice words it for a volume not downloaded. */
    followedPage: (page: string, teiAvailable: boolean) =>
      `You followed a link to page ${page} of this volume, which ${teiAvailable ? 'this server hasn’t indexed' : 'isn’t on this server'}.`,
    /**
     * The line the page shows above its contents when a page link opened it because nothing in the volume opens the
     * page: the app's FollowedPageLink.notice, word for word, with the page as the link names it or, for a break named
     * by its id, none.
     */
    followedPageUnopened: (page?: string) =>
      page === undefined
        ? 'You followed a link to a page of this volume. No document or section that the app can open is printed on that page, so the volume’s contents are shown instead.'
        : `You followed a link to page ${page} of this volume. No document or section that the app can open is printed on that page, so the volume’s contents are shown instead.`,
    /** The link under either line to the page on history.state.gov, the app's FollowedPrintedPageButton, word for word. */
    followedPagePrinted: (page: string) => `Open Page ${page} on history.state.gov`,
    sections: 'Sections',
    documents: (count: number) => `Documents (${count.toLocaleString('en-US')})`,
    /** The row of a section's own text, as the app's Browse names it, by the section's title. */
    readSection: (title: string) => `Read ${title}`,
    /** The sentence under that row, the app's. */
    ownTextNote: 'The text this section prints outside the documents and sections it holds.',
    noContents: 'Neither an index nor the TEI on this server gives this volume’s contents.',
    notIndexedBadge: 'Not indexed on this server',
    editorialNote: 'Editorial Note',
    loading: 'Loading…',
  },
  /**
   * The editors' annotations (FRUS-Explorer#1859 to #1862, and their follow-ups #1868, #1873 and #1874), in
   * the app's words: a volume page's Editors’ Annotations (`VolumeAnnotationsPresentation`,
   * `VolumeAnnotationsSection`), and Browse's axis of that name with a layer's page and its lists
   * (`AnnotationLayer`, `AnnotationsAxis`, `AnnotationsAxisViews`).
   * A count's two forms are the app's one and many, which browse/annotationRules.ts chooses as the app's
   * `CountCopy` does; a `%1$@`/`%2$@` form takes its arguments in the app's order. The web's own: six
   * of the "In the app" sentences (`appUse`), where the app's name a screen this server does not have
   * yet, or a way in. Of a bundled file the server couldn't read, a page says the server's own sentence
   * under the app's title.
   */
  annotations: {
    title: 'Editors’ Annotations',
    families: { named: 'Who is named', provenance: 'Where it came from', connects: 'How it connects' },
    layers: {
      people: 'People tagged',
      abbreviations: 'Abbreviations explained',
      correspondents: 'Senders and recipients',
      subjects: 'Subject lines',
      participants: 'Meeting participants',
      sourceNotes: 'Source notes',
      classification: 'Classification markings',
      excisions: 'Redactions marked as not declassified',
      editorialOmissions: 'Marked editorial omissions',
      despatch: 'Despatch numbers',
      numbered: 'Numbered documents',
      crossReferences: 'Cross-references',
      editorialNotes: 'Editorial notes',
      footnotes: 'Footnotes',
      marginalNotes: 'Marginal notes',
      printedAids: 'Front and back matter',
    },
    /** The two standard layers narrower than a layer, which a volume's page lists as absent. */
    referencesToDocuments: 'References to documents',
    noteOnSources: 'Note on Sources',
    /** The front and back matter's sections by the kind that names each, "intro" for both kinds the app calls Introduction. */
    aids: {
      preface: 'Preface',
      foreword: 'Foreword',
      intro: 'Introduction',
      sources: 'Sources',
      terms: 'Abbreviations',
      persons: 'Persons',
      'list-of-papers': 'List of Papers',
      'note-on-covert-actions': 'Note on U.S. Covert Actions',
      'press-release': 'Press Release',
      'volume-summary': 'Volume Summary',
      index: 'Index',
      errata: 'Errata',
    } as Record<string, string>,
    // A row's line, its parts joined by the app's separator.
    separator: ' · ',
    ofDocumentsOne: (total: string, count: string) => `${count} of ${total} document`,
    ofDocumentsMany: (total: string, count: string) => `${count} of ${total} documents`,
    personsListedOne: (count: string) => `${count} person listed`,
    personsListedMany: (count: string) => `${count} people listed`,
    termsListedOne: (count: string) => `${count} term listed`,
    termsListedMany: (count: string) => `${count} terms listed`,
    /** The kit's `CountCopy.documents`. */
    documentsOne: (count: string) => `${count} document`,
    documentsMany: (count: string) => `${count} documents`,
    sourceForms: {
      citations: 'archival citations (“Source: …”)',
      fileNumbers: 'file numbers above the heading',
      both: 'archival citations and file numbers',
    },
    excisionsOne: (count: string) => `${count} document with a redaction marked`,
    excisionsMany: (count: string) => `${count} documents with redactions marked`,
    editorialOmissionsOne: (count: string) => `${count} document with an editorial omission marked`,
    editorialOmissionsMany: (count: string) => `${count} documents with editorial omissions marked`,
    editorialNotesOne: (count: string) => `${count} editorial note`,
    editorialNotesMany: (count: string) => `${count} editorial notes`,
    xrefDocumentsOne: (count: string) => `${count} document cites another in this volume`,
    xrefDocumentsMany: (count: string) => `${count} documents cite others in this volume`,
    xrefVolumesOne: (count: string) => `${count} document cites other volumes`,
    xrefVolumesMany: (count: string) => `${count} documents cite other volumes`,
    xrefPagesOne: (count: string) => `${count} document cites printed pages`,
    xrefPagesMany: (count: string) => `${count} documents cite printed pages`,
    rowSpoken: (label: string, detail: string) => `${label}: ${detail}.`,
    rowHint: 'Opens what the editors did, and the volumes that carry it.',
    absentTitle: (count: string) => `Not in this volume (${count})`,
    absentSpoken: (label: string) => `Not in this volume: ${label}.`,
    standardFrom: (year: string) => `Standard in the volumes covering ${year} on.`,
    peopleHint: 'Search the names instead.',
    // The axis.
    ofVolumesOne: (total: string, count: string) => `${count} of ${total} volume`,
    ofVolumesMany: (total: string, count: string) => `${count} of ${total} volumes`,
    /** The kit's `CountCopy.volumes`. */
    volumesOne: (count: string) => `${count} volume`,
    volumesMany: (count: string) => `${count} volumes`,
    eraRetrospective: 'the late retrospectives',
    eraSpan: (first: string, last: string) => `${first}–${last}`,
    eraFrom: (first: string) => `${first} on`,
    eraRetrospectiveShort: 'Retro.',
    eraRetrospectiveTitle: 'Late retrospectives',
    standardNoneRetrospective: 'No era made it standard. It is most common in the late retrospective volumes.',
    standardNone: (era: string) => `No era made it standard. It is most common in the volumes covering ${era}.`,
    /** Redactions' sentence in place of an era's: the practice follows the year a volume was published, not the years it covers. */
    standardRedactions:
      'Volumes produced after the passage of the 1991 statute include explicit editorial annotation of redactions made during the declassification process.',
    layerSpoken: (label: string, volumes: string) => `${label}: ${volumes}.`,
    bandSpoken: (era: string, volumes: string) => `${era}: ${volumes}`,
    cellSpoken: (label: string, band: string) => `${label}, ${band}`,
    indexCaption: (volumes: string) =>
      `What the editors of ${volumes} annotated, layer by layer. A layer that runs through a volume, such as people tagged, counts when it reaches at least half the volume's documents. Annotation types found here and there, such as an editorial note, count when one document carries them. Each strip shades the eras, earliest first and the late retrospectives last, by the share of their volumes that carry the layer.`,
    rowHelp: 'What the editors did, when it became standard, and the volumes that carry it',
    // A layer's page.
    practiceHeader: 'What the editors did',
    erasHeader: 'Era by era',
    appHeader: 'In the app',
    volumesHeader: 'Volumes',
    rules: {
      people: 'A volume counts when at least half its documents link a name to its List of Persons.',
      abbreviations: 'A volume counts when at least half its documents link a term to its List of Abbreviations.',
      correspondents: 'A volume counts when at least half its documents mark a sender or a recipient in the heading.',
      subjects: 'A volume counts when one of its documents prints a Subject line.',
      participants: 'A volume counts when one of its documents lists who attended a meeting.',
      sourceNotes: 'A volume counts when at least half its documents carry a source note, of either form.',
      classification: 'A volume counts when at least half its documents carry a classification marking, as the app reads them.',
      excisions: 'A volume counts when one of its documents marks a redaction as not declassified: text in it, or the whole document.',
      editorialOmissions:
        'A volume published from 1925 counts when one of its documents says, in brackets, what the editors left out: “[Here follows …]” or “[Omitted here is …]”.',
      despatch: 'A volume counts when at least a tenth of its documents carry a despatch number.',
      numbered: 'A volume counts when at least half its documents print a document number.',
      crossReferences: 'A volume counts when one of its documents cites another of its documents, another volume or a printed page.',
      editorialNotes: 'A volume counts when it prints an editorial note.',
      footnotes: 'A volume counts when at least half its documents carry a footnote.',
      marginalNotes: 'A volume counts when one of its documents prints a marginal note.',
      printedAids: 'A volume counts when it prints one of the sections listed below.',
      sourceForm: 'A volume counts when at least half its documents carry a source note of this form.',
      aid: 'A volume counts when it prints this section.',
    },
    practices: {
      people: "The editors identified the key people in the volume and included a List of Persons with short summary descriptions of their official roles. These people are tagged as they appear in each document in the volume.",
      abbreviations: "The editors identified common abbreviations in the volume and included a List of Abbreviations that explains what they mean.",
      correspondents: 'The editors marked who sent each document, and to whom, in its heading.',
      subjects: 'Where a memorandum carried a Subject line, the editors printed it with the memorandum.',
      participants: 'Where a memorandum of conversation lists who took part, the editors marked the list.',
      sourceNotes:
        "A source note says where the editors found a document. It was printed first as a file number above the heading, and later as a note that begins “Source:” with the full archival citation. The earliest volumes print none: a despatch there carries its assigned serial number instead.",
      classification:
        "The editors printed each document's security classification, first above the dateline and later in the source note.",
      excisions:
        'The editors mark what declassification review redacted: a gap in the printed text, “[… not declassified]”, or a whole document withheld, listed in its place with its heading, its source note and the number of pages not declassified. From Secretary Kellogg’s 1925 order until the 1991 statute, volumes marked an omission with an ellipsis, whether the editors left the text out or it was not cleared for publication, so declassification redactions cannot be distinguished from editorial omissions. They are not counted here. Volumes published before the 1925 order marked an omission with a row of asterisks, under no written rule and without saying whose cut it was; those are not counted here either.',
      editorialOmissions:
        'Since Secretary Kellogg’s 1925 order, where the editors left out part of a document as not relevant to the volume, they could say so in brackets and describe what was omitted. Until the 1991 statute an ellipsis could also mark an omission, the editors’ or a redaction, and those are not counted here. Volumes published before the order marked an omission with a row of asterisks, not a bracketed note, and are not counted here.',
      despatch:
        'Older volumes print the number a diplomatic post gave each despatch it sent, “No. 74.”, by which the despatch is found in the archives.',
      numbered: 'The editors numbered the documents in print, so that each heading opens with its number: “12. Telegram From …”.',
      crossReferences:
        "The editors' notes point to other documents in the volume, to other volumes and to printed pages: “See Document 12,” “see p. 123.”",
      editorialNotes: 'Where no single document tells the story, the editors wrote a note of their own, set between the documents.',
      footnotes: "The editors' footnotes usually explain context or reference other documents.",
      marginalNotes: "A few volumes print notes written in a document's margin, set off from its text.",
      printedAids:
        'Besides its documents, a volume prints front and back matter to help you use it: a preface; lists of sources, abbreviations, and persons; and an index.',
    },
    /**
     * What the app does with each layer, as the app's `appUse` says it where every screen it names is
     * this server's too; for people, source notes, classification and cross-references the sentence is
     * the web's own, naming only what the web edition has, and despatch numbers take the app's line for
     * a layer nothing else reads. Front and back matter's is the web's own too: a volume's page here lists
     * its persons and doesn't open them, which the reader does where Next or a link reaches them.
     */
    appUse: {
      people: 'The reader opens a linked person’s entry. Where a volume does not link its names, rely on keyword search instead.',
      abbreviations: "The reader opens a linked abbreviation's meaning.",
      sourceNotes: 'The reader shows each document’s source note.',
      classification: 'The reader shows a document’s marking as the volume prints it.',
      numbered: 'Document titles and citations give the number the volume prints.',
      crossReferences: 'The reader follows each one.',
      editorialNotes: 'Search can limit its results to editorial notes.',
      footnotes: 'The reader shows each footnote with its document.',
      printedAids: 'A volume’s page lists them under Front Matter and Back Matter, and the reader opens each one.',
      none: 'The reader shows these as printed. Nothing else in the app reads them yet.',
    },
    // A layer's lists.
    drillWith: 'Volumes with it',
    drillWithout: 'Volumes without it',
    drillWithTitle: (label: string) => `With: ${label}`,
    drillWithoutTitle: (label: string) => `Without: ${label}`,
    drillCitation: 'Archival citations (“Source: …”)',
    drillFileNumber: 'File numbers above the heading',
    eraDrillTitle: (label: string, era: string) => `${label}, ${era}`,
    drillCaption: (count: string, rule: string) => `${count}. ${rule}`,
    drillSpoken: (title: string, volumes: string) => `${title}: ${volumes}`,
    notesOne: (count: string) => `${count} note`,
    notesMany: (count: string) => `${count} notes`,
    /** The kit's `CountCopy.docs`. */
    docsOne: (count: string) => `${count} doc`,
    docsMany: (count: string) => `${count} docs`,
    noteFrom: 'You came here from this volume.',
    notePersonsUnlinked: 'Prints a List of Persons, but none of its documents links a name to it.',
    noteTermsUnlinked: 'Prints a List of Abbreviations, but none of its documents links a term to it.',
    noteBefore1925: 'Published before the 1925 order, when the editors marked an omission with a row of asterisks, not a bracketed note.',
    unavailableTitle: 'Editors’ Annotations Unavailable',
  },

  // ─── The reader ───────────────────────────────────────────────────────────
  reader: {
    previous: 'Previous',
    next: 'Next',
    openOnline: 'Open on history.state.gov',
    textSize: 'Text Size',
    textSizes: { small: 'Small', medium: 'Medium', large: 'Large', extraLarge: 'Extra Large' },
    readingWidth: 'Reading Width',
    readingWidths: { narrow: 'Narrow', standard: 'Standard', wide: 'Wide' },
    cite: 'Cite',
    research: 'Research',
    frameTitle: (header: string) => `Document text: ${header}`,
    toolbar: 'Document',
    /** The selection bar's name, the web's own: the Mac's bar names only its verbs. */
    selectionBar: 'Selection',
    loading: 'Loading the document…',
    linkNotOnServer: (title: string) => `The linked document is in “${title}”, which isn’t on this server.`,
    linkUnknownVolume: 'The referenced volume isn’t part of this collection.',
    linkUnresolved: 'This reference has no destination that can be opened.',
    linkExternal: 'This link leads outside FRUS Explorer for Teams:',
    linkBrokenUnknown: 'This reference could not be resolved.',
  },
  card: {
    done: 'Done',
    personUnavailable: 'Person Information Unavailable',
    personUnavailableDetail: 'The volume’s list of names has no entry for this person.',
    termUnavailable: 'Term Definition Unavailable',
    termUnavailableDetail: 'The volume’s list of abbreviations and terms has no entry for this term.',
    unresolved: 'Unresolved Reference',
    unresolvedReason: (reason: string) =>
      reason === 'unknownPage'
        ? 'The page this reference cites could not be found in the cited volume.'
        : reason === 'unknownVolume'
          ? 'The referenced volume isn’t part of this collection.'
          : reason === 'emptyTarget'
            ? 'This cross-reference has no destination.'
            : 'The document or section this reference cites no longer exists in the cited volume.',
    apparentDestination: 'Apparent destination',
    flagged: 'Flagged by FRUS Explorer’s corpus-wide cross-reference validation.',
    inIndexedDocuments: 'In Indexed Documents',
    /** The app's line for a person no indexed document mentions; the count's line is the kit's, which the server sends. */
    notMentioned: 'Not found in indexed documents',
  },
  /**
   * The review of what an update changed in a document since it was annotated (PLAN's S21f): the banner's
   * Review… and the review sheet's sections, in the app's words (`DocumentChangeBanner`,
   * `DocumentChangeReviewSheet`), the web's own where the app speaks of a device or iCloud. The sentences the
   * kit's rules give, the banner's line, each highlight's standing and its search, and a quotation's check, the
   * server says.
   */
  review: {
    review: 'Review…',
    bannerLabel: 'A change to this document',
    done: 'Done',
    loading: 'Reading the change record…',
    changeHeader: 'What Changed',
    markReviewed: 'Mark Reviewed',
    changeFooter:
      'Marking the document reviewed clears it from “Changed by an update” for you, and for no one else. Highlights stay flagged until you confirm each one, and the next update re-opens the document if it changes again.',
    foundInTEI:
      'This server found the change by comparing the text it serves with its TEI folder, which the reader reads: the Mac indexed an earlier copy.',
    markedReviewed: 'The document is marked reviewed.',
    highlightsHeader: 'Highlights',
    highlightsFooter:
      'Confirm keeps a highlight exactly where it is and clears its warning everywhere you are signed in. Where the app can find the passage again it offers to move the highlight, showing you the words and what surrounds them — it never moves one on its own, and it never guesses when the words appear more than once.',
    noPassage: 'Highlighted passage',
    move: 'Move Here',
    confirm: 'Confirm',
    remove: 'Remove…',
    moveA11y: (passage: string) => `Move Here: ${passage}`,
    confirmA11y: (passage: string) => `Confirm: ${passage}`,
    removeA11y: (passage: string) => `Remove…: ${passage}`,
    moved: 'The highlight is moved to the corrected text.',
    confirmed: 'The highlight is kept where it is.',
    removed: 'The highlight is removed.',
    excerptsHeader: 'Quotations',
    excerptsFooter:
      'A quotation is a copy, so a correction cannot change what it prints — what it can change is whether those words are still in the record it cites. This is the same check that runs when a collection is exported, and it reads the whole document, footnotes included. So a quotation can be affected by a correction described above as touching only the notes, and a quotation can fail this check for reasons older than any correction. Nothing here edits or removes a quotation: it belongs to its collection, and the collection editor is where you change it.',
    othersHeader: 'Other Annotations',
    othersNone: 'No other annotations on this document.',
    notesCount: (count: number) => (count === 1 ? '1 note' : `${count.toLocaleString('en-US')} notes`),
    tagsCount: (count: number) => (count === 1 ? '1 tag' : `${count.toLocaleString('en-US')} tags`),
    collectionsCount: (count: number) => (count === 1 ? 'in 1 collection' : `in ${count.toLocaleString('en-US')} collections`),
    summariesCount: (count: number) => (count === 1 ? '1 summary' : `${count.toLocaleString('en-US')} summaries`),
    inVisitPlan: 'in an archive-visit plan',
    openNote: 'Open note',
    editTags: 'Edit Tags…',
    /** One row a plan the document seeds (S30d). */
    openPlan: (name: string) => `Open the plan “${name}”`,
    othersFooter:
      'These carry no position in the text, so the app cannot judge them against the change — it can only take you to them. Review them by eye; a summary describes the text as it was when it was written, and the app cannot tell you which of these predate the correction.',
  },
  cite: {
    title: 'Cite',
    style: 'Citation style',
    copyCitation: 'Copy Citation',
    copyLink: 'Copy URL',
    copyBibTeX: 'Copy BibTeX',
    copyRIS: 'Copy RIS',
    saveBibTeX: 'Save as .bib',
    copied: 'Copied',
    copyFailed: 'The browser did not allow copying. The text is selected below: press ⌘C or Ctrl+C.',
    toCopy: 'Text to copy',
    close: 'Close',
  },
  /**
   * Send to Zotero Library (PLAN's S22e), from Cite, in the words of the Mac's Share popover
   * (`DocumentSharePopover`), and from a collection's export sheet, in the words of the app's sheet
   * (`CollectionExportSheet`): the row, its captions, and the result and the error, which the app shows as
   * alerts and the web says under the row. The line while a send is out is the web's own.
   */
  zotero: {
    send: 'Send to Zotero Library',
    documentCaption: 'Adds this document — with your tags and research notes — straight to your Zotero library.',
    collectionCaption: 'Over the Zotero web API — carries your tags & research notes.',
    collectionCaptionNoAccount:
      'Connect a Zotero account to send with your tags & research notes. Without one this saves an RIS file for Zotero’s File → Import.',
    sending: 'Sending to Zotero…',
    sentTitle: 'Sent to Zotero',
    viewInZotero: 'View in Zotero',
    errorTitle: 'Couldn’t Send to Zotero',
    section: 'Send to a Reference Manager',
    recover: 'Save a Zotero file instead',
    /** What a send added, a document's and a collection's: the form is the notes', and `documents` is counted in words. */
    resultOne: (notes: string, documents: string) => `Added ${documents} and ${notes} note to Zotero.`,
    resultMany: (notes: string, documents: string) => `Added ${documents} and ${notes} notes to Zotero.`,
    failed: (count: number) => `${count} failed.`,
    /**
     * A send that stopped part-way, which the row finishes (S35b, FRUS-Explorer#2056), in the app's words; and the
     * web's own line while a send's job waits behind another.
     */
    finish: 'Finish Sending to Zotero Library',
    finishCaption: 'Finish Sending sends the rest into the same Zotero collection, and nothing twice.',
    stoppedNone: (when: string) => `A send on ${when} stopped before Zotero confirmed any of its documents.`,
    stoppedOne: (count: string, when: string) => `${count} document reached Zotero on ${when}, before the send stopped.`,
    stoppedMany: (count: string, when: string) => `${count} documents reached Zotero on ${when}, before the send stopped.`,
    stoppedAtNotes: 'The document is in your Zotero library, but not all of its notes are. Finish Sending adds the rest, and nothing twice.',
    stoppedAtDocument: 'The document may not have reached your Zotero library. Finish Sending checks, and adds what did not arrive, nothing twice.',
    notesOne: (count: string) => `Added ${count} note to Zotero.`,
    notesMany: (count: string) => `Added ${count} notes to Zotero.`,
    leftInLibraryOne: (count: string) => `${count} document removed from this collection since the send stopped stays in your Zotero library.`,
    leftInLibraryMany: (count: string) => `${count} documents removed from this collection since the send stopped stay in your Zotero library.`,
    waiting: 'Waiting for the server’s other jobs to finish.',
  },
  /**
   * Look Up (PLAN's S22e), the selection bar's fourth verb, in the words of the app's selection bar
   * (`FloatingSelectionBar`) and its Look Up in NARA Catalog sheet (`NARACatalogLookupView`), whose key
   * warning names the web's place for keys, Settings ▸ Keys, where the app's names Settings → Connections.
   * The strategies' names and hints, and the filing periods, are the kit's, in the server's answer. The web's
   * own: the line while the passage is read, what the results' line says of a search that found records, the
   * sheet's Close as a button where the app's is its title bar's, and the warning on a server that is offline or
   * keeps no user data, where the app's would name a place for keys that server does not have.
   */
  lookUp: {
    verb: 'Look Up in NARA',
    title: 'Look Up in NARA Catalog',
    close: 'Close',
    search: 'Search',
    queryHeader: 'Search Text',
    queryPlaceholder: 'Lot number, file identifier, or keywords',
    queryHint: 'You can edit this text before you search.',
    detectedHeader: 'Detected in This Passage',
    detectedHint: 'Archival citations found in the selected text and around it — select one to fill the search.',
    detectedTapHint: 'Fills the search text with this citation',
    resolved: (naId: string) => `NAID ${naId}, from the records that come with the app`,
    strategyHeader: 'Query Strategy',
    strategyPicker: 'Strategy',
    noKey:
      'A NARA Catalog API key is required for this strategy. Add your key in Settings ▸ Keys. The “Central files identifier” strategy does not require a key.',
    periodHeader: 'NARA Finding Aids by Period',
    periodIntro:
      'Select the filing period that matches the document’s date. Each link opens NARA’s page for that period or one of its filing manuals.',
    resultsHeader: 'NARA Catalog Results',
    searching: 'Searching NARA Catalog…',
    noResults: 'No matching records found. Try editing the search text or selecting a different strategy.',
    viewRecord: 'View in NARA Catalog',
    reading: 'Reading the passage…',
    found: (count: number) => `${count} record${count === 1 ? '' : 's'} found.`,
    offline:
      'This server is offline, so it asks the NARA Catalog nothing. The “Central files identifier” strategy does not need it.',
    noServerKey:
      'This server has no NARA Catalog API key, and keeps no user data, so it has no place for yours. The “Central files identifier” strategy does not require a key.',
  },
  /**
   * Source Explorer (PLAN's S22d), in the words of the app's `SourceExplorerView`, its chips
   * (`ClassificationChip`, `ConfidenceChip`, `ProvenanceChip`), its published-source guidance
   * (`PublishedSourceGuidanceView`), its info button and its rail's tile. The words the kit writes, a
   * panel's titles, notes and rows, come in the answer. The web's own: the way back, the line while the
   * note is resolved, the link to a document's neighbours in their three scopes, and "this server" where the
   * app's pre-1906 section speaks of "this device". From PLAN's S22e the NARA Catalog section searches the
   * catalogue through the server, in the app's words, its key prompt naming the web's place for keys; the
   * web's own: the line a screen reader hears when the search has answered, and the section's words on a
   * server that is offline or keeps no user data.
   */
  sources: {
    /** Add to Archives Visit, the Source Note's menu of three (S30d): the source, the unprinted references, or both. */
    addVisit: 'Add to Archives Visit',
    addVisitSource: 'Add archival source',
    addVisitRefs: (count: number) => `Add unprinted references (${count})`,
    addVisitBoth: 'Add both',
    title: 'Source Explorer',
    tile: 'Sources',
    tileHelp: 'Resolve this document’s source note in the NARA Catalog or RG-59 records',
    back: (title: string) => `Back to ${title}`,
    resolving: 'Resolving the source note…',
    preparing: 'Preparing your index…',
    info: {
      heading: 'About Source Explorer',
      rows: [
        {
          title: 'What you’re seeing',
          detail:
            'A structured breakdown of a document’s source note — the State Department editors’ record of where the document came from (archive, file, lot, telegram or despatch number) and how it was handled.',
        },
        {
          title: 'Why it matters',
          detail:
            'Source notes are your trail back to the original record. The parsed fields let you cite the document precisely and understand its provenance at a glance.',
        },
        {
          title: 'Links to the National Archives',
          detail:
            'Whenever a source note or footnote resolves to a NARA series or file unit, the explorer links straight to the NARA Catalog so you can locate the original record.',
        },
      ],
    },
    rawNote: 'Source Note',
    classification: (marking: string) => `Classification markings: ${marking}`,
    provenance: 'Provenance',
    type: 'Type',
    fileIdentifier: 'File Identifier',
    recordGroup: 'Record Group',
    viewRecord: 'View in NARA Catalog',
    subjectNumericType: 'State Dept. Subject-Numeric File (February 1963–1973)',
    designation: 'File Designation',
    block: 'File Years',
    periodHeader: 'NARA Finding Aids by Period',
    filingPeriod: 'Filing Period',
    subjectNumericPeriod: 'February 1963–1973 (Subject-Numeric File)',
    periodLink: 'Open NARA Finding Aids for This Period',
    manualLink: 'Filing Manual for This Period (PDF)',
    subjectNumericHint:
      'The filing handbooks are on the linked NARA page: the 1963 handbook for 1963 and the 1965 handbook for 1964–1973. Box lists are available on-site at the National Archives at College Park.',
    noYear: 'Select the filing period that matches the document date:',
    cfpfResources: 'Research Resources',
    cfpfAAD: 'Search AAD Electronic Telegrams Database',
    numericalFile: 'Digitized Numerical File (M862)',
    numericalGap:
      'No digitized roll directly covers this file number. Use the Card Index to confirm the case number, then browse the Numerical File series.',
    cardIndex: 'Open Card Index (M1889) in NARA Catalog',
    numericalSeries: 'Browse the Numerical File series',
    scans: 'Digitized Scans',
    lotNumber: 'Lot Number',
    possibleHeader: 'Possible NARA Catalog Record',
    openSeries: 'Open Series in NARA Catalog',
    possibleNote: 'Confirm the lot number with NARA before you cite this series.',
    candidatesHeader: 'Candidate NARA Series',
    creator: 'NARA Creator',
    seeAll: 'See all series by this creator',
    candidatesNote:
      'NARA did not accession this lot as a single series, so no one record is the answer. Review the candidates against the document’s date and type and consult with NARA archivist staff.',
    referralHeader: 'Ask a NARA Archivist',
    seriesCount: 'Series in the collection',
    entryRange: 'HMS/MLR Entry Range',
    browseSeries: 'Browse the collection’s series',
    hmsMlr: 'HMS/MLR Entry',
    seriesDates: 'Series Dates',
    bundledHeader: 'NARA Catalog Record',
    fileSeries: 'File Series',
    access: 'Access',
    use: 'Use',
    extent: 'Extent',
    heldAt: 'Held At',
    findingAids: 'Finding Aids',
    hmsMlrSeries: 'HMS/MLR Entry (series)',
    hmsMlrSeriesNote: 'These entry numbers identify the enclosing file series, not this specific file unit.',
    lotCite:
      'When you ask NARA for the original records, give the HMS/MLR entry number with the lot number. NARA’s staff use it to find the series.',
    bundledNote:
      'The app found this series by its lot number. NARA’s record describes the series as a whole, and may have no scans of its pages.',
    repository: 'Repository',
    nara: 'National Archives and Records Administration',
    series: 'Series',
    lotFile: 'Lot File',
    box: 'Box',
    cia: 'Central Intelligence Agency',
    ciaJob: 'Job Number',
    ciaHeader: 'CIA Research',
    ciaNote:
      'The app doesn’t search the NARA Catalog for CIA records. The CREST database (cia.gov/readingroom) holds declassified CIA documents, including released operational files and historical collections.',
    collection: 'Collection',
    findingAid: 'Finding Aid',
    catalogRecord: 'NARA Catalog Record',
    naraHeader: 'NARA Catalog',
    outsideCustody: (repository: string) =>
      `${repository} is not a National Archives repository, so the NARA Catalog has no record of this collection. A search on the collection name alone can return results that look authoritative but are not. None are shown here.`,
    searchManually: 'Search NARA Catalog Manually',
    naraLoading: 'Searching NARA Catalog…',
    naraNoResult: 'No matching record found in the NARA Catalog.',
    naraFound: (count: number) => `${count} record${count === 1 ? '' : 's'} found in the NARA Catalog.`,
    naraOffline: 'This server is offline, so it asks the NARA Catalog nothing.',
    noServerKey: 'This server has no NARA Catalog API key, and keeps no user data, so it has no place for yours.',
    noKeyLabel: 'NARA Catalog API Key Required',
    noKeyExplanation: 'A free API key is required to search the NARA Catalog. Add your key in Settings ▸ Keys.',
    file: 'File',
    foreignType: 'Foreign Government Archive',
    foreignNote: 'Foreign government archives are not indexed in the NARA Catalog. Consult the archive directly for access.',
    publishedType: 'Previously Published',
    publishedNote: 'This document was previously published. Consult the cited publication for the original source.',
    publishedLookFor: (designation: string) => `Look for ${designation} in this publication.`,
    publishedStale: (date: string) => `Link last verified ${date}.`,
    publications: {
      treatySeries: { name: 'Treaty Series (Department of State)', link: 'Open the U.S. treaties research guide (Library of Congress)' },
      executiveAgreementSeries: {
        name: 'Executive Agreement Series (Department of State)',
        link: 'Open the U.S. treaties research guide (Library of Congress)',
      },
      stateBulletin: { name: 'Department of State Bulletin', link: 'Browse the Bulletin on the Internet Archive' },
      publicPapers: { name: 'Public Papers of the Presidents', link: 'Browse the Public Papers on GovInfo' },
    } as Record<string, { name: string; link: string }>,
    unrecognizedType: 'Unrecognized Format',
    unrecognizedExplanation:
      'The source note format was not recognized. Its raw text is shown under Source Note. Automated NARA Catalog resolution is unavailable for this entry.',
    countrySeries: 'Digitized Department of State Records (to August 1906)',
    countrySeriesIntro:
      'This document is older than the Department’s Numerical File, which began in August 1906. The app matched its dateline and FRUS chapter to the digitized series below, and says how likely each one is. Open a roll and look for the document’s date.',
    noNote: 'Archival Source',
    noNoteDetail:
      'This document has no archival source note, and its exact filing couldn’t be predicted from its dateline and FRUS chapter.',
    /** The two reasons whose app words speak of "this device", said of this server, and the one that closes a window. */
    notChecked: {
      indexReadFailed: 'Not checked — the search index could not be read. Reload this page.',
      documentNotIndexed:
        'Not checked — this document is not in the search index on this server, so its dateline and FRUS chapter could not be read.',
      noVolumeStructure:
        'Not checked — this volume’s chapters are not in the search index on this server, and the chapter is what names the country.',
    } as Record<string, string>,
    neighbours: 'Archival Neighbors',
    matchKey: (key: string) => `Matching archival source: ${key}`,
    allNeighbours: 'Archival Neighbors…',
    collectionHeader: 'Archival Collection',
    collectionCitedOne: (count: string) => `Cited in ${count} volume across the series`,
    collectionCitedMany: (count: string) => `Cited in ${count} volumes across the series`,
    collectionFooter: 'The app matched this source note to its own list of the collections FRUS cites.',
    openCollection: 'View Collection',
    unprinted: 'Unprinted Material',
    inherited: 'Carried from the previous note',
    /** The chips' words (`CentralFilesConfidence`, `ProvenanceSource`) and what a screen reader hears. */
    confidence: (label: string) => `Confidence: ${label}`,
    possible: 'Possible',
    provenanceSources: {
      frusText: { label: 'FRUS text', tier: 'frusOnly', spoken: 'Source: the FRUS volumes only.' },
      naraCatalog: {
        label: 'FRUS + NARA Catalog',
        tier: 'joined',
        spoken: 'Source: FRUS joined to the National Archives catalog.',
      },
      ohPeopleRegister: {
        label: 'FRUS + OH people data',
        tier: 'joined',
        spoken:
          "Source: FRUS joined to the Office of the Historian's working data for people (its HistoryAtState/people repository) and its Principal Officers and Chiefs of Mission.",
      },
      stateDeptSchedule: {
        label: 'FRUS + State Dept. schedule',
        tier: 'joined',
        spoken: "Source: FRUS joined to the State Department's decimal classification schedule.",
      },
      // S28e: the lasso's capture, whose membership is the map's model's reading (`ProvenanceSource.appModel`).
      appModel: { label: 'This app’s model', tier: 'computed', spoken: 'Source: computed by this app.' },
    } as Record<string, { label: string; tier: 'frusOnly' | 'joined' | 'computed'; spoken: string }>,
  },
  /**
   * Archival Neighbors (PLAN's S22d), in the words of the app's `ArchivalNeighborsSheet`. The way back is
   * the web's own; its Add to an Archives Visit since S30d.
   */
  archivalNeighbors: {
    title: 'Archival Neighbors',
    scope: 'Scope',
    scopes: { volume: 'This volume', subseries: 'This subseries', all: 'All volumes' },
    preparing: 'Preparing your index…',
    loading: 'Searching indexed volumes…',
    /** Over the kit's sentence for why, which the server sends. */
    empty: 'No Archival Neighbors',
    /** Why, for a search that did not answer: the app says to close the list and open it again, and a page is reloaded. */
    failed: 'The app couldn’t look for archival neighbors, because the search index didn’t answer. Reload this page to try again.',
    addToVisitOne: (count: string) => `Add the ${count} document shown to an Archives Visit…`,
    addToVisitMany: (count: string) => `Add the ${count} documents shown to an Archives Visit…`,
    backToSources: 'Back to Source Explorer',
    backToCollection: 'Back to the collection',
    back: 'Back',
  },
  /**
   * An archival collection's record (PLAN's S22d and its follow-up), in the words of the app's
   * `CollectionDetailView`, every section of it. The way back is the web's own.
   */
  archivalCollection: {
    title: 'Collection',
    overview: 'Archival Collection',
    repository: 'Repository',
    recordGroup: 'Record Group',
    lot: 'Lot File',
    aliases: 'Also cited as',
    /** A count's two forms here and below (`CountCopy.phrase`), the number grouped. */
    aliasesMoreOne: (count: string) => `${count} more spelling`,
    aliasesMoreMany: (count: string) => `${count} more spellings`,
    catalog: 'NARA Catalog',
    catalogOpen: 'View in NARA Catalog',
    catalogHelp: 'View this collection in the NARA Catalog',
    catalogNAID: (naId: string) => `NAID ${naId}`,
    local: 'In Your Library',
    /** Of the volumes this server has indexed, here and below: the app's reader indexed theirs, and a reader here indexes none. */
    localLoading: 'Counting the indexed documents…',
    /** The form is the documents'; `volumes` is their volumes, counted in words (`CountCopy.volumes`). */
    localCountsOne: (documents: string) => `In the volumes this server has indexed, ${documents} document cites this collection.`,
    localCountsMany: (documents: string, volumes: string) =>
      `In the volumes this server has indexed, ${documents} documents in ${volumes} cite this collection.`,
    localEmpty:
      'No document in the volumes this server has indexed cites this collection. The volumes that cite it, or list it as a source, are below, under Cited Across the Series.',
    localFooter:
      'This counts only the volumes this server has indexed. Cited Across the Series, below, covers every volume, indexed or not.',
    neighbours: 'Show Archival Neighbors',
    neighboursHint: 'Lists the indexed documents drawn from this collection',
    /** The unit-grain add (S30d), its count on the control and again on the picker's banner. */
    addToVisitOne: (count: string) => `Add the ${count} citing document to an Archives Visit…`,
    addToVisitMany: (count: string) => `Add the ${count} citing documents to an Archives Visit…`,
    related: 'Related Collections',
    relatedEmpty: 'No other collection is cited alongside this one in two or more volumes.',
    relatedSharedOne: (count: string) => `${count} shared volume`,
    relatedSharedMany: (count: string) => `${count} shared volumes`,
    /** A row's overlap, said to a screen reader where the row's meter shows it. */
    relatedOverlap: (percent: string) => `Overlap ${percent}`,
    relatedShowAllOne: (count: string) => `Show ${count} related collection`,
    relatedShowAllMany: (count: string) => `Show all ${count} related collections`,
    relatedFooter:
      'These collections are cited in the same volumes as this one, in a list of sources or in a document’s source note. Each bar shows what share of the less-cited collection’s volumes cite both, and the largest share comes first. The same volume doesn’t mean the same documents.',
    timeline: 'Cited Over Time',
    timelineEra: 'Coverage era',
    timelineVolumes: 'Citing volumes',
    timelineCaption: (narrative: string) =>
      `Each bar counts the volumes that cite this collection, and each volume is in one bar. ${narrative}`,
    /** The chart's title wherever it is named apart from the section: its name for assistive technology, and the table's. */
    timelineTitle: (name: string) => `${name} — cited over time`,
    /** What the chart says of the era under the pointer: the web's own, as the search timeline's readout is. */
    timelineReadout: (era: string, count: number) =>
      `${era}: ${count.toLocaleString('en-US')} ${count === 1 ? 'citing volume' : 'citing volumes'}`,
    viewTable: 'View as table',
    divided: 'Divided at NARA',
    /** Two series or more, always: the bundled file of divided lots holds no lot with one. */
    dividedIntro: (count: string) => `NARA divided this lot file across ${count} series.`,
    dividedOneOfThem:
      'The NARA Catalog link above points to one of them; the citation alone does not say which holds a given document.',
    dividedNAID: (naId: string) => `NAID ${naId}`,
    dividedEntries: (entries: string) => `Entry ${entries}`,
    dividedView: 'View',
    dividedFooterOne: (count: string) => `FRUS cites ${count} lot that NARA divided among more than one series.`,
    dividedFooterMany: (count: string) => `FRUS cites ${count} lots that NARA divided among more than one series.`,
    unprinted: 'Unprinted Material',
    /** The form is the citations', which the first does not number; `volumes` is their volumes, counted in words. */
    unprintedCountsOne: (volumes: string) => `In ${volumes}, the editors’ footnotes cite unprinted records in this collection once.`,
    unprintedCountsMany: (total: string, volumes: string) =>
      `In ${volumes}, the editors’ footnotes cite unprinted records in this collection ${total} times.`,
    unprintedFooter:
      'These are records the editors cite but don’t print. The counts above are of documents the volumes print, so the two are never added together.',
    volumesOne: (count: string) => `Cited Across the Series (${count} volume)`,
    volumesMany: (count: string) => `Cited Across the Series (${count} volumes)`,
    showAllVolumesOne: (count: string) => `Show ${count} volume`,
    showAllVolumesMany: (count: string) => `Show all ${count} volumes`,
    showFewer: 'Show fewer',
    volumeHint: 'Opens this volume in the browser',
    children: 'Sub-Series',
    childVolumesOne: (count: string) => `Cited in ${count} volume`,
    childVolumesMany: (count: string) => `Cited in ${count} volumes`,
    childNeighbours: 'Archival Neighbors',
    childNeighboursHelp: 'Show indexed documents drawn from this archival source',
    unavailable: 'Collection Unavailable',
    /** The app sends the reader to the Collections of its Browse; the web lists them in Archival Analytics, which the line links. */
    unavailableDetail:
      'The app can’t find this collection. Its name may have changed in an update, so look for it under Collections in Archival Analytics.',
    /** The web's own, over a link to the record: an address outlives an update here, as a bookmark or in a note. */
    moved: 'An update changed this collection’s address. The app now lists it as:',
    back: 'Back',
  },
  /**
   * A volume's Sources outline (PLAN's S22d and its follow-up), in the words of the app's `VolumeSourcesView`,
   * which Browse opens for a Sources section, with its rows' Archival Neighbors button, Collection and
   * cross-volume links and line for a lot NARA divides, and the Volumes with This Heading sheet the second opens.
   * The neighbours' name is the app's spoken one, since the web draws no glyph for the button.
   */
  volumeSources: {
    loading: 'Loading sources…',
    empty: 'No Sources Listed',
    /** A volume this server has not indexed (`SectionNeedsIndex`), which a reader cannot index from here. */
    notIndexed: 'Not Indexed Yet',
    notIndexedDetail: 'This volume lists its sources. You’ll see them here when this server has indexed the volume.',
    about: 'About These Sources',
    collections: 'Archival Collections',
    expandAll: 'Expand All',
    collapseAll: 'Collapse All',
    bibliography: 'Published Sources',
    catalog: 'View in NARA Catalog',
    catalogHelp: 'View this collection in the NARA Catalog',
    fileSeries: (title: string) => `File Series: ${title}`,
    entryNumbers: (numbers: string) => `HMS/MLR Entry: ${numbers}`,
    seriesEntryNumbers: (numbers: string) => `HMS/MLR Entry (series): ${numbers}`,
    divided: (count: string) => `NARA divided this lot file across ${count} series. Choose Collection below to see them.`,
    neighbours: 'Archival Neighbors',
    neighboursHelp: 'Show indexed documents drawn from this archival source',
    /** Of the volumes this server has indexed, where the app's are the reader's own. */
    neighboursZeroHelp:
      'No document in the volumes this server has indexed cites this source as it’s listed here. The list also tries any other names the app knows for it.',
    /** The button's name for a screen reader where its count is known, in the count's two forms (`CountCopy.phrase`), the number grouped. */
    neighboursCountOne: (count: string) => `Archival Neighbors, ${count} indexed document`,
    neighboursCountMany: (count: string) => `Archival Neighbors, ${count} indexed documents`,
    collectionOne: (count: string) => `Collection · cited in ${count} volume`,
    collectionMany: (count: string) => `Collection · cited in ${count} volumes`,
    collectionHint: 'Opens this collection’s page',
    crossVolumeOne: (count: string) => `Listed in ${count} volume`,
    crossVolumeMany: (count: string) => `Listed in ${count} volumes`,
    crossVolumeHint: 'Shows the volumes whose Sources have this heading',
    crossVolumeTitle: 'Volumes with This Heading',
    volumeHint: 'Opens this volume in the browser',
    done: 'Done',
  },
  /**
   * Related Documents (PLAN's S23d), in the words of the app's `RelatedDocumentsContent`, its weights' row
   * (`AxisWeightRow`) and its rail's tile; since S26d its two experimental axes' captions, its verdicts' menu and
   * Beyond your library, with the app's search row for a document named there (`SemanticUndownloadedRow`), of a
   * volume this server does not serve where the app's is not downloaded. What a weight says of an axis this server
   * cannot rank by, the line while a list is ranked, the way back to the document, the menu's button, a row's
   * verdict and the line for the volumes whose vectors are missing are the web's own.
   */
  related: {
    title: 'Related Documents',
    tile: 'Related',
    tileHelp: 'Find related documents by archival provenance, cross-references, date, and shared people',
    scope: 'Scope',
    scopes: { volume: 'This volume', subseries: 'This subseries', all: 'All volumes' },
    weights: 'Adjust weights',
    reset: 'Reset to app defaults',
    preparing: 'Preparing your index…',
    empty: 'No Related Documents',
    /** The app's says that indexing more volumes may surface some, which its reader can do. */
    emptyDetail:
      'No indexed documents share this document’s archival provenance or cross-references. This server may index more volumes later.',
    emptyDetailScoped: 'No related documents in this scope — switch to All volumes to search the whole index.',
    overflow: (count: number) => `${count.toLocaleString('en-US')} more related — raise a weight or narrow the scope to refine.`,
    subjectsUnavailable: 'Subject data is unavailable on this server.',
    notRanked: {
      semanticSimilarity: 'This server can’t match documents by subject, so this axis isn’t available.',
    } as Record<string, string>,
    /** The two experimental axes' captions, where their sliders are (`axisCaption(for:)`): one while off, one while on. */
    lexicalOff:
      'Off. Raise it to also match documents that reuse this one’s distinctive wording. Experimental; searches only the volumes indexed on this server, so results vary with its library.',
    lexicalOn:
      'Matches share this document’s distinctive wording. Searches only the volumes indexed on this server, so results vary with its library.',
    semanticOff:
      'Off. Raise it to also match documents whose meaning an AI model measured as alike, even when they share no words, citations, or archive. It’s experimental, and no one knows yet how well it works on nineteenth-century material.',
    semanticOn:
      'Each match shows the distinctive words it shares with this document. If there are none, a percentage shows how close its meaning is. Consider providing feedback to say whether it helped. Those verdicts are how this axis gets judged.',
    ranking: 'Ranking the related documents…',
    back: (title: string) => `Back to ${title}`,
    chips: 'Why related',
    /** A row's menu of the app's two verdicts, on a row the semantic axis scored. */
    feedback: 'Feedback',
    feedbackFor: (title: string) => `Semantic match feedback: ${title}`,
    helpful: 'Semantic match: helpful',
    notHelpful: 'Semantic match: not useful',
    /** A row's verdict, once given: the app's Settings words for a helpful one, and the other's beside them. */
    marked: { helpful: 'Marked helpful', notHelpful: 'Marked not useful' } as Record<string, string>,
    recorded: (marked: string, title: string) => `${marked}: ${title}`,
    feedbackFailed: (reason: string) => `The verdict was not recorded: ${reason}`,
    /** Beyond your library (S-3): the section's header, and a document it names, with its volume's line. */
    beyond: 'Beyond your library',
    beyondDocument: (documentId: string, volumeTitle: string) => `Document ${documentId} in ${volumeTitle}`,
    beyondNotServed: 'Volume not on this server — its documents are shown without titles.',
    /** The served volumes whose match files are missing from the image, whose documents the axis couldn't score. */
    missingShards: (count: number) =>
      count === 1
        ? 'One volume this server serves has no match file, so its documents weren’t matched by meaning.'
        : `${count.toLocaleString('en-US')} volumes this server serves have no match files, so their documents weren’t matched by meaning.`,
  },

  /**
   * The cross-reference graph (PLAN's S23e), in the words of the app's `CrossReferenceGraphView`, its
   * reference list (`ReferenceListPanel`), its node's details and its rail's tile. Where the app speaks of
   * the volumes a device has downloaded, the web speaks of those the server serves, and its Download
   * Volume, which a reader cannot do here, is left out; the canvas's keyboard words, the way back, the
   * line while a graph is built and the two groups the keyboard reaches past the app's three are the
   * web's own.
   */
  graph: {
    title: 'Cross-References',
    /** The title with the document it is of, as the app titles a document's window, "1961-63 v5 · Doc 10" (S42d). */
    titleOf: (document: string) => `Cross-References (${document})`,
    tile: 'Graph',
    tileHelp: 'Show this document’s cross-reference graph',
    back: (title: string) => `Back to ${title}`,
    building: 'Drawing the graph…',
    error: 'The Graph Didn’t Load',
    empty: 'No References',
    emptyDetail: 'This document has no recorded cross-references.',
    layout: 'Graph layout',
    layouts: { timeline: 'Timeline', network: 'Network' },
    layoutHelp:
      'Timeline places each document at its date. Network places documents by their connections. Timeline is dimmed when too few documents have dates.',
    depthLabel: 'Depth:',
    depth: 'Reference depth',
    degrees: { 1: '1 hop', 2: '2 hops', 3: '3 hops' } as Record<number, string>,
    degreeHelp: {
      1: 'Direct inbound and outbound references only',
      2: 'Add references to and from each direct neighbor',
      3: 'Extend one further hop from each 2nd-degree node',
    } as Record<number, string>,
    widened: 'Few direct references, so this shows 2 hops',
    resetView: 'Reset view',
    resetViewHelp: 'Restore the graph’s pan and zoom to their original position',
    /**
     * From S34c, the app's Save As menu (FRUS-Explorer#2037, L42), in the toolbar and under the reference list: every
     * document the graph holds as drawn, as a working corpus or as an Archives Visit's seeds; and the kit's line after
     * the visit's add (`CrossReferenceGraphCapture.visitOutcome(documentCount:planName:)`).
     */
    saveAs: 'Save As',
    saveAsHelp: 'Save the graph’s documents as a working corpus, or add them to an Archives Visit',
    saveCorpus: 'Working Corpus…',
    saveVisit: 'Archives Visit…',
    visitAdded: (count: number, plan: string) =>
      `Added ${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} to “${plan}”`,
    undownloaded: 'Some volumes that may reference this document are not on this server.',
    // The app's sentence by its counts (`undownloadedCitingSentence`), of volumes this server does not hold and with none to download.
    undownloadedCounted: (count: number, volumes: number) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'} in ${volumes.toLocaleString('en-US')} ${volumes === 1 ? 'volume' : 'volumes'} this server does not hold also ${
        count === 1 ? 'cites this one. It is shown without a title.' : 'cite this one. They are shown without titles.'
      }`,
    canvas: 'Cross-reference graph',
    canvasHelp:
      'The arrow keys move from node to node, Home and End to the first and last; Enter or Space shows a document’s details or expands a cluster, and Escape closes the details.',
    undated: 'Undated',
    legend: 'Graph legend',
    legendInbound: 'Cites this document',
    legendOutbound: 'Cited by this document',
    legendExtended: 'Further hops',
    legendArrow: 'Points to the cited document',
    legendSize: 'Size = connection count',
    legendUnit: 'Not printed',
    sections: { inbound: 'Inbound References', outbound: 'Outbound References', extended: 'Further hops' },
    dateGroups: 'Date groups',
    archival: 'Archival material',
    list: { inbound: 'Cites This Document', outbound: 'Cited By This Document', extended: 'Further Hops' },
    listRowHint: 'Highlights this document in the graph',
    listClusterHint: 'Expands this volume’s documents',
    open: 'Open document',
    referenceCount: (count: number) => `×${count}`,
    detailPlaceholder: 'Select a document in the graph or the list below to see its details.',
    // The web's own (S36c): the lines at the document selected whose text its details do not show, each a button.
    otherLines: 'Other lines with notes',
    close: 'Close details',
    closeHelp: 'Hide this document’s details panel',
    separateReferences: (count: number) => `${count.toLocaleString('en-US')} separate ${count === 1 ? 'reference' : 'references'}`,
    referencedIn: 'Referenced in',
    referencesFrom: 'References from',
    extendedReference: 'Extended reference',
    context: 'Context',
    unprinted: 'Not printed',
    centralFile: 'Central file, not printed',
    showMore: 'Show more',
    showLess: 'Show less',
    notServed: 'Not on this server',
    expandCluster: 'Expand Cluster',
    expandDateGroup: 'Expand Date Group',
    recenter: 'Recenter',
    viewDocument: 'View Document',
    about: 'About this graph',
    aboutHeading: 'About the Cross-Reference Graph',
    aboutRows: [
      [
        'What the graph shows',
        'Nodes are either FRUS documents or archival locations of documents referenced in FRUS documents. Light blue nodes represent incoming cross-references from other FRUS documents. Orange nodes represent outgoing cross-references to other FRUS documents. Teal nodes represent outgoing archival references. Gray nodes are 2nd- or 3rd-degree neighbors. Larger nodes have more connections in the volumes this server has indexed. Each arrow points at the document being cited.',
      ],
      [
        'Edge context',
        'Wherever feasible, lines between nodes carry the original footnote or editorial-note text that contains the reference that connects them. Select a line, or a document, to read it. A thicker line means the two documents are linked by several separate references.',
      ],
      [
        'Timeline and Network layouts',
        'Timeline mode places each document at its date along a horizontal time axis. Outgoing references usually sit to the left, since they are earlier. Incoming references usually sit to the right, since they are later. A cited page sits at the dates of the documents printed on it. A document or page in a volume this server does not hold sits at the dates the server has for it, often only its volume’s span, which its label then shows. Documents with no recorded date go in the Undated column. Network mode arranges nodes by their connections alone.',
      ],
      [
        'Depth',
        '1 hop shows only direct references to and from the central document. 2 hops adds the neighbors of those documents. 3 hops extends one hop further.',
      ],
      [
        'Navigating the graph',
        'Click a node to see its details; Recenter redraws the graph around that document, and Back returns to the one before. Drag to pan and scroll to zoom. From the keyboard, the arrow keys move from node to node, and Enter shows a document’s details or expands a cluster. The reference list beside the graph lists every document it draws.\n\nTeal nodes are archival material the editors pointed to in a footnote but did not print. There is no document behind one, so the walk ends there (unless you track the cited record down yourself in the archives).\n\nThis graph draws three kinds of archival citation: State Department lot files, collections in the presidential libraries, and the central files cited by decimal number, such as 681.8229/8–2950 — the usual practice in the earlier volumes, and still most archival footnotes in the volumes covering the 1950s — or, from February 1963, by Subject-Numeric file, such as POL 27 VIET S. A central-file node is labeled by the number or code alone, with no subject beside it. A citation that was read but could not be matched is left off rather than drawn as a guess.',
      ],
      [
        'Volumes this server does not hold',
        'A reference can point to a document in a volume this server does not hold. The graph still shows it, because the connection was recorded when the citing volume was indexed. Those nodes have a dashed border.\n\nUsing bundled series-wide cross-reference data, the graph displays documents that cite this one even when this server does not hold their volumes. They carry a dashed border and appear without titles or footnote text; an orange banner at the top of the graph counts them. The 2nd- and 3rd-degree neighbors come only from volumes this server holds.',
      ],
    ] as [string, string][],
  },

  /**
   * A volume's graph and the page that opens one with no document (PLAN's S42d), in the words the app's 1.1.1 gave its
   * `VolumeConnectionGraphView` and its Cross-Reference Graph window's picker (`CrossReferenceGraphWindowView`). For the
   * volumes a reader has indexed there, the web says those this server has. The web's own: the page's names with the
   * volume's, the way back, the legend, the keyboard's words, the table, and what is said of a volume that isn't indexed or
   * that the catalog doesn't list.
   */
  volumeGraph: {
    title: 'Cross-Reference Graph',
    selectVolume: 'Select a Volume',
    noVolumes: 'No Indexed Volumes',
    noVolumesDetail: 'A graph is drawn from the volumes this server has indexed, and it hasn’t indexed any yet.',
    noMatches: 'No indexed volume’s title or number matches this search.',
    volumesError: 'The Volumes Didn’t Load',
    another: 'Choose another volume',
    titleOf: (page: string, volume: string) => `${page} (${volume})`,
    pages: 'Graphs of this volume',
    connections: 'Volume Connections',
    connectionsDetail: 'The volumes this one cites, and the volumes this server has indexed that cite it.',
    documents: 'Browse Documents',
    documentsDetail: 'Choose a document to see what it cites and what cites it.',
    noDocuments: 'No Documents',
    noDocumentsDetail: 'No documents were found for this volume in the index.',
    documentsError: 'The Documents Didn’t Load',
    preparing: 'Preparing your index…',
    loading: 'Loading connections…',
    empty: 'No Cross-Volume References',
    emptyDetail: 'This volume cites no other volume, and no volume this server has indexed cites it.',
    emptyNotIndexed: 'This server hasn’t indexed this volume, and no volume it has indexed cites it.',
    notIndexed: 'This server hasn’t indexed this volume, so its graph shows only the volumes that cite it.',
    referencesTo: (count: number, volume: string) => `${count.toLocaleString('en-US')} ${count === 1 ? 'reference' : 'references'} to ${volume}`,
    referencesFrom: (count: number, volume: string) => `${count.toLocaleString('en-US')} ${count === 1 ? 'reference' : 'references'} from ${volume}`,
    /** The volume at the centre, where a row or the keyboard counts references to it and from it. */
    thisVolume: 'this volume',
    panelEmpty: 'Select a volume to see how often it and this one cite each other.',
    partnerNotIndexed: 'This server hasn’t indexed this volume, so any references it makes aren’t counted here.',
    partnerNotListed: 'This server’s catalog doesn’t list this volume, so you can’t open it here.',
    explore: 'Explore connections',
    exploreHelp: 'Recenter the graph on this volume to explore its own cross-volume references',
    back: 'Back',
    backHelp: 'Return to the previous volume in the navigation history',
    resetView: 'Reset View',
    legendInbound: 'Cites this volume',
    legendOutbound: 'Cited by this volume',
    legendBoth: 'Cites and is cited by this volume',
    legendWidth: 'Thicker line = more references',
    canvas: (volume: string) => `Volumes connected to ${volume}`,
    canvasHelp: 'Use the arrow keys to move between the volumes, Home and End to reach the first and the last, Enter or Space to show the one reached, and Escape to close it.',
    table: (count: number) => `Connected volumes (${count.toLocaleString('en-US')})`,
    columns: ['Volume', 'References to this volume', 'References from this volume'],
    /** In the first of those counts, of a volume whose references this server can't count. */
    rowNotIndexed: 'Not indexed',
    rowNotListed: 'Not in this server’s catalog',
  },

  // ─── Research ─────────────────────────────────────────────────────────────
  /** The reader's Research rail and its Tags section, in the app's words. */
  research: {
    title: 'Research',
    close: 'Close',
    tags: 'Tags',
    /** The section's badge: how many tags the document carries. */
    tagCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'tag' : 'tags'}`,
    addTag: 'Add Tag',
    removeTag: (name: string) => `Remove ${name}`,
    loading: 'Loading the tags…',
  },
  /**
   * Highlights: the colours, the selection bar's names for them, the question a tap asks, and the
   * Highlights section's rows, in the words of the app's review sheet. The section's count, the name of each row's group of colour buttons, Color, and the line for a
   * highlight the page could not draw are the web's own.
   */
  highlights: {
    colors: { yellow: 'Yellow', green: 'Green', blue: 'Blue', pink: 'Pink' },
    /** A colour's button in the selection bar, as VoiceOver reads the app's dot. */
    highlightColor: (color: string) => `Highlight ${color}`,
    removeTitle: 'Remove Highlight',
    removeMessage: 'This highlight will be permanently removed.',
    removeConfirm: 'Remove',
    removeCancel: 'Cancel',
    section: 'Highlights',
    /** The section's badge: how many highlights the document carries. */
    count: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'highlight' : 'highlights'}`,
    color: 'Color',
    remove: 'Remove…',
    noPassage: 'Highlighted passage',
    stale: 'Made against an earlier version of the text — its position may have moved.',
    staleNoPassage:
      'Made against an earlier version of the text, and the words it covered were not stored — it can only be checked by eye.',
    notDrawn: 'This highlight could not be drawn in the text.',
    loading: 'Loading the highlights…',
    // The web's own (S36c): the keys, which the app shows in its menus.
    keys: 'Select text in the document to highlight it. From the keyboard, press Alt+F10 to go to the colors, or for yellow press Shift+Command+H on a Mac and Ctrl+Shift+H elsewhere.',
  },
  /**
   * The rail's Classification (PLAN's S21g), the app's classification control (`ClassificationInfoSection`, the
   * footer of the rail's Document tools), in the app's words, with "reclassified by you" a curator's of this
   * server and "on your other devices too once they sync" everyone on it; in its two questions, one for a correction and
   * one for a restore (`ClassificationQuestion`), the app's other "windows" that show the change when "you reopen them"
   * are the browser's pages, reloaded, the charts of the app's FRUS Research Guide are About the Series', and the restore
   * is offered here alone, since the web's Settings has no Search pane with the app's list of corrections. The section,
   * which the web's rail has in place of the app's info popover, a document the index does not hold, a correction kept
   * for the next export, the questions' sentence on an Import server, and what a change did once made, are the web's own.
   */
  classification: {
    title: 'Classification',
    note: 'Editorial note',
    document: 'Document',
    restore: 'Restore FRUS’s Classification',
    toDocument: 'Reclassify as Document…',
    toNote: 'Reclassify as Editorial Note…',
    overridden: (what: string) => `FRUS tags this as ${what} — reclassified on this server.`,
    overriddenBy: (what: string, who: string) => `FRUS tags this as ${what} — reclassified on this server by ${who}.`,
    noteInline: 'an editorial note',
    documentInline: 'a document',
    nowRedundant: 'FRUS now tags this the same way, so this server’s correction no longer changes anything. You can restore FRUS’s classification.',
    warning:
      'The document’s styling and badges, Search’s filters, counts, and exports will follow your correction, for everyone on this server. The charts in About the Series won’t. Other open pages show the change when you reload them. You can restore FRUS’s classification here at any time.',
    restoreWarning:
      'The document’s styling and badges, Search’s filters, counts, and exports will follow FRUS’s classification again, for everyone on this server. Other open pages show the change when you reload them.',
    warningImport: 'This server serves an export made on the Mac, so the change is applied when the next export is installed.',
    cancel: 'Cancel',
    notIndexed: 'The served index does not hold this document, so its classification cannot be corrected here.',
    waitingExport: 'Kept on this server, and applied when the next export is installed.',
    waitingRestore: 'FRUS’s classification is put back when the next export is installed.',
    waitingJob: 'Waiting to be applied.',
    applied: 'The index follows the new classification.',
    loading: 'Loading the classification…',
  },
  /**
   * The selection bar's Note, which makes a note on the document, as the app's does, and the rail's
   * Notes section, in the app's words. The times since a note changed are the web's own, as near as
   * it comes to the app's relative time.
   */
  notes: {
    note: 'Note',
    title: 'Notes',
    emptyNote: 'Empty note',
    addToHighlight: 'Add Note to Highlight',
    add: 'Add Note',
    loading: 'Loading the notes…',
    /**
     * A document's note block from a research database the Mac exported with the owner's writing, which
     * joins its notes into one (S16e): the web's own words, as the app imports no research database.
     */
    fromResearchDatabase: 'From a research database',
    /** One unit of the time since a note changed. */
    unit: (count: number, unit: 'year' | 'month' | 'week' | 'day' | 'hour' | 'minute' | 'second') =>
      `${count.toLocaleString('en-US')} ${count === 1 ? unit : `${unit}s`}`,
    /** Its two largest units, "2 hours, 23 minutes", as the app's reads. */
    elapsed: (units: readonly string[]) => units.join(', '),
  },
  /**
   * The notes the reader's teams have on the document, beside their own in the Research rail (PLAN's S40a), and the note that an
   * address names. The web's own, since the app has one library, its reader's.
   */
  teamNotes: {
    title: (team: string) => `Notes in ${team}`,
    /** Over each note: who wrote it, with whoever changed it last if that was someone else. */
    writtenAndChangedBy: (writer: string, name: string) => `${writer}, changed by ${name}`,
    /** And for a note from before the server kept who wrote each. */
    changedBy: (name: string) => `Changed by ${name}`,
    writerUnknown: 'Writer not known',
    showMore: 'Show More',
    showLess: 'Show Less',
    open: (team: string) => `Open in ${team}`,
    /** The page stays, as for the header's switcher (`spaces.kept`), with what to press again to go all the same. */
    kept: 'Something you started isn’t saved or finished, so this page is still open. Open the note again to leave without it.',
    unread: (why: string) => `Your teams’ notes on this document couldn’t be read. ${why}`,
    /** In the place of a team's notes, once the reader is in the team no longer (S39c). */
    gone: (team: string) => `You’re no longer in ${team}, so its notes aren’t shown here.`,
    /** At an address that names a note the document no longer has. */
    notHere: 'The note this link leads to isn’t here. It may have been deleted.',
  },
  /**
   * The rail's Summary section: the Mac's summary block's label, its prompt's name and its history
   * control, and for a summary not the model's alone the headnote chips' words, the app's only words
   * for who wrote one. Writing, editing and deleting one's own are the web's own: the app writes no
   * summary of a document by hand.
   */
  summary: {
    title: 'Summary',
    label: 'AI summary',
    aiEdited: 'AI \u{00B7} edited',
    userWritten: 'Yours',
    prompt: (name: string) => `· ${name}`,
    /** A document's newest summary from a research database (S16e), in the prompt's place: the web's own words. */
    fromResearchDatabase: '· From a research database',
    olderHelp: 'Show older summary',
    older: 'Older summary',
    position: (index: number, count: number) => `${index}/${count}`,
    positionLabel: (index: number, count: number) => `Summary ${index} of ${count}`,
    newerHelp: 'Show newer summary',
    newer: 'Newer summary',
    write: 'Write a Summary',
    edit: 'Edit…',
    delete: 'Delete…',
    editTitle: 'Edit Summary',
    cancel: 'Cancel',
    save: 'Save',
    deleteTitle: 'Delete Summary?',
    deleteMessage: 'This summary will be permanently deleted.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
    loading: 'Loading the summaries…',
  },
  /**
   * The note editor, as the app's sheet words it. Its lines for a note being read, an editor being
   * loaded or one that could not be, and a note whose formatting it cannot show are the web's own.
   */
  noteEditor: {
    titleNew: 'New Research Note',
    titleEdit: 'Edit Note',
    delete: 'Delete',
    discard: 'Discard',
    save: 'Save',
    /**
     * Discard Changes?, which Discard and Escape ask while the editor holds changes, since FRUS-Explorer#1941 (L19,
     * `NoteEditorDialogCopy`); its Delete asks All Notes' Delete Note?.
     */
    discardTitle: 'Discard Changes?',
    discardConfirm: 'Discard Changes',
    keepEditing: 'Keep Editing',
    discardMessageNew: 'This note has not been saved.',
    discardMessageEdit: 'Your changes to this note have not been saved.',
    body: 'Note',
    bodyLabel: 'Research note body',
    formatting: 'Formatting',
    tags: 'Tags',
    tagsEmpty: 'No tags yet — add one below.',
    newTag: 'New tag name',
    addTag: 'Add',
    projects: 'Projects',
    projectsEmpty: 'No projects yet.',
    summaries: 'Generated Summaries',
    insert: 'Insert into note',
    remove: 'Remove from note',
    loading: 'Loading the note…',
    editorLoading: 'Loading the editor…',
    editorFailed: 'The formatting editor could not be loaded, so this note is open as plain text.',
    /** The same for a note with formatting, which a change to its text here drops. */
    editorFailedFormatted:
      'The formatting editor could not be loaded, so this note is open as plain text. Its formatting is kept until its text is changed here.',
    unreadable:
      'This note could not be shown with its formatting, so it is open as plain text. Its formatting is kept until its text is changed here.',
    /** The same for a plain note, which has no formatting to keep: a CR or U+2029 among its line breaks. */
    unreadablePlain: 'This note’s line breaks cannot be shown in the formatting editor, so it is open as plain text.',
    formattingKept: 'This note’s formatting cannot be shown here. It is kept until the note’s text is changed here.',
    /** After a save refused because the note changed since the editor opened it (S38d): what the note says now. */
    nowSaved: 'What the note says now',
    nowSavedEmpty: 'The note is now empty.',
  },
  /**
   * A change refused because its record changed after the page read it (S38d, SPEC's Teams), the web's own: who changed
   * it, the reader themself in another window or tab, and when, in the reader's time; then what the page did with what
   * they wrote. Each record by the noun the page names it by.
   */
  recordChanged: {
    nouns: {
      note: 'note',
      highlight: 'highlight',
      tag: 'tag',
      documentTags: 'document’s tags',
      collection: 'collection',
      collectionTemplate: 'template',
      project: 'project',
      savedSearch: 'saved search',
      workingCorpus: 'working corpus',
      volumeScope: 'scope',
      visitPlan: 'Archives Visit',
      summary: 'summary',
      review: 'review',
    } as Record<string, string>,
    /** For a kind this build does not know. */
    noun: 'record',
    /** "at 3:04 PM on Dec 20, 2026" */
    when: (time: string, date: string) => ` at ${time} on ${date}`,
    byOther: (name: string, noun: string, when: string) =>
      `${name} changed this ${noun}${when}, after this page read it, so your change wasn’t saved.`,
    byYou: (noun: string, when: string) =>
      `You changed this ${noun} in another window${when}, after this page read it, so this change wasn’t saved.`,
    bySomeone: (noun: string, when: string) => `This ${noun} was changed${when}, after this page read it, so your change wasn’t saved.`,
    /** Where the page keeps what was written, beside what the record now holds. */
    kept: 'What you wrote is kept here. Save again to put it in place of what is there now.',
    /** The same for a field that saves as it is typed, over someone else's words only once there was time to read them (`readingTime`). */
    keptTyped: 'What you typed is kept here. Once you’ve read what is there now, type in the field again to save yours in its place.',
    /** Where the page shows the record as it now stands, and the change made from the old one is gone. */
    shown: 'This page now shows it as it stands.',
    /** Under a field that keeps what was typed: what the record now holds in it. */
    nowReads: (text: string) => (text === '' ? 'It is now empty.' : `It now reads: ${text}`),
  },
  /**
   * The line over the screen on what was typed in a field that saves itself, was refused, and has gone from the page with its field
   * (S39c's follow-up): the web's own. It begins with `field` and a colon. Why the words weren't saved comes next, as
   * `recordChanged` or the server says it, or `noAnswer`, and `changed` or `other` ends it. `deleted` follows the colon alone, and so
   * does `whosePage.goneTyped`.
   */
  wordsLeft: {
    /** Its region's name, read and not shown. */
    region: 'Not Saved',
    /** "Collection note in “Berlin, 1961”" */
    field: (label: string, record: string) => `${label} in “${record}”`,
    /** For a field that belongs to one document of a collection, by the document's number: "Date line for d15", before its collection. */
    ofDocument: (label: string, documentId: string) => `${label} for ${documentId}`,
    /** For the field that a scope's editor heads "Name" alone. */
    scopeName: 'Scope name',
    /** For the field that holds what a collection prints in place of one of the app's words. */
    wording: (word: string) => `Wording for “${word}”`,
    noAnswer: 'The server could not be reached.',
    changed: 'What you typed is kept. Go back to the field to save it in place of what is there now.',
    other: 'What you typed is kept. Go back to the field to save it.',
    /** Of a record, or a part of one, that is there no more. */
    deleted: 'This was deleted before what you typed could be saved. Copy what you want to keep of it.',
    /** Under it, what was typed, to be read there and copied. */
    typed: 'What You Typed',
    discard: 'Discard',
    discardNamed: (field: string) => `Discard: ${field}`,
    /** Before it is let go. */
    discardTitle: 'Discard this change?',
    discardBody: (field: string) => `${field}: what was typed there isn’t saved anywhere, and discarding it can’t be undone.`,
  },
  /**
   * The formatting bar and its link popover, in the app's words, with the iPhone's Cancel. The bar's
   * name, its glyphs and the line for a link the page could not follow are the web's own.
   */
  richText: {
    toolbar: 'Text formatting',
    bold: 'Bold',
    italic: 'Italic',
    underline: 'Underline',
    color: 'Text Color',
    link: 'Link selected text to a URL',
    glyphs: { bold: 'B', italic: 'I', underline: 'U', link: 'Link' },
    linkTitle: 'Link selection to URL',
    linkPlaceholder: 'https://…',
    linkRemove: 'Remove Link',
    linkApply: 'Apply',
    linkCancel: 'Cancel',
    linkRefused: 'A link here starts with http://, https:// or mailto:.',
  },
  /** The tag picker, as the app's document-mode sheet words it. */
  tagPicker: {
    title: 'Tags',
    titleDoc: (number: string) => `Tags — Doc ${number}`,
    titleId: (documentId: string) => `Tags — ${documentId}`,
    newTag: 'New Tag',
    newTagPlaceholder: 'Tag name…',
    newTagField: 'New tag name',
    add: 'Add',
    yourTags: 'Your Tags',
    empty: 'No user tags yet. Type a name above to create one.',
    badgeNew: 'New',
    created: (name: string) => `Tag ${name} created and selected`,
    cancel: 'Cancel',
    done: 'Done',
  },
  /**
   * All Notes, as the app's Research destination words it, with the count its sheet gives. Each row's
   * Delete… is the web's own, since the app's is in a context menu.
   */
  allNotes: {
    title: 'All Notes',
    project: 'Project',
    allProjects: 'All projects',
    unfiled: 'Not in a project',
    tag: 'Tag',
    allTags: 'All tags',
    search: 'Search notes…',
    emptyNote: 'Empty note',
    noneTitle: 'No Notes',
    empty: 'No notes yet. Notes you write from a document appear here.',
    noneFiltered: 'No notes match the selected filters.',
    showing: (shown: number, total: string) => `Showing ${shown} of ${total}`,
    noteOne: (count: string) => `${count} note`,
    noteMany: (count: string) => `${count} notes`,
    delete: 'Delete…',
    deleteTitle: 'Delete Note?',
    deleteMessage: 'This note will be permanently deleted.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
    loading: 'Loading the notes…',
  },
  /**
   * Project Home, in the words of the app's view, and of its focus subjects' editor (S25c). Why a
   * Refresh of Suggested Next failed (S23d) is the web's own, and so are the editor's line while its
   * subjects load and what it says, for a screen reader, of a subject added or removed.
   */
  projectHome: {
    title: 'Project Home',
    missingTitle: 'No Project Selected',
    missingDetail: 'Choose a project from the project picker to see its workspace.',
    questionPlaceholder: 'What is this project’s research question?',
    dateFrom: (year: number) => `From ${year}`,
    dateTo: (year: number) => `Through ${year}`,
    statCollections: 'Collections',
    statNotes: 'Notes',
    statVisited: 'Documents Visited',
    statSearches: 'Searches Run',
    /** Plan a Visit (S30d): the project's plan opened, or made from its engaged documents. */
    planVisit: 'Plan a Visit',
    focusSubjects: 'Focus subjects',
    focusSubjectsAdd: 'Add',
    focusSubjectsEdit: 'Edit',
    focusSubjectsEmpty: 'Choose subjects to focus discovery on the volumes they define.',
    focusSubjectsTitle: 'Focus Subjects',
    focusSubjectsDone: 'Done',
    focusSubjectsUnavailableTitle: 'Subjects Unavailable',
    focusSubjectsUnavailable: 'The subject index could not be loaded.',
    focusSubjectsLoading: 'Loading subjects…',
    focusSubjectsSearch: 'Search subjects',
    focusSubjectsSelected: 'Focus subjects',
    focusSubjectsSuggested: 'Suggested from your volumes',
    focusSubjectsSuggestedDetail:
      'Subjects that recur across the volumes you’ve already collected, annotated, or opened in this project.',
    focusSubjectsAll: 'All subjects',
    focusSubjectsNoMatches: 'No subjects match.',
    volumeCountOne: '1 volume',
    volumeCountOther: (count: number) => `${count.toLocaleString('en-US')} volumes`,
    focusSubjectAdded: (name: string) => `${name} added to Focus subjects`,
    focusSubjectRemoved: (name: string) => `${name} removed from Focus subjects`,
    focusTags: 'Focus tags',
    focusAdd: 'Add',
    focusEdit: 'Edit',
    focusEmpty: 'Choose tags whose documents should anchor this project’s suggestions.',
    focusTagsTitle: 'Focus Tags',
    focusTagsNoneTitle: 'No Tags',
    focusTagsNone: 'Tag documents while you research, then choose which tags focus this project’s suggestions here.',
    focusTagsFooter: 'Documents you’ve tagged with the chosen tags anchor this project’s Suggested Next.',
    focusTagsDone: 'Done',
    leadsTitle: 'Suggested Next',
    leadsPlaceholder:
      'As you add documents to this project’s collections, related documents you haven’t gathered yet will surface here.',
    leadsRefresh: 'Refresh',
    leadsComputing: 'Finding leads…',
    leadsRefreshFailed: (reason: string) => `Suggested Next could not be refreshed: ${reason}`,
    leadsRefreshUnexplained: 'the server stopped it.',
    /**
     * Beyond your library at the project's grain (S26d), the app's `beyondLibrarySection` and its rows: of the volumes
     * this server does not serve where the app's are not downloaded, and of this server where it speaks of this device,
     * each count in the singular at one, as the app's are, and a project of one document said to be that document's.
     */
    reachTitle: 'Beyond your library',
    reachCaption: (documents: number, seeds: number) => `${documents.toLocaleString('en-US')} ${documents === 1 ? 'document' : 'documents'} in volumes this server does not serve ${documents === 1 ? 'reads' : 'read'} as close to ${seeds === 1 ? `this project's ${seeds} document` : `one of this project's ${seeds.toLocaleString('en-US')} documents`} as that document's nearest neighbors on this server.`,
    reachVolume: (documents: number, seeds: number) => `${documents.toLocaleString('en-US')} ${documents === 1 ? 'document' : 'documents'} · reached from ${seeds.toLocaleString('en-US')} of yours`,
    leadNew: 'NEW',
    relatedOne: 'Related to 1 of your documents',
    relatedMany: (count: number) => `Related to ${count.toLocaleString('en-US')} of your documents`,
    editorialNote: 'Editorial note',
    dismiss: 'Dismiss this lead',
    dismissNamed: (title: string) => `Dismiss this lead: ${title}`,
    recentTitle: 'Recent Activity',
    recentEmpty:
      'No activity in this project yet. Read documents, take notes, or build a collection while this project is active and it will appear here.',
    recentDocuments: 'Recently Read',
    recentNotes: 'Recent Notes',
    recentSearches: 'Recent Searches',
    untitledSearch: '(no query text)',
    results: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'result' : 'results'}`,
    actionCollections: 'Collections',
    actionResearch: 'Research',
    actionSearch: 'Search',
    loading: 'Loading Project Home…',
  },
  /** The History screen, in the app's words. */
  history: {
    title: 'History',
    scopeLabel: 'Project',
    scopeAll: 'All Projects',
    scopeUnfiled: 'Not in a Project',
    scopeA11y: 'Filter history by project',
    scopeHelp: 'Show only history recorded while a specific project was active',
    search: 'Search history…',
    searchA11y: 'Search history',
    filteredTitle: 'No Matches',
    filteredDetail: 'No history matches the current filters.',
    documents: 'Documents Visited',
    documentsEmptyTitle: 'No Documents Visited',
    documentsEmpty: 'Documents you open will appear here.',
    searches: 'Searches Executed',
    searchesEmptyTitle: 'No Searches Executed',
    searchesEmpty: 'Searches you run will appear here.',
    exports: 'Collections Exported',
    exportsEmptyTitle: 'No Collections Exported',
    exportsEmpty: 'Collections you export will appear here.',
    showing: (shown: number, total: number) => `Showing ${shown} of ${total}`,
    loggingOff:
      'Research logging is off, so new activity is not being recorded. Turn it back on in Settings under Research Sessions.',
    showMore: 'Show More',
    delete: 'Delete',
    deleteNamed: (title: string) => `Delete ${title}`,
    resultCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'result' : 'results'}`,
    documentCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'document' : 'documents'}`,
    loading: 'Loading the history…',
  },
  /**
   * The Research page (PLAN's S19b), in the words of the app's `ResearchView`: its sidebar's rows and
   * sections, a list's title and what it says of no documents, and a row's lines, its counts printed
   * as the app's `String(format:)` prints them, the sidebar's as SwiftUI's `Text` groups them. The
   * categories' name, the narrow window's way back to them, the loading line, a highlight's colour and
   * a row's tags and collections named for a screen reader, and what Changed by an update says on a
   * server that does not review changed text are the web's own.
   */
  researchPage: {
    title: 'Research',
    categories: 'Categories',
    allAnnotated: 'All Research Documents',
    hasNotes: 'Contains Notes',
    notes: 'All Notes',
    updated: 'Changed by an update',
    emptyUpdated: 'No document you have annotated has changed since it was indexed on this server.',
    reviewChanges: 'Review Changes…',
    reviewChangesA11y: (title: string) => `Review Changes…: ${title}`,
    vanished: 'No longer in the volume',
    history: 'History',
    historyDetail: 'Documents opened and searches run',
    collections: 'By Collection',
    tags: 'By Tag',
    highlights: 'By Highlight',
    count: (count: number) => count.toLocaleString('en-US'),
    highlightList: (color: string) => `${color} Highlights`,
    unknownTag: 'Tag',
    noDocs: 'No Documents',
    emptyAllAnnotated: 'Research notes, tags, highlights, and collections you add from the document view will appear here.',
    emptyHasNotes:
      'Notes you write on a document will appear here. A document you have only tagged, highlighted, or collected appears under All Research Documents instead.',
    emptyTag: 'No documents have notes or tags matching this tag.',
    emptyCollection: 'This collection has no documents.',
    emptyHighlight: 'No documents have highlights in this color.',
    summaries: (count: number) => (count === 1 ? '1 summary' : `${count.toLocaleString('en-US')} summaries`),
    inVisitPlan: 'In a visit plan',
    moreHighlights: (count: number) => `and ${count} more`,
    noteCount: (count: number) => (count === 1 ? '1 note' : `${count.toLocaleString('en-US')} notes`),
    noText: 'Highlighted passage',
    highlightColor: (color: string) => `${color} highlight: `,
    tagLabel: 'Tag: ',
    collectionLabel: 'Collection: ',
    loading: 'Loading your research…',
  },

  // ─── Archives Visits ──────────────────────────────────────────────────────
  /**
   * Archives Visits (PLAN's S30c), in the app's words (`ArchiveVisitListView`, `ArchiveVisitEditorView`,
   * `ArchiveVisitTierSheet`, and the kit's `ArchiveVisitCopy`), each held to its key by ArchiveVisitMirrorParityTests. Where
   * the app speaks of a device, its sync or its index, the web speaks of this server.
   */
  visits: {
    title: 'Archives Visits',
    caption: 'Plans for consulting the records behind your documents',
    emptyTitle: 'No Archives Visits',
    emptyDetail:
      'An Archives Visit uses information drawn from documents’ source notes and footnotes to generate a draft research-trip plan. Seed one from Source Explorer, Archival Neighbors, a collection, or a project — or start empty below.',
    footer:
      'An Archives Visit is an initial draft of a plan for consulting the records behind these documents — what to see, in what order, at which repository. The whole plan is kept on this server.',
    new: 'New Archives Visit',
    untitled: 'Untitled Archives Visit',
    loading: 'Loading your Archives Visits…',
    documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),
    modified: (date: string) => `Modified ${date}`,
    coverage: (indexed: number, documents: string) => `${indexed.toLocaleString('en-US')} of ${documents} indexed on this server`,
    rowMenu: (name: string) => `Actions for ${name}`,
    rename: 'Rename',
    renameTitle: 'Rename Archives Visit',
    renamePlaceholder: 'Name',
    duplicate: 'Duplicate',
    delete: 'Delete',
    cancel: 'Cancel',
    save: 'Save',
    done: 'Done',
    deleteTitle: 'Delete this Archives Visit?',
    deleteMessage: 'This deletes the plan, its priority tiers, and its per-target notes. Documents and volumes are untouched.',
    gone: 'This Archives Visit no longer exists.',
    backToList: 'Archives Visits',

    // The editor.
    editorTitle: 'Archives Visit',
    nameA11y: 'Archives Visit name',
    tab: 'View',
    tabTargets: 'Targets',
    tabDocuments: 'Documents',
    deriving: 'Deriving research targets from the plan’s documents…',
    about: 'About research targets',
    aboutHelp: 'What a research target is, what its two counts mean, and why they are never added',
    infoBody:
      'A target is one archival unit, such as a lot file or a central-file class. “Published from this file” counts the documents whose own source notes name it. “Cited in footnotes” counts the footnotes that cite something there that FRUS doesn’t print. A target can have either or both, and the two counts are never added, because they answer different questions. One document can seed several targets, each prioritized on its own. A row is stored only once you give it a tier, a note, or an exclusion — the rest derives from the document seeds each time, so it always reflects the index this server serves.',
    infoSparsity:
      'About one FRUS document in eight has a footnote that cites unprinted records the app can list as targets. Most of those documents are from 1946 or later, so a plan of earlier documents may show few.',
    /** `archiveVisit.info.sparsity.measured.v2`, one or many of each count. */
    measuredSparsity: (withReferences: number, indexed: number) =>
      `On this server: ${withReferences.toLocaleString('en-US')} of ${indexed.toLocaleString('en-US')} indexed ${indexed === 1 ? 'document' : 'documents'} ${withReferences === 1 ? 'carries' : 'carry'} such references.`,
    more: 'More',
    tiers: 'Priority Tiers…',
    reseed: 'Re-seed from Project',
    duplicated: (name: string) => `Duplicated as “${name}”`,
    noSeedsTitle: 'No documents seeded',
    noSeedsDetail:
      'Seed this plan from Source Explorer, Archival Neighbors, or a collection. Each can add its documents to an Archives Visit. If the plan belongs to a project, choose Re-seed from Project in its menu.',
    allOff:
      'Every document’s contributions are switched off — turn a document’s archival source or unprinted references back on under Documents.',
    noTargets:
      'The app finds no targets for these documents. Their volumes may not be indexed on this server, or what’s switched on for them may name no records. Look under Documents to see what each one offers.',
    noIndex: 'This server serves no index yet, so no target derives from these documents.',
    noMatches: 'No targets match the current filters.',
    clearFilters: 'Clear Filters',
    /** How much of the plan this server has indexed (`ArchiveVisitCopy.coverage`): none of its documents, or how many and what the rest may lack. */
    coverageNone: (seeded: number) =>
      seeded === 1
        ? 'The one document this plan is built from isn’t indexed on this server, so its targets may be missing.'
        : `None of the ${seeded.toLocaleString('en-US')} documents this plan is built from are indexed on this server, so their targets may be missing.`,
    coverageSome: (indexed: number, seeded: number) =>
      `Of the ${seeded.toLocaleString('en-US')} documents this plan is built from, ${indexed.toLocaleString('en-US')} ${indexed === 1 ? 'is' : 'are'} indexed on this server.`,
    coverageMissing: (missing: number) =>
      missing === 1 ? 'Targets from the other document may be missing.' : `Targets from the other ${missing.toLocaleString('en-US')} may be missing.`,
    filters: 'Filters',
    repository: 'Repository',
    tier: 'Tier',
    claim: 'Named In',
    all: 'All',
    includedOnly: 'Included only',
    drawnFrom: 'Source Notes',
    pointedAt: 'Footnotes',
    unprioritized: 'Unprioritized',
    setTier: 'Set tier',
    tierOf: (target: string) => `Tier of ${target}`,
    targetMenu: (target: string) => `Actions for ${target}`,
    /** Drawn after the app's ⇄, which is hidden from a screen reader, as the app's reads its words alone (`ArchiveVisitCopy.spoken`). */
    substitute:
      'Some of these records are digitized or on microfilm. NARA requires you to read those copies instead of the originals.',
    excluded: 'Excluded from the exported packet',
    editNote: 'Edit Note…',
    include: 'Include in Packet',
    exclude: 'Exclude from Packet',
    removeStored: 'Remove Stored Target',
    drawnFromCount: (count: number) =>
      count === 1 ? '1 document published from this file' : `${count.toLocaleString('en-US')} documents published from this file`,
    pointedAtCount: (count: number) => (count === 1 ? 'cited in 1 footnote' : `cited in ${count.toLocaleString('en-US')} footnotes`),
    drawnFromHeader: (count: number) =>
      count === 1 ? 'Published from this file: 1 document' : `Published from this file: ${count.toLocaleString('en-US')} documents`,
    pointedAtHeader: (count: number) =>
      count === 1 ? 'Cited in 1 footnote, not printed' : `Cited in ${count.toLocaleString('en-US')} footnotes, not printed`,
    /** The buttons under a list's first eight, so never drawn for one (`ArchiveVisitCopy.showAllDocuments`, `showAllCitations`). */
    showAllDocuments: (count: number) => `Show all ${count.toLocaleString('en-US')} documents`,
    showAllCitations: (count: number) => `Show all ${count.toLocaleString('en-US')} citations`,
    quoted: (text: string) => `“${text}”`,
    /** Drawn after the ⇄, as `substitute` is. */
    digitized: 'Digitized or on microfilm',
    inherited: 'This footnote cites the file as “Ibid.,” which refers to the source cited before it.',
    storedHeader: 'Stored targets',
    orphanCaption:
      'None of this plan’s documents leads to this target on this server. A volume may not be indexed here, or you may have removed or switched off the document it came from. The app keeps your tier, note, or exclusion until you remove it.',
    /** Read through `insideQuotes`, whose comma goes inside the target's quotation marks. */
    supersededCaption: (target: string) =>
      `This target is now part of “${target}”, which shows its own tier, note, or exclusion. The app keeps the ones you gave this target until you remove it.`,
    supersededExcluded: 'You excluded it from the packet when it was a target of its own.',
    removeStoredTitle: 'Remove this stored target?',
    /** The app's go on to the reader's other devices, which a server's plan has none of. */
    removeStoredMessage: 'This deletes its tier, note, or exclusion.',
    removeSupersededMessage: (target: string) => `This deletes its tier, note, or exclusion. “${target}” keeps its own.`,
    noteTitle: 'Target Note',
    notePlaceholder: 'Note',
    topicTitle: 'Replace the inquiry topic?',
    topicReplace: 'Replace Topic',
    topicKeep: 'Keep Current Topic',
    topicNow: 'The project’s research question now reads:',
    topicDrafts: 'This plan’s inquiry drafts include:',
    topicAsk: 'Replace the topic with the question?',
    topicFilled: 'The inquiry topic now reads the project’s research question.',

    // The Documents tab.
    nothing: 'Contributes nothing to this plan',
    source: 'Archival source',
    noSource: 'This document carries no source note',
    noRefs: 'This document’s footnotes cite no unprinted records that the app can list as targets',
    notIndexed: 'This volume isn’t indexed on this server, so the app can’t read this document’s notes',
    refsCounted: (count: number) => `Unprinted references · ${count.toLocaleString('en-US')}`,
    refs: 'Unprinted references',
    open: 'Open Document',
    remove: 'Remove',
    removeSeed: (title: string) => `Remove ${title}`,
    documentsFooter:
      'Each document contributes through two kinds of annotation: its own source note and its footnotes’ citations to unprinted material. References beyond FRUS exist on only about 13% of documents, and the control discloses when only one annotation type can provide Archives Visits research targets.',

    // The tiers' sheet.
    tiersTitle: 'Priority Tiers',
    addTier: 'Add a priority tier',
    tiersFooter: 'Targets without a tier stay in Unprioritized, always listed last. An unlabeled tier reads “Priority 1.”',
    members: (count: number) => (count === 1 ? '1 target' : `${count.toLocaleString('en-US')} targets`),
    renameTier: 'Rename Tier',
    tierLabel: 'Label',
    moveUp: 'Move Up',
    moveDown: 'Move Down',
    tierActions: (tier: string) => `Actions for ${tier}`,
    deleteTier: 'Delete Tier',
    deleteTierTitle: (tier: string) => `Delete “${tier}”?`,
    /** `archiveVisit.tiers.delete.message`, its three: a tier with no targets says so. */
    deleteTierMessage: (count: number) =>
      count === 0
        ? 'It has no targets. Nothing is removed from the plan.'
        : count === 1
          ? 'Its 1 target moves to Unprioritized. Nothing is removed from the plan.'
          : `Its ${count.toLocaleString('en-US')} targets move to Unprioritized. Nothing is removed from the plan.`,

    // The editor's Export packet (S30d).
    exportPacket: 'Export packet',
    /** The app's help, with the web's saves where its sheet shares. */
    exportPacketHelp:
      'Open this plan’s packet, with its research targets, repository visit-planning links, and inquiry email drafts, to save as plain text or as a PDF',

    // The plan picker, Add to Archives Visit (S30d), its banner naming what is added, under which claims, from where
    // (`ArchiveVisitCopy.adding`).
    pickerTitle: 'Add to Archives Visit',
    pickerAddingBoth: (count: number, basis: string) =>
      count === 1
        ? `Adding 1 document: its archival source and unprinted references, ${basis}`
        : `Adding ${count.toLocaleString('en-US')} documents: their archival sources and unprinted references, ${basis}`,
    pickerAddingSource: (count: number, basis: string) =>
      count === 1
        ? `Adding 1 document: its archival source, ${basis}`
        : `Adding ${count.toLocaleString('en-US')} documents: their archival sources, ${basis}`,
    pickerAddingRefs: (count: number, basis: string) =>
      count === 1
        ? `Adding 1 document: its unprinted references, ${basis}`
        : `Adding ${count.toLocaleString('en-US')} documents: their unprinted references, ${basis}`,
    pickerSearch: 'Search Archives Visits…',
    pickerAdded: 'Added',
    /** Said aloud as a choice is made, the web's own, as the collection picker says its choice. */
    pickerAnnounceAdded: (name: string) => `Added to ${name}`,
    pickerNoResults: (text: string) => `No Archives Visits match “${text}”.`,
    pickerLoading: 'Loading your Archives Visits…',
    basisSourceExplorer: 'from Source Explorer',
    basisNeighbors: (count: number) => (count === 1 ? 'from the 1 neighbor shown' : `from the ${count.toLocaleString('en-US')} neighbors shown`),
    basisUnit: (name: string) => `from the documents that cite “${name}”`,
    /** Some of a unit's documents, so never the first of one. */
    basisUnitPartial: (shown: number, total: number, name: string) =>
      `from the first ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} documents that cite “${name}”`,
    basisCollection: (name: string) => `from the collection “${name}”`,
    collectionErrorTitle: 'Couldn’t Add to Archives Visit',
    ok: 'OK',

    // The packet's sheet (S30d): its topic, the repositories it covers, what to include, each repository's draft, and
    // its saves.
    packetTitle: 'Archives Visit',
    packetBuilding: 'Reading your documents’ source notes…',
    packetNoIndexTitle: 'The search index isn’t ready',
    /** The app's first sentence, the second a server's: its admin indexes, where the app's reader does. */
    packetNoIndex: 'The packet reads source notes from the search index, which this server isn’t serving yet. Try again once it is.',
    packetEmptyTitle: 'Nothing to plan yet',
    packetEmpty: 'This plan has no documents. Add some, and the packet will list the records behind them.',
    packetOptions: 'Options',
    packetScope: 'Repository',
    packetScopeAll: 'All repositories',
    packetCopyDraft: 'Copy inquiry draft',
    /** Said once a draft is on the clipboard, the web's own, as the app copies with no word. */
    packetCopied: (repository: string) => `Copied the inquiry draft for ${repository}.`,
    packetDeliverables: 'What to Include',
    packetLinks: 'Repository visit-planning links',
    packetTargets: 'Target list',
    packetInquiry: 'Inquiry email drafts',
    packetCrib: 'NARA citation guidance',
    packetTopicHeader: 'Inquiry topic sentence',
    packetTopicSeeded:
      'Seeded from your project’s research question — edit freely. The drafts include what you write here, never the stored note.',
    packetTopicUnseeded: 'The inquiry drafts include what you write here.',
    packetText: 'The packet',
    /** The web's saves for the sheet's two shares, the packet as text and as PDF. */
    packetSaveText: 'Save as Text',
    packetSavePDF: 'Save as PDF',
    packetSaving: 'Saving…',
    packetSaved: (name: string) => `Saved ${name}.`,
  },

  // ─── Collections ──────────────────────────────────────────────────────────
  /**
   * Collections (PLAN's S18d), in the app's words: the Collections tab's list, its project scope and its
   * rows, with their Rename Collection alert and the question before a delete (`CollectionDeletion`,
   * FRUS-Explorer#1831); the Mac's New Collection sheet; the Add to Collection picker; and the Research
   * rail's Collections section. A row's Delete…, which asks the app's question, is the web's own button for
   * its menu's Delete, as All Notes' rows have one.
   */
  collections: {
    title: 'Collections',
    new: 'New Collection',
    newLabel: 'Create new collection',
    emptyTitle: 'No Collections',
    emptyDetail: 'Create a collection to group documents for export.',
    emptyAction: 'New Collection',
    /** The picker's count of a collection's documents, the app's own; a list row's is the server's, the kit's. */
    documentCount: (count: number) => `${count.toLocaleString('en-US')} document${count === 1 ? '' : 's'}`,
    smartLabel: 'Smart collection',
    /** A row's first action since L35 (FRUS-Explorer#2049), the export sheet opened from the list (S33f). */
    export: 'Export…',
    rename: 'Rename',
    /** The Rename Collection alert, whose Save keeps the old name for a name left empty. */
    renameTitle: 'Rename Collection',
    renamePlaceholder: 'Collection Name',
    renameCancel: 'Cancel',
    renameSave: 'Save',
    duplicate: 'Duplicate',
    /** The banner's sentences are read through `insideQuotes`, whose period goes inside the project's quotation marks. */
    showingAll: (project: string) => `Showing collections from every project, including ones outside “${project}”.`,
    scopeToProject: (project: string) => `Scope to “${project}”`,
    /** The kit's `CollectionScreenCopy.filterBannerFiltered` (Copy-6m), the hidden collections grouped. */
    filteredWithHidden: (project: string, hidden: number) =>
      hidden === 1
        ? `Showing collections for “${project}”. 1 other collection is hidden.`
        : `Showing collections for “${project}”. ${hidden.toLocaleString('en-US')} other collections are hidden.`,
    filteredNoHidden: (project: string) => `Showing collections for “${project}”.`,
    showAll: 'Show All',
    untitledProject: 'Untitled Project',
    delete: 'Delete…',
    /** `CollectionDeletion`'s question for one collection, which it names as its row does. */
    deleteTitle: (name: string) => `Delete “${name}”?`,
    deleteMessage:
      'Its section headings, note blocks and headnotes go with it. The documents in it, and your notes and highlights on them, stay.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
    loading: 'Loading the collections…',
    /** The Mac's New Collection sheet. */
    newTitle: 'New Collection',
    newName: 'Name',
    newNamePlaceholder: 'Collection Name',
    newCancel: 'Cancel',
    newCreate: 'Create',
    /** The Add to Collection picker. */
    pickerTitle: 'Add to Collection',
    pickerTitleExcerpt: 'Add Excerpt to Collection',
    pickerNew: 'New Collection',
    pickerNewHelp: 'Create a new collection',
    pickerSearch: 'Search collections…',
    pickerEmpty: 'No Collections',
    pickerEmptyHint: 'Use the button above to create one.',
    /** Read through `insideQuotes`. */
    pickerNoResults: (text: string) => `No collections match “${text}”.`,
    pickerCancel: 'Cancel',
    pickerAdded: 'Added',
    /** The mark for a document the collection held, and its spoken name, since FRUS-Explorer#1941 (L19). */
    pickerAlreadyIn: 'Already here',
    pickerAlreadyInLabel: 'Already in this collection',
    /** What the picker says aloud of a choice (`CollectionPickerCopy.announcement`). */
    pickerAnnounceAdded: (name: string) => `Added to “${name}”`,
    pickerAnnounceAlreadyIn: (name: string) => `Already in “${name}”`,
    smartSentence: 'Smart collection. Its documents come from its saved search.',
    addFailedTitle: 'Not Added',
    /** The rail's Collections section. */
    railTitle: 'Collections',
    railEmpty: 'Not in any collection yet.',
    railAdd: 'Add to Collection',
    /** The section's badge, the web's own: how many collections hold the document. */
    railCount: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'collection' : 'collections'}`,
    railLoading: 'Loading the collections…',
    /** The selection bar's Excerpt. */
    excerpt: 'Excerpt',
    /** Import Collection… and Create Static Snapshot (S18f), with their alerts' titles. */
    importCollection: 'Import Collection…',
    importFailedTitle: 'Couldn’t Import Collection',
    snapshot: 'Create Static Snapshot',
    snapshotFailedTitle: 'Couldn’t Create Snapshot',
    alertOK: 'OK',
    /** What a row's buttons say while their file or snapshot is made, the web's own. */
    importing: 'Importing the collection…',
    snapshotting: 'Running the saved search…',
  },
  /**
   * The collection editor, in the words of the app's iPad editor: its Contents and Add menu, Sort by
   * Date, each row's words and actions, the chips a document row shows, and the apparatus blocks'
   * names.
   */
  collectionEditor: {
    untitled: 'Untitled Collection',
    contents: 'Contents',
    empty: 'No content yet. Add documents, headings, notes, and apparatus from the toolbar above.',
    add: 'Add',
    addLabel: 'Add documents, a section heading, a note block, highlighted passages, or an apparatus block',
    addDocuments: 'Add Documents…',
    addHeading: 'Add Section Heading',
    addProse: 'Add Note Block',
    addHighlights: 'Add Highlighted Passages…',
    /** Add to Archives Visit…, the collection's reading list seeding a plan (S30d). */
    addToVisit: 'Add to Archives Visit…',
    apparatus: 'Apparatus',
    addDocumentsFooter:
      'Search the index, browse volumes, paste citations or history.state.gov links, or gather a tag. New documents are added to the end of the list.',
    sortByDate: 'Sort by Date',
    sortWhole: 'Across the Whole Collection',
    /** What the sort can do to the reader's sections, each choice's second line (`CollectionDateSortScope.detail`, L173). */
    sortWholeDetail: 'Documents can move to another section',
    sortSections: 'Within Each Section',
    sortSectionsDetail: 'Documents stay in their sections',
    settings: 'Collection settings',
    done: 'Done',
    loading: 'Loading the collection…',
    unavailableTitle: 'Collection Unavailable',
    unavailableDetail: 'This collection was deleted, or is not yours.',
    /** A section heading's row. */
    expandSection: 'Expand section',
    collapseSection: 'Collapse section',
    headingPlaceholder: 'Section heading',
    /** A section heading's row by name, the web's own, as the app's outline is drawn indented: its level, and its title. */
    sectionLabel: (title: string, level: number) => `Section at level ${level}: ${title}`,
    hidden: (count: number) => `${count} hidden`,
    sectionDefaults: 'Section defaults',
    sectionDefaultsHelp: 'Set export defaults for every document in this section',
    deleteSectionTitle: 'Delete Section?',
    deleteSectionAction: 'Delete Section',
    /** `CollectionHeadingRow.deleteSectionMessage(entries:)`: a heading with nothing under it has a sentence of its own. */
    deleteSectionMessage: (count: number) =>
      count === 0
        ? 'Deletes this heading. It contains no entries.'
        : count === 1
          ? 'Deletes this heading and the 1 entry it contains.'
          : `Deletes this heading and the ${count.toLocaleString('en-US')} entries it contains.`,
    deleteSectionCancel: 'Cancel',
    /**
     * A row's question before its delete takes the reader's work, in the Delete Section dialog's form, since
     * FRUS-Explorer#1941 (L19, `CollectionEntryDeletion`): its title, its action and its message for what the row holds.
     */
    entryDeleteTitle: {
      noteBlockText: 'Delete Note Block?',
      sectionDefaults: 'Delete Heading?',
      documentHeadnote: 'Remove Document?',
      documentSettings: 'Remove Document?',
    },
    entryDeleteAction: {
      noteBlockText: 'Delete Note Block',
      sectionDefaults: 'Delete Heading',
      documentHeadnote: 'Remove Document',
      documentSettings: 'Remove Document',
    },
    entryDeleteMessage: {
      noteBlockText: 'Its text goes with it.',
      sectionDefaults: 'Its section defaults go with it. The entries under it stay.',
      documentHeadnote:
        'Its headnote and its settings in this collection go with it. The document, and your notes and highlights on it, stay.',
      documentSettings:
        'Its settings in this collection go with it. The document, and your notes and highlights on it, stay.',
    },
    entryDeleteCancel: 'Cancel',
    rename: 'Rename',
    sectionDefaultsMenu: 'Section Defaults…',
    indent: 'Indent',
    outdent: 'Outdent',
    deleteHeadingOnly: 'Delete Heading Only',
    deleteSection: 'Delete Section',
    /** The menu of a row's actions, the web's own name for the app's context menu. */
    actions: 'Actions',
    /**
     * Each row's remove, by the kind of row it deletes, as the app's trash button names it since FRUS-Explorer#1941
     * (L19, `CollectionEntryDeletion.trashLabel(for:)` and `trashHelp(for:)`); a heading's are the section menu's.
     */
    remove: {
      prose: 'Delete note block',
      excerpt: 'Remove excerpt',
      generated: 'Remove block',
      document: 'Remove document',
    },
    removeHelp: {
      prose: 'Delete this note block and its text',
      excerpt: 'Remove this excerpt from the collection',
      generated: 'Remove this block from the collection',
      document: 'Remove this document from the collection',
    },
    configure: 'Configure',
    configureHint: 'Opens this document’s settings',
    moveUp: 'Move Up',
    moveDown: 'Move Down',
    openDocument: 'Open Document',
    /** `CollectionSameSettingsSheet.actionTitle` (L47, FRUS-Explorer#2092): a document's row gives its settings to others. */
    sameSettings: 'Same Settings for Others…',
    duplicate: 'Also in collection',
    documentLabel: (title: string) => `Document ${title}`,
    excerptLabel: (documentId: string, text: string) => `Excerpt from ${documentId}: ${text}`,
    generatedUnsupported: 'Unsupported block',
    /** The app's tells its reader to update FRUS Explorer, which a server's reader can't; an entry's below, the same. */
    generatedUnsupportedDetail: 'This server needs an update to resolve this block.',
    generatedCaption: 'Generated from this collection’s documents at export and in the preview.',
    /** The Note on the Text's row, which says what the Note is written from, where a list's says what it lists (L58). */
    generatedNoteCaption:
      'Written from your overrides on what the collection’s documents print: your titles, dates and headnotes, and what is left out. Prints nothing where there is nothing to say.',
    generatedCount: (count: number) => `Lists ${count.toLocaleString('en-US')} document${count === 1 ? '' : 's'}.`,
    generatedLabel: (title: string) => `Generated block: ${title}`,
    unrecognizedTitle: 'Unsupported entry',
    unrecognizedDetail: 'This server needs an update to show this entry.',
    /** A note block's editor, the web's own words for opening and leaving it. */
    proseLabel: 'Note block',
    proseEdit: 'Edit',
    proseDone: 'Done',
    proseEmpty: 'Empty note block',
    proseLoading: 'Loading the editor…',
    proseFailed: 'The formatting editor could not be loaded. Reload the page to edit this note block.',
    proseKept: 'This note block keeps formatting the web cannot show. Editing it here keeps its text and drops that formatting.',
    /** A note block the formatting editor cannot show as its text reads, the web's own, as the note editor says of a note. */
    proseUnreadable:
      'This note block could not be shown with its formatting, so it is open as plain text. Its formatting is kept until its text is changed here.',
    /** The nine apparatus blocks (`CollectionGeneratedBlockType.displayName`), the Add menu's and step 2's. */
    blocks: {
      bibliography: 'Bibliography',
      chronology: 'Chronology',
      archivalSources: 'Sources & Archives',
      personsIndex: 'Persons Index',
      thematicIndex: 'Thematic Index',
      documentsCited: 'Documents Cited, Not Included',
      abbreviations: 'Abbreviations & Terms',
      archivalFilesCited: 'Archival Files Cited',
      noteOnTheText: 'Note on the Text',
    } as Record<string, string>,
    /** A document row's chips (`entryStatusChips`), a body depth by its chip label. */
    chips: {
      bodyDepth: { full: 'Full', summaryOnly: 'Summary', index: 'Index', selectedPassages: 'Passages' } as Record<string, string>,
      notesOff: 'Notes off',
      notes: (count: number) => (count === 1 ? '1 note' : `${count.toLocaleString('en-US')} notes`),
      highlightsOff: 'Highlights off',
      headnote: 'Headnote',
      seeAlso: 'See also',
    },
    addedOne: 'Added 1 document',
    addedMany: (count: number) => `Added ${count.toLocaleString('en-US')} documents`,
    /** A smart collection's entries from before its link (S18f), `SmartCollectionRule`'s words. */
    earlierHeading: 'Not part of the smart collection: added before it was linked to its saved search.',
    earlierRemove: 'Remove These Entries',
    earlierRemoveTitle: 'Remove These Entries?',
    earlierRemoveMessage: (count: number) =>
      count === 1
        ? 'Removes the entry added before this collection was linked to its saved search.'
        : `Removes the ${count.toLocaleString('en-US')} entries added before this collection was linked to its saved search.`,
    earlierRemoveCancel: 'Cancel',
    earlierEmptyNote: 'Empty note block',
    /** `CollectionEditorNaming.untitledSection`, a heading with no text. */
    untitledSection: 'Untitled section',
    /** The group's name, the web's own. */
    earlierLabel: 'Entries added before the link',
    /** The toolbar's Export…, and the iPhone's Outline | Preview control, which a narrow window shows (S18e). */
    export: 'Export…',
    pane: 'View',
    outline: 'Outline',
    preview: 'Preview',
  },
  /**
   * The live preview beside Contents (PLAN's S18e), the app's `CollectionPreviewView`: the HTML
   * export's page, the first 20 documents until Render All, with the app's bars and caption, a smart
   * collection's results counted as the app counts them (S18f). The frame's name and the missing
   * volumes' note are the web's own, as a server downloads no volume.
   */
  collectionPreview: {
    loading: 'Building preview…',
    unavailable: 'Preview Unavailable',
    /** The kit's `CollectionScreenCopy.previewCapNotice` (Copy-6m), held by a parity test: the browser shows it by its
     * Render All, over a count a smart collection's search answers. */
    capNotice: (shown: number, total: number) =>
      `Showing the first ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} documents`,
    renderAll: 'Render All',
    /** What the preview says once Render All has taken its bar away, the web's own. */
    renderingAll: (count: number) => `Showing all ${count.toLocaleString('en-US')} documents`,
    fidelityNote: 'Preview of the HTML export — PDF and Word pagination will differ',
    frameTitle: 'Preview of the collection’s HTML export',
    missingVolumesNote: 'This server’s folder of volumes does not hold them, so their documents show as citations.',
  },
  /**
   * The export sheet (PLAN's S18e), the app's `ExportSheetView`: the composition's sentence, the format
   * grid, the quotation check and Export {Format}, in the app's words, and from S18f `.fruscollection`
   * with its notes switch and hint, and from S25a PDF, while the server's PDF service answers. Its Send
   * to Zotero Library waits for phase 3's secrets; the word cloud's note and the saved file's line are
   * the web's own.
   */
  collectionExport: {
    title: 'Export collection',
    close: 'Close',
    exportFormat: (format: string) => `Export ${format}`,
    exporting: 'Exporting…',
    complete: 'Export Complete',
    formats: 'Format',
    grid: {
      pdf: { label: 'PDF', caption: 'Formatted reader' },
      html: { label: 'HTML', caption: 'Web page' },
      docx: { label: 'Word', caption: 'Editable .docx' },
      bibtex: { label: 'BibTeX', caption: 'Reference manager' },
      zoteroJSON: { label: 'RIS', caption: 'Zotero / EndNote' },
      fruscollection: { label: '.fruscollection', caption: 'Editable copy for a colleague' },
    } as Record<string, { label: string; caption: string }>,
    /** `nativeShareOptions`: the notes' switch, off unless turned on, and what the file carries. */
    includeNotes: 'Include my research notes',
    nativeHint:
      'Shares an editable copy of this collection: its documents, settings, sections, prose and headnotes, each headnote named by who wrote it. Recipients open it in FRUS Explorer and download any volumes they don’t have. Your research notes stay private unless you include them above.',
    /**
     * `paperOptions` (L48), under the PDF's and Word's cards: `CollectionPaperSizeMemory`'s control and its choices, each
     * with the kit's dimensions, and the line under it, in the app's words, but kept in this browser where the app's are
     * kept on its device.
     */
    paperSize: 'Paper size',
    paperNotChosen: 'Not chosen',
    papers: {
      letter: { name: 'Letter', dimensions: '8.5 × 11 in' },
      a4: { name: 'A4', dimensions: '210 × 297 mm' },
    },
    paperCaptionNotChosenWord:
      'Until you choose, the Word file names no paper size, so Word or Pages uses its own. Your choice is kept in this browser, for every collection.',
    paperCaptionNotChosenPdf: 'Until you choose, the PDF prints on Letter. Your choice is kept in this browser, for every collection.',
    paperCaptionChosen: 'Kept in this browser, for every collection’s PDF and Word file.',
    /** The web's own, where the app draws a spinner: what stands in the sentence's place until the server has counted. */
    counting: 'Counting what this export prints…',
    noWordCloud: 'An export from this server draws no word cloud: the app draws it with a renderer of its own.',
  },
  /**
   * Collection settings, the iPad editor's ⚙ sheet: the name and note, the title page and
   * introduction, the presets, the three composition groups and, from S18f, the Smart Collection rows
   * with Link to Saved Search…, in the app's words. The summary prompt's hint is the web's own, as the
   * server writes no summary, and so is the line under a Summary only it does not offer, which ends in
   * the app's reason.
   */
  collectionSettings: {
    title: 'Collection settings',
    done: 'Done',
    nameHeader: 'Name',
    namePlaceholder: 'Collection Name',
    nameLabel: 'Collection name',
    noteHeader: 'Note',
    notePlaceholder: 'Optional note about this collection…',
    noteLabel: 'Collection note',
    addNote: 'Add a note',
    addNoteLabel: 'Add a collection note',
    frontMatterHeader: 'Title Page & Introduction',
    frontMatterFooter:
      'Rendered on the exported title page; the introduction opens the body, after the table of contents and before the first document. Leave blank to keep the plain document layout.',
    subtitlePlaceholder: 'Subtitle (title page)',
    subtitleLabel: 'Collection subtitle',
    authorPlaceholder: 'Author',
    authorLabel: 'Author line',
    introduction: 'Introduction',
    colophon: 'Include colophon',
    projectProvenance: 'Stamp active project on export',
    methodAppendix: 'Append the query log',
    methodAppendixDetail: 'Every search you ran under the active project, with its scope and result count.',
    // Step 1, Documents (L44, FRUS-Explorer#2058): its row under Template, its six templates, the line a choice writes
    // with its Undo, and the settings a template sets, with See also, which none sets. Step 2's words follow step 1's.
    stepsHeader: 'Template',
    stepsFooter: 'Choose how each document is presented, then what is added around the documents. Each step can be opened by itself.',
    /** `collection.settings.step %lld %@`: a step's row, its number and its name. */
    step: (number: number, title: string) => `${number} · ${title}`,
    /** `collection.settings.step.accessibility %lld %@`: the row's name, read. */
    stepName: (number: number, title: string) => `Step ${number}, ${title}`,
    documents: 'Documents',
    apparatus: 'Apparatus',
    /** `collection.settings.offer.hint %@`: the one tap under step 2's row, which adds a template's suggested blocks. */
    offerHint: (template: string) => `Suggested for ${template}. Adds and removes nothing else.`,
    templatesHeader: 'Templates',
    templatesFooter:
      'A template sets the seven settings below and nothing else: not the apparatus, nor what a section or a document sets for itself.',
    presetActive: 'Active',
    templateHint: 'Sets the seven settings below. Undo stays offered while this screen is open.',
    undo: 'Undo',
    /**
     * The six templates, the kit's since L44: each one's name, its line of what each document prints, and what it needs
     * to print as its name says (`CollectionPreset.needs`), where it needs anything.
     */
    presets: {
      fullTextAsPrinted: { name: 'Full text as printed', subtitle: 'Full text · footnotes · source notes' },
      fullTextWithAnnotations: {
        name: 'Full text with your annotations',
        subtitle: 'Full text · source notes · notes · highlights · headnotes',
        needs: 'A headnote prints only where the document has one.',
      },
      summaries: {
        name: 'Summaries',
        subtitle: 'A summary of each · notes',
        needs: 'Needs a summary prompt, and Apple Intelligence for a document with no summary yet.',
      },
      citationsWithNotes: { name: 'Citations with your notes', subtitle: 'The citation alone · notes' },
      citationsWithSourceNotes: { name: 'Citations with source notes', subtitle: 'The citation alone · source notes' },
      fullTextWithEverything: {
        name: 'Full text with everything',
        subtitle: 'Full text · every option',
        needs: 'A headnote prints only where the document has one.',
      },
    },
    /**
     * Your Templates (L47, FRUS-Explorer#2092): the templates the user saved, Save as Template… with its hint, the name
     * field's words, and a saved card's menu. The footer says this server where the app says each of the user's devices.
     */
    savedTemplatesHeader: 'Your Templates',
    savedTemplatesFooter:
      'Save the seven settings below as a named template so you can reuse them for other collections. Templates you save are listed here for every collection on this server. Renaming or deleting templates doesn’t affect collections that use them.',
    saveTemplate: 'Save as Template…',
    saveTemplateHint: 'Keeps the seven settings below as a template you name.',
    templateNameNew: 'Name for the new template',
    /** `collection.savedTemplate.name.rename %@`: the field's name while a saved template is renamed. */
    templateNameRename: (name: string) => `New name for ${name}`,
    templateNamePrompt: 'Template name',
    templateNameCancel: 'Cancel',
    templateNameSave: 'Save Template',
    templateNameRenameButton: 'Rename',
    templateRename: 'Rename…',
    templateDelete: 'Delete Template',
    documentContent: 'Document content',
    opening: 'Opening',
    /** `CollectionDocumentSettings.openingName(_:)`, the two openings as the picker shows them. */
    openings: { volumeHeading: 'The volume’s heading leads', citation: 'The citation leads' },
    bodyDepth: 'Body depth',
    bodyDepths: {
      full: 'Full document',
      summaryOnly: 'Summary only',
      index: 'Index / outline',
      selectedPassages: 'Selected passages',
    } as Record<string, string>,
    summaryPrompt: 'Summary prompt',
    summaryPromptNone: 'Select…',
    /** `CollectionOwnSettings.promptNotFound` (L174): a prompt chosen here, or on a section or document, that this server lacks. */
    promptNotFound: 'Prompt not found',
    summaryPromptHint: 'Summary only shows the summary stored for each document under this prompt: this server writes none.',
    /** `composition.summaryPrompt.hint`, the app's reason a summary must be had, which the web says where Summary only is not offered. */
    summaryOnlyReason: 'Summaries are generated on demand for documents that don’t already have one for this prompt. Requires Apple Intelligence.',
    summaryOnlyUnavailable: 'Summary only is not offered: none of this collection’s documents has a summary stored.',
    smartHeader: 'Smart Collection',
    smartLink: 'Link to Saved Search…',
    smartUnlink: 'Unlink',
    smartMissing: 'Saved search not found',
    smartMissingExplanation:
      'The linked saved search could not be found. It may have been deleted. Unlink it to add to this collection by hand.',
    /** A saved search that filters by a tag deleted since, which no document can carry (L174). */
    smartDeletedTag:
      'This saved search filters by a tag that has been deleted, here or on another device, so this collection has no documents. Unlink it, then link another saved search or add documents by hand.',
    smartExplanation: 'Documents are resolved from this saved search at export time. Static entries are ignored.',
    smartNoSearches: 'Save a search from the Search tab to enable smart collections.',
    smartPickerTitle: 'Link to Saved Search',
    smartPickerCancel: 'Cancel',
    footnotes: 'Footnotes',
    sourceNote: 'Archival source note',
    seeAlso: 'See also',
    seeAlsoSubtitle: 'Under each document, the documents it cites that are also part of this collection.',
    annotations: 'Your annotations',
    notes: 'Research notes',
    highlights: 'Highlights in body',
    headnotes: 'Headnotes',
    /** `CollectionSetting.onOff(_:)`: a switch's value, as a section's or a document's own choice names it (L44). */
    on: 'On',
    off: 'Off',
    /**
     * Under a setting some sections or documents set for themselves (L44): the count, the server's in the app's words,
     * read with what it opens; the list's Choose All and Choose None, and Clear, which returns the ones chosen to following.
     */
    ownCountHint: (setting: string) => `Lists the sections and documents that set ${setting} for themselves.`,
    /** The count as a screen reader hears it, since two settings' can say the same (S37b, the owner's choice). */
    ownCountA11y: (count: string, setting: string) => `${count}: ${setting}`,
    ownChooseAll: 'Choose All',
    ownChooseNone: 'Choose None',
    ownClear: 'Clear',
    ownClearHint: 'The chosen sections and documents follow the collection again.',
    documentsNext: 'Next: Apparatus',
    // Step 2, Apparatus (L44): the three shortcuts with the line a shortcut writes, the contents list and the word cloud,
    // a tick for each block, with what the Note on the Text would say (L58) and each block's line of coverage (L50),
    // and the three switches no shortcut sets, the title page's words above.
    shortcutsHeader: 'Shortcuts',
    suggestedMenu: 'Suggested for…',
    shortcutAll: 'All',
    shortcutNone: 'None',
    shortcutsFooter:
      'A shortcut sets the contents list, the word cloud and the blocks below, adding and removing. It leaves the three switches at the end as they are.',
    contentsHeader: 'Contents and overview',
    blocksHeader: 'Blocks',
    blocksFooter:
      'A ticked block has its row in the outline, a Chronology first and the others at the end. Unticking removes the row; the outline’s Apparatus menu still adds one.',
    noteOnTheTextLine:
      'This collection’s export adds your own changes to what FRUS volumes printed: it adds your titles or headnotes, or leaves something out. A Note on the Text would say so.',
    exportHeader: 'On export',
    // Citation style and Wording (L43, in the place L44 gives them), the style's names Settings ▸ Reading's.
    citationsHeader: 'Citations & wording',
    citationStyle: 'Citation style',
    wording: 'Wording',
    wordingSubtitle: 'Your own words for the labels an export prints. A word left empty prints the app’s default.',
    /** `composition.wording.field.accessibility %@`: a label's field, named by the app's word. */
    wordingField: (word: string) => `${word}, printed as`,
    // The page (L48, `CollectionPageRows`), under Citations & wording: Between documents, with the kit's names and the
    // line under it for each choice, and Page numbers in Word; the footer's paper is kept in this browser, where the app
    // keeps it on the device.
    pageHeader: 'Page',
    documentBreak: 'Between documents',
    documentBreaks: { formatDefault: 'Each format’s own', newPage: 'A new page for each', runOn: 'Run on' },
    documentBreakSentences: {
      formatDefault:
        'A PDF starts each document on a new page, a printed web page starts a new page after each document, and a Word file runs on.',
      newPage: 'Each document starts on a new page, in a PDF, a printed web page and a Word file.',
      runOn: 'Each document follows the one before it on the page, in a PDF, a printed web page and a Word file.',
    },
    pageNumbersInWord: 'Page numbers in Word',
    pageNumbersInWordSubtitle: 'At the foot of each page of the Word file. A PDF numbers its pages whatever this says.',
    pageFooter: 'Paper size, Letter or A4, is chosen when you export a PDF or a Word file, and kept in this browser for every collection.',
    wordCloud: 'Word-cloud overview',
    tocStyle: 'Contents list',
    tocStyles: { citation: 'Citation', headerAndDateline: 'Header & Dateline' } as Record<string, string>,
    introductionLoading: 'Loading the editor…',
    introductionKept: 'The introduction keeps formatting the web cannot show. Editing it here keeps its text and drops that formatting.',
    introductionUnreadable:
      'The introduction could not be shown with its formatting, so it is open as plain text. Its formatting is kept until its text is changed here.',
  },
  /**
   * The entry inspector, Document Details and Section Details, in the app's words: its identity, title override and
   * date line, the reader's annotations with what the entry includes, New Note… and Insert as Excerpt, the export
   * overrides and section defaults, whose choices' first items the server words as the kit does ("Follow the section:
   * On"), the headnote card with its writer's chip, Edit and Write Your Own (S18f, S33c), the excerpts here and the
   * provenance. The choices are named by the kit's settings, `collectionSettings`' words. The line under a Summary only
   * the web does not offer is its own, ending in the app's reason.
   */
  collectionInspector: {
    sectionTitle: 'Section Details',
    documentTitle: 'Document Details',
    done: 'Done',
    loading: 'Loading document details…',
    document: 'Document',
    volume: 'Volume',
    titleOverride: 'Title override',
    titleOverrideCaption: 'Overrides the document title in the table of contents and the export heading. Leave blank to use the derived title.',
    /** The author's date line (L43), under the title, offered once the document has one; and its two captions. */
    dateLine: 'Date line',
    dateLinePlaceholder: 'Date line, such as Moscow, 22 February 1946',
    dateLineCaption: 'Prints under your title, above the words As published: and the volume’s own heading and dateline.',
    dateLineWithoutTitle:
      'Not printed: a date line that you set prints only under a title of yours. Give the document a title to print it.',
    section: 'Section',
    yourAnnotations: 'Your Annotations',
    noNotes: 'No research notes',
    /** `collection.inspector.note.include %@`: a note's checkbox, named by its opening words (#2006). */
    noteInclude: (opening: string) => `Include the note “${opening}”`,
    noteCaption: 'Selected notes are included when research notes apply to this document. Unselecting every note turns notes off for it.',
    highlightCount: (count: number) => (count === 1 ? '1 highlight' : `${count.toLocaleString('en-US')} highlights`),
    /** `collection.inspector.highlight.include %@`: a highlight's checkbox, named by its passage's opening words. */
    highlightInclude: (opening: string) => `Include the passage “${opening}”`,
    /** `collection.inspector.highlight.includeColour %@`: one with no passage stored, named by its colour. */
    highlightIncludeColour: (colour: string) => `Include the ${colour} highlight`,
    inserted: 'Inserted',
    insertExcerpt: 'Insert as Excerpt',
    noText: 'No stored passage text — open the document and re-create this highlight to excerpt it.',
    highlightCaption: 'Selected passages are included when highlights apply to this document. Unselecting every passage turns highlights off for it.',
    /**
     * At Selected passages (L46): the caption under the highlights, the passages a collection file brought with the lines
     * under them while they print and once they are kept, and the mark on each passage the export leaves out (L113).
     */
    passagesCaption:
      'At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the document’s heading only. Highlights in body says whether the passages print in their colors.',
    /** The same where the document keeps a collection file’s passages, which print then (FRUS-Explorer#2217). */
    passagesCaptionFileKept:
      'At Selected passages, the selected passages are this document’s text, and the rest of it is left out. Unselecting every one prints the passages from the collection file instead. Highlights in body says whether the passages print in their colors.',
    fromFile: 'From the collection file',
    fromFilePrints: 'These passages came with the collection file, and print until you select passages of your own above.',
    fromFileKept: 'These passages came with the collection file. They are kept, and print again if no passage of yours is selected.',
    leftOut: 'Left out',
    summaryFromPrompt: (name: string) => `AI summary — ${name}`,
    summary: 'AI summary',
    relatedCaption: 'Adds a \u{201C}See also\u{201D} line listing cross-referenced documents that are also in this collection.',
    overrides: 'Export Overrides',
    overridesCaption:
      '“Follow” uses the setting of the section this document is in, or the collection’s if no section sets one. Any other choice applies to this document only, and later changes to the section or collection won’t change it.',
    sectionDefaults: 'Section Defaults',
    sectionDefaultsCaption: 'Documents in this section adopt these settings as their defaults. You can override them for each document.',
    excerpts: 'Excerpts in This Collection',
    excerptsCaption: 'Reorder or delete excerpts in the collection list. Insert new ones from the highlight rows above.',
    headnote: 'Headnote',
    /**
     * The headnote card: its title, its chip of who wrote it (L69), whose person's name is the chip's words, its words with
     * none, Edit, Write Your Own (L83) with the line its editor shows over Apple Intelligence's text, Cancel and Save.
     */
    headnoteKeyTakeaway: 'Key takeaway · headnote',
    headnoteChip: {
      ai: 'AI draft',
      aiEditedBy: (name: string) => `AI · edited by ${name}`,
      aiEdited: 'AI · edited',
      user: 'Yours',
      unnamed: 'Writer not named',
    },
    headnoteEmpty: 'No headnote yet. Edit to write a key takeaway, or generate a document summary to seed one.',
    headnoteEdit: 'Edit',
    headnoteWriteYourOwn: 'Write Your Own',
    headnoteEditsDraft: 'Saved as an edit of Apple Intelligence’s draft. To write your own instead, cancel and choose Write Your Own.',
    headnoteCancel: 'Cancel',
    headnoteSave: 'Save',
    /** The card's editor's name, the web's own. */
    headnoteText: 'Headnote text',
    /** New Note…, and `InlineNoteCreateSheet`'s title and Save. */
    newNote: 'New Note…',
    newNoteTitle: 'New Research Note',
    newNoteCancel: 'Cancel',
    newNoteSave: 'Save Note',
    /** The note's field's name, the web's own. */
    newNoteText: 'Note text',
    summaryOnlyUnavailable: 'Summary only is not offered: this document has no summary stored.',
    provenance: 'Provenance',
    noSource: 'No archival source note indexed',
    tags: 'Tags',
  },
  /**
   * Same Settings for Others (L47, FRUS-Explorer#2092, PLAN's S33f), in the app's words: what a document gives, to whom,
   * the Give button with its count, and the sheet's Done. The settings' names and values are the kit's, the server's.
   */
  collectionSameSettings: {
    title: 'Same Settings for Others',
    /** `collection.sameSettings.source.header %@`: the section of the eight, named by the document's row name. */
    sourceHeader: (name: string) => `The settings of ${name}`,
    sourceFooter:
      'Gives the eight settings above, as they are here. A setting on “Follow” stays “Follow,” so a document elsewhere in the collection may get a different value. Titles, date lines, selected notes and highlights, and headnote text are never changed.',
    targetsHeader: 'Give them to',
    none: 'This collection has no other document to give these settings to.',
    chooseAll: 'Choose All',
    chooseNone: 'Choose None',
    giveNone: 'Give These Settings',
    /** `collection.sameSettings.give.one` and `.many`, through `CountCopy.phrase`, the count grouped. */
    give: (count: number) =>
      count === 1 ? 'Give 1 Document These Settings' : `Give ${count.toLocaleString('en-US')} Documents These Settings`,
    gone: 'This document is no longer in the collection.',
    undo: 'Undo',
    done: 'Done',
    /** What the sheet says while it reads the document's settings, the web's own. */
    loading: 'Loading the document’s settings…',
  },
  /** Add Highlighted Passages, in the app's words. */
  addHighlights: {
    title: 'Add Highlighted Passages',
    emptyTitle: 'No Highlighted Passages',
    emptyDetail: 'Highlight passages in this collection’s documents to insert them here as excerpts.',
    insert: (count: number) => `Insert ${count} Excerpt${count === 1 ? '' : 's'}`,
    cancel: 'Cancel',
    loading: 'Loading the highlights…',
  },
  /**
   * Add Documents, in the app's words for its four tabs, Citations and Tags since PLAN's S25d. The Citations
   * tab's hint names the server's index where the app's names the device's, and its line while it resolves is
   * the web's own, where the app shows a spinner; so is the line on a tag's document whose volume the catalogue
   * does not list, which the app's sheet adds.
   */
  addDocuments: {
    title: 'Add Documents',
    cancel: 'Cancel',
    tabs: 'Find documents',
    search: 'Search',
    browse: 'Browse',
    citations: 'Citations',
    tags: 'Tags',
    /** The kit's `CollectionScreenCopy.addButton` (Copy-6m). */
    add: (count: number) =>
      count === 0 ? 'Add Documents' : `Add ${count.toLocaleString('en-US')} ${count === 1 ? 'Document' : 'Documents'}`,
    searchPlaceholder: 'Search indexed documents',
    searchHint: 'Search the full text of the volumes this server has indexed.',
    noResults: 'No results.',
    editorialNote: 'Editorial note',
    filter: 'Filter volumes by title or ID',
    back: 'Volumes',
    selectAll: 'Select All',
    deselectAll: 'Deselect All',
    inCollection: 'In collection',
    loading: 'Loading…',
    notIndexed: 'This server has not indexed this volume, so its documents cannot be listed here.',
    citationsPlaceholder: 'Paste citations or history.state.gov links, one per line…',
    resolve: 'Resolve',
    citationsHint:
      'Each line is resolved against the FRUS manifest and this server’s index — footnotes, bibliography entries, and document links all work.',
    citationsEmpty: 'Nothing to resolve — paste at least one line.',
    noMatch: (reason: string) => `No match — ${reason}`,
    resolving: 'Resolving…',
    tagsNone: 'No user tags yet. Tag documents or research notes to gather them here.',
    tagsBack: 'Tags',
    tagsEmpty: 'No documents carry this tag.',
    notCatalogued: 'The published catalogue does not list this volume, so this server cannot add the document to a collection.',
  },

  // ─── Tools ────────────────────────────────────────────────────────────────
  /**
   * The Word Cloud (S24i), in the app's words: its title, Scope, the menu's groups, Show, Size words by, the sentiment
   * legend, the word's menu, Distinctive's title and the error's and loading's lines. The lenses, measures, chip, count
   * line, states and caveats are the app's or the kit's, from the server. The web's own: the list's columns and title, the
   * canvas's name, what the settings took out, and a count's job.
   */
  wordCloud: {
    title: 'Word Cloud',
    /** The reader's rail's tile, the app's, and its help, the web's own: since S29e the cloud is the document's own. */
    tile: 'Word Cloud',
    tileHelp: 'Show the word cloud of this document’s own text',
    scope: 'Scope',
    subseries: 'Subseries',
    volume: 'Volume',
    /**
     * The scope menu's other lists (S29e), the app's: the reader's own records, By Subject, whose subjects are under its
     * section's title, Subjects — experimental, and Date Range.
     */
    collection: 'Collection',
    tag: 'Tag',
    savedSearch: 'Saved Search',
    /**
     * A working corpus as the cloud's scope (S34a, L65), the app's words: the group, and each corpus with how much of it
     * is indexed, or that none is, when it cannot be chosen.
     */
    workingCorpus: 'Working Corpus',
    workingCorpusItem: (name: string, indexed: number, total: number) =>
      `${name} (${indexed.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} indexed)`,
    workingCorpusNone: (name: string) => `${name} — none indexed yet`,
    customScopes: 'My Volume Scopes',
    bySubject: 'By Subject',
    subjectExperimental: 'Subjects — experimental',
    dateRange: 'Date Range',
    rangeStart: 'Range start',
    rangeEnd: 'Range end',
    /** The web's own: Date Range's two days are applied by Show, as Chronology applies its range. */
    applyRange: 'Show',
    untitled: 'Untitled',
    document: (documentId: string) => `Document ${documentId}`,
    viewInChronology: 'View in Chronology',
    show: 'Show',
    /** The app's info sheet's Lenses, but for what picks the words out: the server's tagger, where the app's is its device's. */
    lensHelp:
      'Each lens narrows the cloud to one kind of word. People, Places, and Organizations show names; Topics, Actions, and Descriptors show nouns, verbs, and adjectives. This server’s tagger picks those out, and it gets some wrong. Concepts and Sentiment show only the words on the app’s own lists.',
    sizeBy: 'Size words by',
    /**
     * From the app's info sheet's Frequency vs. Distinctive: what sizes the words under each measure, and what Distinctive
     * counts, which is why its count line can name fewer documents than Frequency's.
     */
    measureHelp:
      'Frequency sizes each word by how often it appears here. Distinctive compares this scope with bundled reference data for the whole series. It sizes each word by how strong the evidence is that the word is used more here than across the series. Distinctive counts the documents alone, as the reference data does. It leaves out each volume’s front matter and the editors’ notes that open its chapters.',
    positive: 'Positive',
    negative: 'Negative',
    neither: 'Neither',
    boilerplate: 'Hide common diplomatic words',
    showHidden: (count: number) => `Show ${count.toLocaleString('en-US')} hidden ${count === 1 ? 'word' : 'words'}`,
    settingsLink: 'Word Cloud Settings',
    analyze: 'Analyze in Corpus Analytics',
    searchTerm: 'Search for this term',
    hideSession: 'Hide in this word cloud',
    hideLens: 'Hide this word in this lens',
    hideGlobal: 'Hide this word in all word clouds',
    tapHint: 'Charts this term in Corpus Analytics',
    hiddenAnnouncement: (term: string) => `${term} hidden from this word cloud`,
    hiddenInLens: (term: string) => `${term} hidden in this lens`,
    hiddenEverywhere: (term: string) => `${term} hidden in all word clouds`,
    keynessTitle: 'No Distinctive Ranking',
    /**
     * Distinctive's list (S29f), the app's keyness list: each word's multiple and its two counts, composed as the app's row,
     * the counts grouped as the app's are, its G² to one place and the app's reading of it aloud.
     * The list's name, its columns, which call G² the score as the app's reading does, and the cloud's label are the web's own.
     */
    keynessListTitle: 'Terms by distinctiveness',
    keyness: 'Score',
    foldPhrase: (multiple: string) => `${multiple}× more often here`,
    keynessCounts: (here: number, seriesWide: number) => `${here.toLocaleString('en-US')} here · ${seriesWide.toLocaleString('en-US')} series-wide`,
    keynessCountsUnpriced: (here: number, cutoff: number) =>
      `${here.toLocaleString('en-US')} here · fewer than ${cutoff.toLocaleString('en-US')} series-wide (unpriced)`,
    keynessValue: (logLikelihood: number) =>
      logLikelihood.toLocaleString('en-US', { minimumFractionDigits: 1, maximumFractionDigits: 1, roundingMode: 'halfEven' }),
    keynessA11y: (value: string, fold: string, counts: string) => `score ${value}; ${fold}; ${counts}`,
    keynessCanvasLabel: (drawn: number, total: number) =>
      `Word cloud of ${drawn.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} terms, each sized by how distinctive it is of this scope. The list below names every term with its score.`,
    backToDocument: 'Back to the document',
    /** A count that outlasts a request (S29e), the web's own: its job, followed until it ends. */
    jobWaiting: 'Waiting for the server’s other jobs to finish.',
    jobProgress: (fraction: number) => `${Math.round(fraction * 100)}% counted`,
    jobProgressLabel: 'Counting this scope’s words',
    jobCancelled: 'The count was stopped before it finished.',
    countAgain: 'Count Again',
    errorTitle: 'Couldn’t Build Word Cloud',
    loading: 'Building word cloud…',
    countLine: (count: number) => `${count.toLocaleString('en-US')} ${count === 1 ? 'term' : 'terms'}`,
    /** A count's line, the app's "12 terms from 4,591 documents" (S29e). */
    countFrom: (count: number, documents: number) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'term' : 'terms'} from ${documents.toLocaleString('en-US')} ${documents === 1 ? 'document' : 'documents'}`,
    removed: (removed: number, listed: number) =>
      `Your settings took ${removed === 1 ? 'one word' : `${removed} words`} out of this list of ${listed}.`,
    canvasLabel: (drawn: number, total: number) =>
      `Word cloud of ${drawn.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} terms, each sized by its count. The list below names every term with its count.`,
    wordTitle: (term: string, count: number) => `${term}: ${count.toLocaleString('en-US')}`,
    listTitle: 'Terms by count',
    rank: 'Rank',
    term: 'Term',
    polarity: 'Polarity',
    count: 'Count',
    actions: 'Actions',
    more: 'More',
    moreFor: (term: string) => `More for ${term}`,
  },
  /**
   * Archival Analytics (S24h), in the app's words: its title, Mode, the filter row's captions, the network's controls,
   * dock actions and picker, the flows' controls, the full list's two titles, and the loading and empty states. The
   * rankings, sentences, captions, cards, caveats and tables are the kit's or the views', from the server. The charts'
   * descriptions, the canvas's name and help, a picker's count and the full list's region are the web's own.
   */
  archivalAnalytics: {
    title: 'Archival Analytics',
    mode: 'Mode',
    modeHelp:
      'Choose what to see: collections ranked by era, the network of collections that the same volumes cite, references between collections, or where your own volumes’ documents come from.',
    collections: 'Collections',
    network: 'Network',
    flows: 'Flows',
    yourLibrary: 'Your Library',
    era: 'Era',
    show: 'Show',
    countBy: 'Count by',
    administration: 'Administration',
    custodians: {
      stateDepartment: 'Department of State',
      lotFile: 'State lot files',
      presidentialLibrary: 'Presidential libraries',
      otherInstitution: 'Other institutions',
    },
    loadingCollections: 'Loading collections…',
    loadingLibrary: 'Counting your indexed source notes…',
    unavailableTitle: 'Data Unavailable',
    allCollections: 'All Collections',
    allClasses: 'All Classes',
    allUnitsList: (title: string, header: string) => `${title}: ${header}`,
    done: 'Done',
    focus: 'Focus',
    focusNone: 'Choose…',
    measure: 'Link strength',
    umbrella: 'Central Files',
    group: 'Group',
    back: 'Back',
    threshold: 'Show links above',
    thresholdA11y: 'Minimum link strength, as a share of the strongest link',
    resetView: 'Reset View',
    sectorHint: 'Select to inspect this custodian’s partners as a group',
    recentre: 'Explore This Collection',
    neighbors: 'Show Archival Neighbors',
    openCollection: 'Open Collection',
    classNeighbors: 'Show Documents in This Class',
    cancel: 'Cancel',
    pickerTitle: 'Focus Collection',
    pickerPrompt: 'Set focus collection…',
    candidateCount: (count: number) => (count === 1 ? '1 collection' : `${count.toLocaleString('en-US')} collections`),
    canvas: (focus: string) => `Collections cited in the same volumes as ${focus}`,
    canvasHelp:
      'Use the arrow keys to move between the collections, Home and End to reach the first and the last, Enter or Space to show the one reached, and Escape to close it.',
    layer: 'References',
    direction: 'Direction',
    chartDescription: (heading: string) => `${heading}. The table beside the chart lists its numbers.`,
  },
  /**
   * About the Series (S24h), in the app's words: its title, the scope bar's menu and reset, and the category filter's
   * Other. The pages' titles, the dashboards' intros, charts, captions, cards and caveats are the kit's or the
   * dashboards', from the server. The pages' navigation and the charts' descriptions are the web's own.
   */
  aboutSeries: {
    title: 'About the Series',
    pages: 'About the Series pages',
    scopeA11y: 'Analysis scope',
    wholeSeries: 'Whole series',
    resetA11y: 'Reset scope to the whole series',
    /** The menu's folded lists (S38f), as the app's bar has them: By Subseries by decade, and By Subject by category under its section's title. */
    bySubseries: 'By Subseries',
    customScopes: 'My Volume Scopes',
    customScope: (name: string, count: number) => `${name} (${count.toLocaleString('en-US')} ${count === 1 ? 'volume' : 'volumes'})`,
    customScopeNone: (name: string) => `${name} — no volumes in this series`,
    bySubject: 'By Subject',
    subjectsNote: 'Subjects — experimental',
    hideOther: 'Hide Other Sources',
    showOther: 'Show Other Sources',
    chartDescription: (heading: string) => `${heading}. The table beside the chart lists its numbers.`,
  },
  /**
   * Semantic Analytics (S28b, S28c), in the app's words: its title, the Mac's Zoom In, Zoom Out and Fit the Map, the map's
   * loading and its refusals, the regions' table and its columns, and the summary the app's list of the regions opens
   * with; since S28c the lens picker's Color by, the administration menu's item with no mapped volume, the map's caveat,
   * a region's card and a point's (their titles, Dismiss, what a region is, the era caveat, Between regions, Open Document
   * and that a volume is not here, a server's), the notice for a page with no point on the map, and the rail's On the
   * Map. The lenses' names, keys and captions, the scope's sentence, a card's headline and era rows are the kit's, from
   * the server. The map's name, its controls' group, the keyboard's help, the zoom's status, the region's documents and
   * the sentences for a browser without WebGL2 or whose WebGL2 fails are the web's own.
   */
  /**
   * What a screen reader is told when something changes away from the focus, and no words on the page say it (PLAN's S36c;
   * shell/announce.ts): the web's own, in the manner of the app's `AccessibilityNotification.Announcement`.
   */
  said: {
    /** A filter's or a search's answer, in the form of the app's "%lld matches found". */
    matches: (count: number) =>
      count === 0 ? 'No matches found.' : `${count.toLocaleString('en-US')} ${count === 1 ? 'match' : 'matches'} found.`,
    /** Once on a page, as a selection first brings the bar, which takes no focus. */
    selectionBar: 'Press Alt+F10 to go to the bar over the selection.',
    highlighted: (color: string) => `Highlighted in ${color.toLowerCase()}.`,
    highlightRemoved: 'The highlight was removed.',
    tagRemoved: (name: string) => `Removed the tag ${name}.`,
    summaryInserted: 'The summary is at the end of the note.',
    deleted: (name: string) => `Deleted ${name}.`,
    merged: (name: string, into: string) => `Merged ${name} into ${into}.`,
    removed: (name: string) => `Removed ${name}.`,
    dismissed: (name: string) => `Dismissed ${name}.`,
    saved: (name: string) => `Saved ${name}.`,
    renamed: (name: string) => `Renamed to ${name}.`,
    added: (name: string) => `Added ${name}.`,
    duplicated: (name: string) => `Duplicated as ${name}.`,
    /** A row moved in its list, whose button keeps the focus. */
    movedTo: (place: number, count: number) => `Moved to ${place.toLocaleString('en-US')} of ${count.toLocaleString('en-US')}.`,
    inDateOrder: 'The documents are in date order.',
    sectionsInDateOrder: 'The documents are in date order within each section.',
    /** A section heading indented or outdented, its level counted from 1. */
    atLevel: (level: number) => `The section is at level ${level}.`,
    passagesAdded: (count: number) => `Added ${count.toLocaleString('en-US')} ${count === 1 ? 'passage' : 'passages'}.`,
    entriesRemoved: (count: number) => `Removed ${count.toLocaleString('en-US')} ${count === 1 ? 'entry' : 'entries'}.`,
    noteListed: 'The new note is in the list.',
    previewUpdated: 'The preview is updated.',
    reseeded: 'The plan is seeded from the project again.',
    /** A page's charts, list or graph, read again after a choice above them, where the page has no line that says more. */
    chartsUpdated: 'The charts are updated.',
    listUpdated: 'The list is updated.',
    graphUpdated: 'The graph is updated.',
    /** A map's or a graph's card, opened from its list box, which keeps the focus. */
    cardOpen: (name: string) => `${name}. Its card is open after the map.`,
    /** A year typed that the series does not hold, set to the nearest it does. */
    yearsKept: (from: number, to: number) => `The years are set to ${from} and ${to}.`,
    counted: 'The counts are in the term detail.',
    /** Before a visit's documents are offered, while they are read, which the button waits for. */
    readingDocuments: 'Reading the documents…',
    /** And after it, where none of them is in the index, and no plan is offered. */
    noDocuments: 'There are no documents to add.',
  },
  // The web's own (S36c): the buttons that move a figure's view, whatever the figure (shell/ViewButtons.tsx).
  figureView: {
    view: 'View',
    in: 'Zoom In',
    out: 'Zoom Out',
    left: 'Move Left',
    right: 'Move Right',
    up: 'Move Up',
    down: 'Move Down',
  },
  // The web's own (S38f): the scope menus' search field and its line when nothing matches (shell/ScopePicker.tsx), in the
  // collection picker's form.
  scopePicker: {
    search: 'Search scopes…',
    noMatches: (text: string) => `No scopes match “${text}”.`,
  },
  semanticAnalytics: {
    // Since S34d the page of the series' three maps, as the app's window is since its L93 (FRUS-Explorer#2152).
    title: 'Series Maps',
    loading: 'Loading the map…',
    unavailableTitle: 'Map Unavailable',
    // The server's sentence for a map's data it couldn't read (ServerWords.swift), for points that don't match their index.
    unreadable: 'This server couldn’t read its data for this map. Ask the person who runs it to restart or update it.',
    noWebGL2: 'This browser can’t draw the map, which needs WebGL2. Its regions are in the table.',
    failed: 'This browser couldn’t draw the map. Its regions are in the table.',
    zoomIn: 'Zoom In',
    zoomOut: 'Zoom Out',
    zoomFit: 'Fit the Map',
    controls: 'Map view',
    map: 'Semantic map',
    // The web's own (S36c): shown while Lasso is on, the way to gather without a drag.
    lassoCorners: 'To gather without dragging, click each corner of a shape in turn, then its first corner again.',
    mapHelp:
      'With the map focused, Up and Down move between its regions, largest first, and Enter opens a region’s card, with its documents. Shift with an arrow key moves across the map, + and − zoom in and out, and 0 fits the whole map. With a pointer, click a region’s name or a point, drag to move the map, and scroll, pinch or double-click to zoom.',
    zoom: {
      whole: 'The whole map.',
      zoomedIn: (times: string) => `Zoomed in ${times} times.`,
      zoomedOut: (times: string) => `Zoomed out ${times} times.`,
      moved: 'Moved, at the whole map’s zoom.',
    },
    // S28c: the lens picker, the administration menu, the map's caveat, the cards, the notice and the rail's tile.
    colorBy: 'Color by',
    administrationNone: (president: string) => `${president} (no volumes yet)`,
    // S34b: the reader's own sets in the scope menu (L77), Your Research's lists, each a group named by its kind, as the
    // app's submenus are; and what the line under the controls says while a saved search reads the set.
    research: {
      group: (kind: string) => `Your Research: ${kind}`,
      tag: 'Tag',
      collection: 'Collection',
      workingCorpus: 'Working Corpus',
      savedSearch: 'Saved Search',
      searching: 'Running the saved search…',
    },
    // What a place on the map means, the kit's `SemanticMapExport.mapPosition`: under the map, and at the end of the
    // regions' summary.
    caveat: 'Documents near each other are alike in meaning, but distance between far-apart regions means nothing.',
    region: {
      title: 'Region',
      dismiss: 'Dismiss region',
      dismissHelp: 'Closes this region’s card',
      whatItIs:
        'A region is a group the corpus fell into on its own — documents whose meaning an AI model detected to be alike, found by mathematical clustering rather than chosen by a human editor. Its name reflects the most distinctive words in a sample of those documents. It is NOT a subject heading, so read it as a hint at what the group is about rather than a claim about every document in it. Browse lists the same groups under Clusters.',
      eraCaveat: 'A document counts in the era its volume covers, not by its own date.',
      documents: 'Its documents',
      documentsInScope: 'Its documents in the scope',
      shown: (shown: number, total: number) =>
        total === 1 ? 'Its one document.' : `${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')}, in their volumes’ order.`,
      capped: (kept: number, total: number) =>
        `The first ${kept.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} can be listed here.`,
      more: 'Show More',
      none: 'None of its documents is in the scope.',
      show: (headline: string) => `Show on the map: ${headline}`,
    },
    point: {
      dismiss: 'Dismiss',
      betweenRegions: 'Between regions',
      open: 'Open Document',
      notServed: 'This volume is not on this server.',
      // S34b: the card's door to Browse (L79).
      showInBrowse: 'Show Cluster in Browse',
      // The web's own (S36c): what the point's color says under a lens, in the key's words.
      lens: (lens: string, value: string) => `${lens}: ${value}`,
    },
    // Its sentences, which give the day the map was made, are the server's, the kit's day in the app's words.
    notOnMap: {
      title: 'This page has no point on the map',
      dismiss: 'Dismiss',
    },
    tile: 'On the Map',
    // The app's tile is a menu of the series' three maps since its L147, and says so; the web's opens the one, which it names.
    tileHelp: 'Show this document on the semantic map, among the documents most like it in meaning',
    // The region list's header, the first two sentences of the app's `spokenSummary`: its counts, the scope's under one,
    // in the singular for one. The third, what a point's position means, is the caveat's on the map and the server's on a
    // slice, whose two ends it names (FRUS-Explorer#2185).
    summary: (regions: number, documents: number, between: number) =>
      [
        `Semantic map: ${regions.toLocaleString('en-US')} ${regions === 1 ? 'region' : 'regions'} covering ${documents.toLocaleString('en-US')} ${documents === 1 ? 'document' : 'documents'}.`,
        between === 1
          ? `Not listed: ${between.toLocaleString('en-US')} document that sits between regions.`
          : `Not listed: ${between.toLocaleString('en-US')} documents that sit between regions.`,
      ].join(' '),
    table: 'Semantic map regions',
    columns: { region: 'Region', terms: 'Terms', documents: 'Documents' },
    // S28e: the lasso, a region's save, the two-pole axis and its slice, Nearest in meaning and the export. Where a
    // capture is cut short, its sentence names the volume it stops in, by its short citation, and is read through
    // `onePeriod` (semanticMapRules.ts), since a citation may end in a period of its own.
    lasso: {
      toggle: 'Lasso',
      help: 'With Lasso on, drag around points to gather them; turn it off to drag the map again.',
      title: 'Lasso',
      dismiss: 'Dismiss',
      documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),
      emptyInScope: 'Nothing in scope here',
      emptyInScopeDetail: 'Everything you drew around is outside the current scope. Widen the scope, or draw around the colored documents.',
      truncated: (kept: number, total: number, stopsIn: string) =>
        `A working corpus can hold ${kept.toLocaleString('en-US')} documents. This one would have the first ${kept.toLocaleString('en-US')} of these ${total.toLocaleString('en-US')}, in order by volume, and stop in ${stopsIn}.`,
      save: 'Save as Working Corpus',
      saved: (name: string) => `Saved as ${name}`,
      gathering: 'Gathering what the lasso enclosed…',
      failed: 'The lasso couldn’t be read.',
    },
    regionSave: {
      save: 'Save as Working Corpus',
      /** Read through `insideQuotes`, whose period goes inside the name's quotation marks. */
      saved: (name: string) => `Saved as “${name}”. Find it under Working Corpora, where it can scope a search.`,
      truncated: (kept: number, total: number, stopsIn: string) =>
        `It has the first ${kept.toLocaleString('en-US')} of the region’s ${total.toLocaleString('en-US')} documents, in order by volume, so it stops in ${stopsIn}. A working corpus can hold no more.`,
    },
    axis: {
      title: 'Axis',
      clear: 'Clear axis and return to the map',
      back: 'Back to the map',
      from: 'Axis: from here',
      to: '…to here',
      poles: (from: string, to: string) => `${from} → ${to}`,
      needsSecondPole:
        'Select a document in a different volume and choose “…to here.” The map will then display every document in the series by where it falls between your chosen documents’ enclosing volumes.',
      whatItAdds:
        'On the map no direction has a meaning. A slice gives one that does: left to right becomes how far each document “leans” between two volumes you pick, with time running up the side. Any two volumes should produce a spread, so read it as a contrast you are interested in investigating — not one the corpus found.',
      low: (volume: string) => `← ${volume}`,
      high: (volume: string) => `${volume} →`,
      gutter: (count: number) => `undated (${count.toLocaleString('en-US')})`,
      laying: 'Laying out the slice…',
      /** A volume's short citation that has a comma in it closes with one, as the app's `closed` closes it before “toward”. */
      laid: (from: string, to: string) => `Laid out from ${from.includes(', ') ? `${from},` : from} to ${to}.`,
      scale: (minYear: number, maxYear: number, undated: number) =>
        `Up the side, the years ${minYear} to ${maxYear}${undated > 0 ? `, and ${undated.toLocaleString('en-US')} ${undated === 1 ? 'document' : 'documents'} of undated volumes below them` : ''}.`,
      // A slice no volume's year can place, which the bundled catalogue never gives (FRUS-Explorer#1986).
      undatedScale: (undated: number) =>
        `No volume on the slice has a coverage year, so its ${undated.toLocaleString('en-US')} ${undated === 1 ? 'document is' : 'documents are'} in the undated row at the bottom.`,
    },
    // The app's list compares the volumes the reader has indexed and the match files on the device; a server's, those it
    // has indexed and the match files in its image, which it doesn't download, so nothing is said of one on its way.
    nearest: {
      loading: 'Finding nearest documents…',
      header: 'Nearest in meaning',
      score: (percent: number) => `${percent}%`,
      fence: 'This list covers only volumes this server has indexed and has a match file for. The series may hold nearer documents.',
      noIndex: 'This list compares the volumes this server has indexed, and there are none yet.',
      noShard: 'This list needs match files that aren’t on this server. Ask the person who runs it to restart or update it.',
      failed: 'The nearest documents couldn’t be found.',
    },
    export: {
      label: 'Export',
      accessibleLabel: 'Export map data',
      csv: 'Chart data (CSV)…',
      png: 'Figure (PNG)…',
      failed: 'Export Failed',
      renderError: 'The app couldn’t draw the figure. Try again.',
    },
  },
  /**
   * Series Maps (S34d), the app's window of the series' three maps since its L93, in the app's words: the picker that
   * shows one, Show and the maps' names; each map's header, its title, and Meaning's line, its warning, its Hide this
   * explanation and the line it collapses to; the series maps' loading and refusal; and the day's card, its steps,
   * Dismiss, Outside the scope, Open, and Open in Chronology with the note under it, a server's, as is a volume it does
   * not serve. Since S34e the Cross-References' key, and the document's card, its Dismiss, Open Document and
   * Cross-Reference Graph, and its note for a volume the server does not serve, a server's. The Timeline's and the
   * Cross-References' lines, a decade's labels, the line under each map, their tables, a day's name and its count, a
   * document's name and how many cite it, and a card's two lists' titles are the kit's, from the server. The Timeline's
   * and the graph's names for a screen reader, their keyboards' help, and why a browser does not draw the graph are the
   * web's own.
   */
  seriesMaps: {
    show: 'Show',
    kinds: { map: 'Meaning', chronology: 'Timeline', crossReferences: 'Cross-References' },
    header: {
      language: {
        title: 'A model’s reading of the series',
        source:
          'Every document placed by an AI model’s measurement of its meaning. Regions are named by the vocabulary that distinguishes them. Select a document to open it, draw a lasso to keep a set, or pick two poles to see the series along an axis you set.',
        experimental:
          'Experimental: a model’s reading, not an editorial fact; editorial annotations sufficient to corroborate similarity measurements absent before 1900.',
        dismiss: 'Hide this explanation',
        collapsed: 'Experimental — a model’s reading of the language',
        restore: 'Experimental. Show what this map measures',
      },
      chronology: 'A timeline of the entire series',
      graph: 'The entire series’ cross-references',
    },
    unavailable: 'Map Unavailable',
    pending: 'Loading the series maps…',
    timeline: {
      name: 'Timeline',
      help: 'Each decade is a strip with a column for every day. With a decade focused, Enter shows its busiest day; with a day shown, the Left and Right arrow keys move to the day before or after with documents, and Escape closes its card. With a pointer, click a strip to show the nearest day with documents.',
    },
    day: {
      previous: 'Previous day with documents',
      next: 'Next day with documents',
      dismiss: 'Dismiss',
      outside: 'Outside the scope',
      open: 'Open',
      notServed: 'Not on this server',
      openChronology: 'Open in Chronology',
      chronologyNote: 'Chronology lists the documents in the volumes on this server, by day, around this one.',
      failed: 'The day couldn’t be read.',
    },
    graph: {
      name: 'Cross-reference graph',
      help: 'With the graph focused, Up and Down move between its most-cited documents, most cited first, each ringed on the graph, and Enter opens a document’s card, with the documents it cites and those that cite it. Shift with an arrow key moves across the graph, + and − zoom in and out, and 0 fits the whole graph. With a pointer, click a document to open its card, drag to move the graph, and scroll, pinch or double-click to zoom.',
      key: { footnote: 'In a footnote', text: 'In an editorial note or other text' },
      noWebGL2: 'This browser can’t draw the graph, which needs WebGL2. Its most-cited documents are in the table.',
      failed: 'This browser couldn’t draw the graph. Its most-cited documents are in the table.',
      unreadable: 'The graph’s scope couldn’t be read.',
      card: {
        dismiss: 'Dismiss',
        open: 'Open Document',
        graph: 'Cross-Reference Graph',
        notServed: 'This volume is not on this server, so its cross-reference graph shows only the documents in other volumes that cite it.',
      },
    },
  },
  /**
   * Person Analytics (S24g), in the app's words: its title and Mode, the add field, the chips, By decade and Values,
   * Export, the network's Focus bar, dock, legend and states. The headings, subtitles, captions, empty states, axis
   * titles and tables are the kit's or the view's, from the server. Figure (SVG)…, the charts' and the network's
   * descriptions, the tables' titles, the keyboard's help and a volume this server does not serve are the web's own.
   */
  personAnalytics: {
    title: 'Person Analytics',
    /** With no index to read, over the server's own sentence, which says why. */
    preparing: 'Preparing your index…',
    mode: 'Mode',
    modeHelp: 'Show charts of people over time, or a network of people named in the same documents.',
    trends: 'Trends',
    network: 'Network',
    person: 'Person',
    documents: 'Documents',
    findMentions: 'Find all mentions',
    compare: (name: string) => `Compare ${name}`,
    addPlaceholder: 'Add a person to compare…',
    removeFromComparison: (name: string) => `Remove ${name} from comparison`,
    byDecade: 'By decade',
    byDecadeHelp: 'Show decades instead of years.',
    values: 'Values',
    valuesHelp:
      'Plot how many dated documents tag each person, or each person’s share of all dated documents in that period — so a growing corpus doesn’t masquerade as a rising person.',
    raw: 'Raw count',
    percent: '% of documents',
    exportRelationship: 'Export relationship CSV',
    exportRelationshipHelp: 'Save the number of documents that name both people, with how they were counted.',
    focusLabel: 'Focus:',
    focusNone: 'None',
    focusPlaceholder: 'Set focus person…',
    noFocusTitle: 'Pick a Focus Person',
    noFocusDetail: 'Search for a person above to center the network on them.',
    loadingNetwork: 'Loading co-mention network…',
    graphError: 'The Graph Didn’t Load',
    resetView: 'Reset View',
    back: 'Back',
    explore: 'Explore connections',
    openInSearch: 'Open in Search',
    dockEmpty: 'Select a person to see their shared documents and connections.',
    legendFocus: 'Focus person',
    legendPartner: 'Co-mentioned (size = shared documents)',
    canvas: (focus: string) => `Co-mention network of ${focus}`,
    canvasHelp: 'Use the arrow keys to move between the people, Home and End to reach the first and the last, Enter or Space to show the one reached, and Escape to close it.',
    partnersTable: 'Co-mentioned people',
    sharedDocuments: 'Shared documents',
    chartDescription: (heading: string) => `${heading}. The table beside the chart lists its numbers.`,
    table: 'Chart data',
    matches: 'Matching people',
    matchCount: (count: number) => (count === 1 ? '1 matching person' : `${count} matching people`),
    /** Said where more have the name than the list shows, which the app's cuts without a word. */
    matchesCut: (count: number) => `The first ${count} matching people`,
  },
  /**
   * Cross-Reference Analytics (S24g), in the app's words: its title, References made's bars, the axes, the matrix's
   * table and the row of a volume not held. The captions, subtitles, empty states, the matrix's labels and legend and
   * the tables are the kit's or the view's, from the server. Figure (SVG)…, the charts' descriptions, the tables'
   * titles and a volume this server does not serve are the web's own.
   */
  crossReferenceAnalytics: {
    title: 'Cross-Reference Analytics',
    /** With no index to read, over the server's own sentence, which says why. */
    preparing: 'Preparing your index…',
    outDegree: 'References made',
    outDegreeHelp: 'Show how many references documents make, beside how many they receive.',
    degree: 'References',
    documents: 'Documents',
    direction: 'Direction',
    inDegreeSeries: 'References received',
    outDegreeSeries: 'References made',
    document: 'Document',
    referencesReceived: 'References received',
    viewAsTable: 'View as table',
    notServed: 'In a volume this server does not serve',
    citing: 'Citing volume',
    cited: 'Cited volume',
    references: 'References',
    chartDescription: (heading: string) => `${heading}. The table beside the chart lists its numbers.`,
    table: 'Chart data',
    matrixFrame: (heading: string) => `${heading}: its cells`,
  },
  /**
   * Corpus Analytics (S24f), in the app's words: its field and Search, its scope, year and Group by chips, the
   * administration presets, Measure and Values, the curve and the colours, Export, the hand-off link, the
   * prompt and the notes. The chart's title, the axis titles, the footnotes, the notes under the chart, the occurrence
   * notice, the dispersion line, the states with nothing to chart and the table's words are the kit's or the view's, from
   * the server. The volumes named as this server's, Figure (SVG)… beside the app's PNG, what View documents says of
   * Search's count, the chart's description and the table's title are the web's own.
   */
  corpusAnalytics: {
    title: 'Corpus Analytics',
    term: 'Term',
    termPlaceholder: 'Term…',
    search: 'Search',
    promptTitle: 'Enter a Term',
    promptDetail: 'Type a keyword and click Search to chart its frequency across the volumes this server has indexed.',
    /** With no index to read, over the server's own sentence, which says why. */
    preparing: 'Preparing your index…',
    errorTitle: 'This Chart Didn’t Load',
    loading: 'Loading…',
    scope: 'Analysis scope',
    /** What the menu offers, in one text for every page that has it (`AnalyticsScopeBar.menuHelp`). */
    scopeHelp: 'Count only the volumes you choose: a subseries, a volume, a subject, or one of your volume scopes.',
    wholeCorpus: 'Whole corpus',
    /** From S32a, the scope with nothing narrowed over the volumes indexed, where the app's bar says so (`wholeScope: .indexed`). */
    allIndexed: 'All indexed volumes',
    /**
     * The menu's folded lists (S38f), as the app's bar has them: By Subseries, By Volume by subseries, and By Subject by
     * category under its section's title.
     */
    bySubseries: 'By Subseries',
    byVolume: 'By Volume',
    customScopes: 'My Volume Scopes',
    customScope: (name: string, indexed: number, total: number) => `${name} (${indexed} of ${total} indexed)`,
    customScopeNone: (name: string) => `${name} — none indexed yet`,
    bySubject: 'By Subject',
    topicsNote: 'Subjects — experimental',
    yearRange: 'Year range',
    startYear: 'Start year',
    endYear: 'End year',
    reset: 'Reset',
    /** What Reset shows again: every year, and every volume too on a page whose Reset clears its scope (`resetsVolumes`). */
    resetHelp: 'Show every year again.',
    resetHelpVolumes: 'Show every year and every volume again.',
    categoricalNote: 'By Subseries and By Volume count every year, whatever years you’ve chosen.',
    groupBy: 'Group by',
    groupByHelp: 'Group the chart',
    overTime: 'Over time',
    brokenDown: 'Broken down by',
    axes: {
      byDecade: 'By Decade',
      byYear: 'By Year',
      byMonth: 'By Month',
      byDay: 'By Day',
      bySubseries: 'By Subseries',
      byVolume: 'By Volume',
    },
    administration: 'Administration',
    administrationHelp: 'Set the year range to a presidential administration’s years in office',
    measure: 'Measure',
    measureHelp:
      'Count matching documents, or every occurrence of the word. A term mentioned fifty times in one document is one document and fifty occurrences, so the two can move in opposite directions.',
    documents: 'Documents',
    occurrences: 'Occurrences',
    values: 'Values',
    valuesHelp:
      'Plot raw matching-document counts, or each period’s matches as a share of the indexed documents in that period so a rising corpus size doesn’t masquerade as a rising term.',
    raw: 'Raw count',
    percent: '% of documents',
    fitLine: 'Curve',
    fitLineHelp: 'Draw a curve that joins the bars’ tops. It isn’t a trend line.',
    /** By Day's, which draws a point for each day. */
    fitLineHelpPoints: 'Draw a curve that joins the points. It isn’t a trend line.',
    colors: 'Colors per chart',
    colorsHelp: 'How many colors the bars use; with more volumes, the last is a gray “Other volumes”',
    export: 'Export',
    exportHelp: 'Save this chart or its numbers, with how they were counted.',
    exportCSV: 'Chart data (CSV)…',
    exportPNG: 'Figure (PNG)…',
    exportSVG: 'Figure (SVG)…',
    exportFailed: 'Export Failed',
    renderError: 'The app couldn’t draw the figure. Try again.',
    viewDocuments: 'View documents',
    /** The app's tooltip sends the reader to its ⓘ, which the web hasn't: this is what the ⓘ says of View documents. */
    handoffHelp:
      'Open these documents in Search. Search’s count can differ from the chart’s. When you’ve narrowed the years, Search counts every document whose dates overlap them. So it includes a document that starts earlier, and it leaves out a page with no date. The chart counts document text only, so Search opens with notes and summaries off.',
    drillHint: 'Select a bar to open the matching documents in Search.',
    volume: 'Volume',
    chartDescription: (heading: string) => `${heading}. The table beside the chart lists its numbers.`,
    table: 'Chart data',
    legend: 'Volumes',
  },
  /**
   * Chronology (S24f), in the app's words: its range, Show, the summary's Search in this range, the toolbar's
   * chart, order and colours, the legend's filter, the chips' sections, the badges, the empty states and the
   * notes. The summary, the sections' labels and lines, the chips and the span labels are the kit's or the
   * view's, from the server. The export and its table's title are the web's own: the app's Chronology exports
   * nothing.
   */
  chronology: {
    title: 'Chronology',
    from: 'From',
    to: 'To',
    show: 'Show',
    searchRange: 'Search in this range',
    /** From S29e, the app's toolbar button, the range's word cloud, as a link beside Search in this range. */
    wordCloud: 'Word Cloud for this range',
    wordCloudHelp: 'Build a word cloud from the documents in the displayed date range',
    /**
     * From S34c, the app's toolbar menu over the range on show (FRUS-Explorer#2051, L56): Search in this range and Word
     * Cloud for this range, which the summary line also offers, and the range saved as a working corpus.
     */
    rangeMenu: 'This Range',
    rangeMenuHelp: 'Search in the displayed date range, build a word cloud from it, or save it as a working corpus',
    saveCorpus: 'Save as Working Corpus…',
    saveCorpusHelp: 'Save every document of the displayed date range as a working corpus',
    promptTitle: 'Choose a Date Range',
    promptDetail: 'Pick a start and end date, then click Show to browse every indexed document from that period.',
    emptyTitle: 'No Documents',
    /** The app's says to index more volumes too, which a reader here can't. */
    emptyDetail: 'No indexed documents fall within this date range. Try widening it.',
    errorTitle: 'These Dates Didn’t Load',
    /** With no index to read, over the server's own sentence, which says why. */
    preparing: 'Preparing your index…',
    loading: 'Loading…',
    hideChart: 'Hide chart',
    showChart: 'Show chart',
    chartToggleHelp: 'Show or hide the document distribution chart',
    oldestFirst: 'Oldest first',
    newestFirst: 'Newest first',
    sortHelp: 'Toggle chronological order',
    colors: 'Colors per chart',
    colorsHelp: 'How many colors the chart uses; with more volumes, the last is a gray “Other volumes”',
    chartX: 'Date',
    chartY: 'Documents',
    chartSeries: 'Volume',
    chartDescription:
      'Document distribution over the selected dates, stacked by volume. Counts are listed in the legend and in each date section below.',
    legend: 'Volumes',
    legendHint: 'Filters the list to this volume',
    showAll: 'Show all',
    approximate: '~ approximate',
    editorialNote: 'Editorial note',
    frontMatter: 'Front matter',
    undatedNote: 'Documents with no date aren’t shown.',
    table: 'Chart data',
  },
  /**
   * Citation Lookup, in the words of the app's window and of Search's Find by Citation, with the kit's
   * names for the modes. Each result's label, a Batch row's own label and the table's summary are the
   * kit's, from the server. View Volume, which stands where the app offers Download Volume, and its
   * tooltip are the web's own.
   */
  lookup: {
    title: 'Citation Lookup',
    findByCitation: 'Find by Citation',
    findByCitationHelp: 'Resolve a pasted or manually entered FRUS citation to a specific document',
    mode: 'Input mode',
    modes: { paste: 'Paste Citation', structured: 'Structured Entry', batch: 'Batch' },
    pasteHeader: 'Citation Text',
    pastePlaceholder: 'Paste a FRUS citation…',
    batchHeader: 'Footnotes',
    batchFooter:
      'Paste a chapter’s footnotes. Numbered notes are split on their numbers, and a note wrapped across lines is rejoined; an unnumbered list is one citation per line.',
    fieldsHeader: 'Parsed Fields',
    fieldsFooter: 'Provide at least a document number, page number, or volume to search.',
    subseries: 'Subseries',
    subseriesPlaceholder: 'e.g. 1969-76',
    volume: 'Volume',
    volumePlaceholder: 'e.g. I or 1',
    part: 'Part',
    partPlaceholder: 'e.g. 1 or I',
    document: 'Document no.',
    documentPlaceholder: 'e.g. 15',
    page: 'Page',
    pagePlaceholder: 'e.g. 47',
    lookUp: 'Look Up',
    lookUpHelp: 'Resolve the citation to matching FRUS documents',
    searching: 'Looking up…',
    errorTitle: 'Lookup Error',
    noMatchTitle: 'No Matches Found',
    noMatchDetail: 'No FRUS documents matched the provided citation. Check the subseries and volume, then try again.',
    results: (count: number) => `Results (${count} found)`,
    /** What a lookup that found matches announces, as the app's announcement words it. */
    matchesFound: (count: number) => (count === 1 ? '1 match found' : `${count} matches found`),
    viewDocument: 'View Document',
    viewDocumentHelp: 'Open this document',
    viewVolume: 'View Volume',
    viewVolumeHelp: 'Open this volume’s page in Browse, which says what this server holds of it',
    batchEmptyTitle: 'Nothing to Triage',
    batchEmptyDetail: 'No citations were found in that text.',
    needsWorkFirst: 'Needs work first',
    /** A resolved note, by the heading of the document it found. */
    resolved: (title: string) => `Resolved — ${title}`,
    possibleDocuments: (count: number) => (count === 1 ? '1 possible document' : `${count} possible documents`),
    noMatch: 'No match',
  },

  // ─── Settings ─────────────────────────────────────────────────────────────
  /** Settings ▸ Tags, its editor and its merge sheet, in the app's words. */
  settings: {
    title: 'Settings',
    panes: 'Settings',
    tags: 'Tags',
    tagsEmpty:
      'No tags yet. Tags are the labels you apply to research notes and documents as you read — create one here, or from any note.',
    tagsFooter: 'Tags are labels you apply to research notes and documents. They work in every project.',
    // S17f: the reader's own order, which the Move commands set.
    tagsOrderFooter: 'This order is also the order of your tags in the note editor, the document tag picker, and Search.',
    newTag: 'New Tag…',
    newTagDefault: 'New Tag',
    edit: (name: string) => `Edit ${name}`,
    loading: 'Loading the tags…',
    userDataOff: 'This server keeps no tags or other research data of yours: it is read-only.',
  },
  tagEditor: {
    title: 'Edit Tag',
    nameHeader: 'Name',
    namePlaceholder: 'Tag name',
    nameField: 'Tag name',
    manage: 'Manage',
    merge: 'Merge into Another Tag…',
    delete: 'Delete Tag',
    manageFooterOnly:
      'Merging needs a second tag to merge into. Deleting removes this tag from every note and document that carries it; nothing else is deleted.',
    manageFooter:
      'Merging re-tags everything here with the tag you choose, then removes this one. Deleting removes this tag from every note and document that carries it; nothing else is deleted.',
    cancel: 'Cancel',
    save: 'Save',
    /** `DeleteQuestion.tag`'s title, which names the tag, or asks this of one with no name (FRUS-Explorer#2333). */
    deleteTitle: (name: string) => (name.trim() === '' ? 'Delete Tag?' : `Delete “${name.trim()}”?`),
    /** The app's counts the notes and the documents, which no answer here does. */
    deleteMessage: 'Deleting removes this tag from every note and document that carries it; nothing else is deleted.',
    /** Its sentence for the saved searches that filter by the tag. One's name is read through `insideQuotes`. */
    deleteSearch: (name: string) => `This tag is a filter in the saved search “${name}”, which will find nothing without it.`,
    deleteSearches: (count: number) =>
      `This tag is a filter in ${count.toLocaleString('en-US')} saved searches, which will find nothing without it.`,
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
  },
  mergeTag: {
    title: 'Merge Tag',
    into: (name: string) => `Merge “${name}” into:`,
    /** Read through `insideQuotes`, whose period goes inside the name's quotation marks. */
    explanation: (name: string) =>
      `The app switches every note, document, and saved search that uses “${name}” to the tag you choose. Then it deletes “${name}”.`,
    cancel: 'Cancel',
    confirm: 'Merge',
  },
  /**
   * Settings ▸ Account (PLAN's S38b), the web's own: the name a person shows, which behind a proxy is their name on the
   * server until they give one.
   */
  account: {
    title: 'Account',
    nameHeading: 'Your Name',
    signsInAs: (id: string) => `You sign in as ${id}.`,
    shown: 'Your name appears at the top of each page, and in the members of each team you’re in.',
    field: 'Name to show',
    save: 'Save Name',
    saved: (name: string) => `Others now see you as ${name}.`,
    none: 'This server has no sign-in: you’re its one user, and no one else sees your name.',
    userDataOff: 'This server keeps no user data, so it keeps no name of yours to show.',
  },
  /**
   * Settings ▸ Members (PLAN's S39c), the web's own, in a team's space: who is in the team, for each of them; what its managers
   * do there; and leaving it. A person is named as Administration ▸ Teams names them.
   */
  members: {
    title: 'Members',
    roles:
      'Viewers can read the team’s research. Editors can also add to it, change it, and delete from it. Managers can also add and remove members, set roles, and export, import, or erase the team’s research.',
    loading: 'Loading the team’s members…',
    caption: (team: string) => `The members of ${team}, by name`,
    name: 'Name',
    role: 'Role',
    actions: 'Actions',
    /** The reader's own row. */
    you: (name: string) => `${name}, you`,
    /** Someone who can't sign in until an admin enables their account, or gives it a password. */
    cannotSignIn: (name: string) => `${name}, can’t sign in`,
    /** A role as a sentence names it. */
    asRole: { viewer: 'a viewer', editor: 'an editor', manager: 'a manager' },
    roleSet: (name: string, role: string) => `${name} is now ${role}.`,
    remove: 'Remove…',
    removeA11y: (name: string) => `Remove ${name}`,
    removeTitle: (name: string, team: string) => `Remove ${name} from ${team}?`,
    removeMessage: 'They can’t open the team’s research from then on. What they added to it stays with the team.',
    removeConfirm: 'Remove',
    removed: (name: string, team: string) => `Removed ${name} from ${team}.`,
    add: 'Add a Member',
    addLocal: 'The name of their account on this server.',
    addHeader: 'The name the proxy signs them in by. If the server doesn’t hold that person yet, it makes their user.',
    addAction: 'Add Member',
    added: (name: string, role: string) => `Added ${name} as ${role}.`,
    already: (name: string) => `${name} is already in the team. Set their role in the list.`,
    leave: 'Leave the Team',
    leaveLead: 'What you added to the team’s research stays with the team.',
    leaveAction: 'Leave…',
    leaveA11y: (team: string) => `Leave ${team}`,
    leaveTitle: (team: string) => `Leave ${team}?`,
    leaveMessage: 'You can’t open the team’s research from then on, unless one of its managers adds you again. What you added to it stays with the team.',
    leaveConfirm: 'Leave',
    /** In place of another role and a way out, whose absence would puzzle the one who runs the team; `others`, where it has more managers, who can't sign in. */
    onlyManager: (others: boolean) =>
      `You’re the team’s only manager${others ? ' who can sign in' : ''}, and a team always has one. To leave, or to give yourself another role, make someone else a manager first.`,
    /** To what else a manager does, in Settings ▸ Data. */
    data: 'To export, import, or erase the team’s research, open',
    toData: 'Settings ▸ Data',
  },
  /** Settings ▸ Data, the web's own pane, with the app's Markdown export in its words. */
  dataSettings: {
    title: 'Data',
    // The export (PLAN's S16d), in the words of the app's export sheet.
    contents: 'Contents',
    tagsAndAssignments: 'Tags & Assignments',
    includeSummaries: 'Include AI-Generated Summaries',
    includeSummariesFooter: (count: number) =>
      count === 0
        ? 'You have no generated summaries to add yet.'
        : count === 1
          ? 'Adds 1 generated summary to the JSON export. Off by default since AI output can be large.'
          : `Adds all ${count.toLocaleString('en-US')} generated summaries to the JSON export. Off by default since AI output can be large.`,
    exportJSON: 'Export as JSON',
    jsonError: (detail: string) => `Couldn’t prepare the export: ${detail}`,
    jsonFooter:
      'One JSON file with your notes, tags, highlights, collections, collection templates, custom prompts, projects, Archives Visits, saved searches, working corpora, volume scopes, corrections, reviewed changes, Suggested Next leads, and synced settings. It also holds the research trail the app recorded: the documents you opened, the searches you ran and how many documents each one found, and the collections you exported.',
    exportMarkdown: (count: number) => `Export Notes as Markdown (${count.toLocaleString('en-US')})`,
    preparing: 'Preparing export…',
    empty: 'No research notes to export.',
    footer:
      'One Markdown file per research note, with a citation and link back to the source document. Compatible with Obsidian and similar note-taking tools.',
    // A team's export and import (S39a), the web's own words, since the Mac has no teams.
    teamNoSummaries: 'The team has no generated summaries to add yet.',
    teamJSONFooter:
      'One JSON file with the team’s notes, tags, highlights, collections, collection templates, custom prompts, projects, Archives Visits, saved searches, working corpora, volume scopes, reviewed changes, and Suggested Next leads. It holds nothing of what a member read or searched, and none of their settings.',
    teamImportLead: 'What the file holds becomes the team’s, for every member to read. A file’s history and settings are its owner’s, and are left out.',
    // The import (PLAN's S16c), the web's own words, as the web's pane is its own, but for the records'
    // names, which are the app's export sheet's Contents, and the missing search's sentence. The rules are
    // the kit's, which the app's Import from JSON… takes too, since FRUS Explorer 1.0 (1823).
    importTitle: 'Import a JSON Export',
    importLead:
      'Import the file FRUS Explorer writes on the Mac with Settings ▸ Data & Recovery ▸ Export as JSON; turn on Include AI-Generated Summaries there to bring your summaries. Each record keeps its id from the Mac, and a record you already have here is replaced only by a newer copy. Nothing here is deleted.',
    importFile: 'Export file',
    importAction: 'Import',
    importQueued: (name: string) => `${name} waits for the server’s other work…`,
    importRunning: (name: string) => `Importing ${name}…`,
    importDone: (name: string) => `Imported ${name}`,
    importFailed: (name: string) => `${name} could not be imported. Nothing of it was kept.`,
    importLost: (name: string) =>
      `The import of ${name} can no longer be followed, as after the server restarts, so whether it finished is not known here. Importing the file again changes nothing it brought.`,
    importWritten: (version: number, date: string) => `A version-${version} export, written on ${date}.`,
    reportCaption: 'What the export held, and what became of it',
    reportType: 'Records',
    reportInFile: 'In the file',
    reportAdded: 'Came in',
    reportReplaced: 'Replaced',
    reportKept: 'Kept',
    reportKeptNote: 'Replaced: you had an older copy here. Kept: you had a copy as new or newer.',
    notCarried: (version: number, names: string) => `A version-${version} export carries no ${names}.`,
    repeated: (count: number, name: string) =>
      `${count.toLocaleString('en-US')} of the ${name.toLowerCase()} came twice in the file: each is kept once, the newer copy.`,
    setAsideSettings: (count: number) =>
      count === 1
        ? 'The file held a second set of synced settings, from a device iCloud had not yet merged: the earliest set is kept, as the app keeps it.'
        : `The file held ${count.toLocaleString('en-US')} more sets of synced settings, from devices iCloud had not yet merged: the earliest set is kept, as the app keeps it.`,
    setAsideCorrections: (count: number) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'correction was' : 'corrections were'} left out: a correction changes the index everyone here reads, and only a curator imports one.`,
    formattingKept: (count: number) =>
      count === 1
        ? 'One note keeps formatting this server cannot show: it opens as plain text until you edit it here.'
        : `${count.toLocaleString('en-US')} notes keep formatting this server cannot show: they open as plain text until you edit them here.`,
    // The app's done line counts these two as Notes now in plain text and Summaries now AI-generated.
    madePlain: (count: number) =>
      count === 1
        ? 'One note is now plain text: an export before version 7 cannot carry a note’s formatting, and this one replaced the note’s text.'
        : `${count.toLocaleString('en-US')} notes are now plain text: an export before version 7 cannot carry a note’s formatting, and this one replaced their text.`,
    madeAIGenerated: (count: number) =>
      count === 1
        ? 'One summary is now shown as an AI summary: an export before version 5 cannot say who wrote a summary, and this one replaced the summary’s text.'
        : `${count.toLocaleString('en-US')} summaries are now shown as AI summaries: an export before version 5 cannot say who wrote a summary, and this one replaced their text.`,
    headnoteDrafts: (count: number) =>
      count === 1
        ? 'One summary is a collection’s headnote draft, which no list of a document’s summaries shows.'
        : `${count.toLocaleString('en-US')} summaries are collections’ headnote drafts, which no list of a document’s summaries shows.`,
    withoutAuthorship: (count: number) =>
      `${count.toLocaleString('en-US')} ${count === 1 ? 'summary says' : 'summaries say'} nothing of who wrote ${count === 1 ? 'it' : 'them'}, as exports before version 5 do, and ${count === 1 ? 'is' : 'are'} shown as AI summaries.`,
    inertEntries: (count: number) =>
      count === 1
        ? 'One collection entry has no document. A version-6 export does not say what it was, a section heading, a note block or an apparatus block, so it is kept as an entry this server does not show.'
        : `${count.toLocaleString('en-US')} collection entries have no document. A version-6 export does not say what they were, section headings, note blocks or apparatus blocks, so they are kept as entries this server does not show.`,
    unlinkedLead: 'These smart collections keep their link to a saved search this export does not carry:',
    missingSearch: 'The linked saved search could not be found. It may have been deleted.',
    // The method appendix (PLAN's S17f), in the words of the app's export sheet; the two files' own
    // links are the web's, since a browser saves one file at a time.
    appendixAction: 'Export Query Log as a Method Appendix',
    appendixEmpty: 'No searches recorded yet.',
    appendixFooter:
      'Every search the app recorded, in a Markdown table and a CSV. Each row lists the scope the search ran under and how many volumes were indexed at the time. If the app couldn’t count every document a search found, the table says “at least 15,000,” for example, so a partial count is never printed as a total.',
    appendixMarkdown: 'Markdown table (frus-query-log.md)',
    appendixCSV: 'CSV (frus-query-log.csv)',
    /** What the app's lists call a collection with no name (`CollectionEditorNaming.listName`). */
    untitledCollection: 'Untitled Collection',
    types: {
      ResearchNote: 'Research Notes',
      UserTag: 'Tags',
      DocumentTagAssignment: 'Tag Assignments',
      DocumentHighlight: 'Highlights',
      Collection: 'Collections',
      CollectionEntry: 'Collection Entries',
      SummarizationPrompt: 'Custom Prompts',
      Project: 'Projects',
      ArchiveVisitPlan: 'Archives Visits',
      ArchiveVisitDocument: 'Archives Visit Documents',
      ArchiveVisitTarget: 'Archives Visit Targets',
      SavedSearch: 'Saved Searches',
      WorkingCorpus: 'Working Corpora',
      CustomVolumeScope: 'Volume Scopes',
      DocumentClassificationOverride: 'Classification Corrections',
      PersonClusterOverride: 'Person Corrections',
      AnnotationReview: 'Reviewed Changes',
      ProjectLeadEntry: 'Suggested Next Leads',
      SyncedPreferences: 'Synced Settings',
      CollectionTemplate: 'Collection Templates',
      ReadingHistoryEntry: 'Documents Visited',
      SearchHistoryEntry: 'Searches Executed',
      ExportHistoryEntry: 'Collections Exported',
      GeneratedSummary: 'Generated Summaries',
    },
  },
  /**
   * Settings ▸ Data's Semantic Match Feedback (PLAN's S26d), in the words of the app's screen of that name
   * (`SemanticFeedbackView`): the experiment, how to give a verdict, what is recorded, the file and Clear Recorded
   * Feedback with its question. Where the app keeps the verdicts on the device and prepares a file to share or to mail,
   * the server keeps them with the user's account and the browser saves the file, which the words say; how to give one
   * names the web's menu, where the app's is a long press, and the footer's first sentence and the line once cleared
   * are the web's own.
   */
  semanticFeedback: {
    title: 'Semantic Match Feedback',
    aboutHeader: 'About the “Semantically similar” axis',
    what: 'The “Semantically similar (experimental)” axis in Related Documents finds documents whose language an AI model scores as close in meaning, rather than by citations or archival provenance. It contributes to every Related Documents list unless you lower its weight there to zero. It’s still experimental: no one knows yet how well it works on nineteenth-century material, and that’s what your verdicts below are for.',
    unknown:
      'An automatic check can’t answer that question. It relies on the editors’ cross-references, and that citation style was rare before 1900, so the check reaches fewer than 1,000 early documents in the whole series. Nineteenth-century volumes are where the axis should help most, and where it has been measured least.',
    howHeader: 'How to give feedback',
    /** Only a row the axis scored has the menu, where the app's has a mark, seven dots in a circle, to press on. */
    how: 'In Related Documents, open the Feedback menu of a document matched by meaning, then choose whether the match was helpful. Verdicts are worth the most when you start from a nineteenth-century document.',
    recordedHeader: 'Recorded with your account',
    total: 'Verdicts recorded',
    helpful: 'Marked helpful',
    footer: (address: string) =>
      `Kept on this server with your account, and in no research export. Each verdict records the two documents, your judgment, the match score, which release of the match files it applies to, and when you made it. The server shares none of this on its own: to contribute your verdicts, choose Download Feedback File, then send the file to ${address}.`,
    download: 'Download Feedback File',
    clear: 'Clear Recorded Feedback',
    clearConfirm: 'Delete every recorded verdict on this server?',
    clearAction: 'Delete Feedback',
    cancel: 'Cancel',
    cleared: 'Every recorded verdict was deleted.',
    loading: 'Loading the verdicts…',
  },
  /**
   * Settings ▸ Keys (PLAN's S20c), the web's own pane for the app's Connections: the services' names, the
   * status, About and field lines, the links to a key, Add Key…, Replace Key…, Remove Key, Save,
   * Cancel, Saved, Removed and the question before a removal, in the app's words; the rest are the
   * web's own, since a key is kept on this server and not in a keychain.
   */
  keys: {
    title: 'Keys',
    nara: 'NARA Catalog',
    zotero: 'Zotero',
    stored: 'Key stored',
    notStored: 'No key stored',
    naraAbout:
      'This is a free key from the National Archives. Source Explorer and Look Up in NARA need it to search the NARA Catalog. Everything else in the app works without it.',
    naraGetKey: 'Get a free key from NARA',
    naraField: 'Paste your key',
    naraFieldA11y: 'NARA Catalog key',
    zoteroAbout:
      'Send to Zotero Library sends FRUS documents to your Zotero library with your tags and research notes attached, and Zotero syncs them to all your devices.',
    zoteroGetKey: 'Create a Zotero API key',
    zoteroField: 'Paste your Zotero API key…',
    zoteroFieldA11y: 'Zotero API key',
    add: 'Add Key…',
    replace: 'Replace Key…',
    remove: 'Remove Key',
    save: 'Save',
    cancel: 'Cancel',
    /** A service's button as a screen reader hears it, since the other service's says the same (S37b, the owner's choice). */
    actionA11y: (action: string, service: string) => `${action} for ${service}`,
    saved: 'Saved',
    removed: 'Removed',
    removeTitle: 'Remove the stored key?',
    removeConfirm: 'Remove',
    removeMessage: 'The server forgets it, for every browser you sign in from. Nothing you’ve already saved is affected.',
    instanceNara: 'This server has a NARA Catalog key of its own, which serves you while you have none.',
    footer:
      'Each key is kept on this server, encrypted, and is never shown again once it is saved: the server alone uses it, to reach the service for you. Whoever runs this server holds the key file that opens them.',
    loading: 'Loading the keys…',
    userDataOff: 'This server keeps no keys or other data of yours: it is read-only.',
  },
  /** Settings ▸ Projects, the project editor and Merge Project, in the app's words. */
  projects: {
    title: 'Projects',
    activeLabel: 'Active Project',
    global: 'Global Context',
    home: 'Project Home',
    activeFooter:
      'The app files your new notes, collections, Archives Visits, summaries, and history under the active project. Your lists still show everything, whichever project is active. In Global Context, new work belongs to no project.',
    empty:
      'No projects yet. A project gathers the notes, collections, Archives Visits, summaries, and history of one line of research.',
    listHeader: 'All Projects',
    new: 'New Project…',
    listFooter: 'This order is also the order of the Active Project picker, the project switcher, and the note editor’s project list.',
    active: 'active',
    edit: 'Edit',
    mergeShort: 'Merge into…',
    relatedHeader: 'Related',
    tags: 'Tags',
    scopes: 'Volume Scopes',
    relatedFooter: 'Open Tags to rename, merge, or delete a tag. Open Volume Scopes to edit or delete a scope — scopes cannot be merged.',
    noneYet: 'None yet',
    tagCount: (count: number) => (count === 1 ? '1 tag' : `${count.toLocaleString('en-US')} tags`),
    scopeCount: (count: number) => (count === 1 ? '1 scope' : `${count.toLocaleString('en-US')} scopes`),
    editorNew: 'New Project',
    editorEdit: 'Edit Project',
    cancel: 'Cancel',
    save: 'Save',
    nameHeader: 'Name',
    namePlaceholder: 'Project name',
    nameField: 'Project name',
    questionHeader: 'Research Question',
    questionField: 'Research question',
    manage: 'Manage',
    merge: 'Merge into Another Project…',
    delete: 'Delete Project',
    manageFooterOnly:
      'Merging needs a second project to merge into. Deleting keeps your notes, collections, and history — it only unlinks them from this project.',
    manageFooter:
      'Merging moves everything filed here into the project you choose. Deleting keeps your notes, collections, and history — it only unlinks them from this project.',
    /** The question names the project, unless its name is empty; its message leaves out the app's other devices, since nothing syncs. */
    deleteTitle: (name: string) => (name.trim() === '' ? 'Delete Project?' : `Delete “${name.trim()}”?`),
    deleteMessage:
      'Its research question and focus settings go with it. Your notes, collections, Archives Visits, summaries, and history stay, but they no longer belong to this project.',
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
    mergeTitle: 'Merge Project',
    mergeInto: (name: string) => `Merge “${name}” into:`,
    /** Read through `insideQuotes`, whose comma goes inside the name's quotation marks. */
    mergeExplanation: (name: string) =>
      `The app moves every note, collection, Archives Visit, summary, and history entry in “${name}” to the project you choose. Then it deletes “${name}”, with its research question and focus settings.`,
    mergeCancel: 'Cancel',
    mergeConfirm: 'Merge',
    loading: 'Loading the projects…',
  },
  /** The Move commands of the Settings lists, in the app's words. */
  listOrder: {
    moveToTop: 'Move to Top',
    moveUp: 'Move Up',
    moveDown: 'Move Down',
    moveLabel: (command: string, name: string) => `${command}: ${name}`,
  },
  /**
   * Settings ▸ Research Sessions and the Session Log, in the app's words, but for where the records are: on this server,
   * where the app's are on the device and in iCloud.
   */
  sessions: {
    title: 'Research Sessions',
    recording: 'Recording',
    logging: 'Log Research Sessions',
    loggingFooter:
      'Despite its name, this switch covers everything the app can track about your work: the documents you open, the text of the searches you run, and the collections you export. The app keeps one record of each. The History screen, a project’s Recently Read and Recent Searches cards, its Documents Visited and Searches Run counts, and the Session Log all read those same records. The Session Log groups them into sessions, and a session ends after 30 minutes without activity. The records stay on this server. When you turn the switch off, the recording stops. Anything recorded before you turned it off stays until you delete it.',
    activity: 'Recorded Activity',
    log: 'Session Log',
    activityEmpty:
      'Nothing has been recorded yet. While the switch is on, the documents you open and the searches you run appear here.',
    activityFooter:
      'The app infers sessions from the times you opened documents, ran searches, and exported collections. A gap of 30 minutes starts a new session. The same records fill the History screen and a project’s Recents.',
    manage: 'Manage',
    deleteAll: 'Delete Recorded Sessions…',
    manageFooter:
      'This deletes the whole record of your work: every document you opened, every search you ran, and every collection you exported. It goes from this server. Your notes, highlights, tags, and collections are not touched. To delete single entries instead, use the History screen.',
    deleteTitle: 'Delete Recorded Sessions?',
    deleteMessage: (events: string) =>
      `The app permanently deletes ${events}: every document you opened, every search you ran, and every collection you exported. Your notes, highlights, tags, and collections are kept.`,
    deleteConfirm: 'Delete',
    deleteCancel: 'Cancel',
    nothingRecorded: 'Nothing recorded yet',
    sessionCount: (count: number, exact: boolean) =>
      exact
        ? count === 1
          ? '1 session'
          : `${count.toLocaleString('en-US')} sessions`
        : count === 1
          ? 'at least 1 session'
          : `at least ${count.toLocaleString('en-US')} sessions`,
    eventCount: (count: number) => (count === 1 ? '1 event' : `${count.toLocaleString('en-US')} events`),
    lastToday: (time: string) => `last today ${time}`,
    lastOlder: (date: string) => `last ${date}`,
    emptyTitle: 'No Sessions Yet',
    emptyDetail: 'Your research activity will appear here as you open documents, run searches, and export collections.',
    showMore: 'Show More',
    showingRecent: (shown: number, total: number) =>
      `Showing the most recent ${shown.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} events.`,
    oldestPartial: 'The oldest session listed may reach further back than the activity loaded.',
    ongoing: 'Ongoing',
    results: (count: number) => (count === 1 ? '1 result' : `${count.toLocaleString('en-US')} results`),
    searchLine: (query: string, results: string) => `“${query}” — ${results}`,
    documents: (count: number) => (count === 1 ? '1 document' : `${count.toLocaleString('en-US')} documents`),
    exportLine: (format: string, documents: string) => `Exported ${format} — ${documents}`,
    loading: 'Loading the sessions…',
  },
  /**
   * Settings ▸ Word Cloud (S24i), the app's pane in its words: Sample, Filtering, Thresholds, Appearance and Hidden Words,
   * the lenses as its picker names them, the typefaces and densities. The web's own: the thresholds' fields' names, which
   * the app's steppers write with their value, the add and remove buttons' text, and the line for a server that keeps
   * no reader's settings.
   */
  wordCloudSettings: {
    title: 'Word Cloud',
    sample: 'Sample',
    sampleNone: 'These settings keep nothing from the sample. Lower a threshold or turn a filter off.',
    sampleA11y: (terms: string) => `Sample of kept terms: ${terms}`,
    filtering: 'Filtering',
    boilerplate: 'Hide common diplomatic words',
    markings: 'Filter classification markings',
    foldPlurals: 'Merge plural and singular forms',
    markingsFooter:
      'Classification markings include terms like “Top Secret” and “Confidential,” precedence words like “Priority” and “Immediate,” and month names. These words describe the handling of a document, not its content. Left in, they crowd the cloud, especially the named-entity lenses.',
    thresholds: 'Thresholds',
    minLength: 'Minimum word length',
    minCount: 'Minimum occurrences',
    /** A number typed out of the field's range, which the field does not keep. */
    outOfRange: (label: string, min: number, max: number) => `${label} can be ${min} to ${max}.`,
    effect: 'Effect',
    measuring: 'Measuring…',
    thresholdsFooter:
      'Drops terms shorter than the minimum length, and terms appearing fewer than the minimum number of times. Raising either option results in a sparser cloud of stronger terms. Occurrences are counted across the whole scope before the top terms are picked, so raising the minimum count may thin a “long tail” you never see rather than the sample above.',
    appearance: 'Appearance',
    font: 'Font',
    density: 'Density',
    fonts: { rounded: 'Rounded', standard: 'Default', serif: 'Serif', monospaced: 'Monospaced' },
    densities: { compact: 'Compact', balanced: 'Balanced', airy: 'Airy' },
    appearanceFooter:
      'Choose the typeface the cloud is drawn in and how tightly its words pack together. Compact fits more terms; airy spaces them out for legibility. These settings apply on this device only.',
    hiddenWords: 'Hidden Words',
    appliesTo: 'Applies to',
    everyCloud: 'Every cloud',
    lenses: {
      allTerms: 'All terms',
      people: 'People',
      places: 'Places',
      organizations: 'Organizations',
      topics: 'Topics (nouns)',
      actions: 'Actions (verbs)',
      descriptors: 'Descriptors (adjectives)',
      concepts: 'Concepts',
      sentiment: 'Sentiment',
    },
    addPrompt: 'Add a word…',
    addA11y: 'Add hidden word',
    add: 'Add',
    empty: 'No custom words yet.',
    remove: (word: string) => `Remove ${word}`,
    removeShort: 'Remove',
    globalFooter: 'The app leaves these words out of every word cloud, as it does common words like “the” and “which.”',
    lensFooter:
      'The app leaves these words out only in the lens you chose. Use it for a word the app keeps getting wrong there, such as a name it takes for a place.',
    noSettings: 'This server keeps no reader’s settings, so its word clouds are drawn at the app’s own settings.',
  },
  /**
   * Settings ▸ Reading, the web's own pane for the app's Display ▸ Reading and Citations sections, in
   * their words.
   */
  reading: {
    title: 'Reading',
    openIn: 'Open Documents In',
    openInA11y: 'Default document mode',
    modes: { read: 'Read', research: 'Research', rememberLast: 'Remember Last' },
    footer:
      '“Remember Last” reopens documents in the mode you used last, Read or Research. Research mode shows the Research rail in a side panel beside the document. Read mode hides the rail so you can just read. The rail toggle inside a document always wins for that document.',
    citations: 'Citations',
    citationStyle: 'Citation Style',
    citationFooter: 'Used when you copy or share a citation. New collections start with it too, and each can choose its own.',
    /** The kit's names for the styles in Settings (`CitationStyle.displayName`). */
    styles: { historyAtState: 'History at State (Recommended)', chicago: 'Chicago', turabian: 'Turabian' },
  },

  // ─── Admin ────────────────────────────────────────────────────────────────
  /**
   * Administration (PLAN's S20d), the web's own, since the Mac has one user and no admin: its panes,
   * Status, Jobs, Users, Backups and Keys, their lists, an admin's changes to the accounts, and the
   * recovery actions SPEC names, erasing a user's research and resetting the index; what a user's
   * research holds is named in the export sheet's words (Settings ▸ Data's `types`).
   */
  admin: {
    title: 'Administration',
    link: 'Admin',
    panes: 'Administration',
    loading: 'Loading…',
    stale: (detail: string) => `This may be out of date, since it could not be read again: ${detail}`,
    notAdmin: 'Administration is for admins, and your account does not hold the role.',
    userDataOff:
      'This server keeps no user data (FRUS_USER_DATA is off), and its administration lives in the user store: use frus-teams on the server instead.',
    yes: 'Yes',
    no: 'No',
    cancel: 'Cancel',
    never: 'Never',
    /** A time the server gave, in the browser's own zone. */
    time: (text: string) => new Date(text).toLocaleString('en-US', { dateStyle: 'medium', timeStyle: 'short' }),
    bytes: (count: number) =>
      count >= 1_048_576 ? `${(count / 1_048_576).toFixed(1)} MB` : count >= 1_024 ? `${Math.round(count / 1_024)} KB` : `${count} bytes`,
    status: {
      title: 'Status',
      server: 'Server',
      version: 'Version',
      mode: 'Mode',
      modes: { import: 'Import: an index exported from the Mac', standalone: 'Standalone: the server keeps its own library' },
      auth: 'Sign-in',
      auths: { none: 'None: one user, on this machine', header: 'Through a proxy that signs people in', local: 'Accounts of this server’s own' } as Record<string, string>,
      started: 'Running since',
      index: 'Index',
      readiness: 'State',
      noIndex: 'No index is served.',
      served: (volumes: number, catalogue: number, documents: number) =>
        `${volumes.toLocaleString('en-US')} of the catalogue’s ${catalogue.toLocaleString('en-US')} volumes, ${documents.toLocaleString('en-US')} documents`,
      volumes: 'Volumes served',
      indexVersion: 'Index version',
      indexVersions: (index: number, supported: number) =>
        index === supported ? String(index) : `${index}, where this server serves ${supported}`,
      exported: 'Exported',
      exportedBy: (version: string, build: string) => `by FRUS Explorer ${version} (${build})`,
      store: 'User store',
      stores: { sqlite: 'app.db, SQLite', postgreSQL: 'PostgreSQL' },
      migration: 'Migration',
      migrations: (at: number, latest: number) => (at === latest ? `${at}, this build’s` : `${at} of ${latest}`),
      backups: 'Backups',
      backupsDaily: (daily: number, kept: number) => `${daily} daily ${daily === 1 ? 'backup' : 'backups'} kept, of ${kept} at most`,
      backupsAt: (hour: string, zone: string) => `Each day at ${hour}, ${zone}`,
      backupsNewest: 'Newest',
      backupsNone: 'None yet: the first is taken once the store holds research.',
      backupsHost: 'Copied to the host’s folder',
      backupsRemote: 'Sent to a remote',
      backupsSent: 'Newest sent',
      backupsSentNone: 'None yet: the server sends each backup once it’s taken.',
      backupsSendFailed: 'Last send',
      backupsService: 'The user store is a PostgreSQL database, whose backups are its database service’s.',
      keys: 'Stored keys',
      keyFile: 'Key file',
      keysStored: (count: number) => (count === 1 ? '1 key stored' : `${count.toLocaleString('en-US')} keys stored`),
      jobs: 'Jobs',
      jobsNone: 'No job is running.',
      jobsQueued: (count: number) => (count === 1 ? '1 waiting' : `${count} waiting`),
      recovery: 'Recovery',
      reset: 'Reset the Index…',
      resetLead:
        'Removes the index this server serves, so that it waits for an export in /data/import, as at its first start. Search stops until one is imported; the reader keeps working from the TEI files, and nobody’s research changes.',
      resetStandalone:
        'Empties the index and indexes every volume of the library into it again, one after another, in a job that Jobs follows. Search answers over what is indexed meanwhile, and nobody’s research changes.',
      resetMessageStandalone:
        'The server empties its index and indexes every volume in its library again. Search finds less until the indexing ends, which takes about as long as the library’s first indexing did. Nobody’s notes, highlights or other research change.',
      upkeep: 'Index upkeep',
      upkeepLead:
        'Compacting gives the disk back the room that removed and re-indexed volumes left in the index; search waits while it runs. Checking runs SQLite’s quick check and both full-text indexes’ own, while search answers. Each is a job that Jobs follows.',
      indexFile: 'Index file',
      indexRoom: (file: string, reclaimable: string) => `${file}, of which ${reclaimable} is free space a compaction would give back`,
      // The app's words for its Storage pane's line under the index's size (`IndexCompaction.subtitle`).
      compactAvailable: (reclaimable: string, percent: number) => `${reclaimable} of this is free space left by reindexing — ${percent}% of the file.`,
      compactBlocked: (reclaimable: string, required: string) => `${reclaimable} could be reclaimed, but compacting needs about ${required} of free space first.`,
      compact: 'Compact the Index',
      compactQueued: 'The compaction is queued as a job: Jobs follows it.',
      check: 'Check the Index',
      checkQueued: 'The check is queued as a job: Jobs follows it.',
      resetTitle: 'Reset the index?',
      resetMessage:
        'The server stops serving its index and removes it, with the index the last import replaced. Search stops until you copy an export into /data/import. Nobody’s notes, highlights or other research change.',
      resetConfirm: 'Reset',
      resetQueued: 'The reset is queued as a job: Jobs follows it.',
    },
    jobs: {
      title: 'Jobs',
      lead: 'Long work runs as a job, one at a time, in the order asked for: an index imported from /data/import, a JSON export imported into someone’s research, an index reset, and the library’s downloads and indexing. A job stops between two of its steps when it is cancelled.',
      caption: 'The jobs the server holds, newest first',
      empty: 'No jobs yet.',
      job: 'Job',
      state: 'State',
      progress: 'Progress',
      askedBy: 'Asked by',
      queued: 'Queued',
      started: 'Started',
      finished: 'Finished',
      actions: 'Actions',
      kinds: {
        indexImport: 'Index import',
        researchImport: 'Research import',
        projectLeads: 'Suggested Next',
        indexReset: 'Index reset',
        libraryDownload: 'Library download',
        libraryIndex: 'Library indexing',
        libraryRemove: 'Library removal',
        indexCompact: 'Index compaction',
        indexCheck: 'Index check',
        indexReviews: 'Reviews recorded in the index',
        indexCorrections: 'Corrections applied to the index',
        teiComparison: 'Comparison with the TEI folder',
        wordCloud: 'Word Cloud count',
        zoteroSend: 'Send to Zotero Library',
      } as Record<string, string>,
      states: { queued: 'Waiting', running: 'Running', succeeded: 'Finished', failed: 'Failed', cancelled: 'Cancelled' },
      stopping: 'Stopping at its next step',
      theServer: 'The server',
      percent: (fraction: number) => `${Math.round(fraction * 100)}%`,
      cancel: 'Cancel…',
      cancelA11y: (job: string) => `Cancel ${job}`,
      cancelTitle: 'Cancel this job?',
      cancelMessage:
        'A job waiting leaves the line at once. A job running stops before its next step, and what it had not finished is not kept.',
      cancelConfirm: 'Cancel Job',
      keepRunning: 'Keep It',
      cancelled: (job: string) => `Cancelled ${job}.`,
      stopAsked: (job: string) => `${job} stops before its next step.`,
    },
    /** Administration ▸ Library (PLAN's S21c): a Standalone server's volumes and their downloads. */
    library: {
      title: 'Library',
      lead: 'The volumes this server keeps, in /data/volumes, each downloaded from the address the catalogue names and kept only once its length and hash are those GitHub’s listing gives, with its figure images. A download is a job, which Jobs follows: it stops between two volumes when it is cancelled, and goes on volume by volume when the server starts again after a restart stopped it. The volumes a download brings are then indexed, in a job of their own, which search reads as each volume is stored.',
      sideload: 'Side-Load a Volume',
      sideloadLead:
        'A volume’s TEI file from elsewhere, of 64 MB at most, named after the volume, as frus1969-76v99.xml: the server checks it as FRUS Explorer does, keeps it in the library and indexes it. A volume the catalogue does not list is described by its own header, and its citations say that this server cannot confirm it is published.',
      sideloadFile: 'TEI file',
      sideloadButton: 'Side-Load',
      sideloadChoose: 'Choose a volume’s TEI file first.',
      sideloading: (file: string) => `Sending ${file}…`,
      sideloadTooLarge: (size: string) => `The file is ${size}: a side-load takes 64 MB at most.`,
      sideloaded: (volume: string) => `${volume} is side-loaded: its indexing is queued as a job, which Jobs follows.`,
      sideloadedMark: 'Side-loaded',
      // Check for Corrections and Update (PLAN's S21f), in the app's Keeping Current's words.
      keepingCurrent: 'Keeping Current',
      keepingCurrentFooter: 'Updating re-downloads and re-indexes a volume. Your notes, highlights, tags, and summaries are preserved.',
      checkCorrections: 'Check for Corrections',
      checkingCorrections: 'Checking…',
      checkCorrectionsHelp: 'Compares this server’s volumes with the published copies, and lists any that differ',
      upToDate: 'All downloaded volumes are up to date',
      upToDateDetail: 'This server’s volumes in its catalog match their published copies.',
      differing: (count: number) =>
        count === 1
          ? 'One downloaded volume differs from its published copy.'
          : `${count.toLocaleString('en-US')} downloaded volumes differ from their published copies.`,
      update: 'Update',
      updateA11y: (volume: string) => `Update ${volume}`,
      updateAll: 'Update All',
      sideloadedCopy: 'An admin added this copy from a file. Update replaces it with the published volume.',
      updateQueued: (subject: string) => `The update of ${subject} is queued as a job, which Jobs follows: its indexing follows it.`,
      updateWaits: 'Its corrected file waits to be indexed again, which the indexing after a download does, and Index asks for.',
      // After an Update, in the app's words, of every user's research on this server.
      afterUpdate: 'After an Update',
      noChanges: 'No changes waiting',
      noChangesDetail: 'There are no changes from volume updates to review.',
      changesWaiting: 'Updates changed documents',
      changesTotals: (changed: number, volumes: number) =>
        `${changed === 1 ? '1 document' : `${changed.toLocaleString('en-US')} documents`} changed in ${volumes === 1 ? '1 updated volume' : `${volumes.toLocaleString('en-US')} updated volumes`}.`,
      /** How many of the changed documents carry anyone's research: one changed document is "it", and none of several is said in words. */
      changesCarried: (changed: number, annotated: number) =>
        changed === 1
          ? annotated === 0
            ? 'It doesn’t carry research on this server.'
            : 'It carries research on this server.'
          : annotated === 0
            ? 'None of them carry research on this server.'
            : annotated === 1
              ? '1 of them carries research on this server.'
              : `${annotated.toLocaleString('en-US')} of them carry research on this server.`,
      changedBody: (count: number) => `${count.toLocaleString('en-US')} with changed text`,
      changedApparatus: (count: number) => `${count.toLocaleString('en-US')} with changed footnotes, source note, or heading`,
      changedVanished: (count: number) => `${count.toLocaleString('en-US')} no longer in the volume`,
      changedAnnotated: (annotated: number, changed: number) =>
        `${annotated.toLocaleString('en-US')} of ${changed === 1 ? '1 changed document' : `${changed.toLocaleString('en-US')} changed documents`} ${annotated === 1 ? 'carries' : 'carry'} research`,
      /** A volume none of whose changed documents carry research, which the app's list leaves out. */
      changedAlone: (changed: number) =>
        changed === 1 ? '1 changed document, with no research on it' : `${changed.toLocaleString('en-US')} changed documents, with no research on them`,
      afterUpdateFooter:
        'When a volume update changes a document that carries someone’s research (a note, tag, highlight, quotation, collection, summary, or Archives Visit), that person’s Research page lists it under “Changed by an update” until they review it. A change leaves these counts once everyone whose research is on the document has reviewed it, or, on a document no one annotated, once anyone has.',
      // Import mode's comparison of the served index with the TEI folder (SPEC's import step 5), the web's own.
      teiCheck: 'The TEI folder against the index',
      teiCheckRunning: (done: number, total: number, volume?: string, waiting = false, recheck = false) =>
        `${recheck ? 'Comparing the volumes whose TEI file changed since the last comparison' : 'Comparing the index with the TEI folder'}: ${done.toLocaleString('en-US')} of ${total.toLocaleString('en-US')} volumes${waiting ? ', going on once the jobs waiting have run' : volume ? `, now ${volume}` : ''}.`,
      teiCheckDone: (checked: number, changed: number) =>
        changed === 0
          ? `The index matches the TEI folder in all ${checked.toLocaleString('en-US')} volumes compared.`
          : `${changed.toLocaleString('en-US')} of the ${checked.toLocaleString('en-US')} volumes compared have a document whose TEI changed after the export was indexed.`,
      teiCheckLead:
        'Each document of the export is indexed again from the TEI folder, as FRUS Explorer indexes it, and compared with the export’s record of it, so that a document whose TEI changed after the Mac indexed it is listed for review, as an update’s is.',
      teiUnchecked: (volume: string, reason: string) => `${volume}: ${reason}`,
      upgrade: (to: number, count: number) =>
        count === 1
          ? `Re-indexing for index version ${to}: one volume is still to go, while search answers.`
          : `Re-indexing for index version ${to}: ${count.toLocaleString('en-US')} volumes are still to go, while search answers.`,
      leadImport:
        'This server serves an index exported from the Mac, and reads its volumes from the TEI folder mounted at /data/volumes, which it never writes. The library downloads in Standalone mode.',
      fromGitHub: 'Volumes come from GitHub’s HistoryAtState/frus repository, and their figure images from history.state.gov.',
      fromMirror: 'Volumes and their figure images come from the mirror this server’s operator names (FRUS_LIBRARY_MIRROR).',
      count: (count: number, word: string) => `${count.toLocaleString('en-US')} ${word.charAt(0).toLowerCase()}${word.slice(1)}`,
      statuses: {
        notDownloaded: 'Not downloaded',
        queued: 'Waiting to download',
        downloading: 'Downloading',
        downloaded: 'Downloaded',
        indexing: 'Indexing',
        indexed: 'Indexed',
        failed: 'Failed',
      },
      importStatuses: { downloaded: 'In the TEI folder', notDownloaded: 'Not in the TEI folder' },
      shows: {
        notDownloaded: 'Not downloaded',
        queued: 'Waiting or downloading',
        downloading: 'Downloading',
        downloaded: 'Downloaded',
        indexing: 'Indexing',
        indexed: 'Indexed',
        failed: 'Failed',
      },
      downloadAll: 'Download All',
      downloadAllNote: (count: number) =>
        `Every volume not downloaded: ${count.toLocaleString('en-US')} of the catalogue’s, less any GitHub’s listing no longer names.`,
      allDownloaded: 'Every volume of the catalogue is downloaded.',
      allWaiting: (count: number) =>
        count === 1 ? 'The one volume not downloaded waits for its download.' : `The ${count.toLocaleString('en-US')} volumes not downloaded wait for their download.`,
      queued: (subject: string) => `The download of ${subject} is queued as a job: Jobs follows it.`,
      queuedPlain: 'The download is queued as a job: Jobs follows it.',
      indexAll: 'Index All Waiting',
      indexAllNote: (count: number) =>
        count === 1
          ? 'One volume is downloaded and not indexed, or its last pass did not index it.'
          : `${count.toLocaleString('en-US')} volumes are downloaded and not indexed, or their last pass did not index them.`,
      noneWaitsForIndex: 'No volume waits to be indexed.',
      indexing: (volume: string) => `Indexing ${volume}: Jobs follows it.`,
      indexingWaits: 'An indexing job waits: Jobs follows it.',
      index: 'Index',
      indexA11y: (volume: string) => `Index ${volume}`,
      indexQueued: (subject: string) => `The indexing of ${subject} is queued as a job: Jobs follows it.`,
      indexQueuedPlain: 'The indexing is queued as a job: Jobs follows it.',
      filter: 'Find a volume',
      show: 'Show',
      showAll: 'All volumes',
      shownCount: (shown: number, all: number) =>
        shown === all ? `${all.toLocaleString('en-US')} volumes` : `${shown.toLocaleString('en-US')} of ${all.toLocaleString('en-US')} volumes`,
      caption: 'The catalogue’s volumes, with what this server holds of each',
      volume: 'Volume',
      state: 'State',
      file: 'File',
      actions: 'Actions',
      indexedWithoutFile: 'Its file is not downloaded, so the reader cannot open its documents: Download brings it.',
      indexedWithoutFileHere: 'Its file is not in this server’s folder, so the reader cannot open its documents.',
      askedBy: (user: string) => `Asked for by ${user}`,
      figures: (count: number) => (count === 1 ? '1 figure image' : `${count.toLocaleString('en-US')} figure images`),
      catalogueSize: (size: string) => `${size} in the catalogue`,
      download: 'Download',
      downloadA11y: (volume: string) => `Download ${volume}`,
      downloadAgain: 'Download Again',
      downloadAgainA11y: (volume: string) => `Download Again ${volume}`,
      remove: 'Remove…',
      removeA11y: (volume: string) => `Remove ${volume}`,
      removeTitle: (volume: string) => `Remove ${volume}?`,
      removeMessage:
        'Its file and figure images are deleted from /data/volumes, and the reader can no longer open its documents until it is downloaded again.',
      removeMessageIndexed:
        'Its documents leave the index, in a job that Jobs follows, and then its file and figure images are deleted from /data/volumes: search, Browse and the reader no longer have it until it is downloaded again.',
      removeConfirm: 'Remove',
      keep: 'Keep It',
      removed: (volume: string) => `Removed ${volume}.`,
      removalQueued: (volume: string) => `The removal of ${volume} is queued as a job: Jobs follows it.`,
      removing: 'Being removed, in a job: Jobs follows it.',
      removeSideloaded: 'The catalogue does not list it, so only a side-load of its file brings it back.',
    },
    /** Administration ▸ Corrections (PLAN's S21g), the web's own: the log of the corrections curators made, newest first. */
    corrections: {
      title: 'Corrections',
      lead: 'The corrections curators made to the index everyone shares on this server, newest first: who made each, when, and whether the index holds it yet.',
      empty: 'No curator has corrected the index on this server.',
      caption: 'The corrections, newest first',
      when: 'When',
      who: 'Who',
      what: 'Correction',
      state: 'Index',
      asNote: (document: string) => `${document} reclassified as an editorial note`,
      asDocument: (document: string) => `${document} reclassified as a document`,
      restored: (document: string) => `FRUS’s classification of ${document} restored`,
      merged: (a: string, b: string) => `${a} and ${b} merged`,
      separated: (a: string) => `${a} separated`,
      mergeUndone: (a: string, b: string) => `The merge of ${a} and ${b} undone`,
      separationUndone: (a: string) => `The separation of ${a} undone`,
      applied: 'Applied',
      waitingExport: 'Waits for the next export',
      waitingJob: 'Waiting',
    },
    /**
     * Administration ▸ Semantic (PLAN's S27b), opening with Search Model: the app's section (Settings ▸
     * Meaning Search, `SemanticModelSection`) in a server's words, whose model is in its image, with
     * nothing to download or remove. SemanticMirrorParityTests holds the mirrored lines to the app's.
     */
    semantic: {
      title: 'Semantic',
      searchModel: 'Search Model',
      /** The app's `settings.model.present.detail`, "Downloaded and verified — %@ on this device.", in a server's words. */
      present: (size: string) => `In the image and verified — ${size} on this server.`,
      notVerified: 'In the image, and not the model the bundled vectors were made with: this server cannot search by meaning with it.',
      notRead: 'In the image; its digest has not been read.',
      missing: 'Not in the image: this server cannot search by meaning.',
      /** The app's `settings.model.unavailable.detail`, in a server's words. */
      unavailable: 'This server cannot use the search model. Nothing is wrong with its library.',
      /** The app's `settings.model.path.label`. */
      modelFile: 'Model File',
      size: 'Size',
      /** A size in decimal megabytes, as the app's section and its footer give the model's, 310 MB. */
      megabytes: (bytes: number) => `${Math.round(bytes / 1_000_000).toLocaleString('en-US')} MB`,
      bytes: (count: number, published: boolean) =>
        `${count.toLocaleString('en-US')} bytes${published ? ', the length the app publishes' : ', where the app publishes 309,855,456'}`,
      digest: 'SHA-256',
      digestVerified: 'The digest the bundled vectors’ index names.',
      digestOther: (named: string) => `The bundled vectors’ index names ${named}.`,
      licence: 'Licence',
      engine: 'Engine',
      engineLine: (commit?: string) => `llama.cpp’s llama-server${commit ? `, commit ${commit}` : ''}`,
      engineMissing: (path: string) => `None at ${path}.`,
      encoder: 'Encoder',
      states: {
        off: 'Off: FRUS_ENCODER is off, so it never starts, and this server offers no search by meaning.',
        unavailable: 'On, and it cannot start.',
        idle: 'On, and idle: it starts at the next search by meaning.',
        starting: 'On, and starting.',
        stopping: 'On, and stopping.',
      } as Record<string, string>,
      loaded: (since: string, memory?: string) => `On, and loaded since ${since}${memory ? `, holding ${memory}` : ''}.`,
      stops: (at: string, minutes: number) => `It stops at ${at} unless another search comes, ${minutes} minutes after the last, and gives back its memory.`,
      queries: 'Searches',
      queryCount: (queries: number, starts: number) =>
        `${queries.toLocaleString('en-US')} ${queries === 1 ? 'query' : 'queries'} embedded since the server started, in ${starts.toLocaleString('en-US')} ${starts === 1 ? 'start' : 'starts'}`,
      problem: 'Problem',
      /** The app's `settings.model.footer`, in a server's words: its model is in the image, never downloaded. */
      footer:
        'Meaning searches rank documents by what an AI model detects your question to mean. The model, Google’s EmbeddingGemma 2, is 310 MB in the image and runs entirely on this server. The feature is experimental.',
      /**
       * Match Files (PLAN's S26c): the app's section of that name (`SemanticStorageSection`, with
       * `SemanticStorageReport`'s sentences) in a server's words, whose match files, a shard of the vectors a volume,
       * are all in its image: nothing to download or remove. The server checks every one before it answers, so its
       * Problems say so, where the app's list is what it has noticed. SemanticStorageMirrorParityTests holds the
       * mirrored lines to the app's.
       */
      vectors: {
        /** The app's `settings.vectors.header`. */
        header: 'Match Files',
        generation: 'Generation',
        generationLine: (name: string, made: string) => `${name}, made on ${made}`,
        model: 'Model',
        modelLine: (model: string, native: number, dimensions: number) => `${model}, its ${native} dimensions cut to ${dimensions}`,
        documents: 'Documents',
        documentsLine: (documents: number, volumes: number) =>
          `${documents.toLocaleString('en-US')} in ${volumes.toLocaleString('en-US')} volumes`,
        /** The app's `settings.vectors.downloaded.label`, "Downloaded": the server's match files are in its image. */
        held: 'In the Image',
        /** The app's `settings.vectors.downloaded.value`, "%lld of %lld", and `.detail`, "%@ of %@ on this device.". */
        heldLine: (held: number, published: number, bytes: string, publishedBytes: string) =>
          `${held.toLocaleString('en-US')} of ${published.toLocaleString('en-US')} — ${bytes} of ${publishedBytes} on this server.`,
        /**
         * A size as the app's section writes one, `ByteCountFormatter`'s file style: decimal units, whole bytes and
         * kilobytes, megabytes to one place and larger units to two, a fraction of zero left out, and Zero KB for none;
         * the server's `SemanticStorageWords.fileSize`, which the command writes.
         */
        fileSize: (bytes: number) => {
          if (bytes <= 0) return 'Zero KB';
          if (bytes < 1_000) return `${bytes.toLocaleString('en-US')} ${bytes === 1 ? 'byte' : 'bytes'}`;
          const units: [string, number, number][] = [
            ['KB', 1e3, 0],
            ['MB', 1e6, 1],
            ['GB', 1e9, 2],
            ['TB', 1e12, 2],
          ];
          let chosen: [string, number, number] = ['KB', 1e3, 0];
          for (const unit of units) {
            if (bytes >= unit[1] * 0.9995) chosen = unit;
          }
          const text = (bytes / chosen[1]).toLocaleString('en-US', { minimumFractionDigits: 0, maximumFractionDigits: chosen[2] });
          return `${text} ${chosen[0]}`;
        },
        /** The app's `settings.vectors.problems.label`. */
        problems: 'Problems',
        /** The app's `settings.vectors.problems.none.v2` and `.some`, whose list is partial; the server's is whole. */
        problemsCaption: (count: number, checked: number) => {
          const found =
            count === 0
              ? 'The server found no problems.'
              : count === 1
                ? 'The server found a problem with 1 match file.'
                : `The server found problems with ${count.toLocaleString('en-US')} match files.`;
          const scope =
            checked === 0
              ? 'The image holds none of the match files the bundled manifest names.'
              : `It checked ${checked === 1 ? 'the one match file' : `all ${checked.toLocaleString('en-US')} match files`} in its image against the bundled manifest.`;
          return `${found} ${scope}`;
        },
        refusedCaption: 'The match files this server refused, by volume',
        volume: 'Volume',
        why: 'Why',
        missing: 'Missing',
        /** The server's own words for each listed, `SemanticStorageWords.missing`. */
        missingLine: (count: number, named: string[]) =>
          `${count.toLocaleString('en-US')}: ${named.join(', ')}${count > named.length ? ` and ${(count - named.length).toLocaleString('en-US')} more` : ''}. The file isn’t in the image.`,
        /** The app's `settings.vectors.unavailable.label` and `.detail.v2`, in a server's words. */
        unavailableLabel: 'Not available',
        unavailable:
          'This server can’t match documents by subject, so Meaning searches and the semantic matches in Related Documents aren’t available. Nothing is wrong with its library.',
        /** The app's `settings.vectors.footer.v4`, in a server's words: each volume's match file is in the image. */
        footer:
          'The server can find documents on the same subject even when they use none of the same words. Each volume needs a small extra file for this, its match file, which the image holds for every volume. Meaning searches need these files, and so do the semantic matches in Related Documents. The feature is experimental, and how well it works on nineteenth-century material is not yet established.',
      },
    },
    users: {
      title: 'Users',
      leads: {
        local: 'Each person signs in with an account of this server’s own. An admin makes each account and gives the person its first password.',
        header: 'People sign in through the proxy in front of this server, which keeps their accounts: a user is made the first time it names them. FRUS_ADMIN_USERS names the admins.',
        none: 'This server has no sign-in: it has one user, owner, who holds every role.',
      } as Record<string, string>,
      caption: 'The users this server holds, by name',
      name: 'Name',
      displayName: 'Display name',
      role: 'Role',
      roleA11y: (name: string) => `Role of ${name}`,
      setRole: 'Set Role',
      setRoleA11y: (name: string) => `Set Role of ${name}`,
      roles: { reader: 'Reader', curator: 'Curator', admin: 'Admin' },
      lastSignIn: 'Last sign-in',
      account: 'Account',
      active: 'Active',
      disabled: 'Disabled',
      noPassword: 'No password',
      actions: 'Actions',
      disable: 'Disable…',
      enable: 'Enable',
      disableA11y: (name: string) => `Disable ${name}`,
      enableA11y: (name: string) => `Enable ${name}`,
      password: 'Set Password…',
      passwordA11y: (name: string) => `Set Password for ${name}`,
      erase: 'Erase Research…',
      eraseA11y: (name: string) => `Erase Research of ${name}`,
      add: 'Add an Account',
      addName: 'Name',
      addDisplayName: 'Display name (optional)',
      addRole: 'Role',
      newPassword: 'Password',
      confirmPassword: 'Password again',
      passwordRule: 'At least 15 characters.',
      mismatch: 'The two passwords differ.',
      addAction: 'Add Account',
      added: (name: string) => `Made ${name}’s account.`,
      changed: (name: string) => `Changed ${name}’s account.`,
      disableTitle: (name: string) => `Disable ${name}?`,
      disableMessage: 'They are signed out at once and cannot sign in until an admin enables the account. Their research is kept.',
      disableConfirm: 'Disable',
      passwordTitle: (name: string) => `Set a password for ${name}`,
      passwordMessage: 'They are signed out everywhere, and sign in with the new password, which you give them.',
      passwordSave: 'Set Password',
      passwordSet: (name: string) => `Set ${name}’s password.`,
      eraseTitle: (name: string) => `Erase the research of ${name}?`,
      eraseLoading: 'Counting what they hold…',
      eraseHolds: (name: string) => `${name} holds, on this server:`,
      eraseNothing: (name: string) => `${name} holds no research on this server.`,
      eraseMessage:
        'All of it is erased, and cannot be brought back but from a backup. Their account, its role and its password stay as they are.',
      eraseChanged: 'What they hold changed since it was counted, so nothing was erased. Here is what they hold now.',
      eraseConfirm: 'Erase',
      erased: (name: string, count: number) =>
        `Erased ${count.toLocaleString('en-US')} ${count === 1 ? 'record' : 'records'} of ${name}’s research.`,
      storedKeys: 'Stored Keys',
      /** The verdicts on semantic matches (S26d), which an erasure removes with the research. */
      semanticFeedback: 'Semantic Match Verdicts',
      /** The sends to Zotero that stopped part-way (S35b), which an erasure removes with the research. */
      stoppedZoteroSends: 'Stopped Zotero Sends',
      /** When each member of a team last ran each of its saved searches (S38b), which an erasure removes too. */
      teamSearchRuns: 'Team Search Runs',
      inboxItems: 'Copies Waiting in an Inbox',
      holding: (count: number, name: string) => `${count.toLocaleString('en-US')} ${name}`,
    },
    /**
     * Administration ▸ Teams (PLAN's S38b), the web's own: the teams, each with its members, a new team with its first
     * manager, a team renamed, and a team deleted after a question that names what it holds, as Erase Research… names it.
     */
    teams: {
      title: 'Teams',
      leads: {
        local: 'A team keeps research that its members share. You make each team with its first manager, who needs an account on this server.',
        header:
          'A team keeps research that its members share. You make each team with its first manager. If the server doesn’t hold that person yet, it makes their user under the name you give.',
        none: 'This server has no sign-in, so it has no teams. A team needs people who sign in, through a proxy or with accounts of the server’s own.',
      } as Record<string, string>,
      reads: 'You see each team’s name and members here. You can read a team’s research only as one of its members.',
      caption: 'The teams on this server, by name',
      empty: 'There are no teams on this server yet.',
      name: 'Name',
      members: 'Members',
      actions: 'Actions',
      roles: { viewer: 'Viewer', editor: 'Editor', manager: 'Manager' },
      /** A member as the list names them: their display name, with their name on the server where the two differ. */
      named: (displayName: string, id: string) => (displayName === id ? id : `${displayName} (${id})`),
      member: (name: string, role: string) => `${name}, ${role}`,
      rename: 'Rename…',
      renameA11y: (name: string) => `Rename ${name}`,
      /** Another manager beside those the team has (S39c), someone in it already or new to it. */
      manage: 'Add a Manager…',
      manageA11y: (name: string) => `Add a Manager to ${name}`,
      manageTitle: (name: string) => `Add a manager to ${name}`,
      manageMessage: 'A member you name becomes a manager. Someone who isn’t in the team yet joins it as one.',
      manageField: 'Manager’s name',
      manageSave: 'Add Manager',
      managed: (name: string, team: string) => `${name} is now a manager of ${team}.`,
      managesAlready: (name: string, team: string) => `${name} is already a manager of ${team}.`,
      /** Under a team none of whose managers can sign in, as each says beside its name. */
      noManager: 'None of this team’s managers can sign in, so no one can run it. Add another manager.',
      delete: 'Delete…',
      deleteA11y: (name: string) => `Delete ${name}`,
      make: 'Make a Team',
      makeName: 'Name',
      makeManager: 'First manager',
      managerLocal: 'The name of their account.',
      managerHeader: 'The name the proxy signs them in by.',
      makeAction: 'Make Team',
      made: (name: string) => `Made the team ${name}.`,
      renameTitle: (name: string) => `Rename ${name}`,
      renameField: 'New name',
      renameSave: 'Rename',
      renamed: (from: string, to: string) => `Renamed ${from} to ${to}.`,
      deleteTitle: (name: string) => `Delete the team ${name}?`,
      deleteLoading: 'Counting what the team holds…',
      deleteHolds: (name: string) => `${name} holds, on this server:`,
      deleteNothing: (name: string) => `${name} holds no research on this server.`,
      deleteMessage:
        'The team and all of its research are deleted, and can’t be brought back but from a backup. Its members keep their own research and their accounts.',
      deleteChanged: 'What the team holds changed since it was counted, so nothing was deleted. Here is what it holds now.',
      deleteConfirm: 'Delete Team',
      deleted: (name: string, count: number) =>
        `Deleted the team ${name}, with ${count.toLocaleString('en-US')} ${count === 1 ? 'record' : 'records'} of its research.`,
    },
    backups: {
      title: 'Backups',
      lead: (hour: string, zone: string) =>
        `The server backs up its user store every day at ${hour}, ${zone}, and keeps the newest seven, beside the copies it takes before a migration or a restore. frus-teams backup takes one now.`,
      leadPlain: 'The server backs up its user store every day, and keeps the newest seven, beside the copies it takes before a migration or a restore.',
      service: 'The user store is a PostgreSQL database: its backups are its database service’s, and the server takes none.',
      download: 'Download the Newest Backup',
      downloadNote: 'One tar archive: the newest daily backup and a manifest of what it holds. No backup holds the key file the stored keys are sealed under.',
      caption: 'The backups and copies the server keeps, newest first',
      empty: 'No backup yet: the first is taken soon after the store holds research.',
      name: 'Backup',
      kind: 'Kind',
      kinds: { daily: 'Daily', beforeMigration: 'Before a migration', beforeRestore: 'Before a restore' },
      taken: 'Taken',
      size: 'Size',
      migration: 'Migration',
      onHost: 'On the host',
      /** S36a: the remote FRUS_BACKUP_REMOTE names. */
      remote: (name: string) =>
        `The server also sends each daily backup to ${name}, which keeps each for as long as its own retention rule says.`,
      sent: 'Sent',
    },
    /** S36a: a send to the remote that failed, in Status and in Backups. */
    sendFailed: (name: string, time: string, reason: string) =>
      `${name} couldn’t be sent to the remote at ${time}. It stays on this server, which tries again an hour later. ${reason}`,
    keys: {
      title: 'Keys',
      lead: 'The instance’s NARA Catalog key serves each user who has no key of their own. Users keep their own in Settings ▸ Keys.',
      removeMessage: 'The server forgets the instance’s key: a user with no key of their own then has none.',
    },
  },
} as const;
