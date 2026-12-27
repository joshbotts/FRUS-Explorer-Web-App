# Installing FRUS Explorer for Teams

FRUS Explorer for Teams runs as one container on a Mac or a Linux host. It serves a research database exported from FRUS Explorer on a Mac or, in [Standalone mode](#standalone-mode), one it makes itself from the volumes it downloads. The steps below set it up for one person on one machine: the server listens on this machine's 127.0.0.1 only, and asks no one to sign in. For more people, give it [accounts](#accounts) of its own, or a reverse proxy that signs people in, as [Signing in through the proxy](#signing-in-through-the-proxy) sets out; each person then keeps research of their own.

**What it does:** the server imports an export, checks it and serves it, with a browser interface at http://localhost:8080. There you can browse the series, search it by keywords or by meaning, read and cite its documents, annotate them, gather them in collections and export those, and open the app's analytics and its maps. [6. Browse, search, read, cite and tag](#6-browse-search-read-cite-and-tag) goes through it all.

## What you need

- **Docker with Compose.** On a Mac, Docker Desktop, Podman Desktop or Colima; Docker Desktop needs a paid subscription in larger organisations. On Linux, Docker Engine with the Compose plugin. This guide uses `docker compose`; it was tested with Docker Desktop 4.93.
- **About 15 GB free for Docker:**
  - the image is about 915 MB, a download of about 570 MB, with the app's data files, search by meaning's model, 310 MB of it, and every semantic vector, 162 MB (see [Semantic](#semantic));
  - the index for the full corpus is 2.9 GB;
  - an import needs room for the export and a copy while it is checked;
  - a later import keeps the previous index for rollback, so a re-import needs about four times the index while it runs;
  - an export made with your notes, summaries and tags needs about twice the index more while the server removes them from its copy, about 20 GB in all for the full corpus.
- **Memory.** Importing and serving the full corpus used about 130 MB, and the reader levelled off at about 170 MB over the largest volumes, so Docker Desktop's default allocation is plenty. With twenty people searching, reading and writing at once the server used about 600 MB, and with fifty about 650 MB; what is left of Docker's memory keeps the files it reads most at hand. A search ordered by date, or read in its timeline, holds up to 7,500 results, half as many as the app's search window since 1.1.1, and the server keeps the last two such searches: by estimate, up to about 40 MB more. It also keeps the pages and counts of the last four searches, a few megabytes at most, and for Search Within These Results the last four lists held, a keyword search's up to its 7,500 results, and the last four searches within them: by estimate, up to about 80 MB more at the most, and far less for a search by meaning's hundred. For Related Documents' shared words it keeps the words its tagger read in the documents it read last, up to 500,000 of them: by estimate, about 20 MB more at the most. Search by meaning's encoder holds about 450 MB more while it runs, which it stops doing three minutes after the last search by meaning ([Semantic](#semantic)). The semantic map holds a few megabytes once read, and keeps the last four slices laid out, each 3 MB.
- **A FRUS Explorer research export** from a Mac running a build that matches the server's index version: 81 on `edge` today, at which FRUS Explorer 1.1.1 (1867) indexes, and 78 on the release `:1.1-1865`, at which FRUS Explorer 1.1 (1865) does, on the App Store since 13 December 2026. The builds before that one index earlier: TestFlight's 1.1 (1864) at 77, and FRUS Explorer 1.0 (1861), the App Store's build until then, at 75, as did its last TestFlight build, 1.0 (1823). The earlier TestFlight builds index at 74, 1.0 (1812), or 71, 1.0 (1776) and 1.0 (1787). Until you update the app, serve an export from 1.1 (1865) with the release `:1.1-1865`, and one from 1.0 (1861) with the release `:1.0-1861`, which serves index version 75. Both releases are under the image's earlier name ([Releases](#releases)). The server refuses any other version and says which it needs. On the Mac, **Settings ▸ System ▸ Data & Recovery** says under **Export Research Database…** which version a copy will carry: *The copy will carry index version 81.*
- **The TEI volumes**, which the reader renders documents from. Without them the server still imports and serves the index.

## 1. Get the Compose file

```bash
mkdir ~/frus-teams
```

```bash
cd ~/frus-teams && curl -fsSLO https://raw.githubusercontent.com/joshbotts/FRUS-Explorer-Web-App/main/compose.yaml
```

The data lives in a Docker volume named after this folder (`frus-teams_frus-data`), so keep using the same folder.

## 2. Point it at the TEI volumes

The server mounts a folder of TEI volumes read-only. Settings go in a file named `.env` beside `compose.yaml`.

**On a Mac with FRUS Explorer,** use the app's own folder, which holds the TEI files and the figure images:

1. Let Docker Desktop read FRUS Explorer's data, which macOS keeps from other apps. In **System Settings ▸ Privacy & Security ▸ Files & Folders** (macOS 27), find **Docker** and turn on **FRUS Explorer** beneath it. Docker is listed there only after it has tried to read the folder. If it is missing, carry on to step 3. If macOS asks, allow it. If `docker compose up -d` fails with "operation not permitted" on the `Volumes` path, turn the setting on here and run the command again.
2. Write the path into `.env`:

```bash
echo "FRUS_TEI_DIR=$HOME/Library/Containers/bottsywattsy.FRUS-Explorer/Data/Library/Application Support/FRUSExplorer/Volumes" > .env
```

**On Linux, or a Mac without FRUS Explorer,** clone the TEI volumes from the Office of the Historian's repository. A shallow clone fetches the current files only, about 3 GB; the full history is 14 GB. It has the same TEI XML as FRUS Explorer downloads, but not the figure images.

```bash
git clone --depth 1 https://github.com/HistoryAtState/frus.git
```

```bash
echo "FRUS_TEI_DIR=$PWD/frus/volumes" > .env
```

Without `FRUS_TEI_DIR`, Compose mounts an empty `tei` folder beside `compose.yaml`, and the reader has no volumes to render.

## 3. Start the server

**On Linux,** first make the folder that receives a copy of each daily backup of your research, and let the server's user write to it (on a Mac, Docker Desktop makes it):

```bash
mkdir backups && sudo chown 10001:10001 backups
```

```bash
docker compose up -d
```

```bash
curl -s -w '  %{http_code}\n' http://localhost:8080/readyz
```

It answers `"step":"waiting_for_export"` with status `503`: the server is running and has no index yet. `curl http://localhost:8080/healthz` answers `{"status":"ok"}` whenever the server is up.

## 4. Export the research database on the Mac

In FRUS Explorer, open **Settings ▸ System ▸ Data & Recovery ▸ Export Research Database…**; the line under it names the index version the copy will carry, which must be the server's (81 on `edge` today, 78 on the release `:1.1-1865` and 75 on `:1.0-1861`, both releases under the image's earlier name, as [Releases](#releases) says). Leave **Include My Notes, Summaries, and Tags** off, and bring your research with the app's JSON export instead: see [Bring your research from the Mac](#bring-your-research-from-the-mac). With it on, the server keeps your writing in your research data before it serves the index, but the index holds only part of it: for each document one block of its notes, joined, and its newest summary, and your tags. The full corpus exports to about 2.9 GB.

## 5. Import it

Copy the file into the server's drop zone, with your export's path in place of the example:

```bash
docker compose cp ~/Documents/frus-index.sqlite frus:/data/import/
```

The server waits until the copy has finished, then checks the export and installs it. Follow it with:

```bash
curl -s -w '  %{http_code}\n' http://localhost:8080/readyz
```

`/readyz` names each step as it goes, then answers `200` when the index is open, saying how many documents and volumes it serves. On an Apple silicon Mac, the full corpus was ready about 40 seconds after the copy began.

| Step | What the server is doing |
| --- | --- |
| `waiting_for_export` | Waiting for a file in the drop zone, or for one still being copied |
| `copying_export` | Copying the export beside the live index |
| `checking_format` | Checking that it is a FRUS Explorer research export |
| `checking_versions` | Checking the index and FTS schema versions |
| `checking_writing` | Checking that it holds no notes, summaries or tags, or, for an export made with them, reading them |
| `stripping_writing` | For an export made with your notes, summaries and tags: removing them from the copy with FRUS Explorer's own steps, each named as the app names it |
| `applying_corrections` | Giving the copy the corrections curators made on this server ([A curator's corrections](#a-curators-corrections)); a server that keeps none leaves it out |
| `checking_integrity` | Checking the database and both full-text indexes |
| `moving_writing` | For an export made with your notes, summaries and tags: keeping them in your research data |
| `installing_index` | Making the copy the live index, keeping the old one for rollback |
| `opening_index` | Opening the index read-only |
| `indexing_library` | A Standalone server compacting its index, or emptying it for a reset: search answers again once that is done, and the reader opens documents meanwhile ([Standalone mode](#standalone-mode)). While it only indexes, the step stays `ready` and search answers; a new one says `waiting_for_export` until its first volume is indexed |
| `ready` | Serving the index |

`curl http://localhost:8080/api/v1/status` shows the versions, the index's document and volume counts, and the last import's outcome: for an export made with your writing, what was kept in your research data. While an index is served, a new import runs behind it, and `/readyz` stays `200`, so follow a re-import there.

Once an index is served, the server also compares it with the TEI folder: it reads each volume's file and holds it to the export's record of the file FRUS Explorer indexed the volume from, which an export from FRUS Explorer 1.0 (1823) on keeps, at index version 75. A volume whose file is that file is unchanged. A volume whose file is another, or of which the export records none, has its documents hashed as FRUS Explorer's indexer does, and a volume whose hashes differ from those the export records is indexed again from its file, as FRUS Explorer indexes it, so that a document whose TEI changed after the Mac indexed it, as when the folder holds a corrected volume the Mac has not indexed, is listed for review, as an update's is: on the Research page of each user who annotated it, under **Changed by an update**, and with a banner in the reader. It is a job of the server's queue. The first comparison after an import reads every volume's file once: under a second for 24 unchanged volumes on an Apple-silicon Mac under Docker Desktop, and about four seconds for all 553, more when the files are read cold after a start. Each volume whose file is not the one the export indexed takes about half a second more there, to compare its documents, and each that differs about as long again as indexing it. After each volume it gives way to any other job, such as another import or a user's Suggested Next, and goes on afterwards from where it stopped, after a restart too. Later, when a volume's file in the TEI folder changes, as after a `git pull`, only that volume is compared again. A server upgraded from a release that compared every volume's documents compares its export afresh once, at its first start. If an admin cancels the comparison in **Admin ▸ Jobs**, or it stops at an error, it goes on at the server's next start. The findings are kept in `/data/tei-check/`. **Admin ▸ Library ▸ After an Update** says how far it has gone, and **Admin ▸ Jobs** lists its jobs. The export itself is never written.

The installed export is removed from the drop zone, so you can delete your own copy or keep it. Restarting the server copies nothing: the index stays in the volume.

## 6. Browse, search, read, cite and tag

Open http://localhost:8080 in a browser.

- **Browse** lists the 553 volumes of the published catalogue. Type a title or volume number in the box above them to narrow the list, or choose a subseries, or show only the volumes this server indexes. A volume shows its sections: from the index when it holds them, otherwise read from the volume's TEI. A section lists its documents. The index names the documents it holds; the others are named by their number, or a preface or other prose section by its title, and the reader opens them from the TEI. Where a section prints text of its own outside its documents and sections, such as a meeting's list of those present or a footnote on its heading, the section lists it first, as **Read** and the section's title, as the app does; the reader opens it, and its **Previous** and **Next** lead to the text before and after it. The index holds these rows, so a volume this server has not indexed lists none. A volume's list of sources shows, as the app's does, the editors' note on them, the archival collections the volume drew on, nested as the volume prints them, each with its link to the National Archives Catalog where the files the image carries resolve it and its NARA entry numbers, and the published sources; **Collapse All** and **Expand All** close and open its branches. The index holds these rows too.
- **Clusters**, among Browse's axes after **All Volumes**, lists the regions of the app's semantic map, largest first, each with its four most distinctive words, its count and its eras' histogram, as the app's Browse does. A region lists its documents, 500 at a time with **Show more**, a section a volume, those of a volume this server serves opening in the reader; **See on the semantic map** opens the map on it, and **Save as Working Corpus**, where the server keeps user data, saves its first 15,000, as the app does.
- **People**, among Browse's axes, lists everyone the indexed volumes' lists of persons name, as the app's People browser does: by letter, each with what the volumes say of them, their years and how many documents mention them, and a mark where another person may be the same one. Type a name to narrow the list, in any spelling a volume prints, its words in any order and with or without their accents: “Chou En-lai” finds Zhou Enlai, and the row shows the spelling that was found. A name opens its sheet: the volumes' description; the life years, the name authority's, with a year it lacks from the Department's register of principal officers and chiefs of mission, and the authority's role; **Subjects**, the subjects of the volumes that mention them, each opening the list of volumes that cover it, which opens a volume's page; **Find all mentions**, a search of the documents that mention them, and **View on VIAF** and **View on Wikidata** where the authority knows them; and **Career**, their posts in the register, where it has them. A curator also merges two people and separates a record from one there: see [A curator's corrections](#a-curators-corrections).
- **Search** takes the app's query language: **Search syntax**, under the box, sums it up. The results come best first, with the exact count, and the filters narrow them by kind of document, date, front matter and person. **Person** lists the people a name finds as you type it, by any spelling a volume prints, and choosing one keeps the documents that mention them. **Sort** reads them by **Relevance** or by date, **Date ↑** oldest first or **Date ↓** most recent first, with undated documents last. A search keeps its 7,500 most relevant results, where the app keeps 15,000 since 1.1.1, so a larger match is read by date within those, and the results say so. Each result names its volume and, unless its title already begins with it, its document number, then its dateline, or for a result that prints none, such as a chapter of an older volume, the day or span of days the index dates it by, as the app's search does. A search you replace with another stops on the server at once, as the app's does, so the new one does not wait behind it. Over the whole corpus, a search for an exact word (`=word`) reads every document that holds a word with the same stem, and answers in under two seconds. The server keeps a search's page and count a while, so the concordance of the page reads the page it found, and another page of the search does not count it again.
- **Search by**, over the box, chooses **Keywords** or **Meaning**, as the app's picker does, where the server searches by meaning, which it does unless its encoder is turned off ([Semantic](#semantic)); a search opens on Keywords, and the address keeps the choice. **Meaning** ranks documents by what a question in your own words means, across the whole series, by the app's own engine over the model and the vectors in the image: the hundred closest matches, each with its **Semantic match** percentage, under a strip that says what a search by meaning is and what it could not rank. Inside a working corpus it ranks every document of the corpus the server holds. The filters, the order, the pages, **Checklist** and **Save as Working Corpus…** work as for a keyword search; the readings, the facets and **Search in** are the keyword search's. The closest matches in volumes this server does not serve are listed apart under the results, each opening its volume's page in **Browse**. The trail records a search by meaning as one, and a working corpus saved from it says it holds a Meaning search's closest matches.
- **Search within these results**, as in the app: over a Meaning search's closest matches, **Find Words in These Matches** holds the list and finds words in it, keeping in their order the matches that contain them; over a keyword search's results or a browse, **Rank These Results by a Question** holds them and orders them by a question, the closest first and any it cannot rank last, and over a search past its 7,500 most relevant results it ranks every result of the search and lists the closest 7,500. The row that names the held list takes **Search by**'s place, with **Swap**, which turns the two searches round, and **✕**, which shows the list again as it was. A search within a list is not saved as a search, but **Save as Working Corpus…** keeps its results, and the trail records it with the list it ran within. The list lasts while the tab is open, and the address names it, so a link or a reload holds it again.
- **Semantic matches (experimental):** a keyword search that finds nothing lists, under the term that found nothing, the documents nearest to its words in meaning across the whole series, which read none of your filters, as the app's do, wherever the server searches by meaning.
- **Your own writing** is searched with the documents, as in the app. **Search in**, first among the filters, chooses **Documents**, **Notes** and **Summaries**, each a button that turns it on or off: your notes, and the summaries of your documents, the AI's and your own. **My Tags**, among the filters, lists your tags; switch one on and the search keeps the documents that carry it, and every tag switched on. Opened, it counts each tag over the results. The filter shows as a **Tags** token, which clears it, and each result shows the first three of its tags. The facets, the Query Inspector's counts and the readings count your writing too. A search reads only your own: behind a proxy that signs people in, everyone searches their own, and a search sent to another address than `FRUS_PUBLIC_URL`'s reads no one's.
- **Saved searches, working corpora and scopes** are kept as in the app, each yours alone. **Save this search**, beside the search box, names a search and keeps it whole; **Saved searches** lists them, newest first, and marks one that finds more than when you last ran it, with how many more, **+N since last run**. Choose one to run it again. **Delete** asks first, and says which smart collections the search supplies. A saved search that filters by a tag filters by the other once you merge that tag into another. Once the tag is deleted the search finds nothing, and **Search Without It** runs it without the tag that once, leaving it as you saved it. A saved search for a person goes on finding that person as volumes are added and removed and people are merged, and finds nothing while no volume here names them. It knows them by their name and by their entry in one volume's list of persons. A link holds only their number and name, so it can find someone else of that name, and can find nothing once the person is merged into another. A saved search has the same limits once that volume is removed, or if it was saved before this release. **Save as Working Corpus…**, beside the readings, keeps the documents a search shows as a fixed set, which **Browse ▸ Working Corpora** lists and opens by volume, and which **My Working Corpora**, among the filters, searches inside, named over the results. There **Select** chooses corpora to make a new one from, as the app does: **Combine…**, **Documents in Common…** and **Subtract…**, which asks which corpus keeps its documents. On a corpus's page **Select** chooses its documents, a volume at a time with **Choose All** or one by one, for **Save the Chosen as a Corpus…** or **Save the Rest as a Corpus…**. Each asks before it saves, says what the new corpus holds and how much of it this server indexes, and leaves the corpora it was made from as they were; one that would hold nothing says why, and nothing is saved. A corpus's page opens its **Word Cloud**. **Browse ▸ My Scopes** keeps sets of volumes you assemble: **New Scope**, then **Add Volumes…**; **My Volume Scopes**, among the filters, fills the volume filter with the scope's volumes this server indexes.
- **Projects and the history** are kept as in the app, each yours alone. **Settings ▸ Projects** makes, names, merges and deletes projects; the **Project** picker in the header chooses the one you work in, which **Project Home** shows: its research question, what is filed under it and recorded while it was active, its **Focus subjects**, chosen from the app's subjects, with those the volumes you work in suggest, its focus tags, the **Suggested Next** leads, the documents most related to those the project collects, notes and tags, which the server finds again on **Refresh** and after an import, each with the opening of its document's text, and its recent activity. Every document you open and every search you run is recorded, under the project you work in, and **Research ▸ History** lists them, as **Settings ▸ Research Sessions ▸ Session Log** groups them into sessions; **Log Research Sessions** there stops the recording, and **Delete Recorded Sessions…** deletes it. **Settings ▸ Data ▸ Export Query Log as a Method Appendix** writes every search you ran as the app's method appendix, a Markdown table and a CSV. **Settings ▸ Reading** keeps the citation style and the mode documents open in, and **Settings ▸ Tags** and **Projects** the order of your tags and projects, each yours wherever you sign in; an export from the Mac brings its synced settings.
- **Collections** are kept as in the app, each yours alone. **Collections**, in the header, lists them, the most recently changed first, those of the project you work in with **Show All** for every one; **New Collection** names one and opens its editor, **Duplicate** copies one, and **Delete…** deletes one after asking. In the editor, **Add** adds documents, found by a search of the index or in a volume, a section heading, a note block with the notes' formatting, your highlighted passages as excerpts, and the nine apparatus blocks. Each row's **⋯** menu moves it up or down, indents or outdents a heading, to three levels, and removes it; **Sort by Date** orders the documents across the collection or within each section; **Configure** on a document sets how it is exported, each **Default** saying what it comes to, with a **Title override** and a **Date line** under it, and, at **Selected passages**, which of its highlighted passages print; **Section defaults** on a heading sets its section's, whether its documents print their headnotes among them; **Same Settings for Others…**, on a document's menu, gives its export settings to the other documents you choose, never a title, date line or headnote; and **Collection settings** holds the name; step 1, **Documents**, with the app's six templates, named for what they do, **Summaries** among them once a document of the collection has a summary, and the settings each writes, what each document prints; under them **Your Templates**, those you save with **Save as Template…**, here or in the app, listed for every collection on this server, each with **Rename…** and **Delete Template** in its menu; step 2, **Apparatus**, a tick for each block, with what its volumes give it, the shortcuts that set them, the contents list, the word cloud and what an export adds, and under the two steps the one tap that adds the blocks suggested for the documents' template; the title page and introduction; **Citations & wording**, the notes' citation style and the collection's own words for its labels; and **Page**, whether each document starts a new page or runs on, and whether the Word file numbers its pages. **Excerpt**, in the reader's selection bar, keeps the passage selected in a collection you choose. Beside **Contents**, the preview shows the collection as its HTML export prints it, the first 20 documents until **Render All**; a narrow window shows one or the other, under **Outline** and **Preview**. In the preview, a contents row or a cross-reference to a document of the collection goes to its place, and a link outside the collection, as to history.state.gov, opens in a new tab. The preview is built again a moment after a change; while the keyboard is in it, it waits until you leave it. **Export…**, in the editor or first on the collection's row in **Collections**, opens on the format the collection last exported as in that browser, and saves the collection as HTML, Word, BibTeX or RIS, the app's files, after checking each excerpt it quotes against its document; **Research ▸ History** lists each export while research sessions are logged. Its **Send to Zotero Library** sends the collection's documents to your Zotero library, in a Zotero collection of its name, with your tags and research notes, once a Zotero key is stored in Settings ▸ Keys, and without one saves the RIS file, as the app does. The server sends them in the background, and the row says each step as it goes, with any wait Zotero asks for. A send that stops part-way, as when Zotero is down, can be finished for 12 hours: **Finish Sending to Zotero Library** sends the rest into the same Zotero collection, and nothing twice. **Export…** saves a `.fruscollection` file too, the app's own, with your notes only when **Include my research notes** is on, and **Import Collection…**, in **Collections**, makes a collection of one, a file the Mac app wrote among them. **Collection settings ▸ Link to Saved Search…** makes a smart collection, whose documents are the saved search's results in the preview and each export, and **Create Static Snapshot**, on its row in **Collections**, freezes them as an ordinary collection. **Configure** on a document holds its headnote, whose **Edit** writes your own. An export draws no word cloud, a document of a volume your folder of volumes lacks prints as its citation, and a document set to **Summary only** needs a summary stored. **PDF**, first in **Export…**, needs the server's PDF service, which [PDF export](#pdf-export) starts.
- **Archives Visits** are kept as in the app, each yours alone. **Archives Visits**, at the top of **Research**, lists your plans, the most recently changed first, and **New Archives Visit** makes one under the project you work in. A plan's **Targets** are the archival records its documents' source notes and footnotes point to, worked out by the app's own code, under each repository with its visit-planning links, each given a tier, a note or **Exclude from Packet**; its **Documents** are the documents that seed it, each with its two switches. **Add to Archives Visit**, in **Source Explorer**'s Source Note, under **Archival Neighbors**, in a collection's record's **In Your Library** and in a collection editor's **Add** menu, adds documents to a plan or makes one with them, and **Plan a Visit**, on **Project Home**, opens the project's plan or makes one from its documents. **Export packet** opens the plan's packet, the app's own text: each repository's visit-planning links, targets and inquiry draft, with your topic sentence, **Copy inquiry draft** for each repository, **What to Include**, and what the packet covers; **Save as Text** saves it, and **Save as PDF** too while the server has its PDF service ([PDF export](#pdf-export)).
- **Checklist**, beside the readings, hides each result you mark reviewed, or open, until you turn it off, a page at a time with **Mark Page Reviewed** and **Undo**. Like the app's, it lasts as long as the browser tab, and nothing of it is kept on the server.
- **The Query Inspector**, under the filters, shows what the query compiles to as you type it. The ▾ button beside it, named **Show term detail**, lists each term with its tags and how many indexed documents hold it, and **Count each term in scope…** counts each within the filters. A search that finds nothing names the term that matched nothing.
- **Facets**, beside the results, break the whole match down by year, volume, person, document type, archival provenance and subject, each counted when you open it. Choose years or volumes to include or exclude, then press **Apply**; a person, a type or a subject narrows the search at once. A year, a person or a subject shows as a token above the results, which clears it, and a type sets the Document type filter.
- **Reading**, beside **Sort**, shows the results as a **List**, a **Timeline**, a **Concordance** or **Collocates**, as the app's search window does:
  - the **Timeline** counts by year the results the search keeps, as a **Chart**, whose counts are all in the **Table of the counts** beneath it, or as a **List** of each year's documents, in the order **Sort** gives them. Results with no date are left out, and counted. When a search reaches the 7,500 results it keeps, it says that its shape is theirs, not the whole match's;
  - the **Concordance** lines up every occurrence of the search's words in the page of results on screen, each between the words either side of it, and **Align by** orders the lines by what comes before the word, what follows it, the date or the volume. A line opens its document. On a narrow screen the lines scroll sideways. A phrase, a prefix or an exact word may match a document without giving it a line, and the concordance says how many did;
  - **Collocates** lists the words the search's matches keep company with, across every result the search keeps, less those Checklist Mode hides: the words **Within** 5, 10, 20 or 50 words of each match, a word near two matches counted once, ranked against the corpus reference the server's tagger counted (see [Language](#language)) by **Evidence**, how sure the difference is, or by **Concentration**, how many times more often the word appears here, each word with that multiple, its count near the matches and corpus-wide. Above the list it says which results it read and where it stopped, and a word opens a search for it. It counts words as your Word Cloud settings do, their minimum length, plurals, markings and **Hide common diplomatic words**, though not the words you hide from clouds, and says so when a setting makes the reference incomparable.
- **A result** opens the document in the reader, with **Previous** and **Next** for its neighbours in the volume, **Text Size**, **Reading Width** and **Open on history.state.gov**. **Reading Width**, as in the app's Settings, sets how long the lines may grow: **Narrow**, **Standard** or **Wide**, about 70, 90 or 130 characters a line at Medium text in Chrome, where the app, drawing in Safari's engine, gives about 77, 100 or 145; Standard to begin with; a narrow window, or Cite open beside the document, makes them shorter. **Appearance**, at the top, follows the system or stays light or dark. Each choice is kept in this browser.
- **Links in a document** work as they do in the app:
  - a cross-reference opens the document it names, or the note in it, and **Back** returns to the document you were reading. A note is brought into view and highlighted for a moment, as in the app;
  - a person's name opens a card with their entry from the volume's list of names and, once an export is imported, how many indexed documents mention them; a term opens its definition. **Done** or Escape closes the card;
  - a reference to a printed page, such as "p. 387", opens what is printed on that page, as the app does: the document the index places there or, where it places none, the section that begins on the page or prints it, such as a volume's Preface or Index. A line of a volume's own contents opens what begins on its page. In a volume this server has not indexed, the link opens the document FRUS Explorer's page map names. Where nothing opens, as on a blank page, or the map names no document, such as for the first page of a range across documents, the link opens the volume in **Browse**, which names the page and, where history.state.gov has it, offers it there;
  - a reference to a whole volume, such as "volume V", opens the volume in **Browse**. For a volume outside the catalogue, such as a microfiche supplement, the reader says so and offers its page on history.state.gov;
  - a reference that resolves nowhere opens an explanation;
  - a document in a volume this server does not have offers its page on history.state.gov.
- **Cite** opens the citation beside the document, in the History at State, Chicago or Turabian style. **Copy Citation** copies it as plain text, and **Copy URL** the document's address on history.state.gov. **Copy BibTeX** and **Copy RIS** copy its record for a reference manager such as Zotero, and **Save as .bib** saves the BibTeX as a file. The browser allows copying at http://localhost but not at another machine's address over plain http, so the panel then selects the text for you to copy. With a Zotero key stored in Settings ▸ Keys, **Send to Zotero Library** adds the document to your Zotero library, with your tags and research notes, as the app does. It says each step as it goes, with any wait Zotero asks for, and then what was added, with **View in Zotero**. A send that stops part-way says how far it got, and **Finish Sending to Zotero Library** sends the rest, for 12 hours.
- **Sources**, between **Cite** and **Graph**, shows where the document came from, as the app's Source Explorer does: its source note with its classification, what the note cites read by the app's own rules (a lot file's NARA series with NARA's facts about it, a decimal file's filing period, finding aids and scans, a presidential library's collection, a repository outside the National Archives and where its papers are, the rolls a document from before 1906 was likely filed in), the other indexed documents drawn from the same archival source, the collection the note names and the unprinted material its footnotes point at. **Archival Neighbors…** lists those documents in **This volume**, **This subseries** or **All volumes**, and a collection's name opens its record. Everything but the **NARA Catalog** section comes from the files the image carries. That section searches the National Archives Catalog for a lot file, a collection or a presidential library's papers, as the app does, once there is a NARA Catalog key: yours, from Settings ▸ Keys, or the server's own, which an admin stores in Administration ▸ Keys or gives it in `FRUS_NARA_API_KEY`. The server asks NARA for you and keeps each answer that found records for you alone for a day, so the same search of yours costs one call, and nothing tells another person what you searched; and it counts each person's requests to NARA with the server's key, at most 100 a day, a lot's search holding four, each request whatever NARA answers, so that one person cannot spend it for everyone; with `FRUS_AUTH=none` every visitor is one person, so the answers kept and the 100 are everyone's, and a server others reach keeps them apart only by signing them in. Your own key has NARA's limit alone.
- **Graph**, between **Cite** and **Related**, draws the document's cross-references as the app's graph does: the documents that cite it and those it cites, with **Depth** from one hop to three, widened to two when it has few, on a **Timeline** of their dates or as a **Network**. Teal nodes are archival material its footnotes cite that FRUS did not print, and a dashed node is in a volume this server does not hold. Click a node, or move to it with the arrow keys once the graph has the focus and press **Enter**, for its details, **Recenter** and **View Document**; the reference list beside the graph lists every document it draws. The graph's dates are in the container's time zone, `TZ`.
- **Related**, beside **Cite**, lists the documents most related to the one you read, as the app's Related Documents ranks them: by their archival provenance, the cross-references between them, their dates, where the editors placed them, the people they mention, their topics, their meaning, which the app's language model measured, and, once you raise it, their wording, with a chip for each reason: a row matched by meaning or by wording names up to three words it shares with the one you read, the rarest across the series first, counted by the server's own tagger, as the app's chip names them. **This volume**, **This subseries** and **All volumes** choose where to look, and **Adjust weights** tunes the reasons, which this browser keeps for the next list. A row matched by meaning has a **Feedback** menu with the app's two verdicts, **Semantic match: helpful** and **Semantic match: not useful**, which the server keeps for you, where it keeps user data; **Settings ▸ Data ▸ Semantic Match Feedback** counts them and saves them as the app's file, `frus-semantic-feedback.json`, to send to the address it names. Under the list, **Beyond your library** names the volumes this server does not serve that hold documents as near, some of those documents too, each opening the volume's page in Browse; with **This volume** or **This subseries** it looks past them, and a document it names in a volume the server serves opens itself. **Project Home** has the same under **Suggested Next**, for the documents the project gathers.
- **Analytics**, in the header, opens the app's analytics, each drawn from the app's own code over the served index or the data the app bundles, each chart with its table beside it, its CSV with the app's method block, and, where the app draws one, its figure as PNG or SVG: **Corpus Analytics** charts a term over the years, a decade, the volumes or the subseries, in documents or occurrences; **Person Analytics** ranks the people mentioned, follows up to five over time and draws the co-mention network around one, and a link to it stays with the people it names as volumes are added and other people are merged, within the limits a link to a search has; **Cross-Reference Analytics** ranks the most-referenced documents, with the degree distribution, the volumes' heat matrix and PageRank's landmarks; **Archival Analytics** ranks the archival collections the volumes drew on by era, draws a collection's co-citation network and the editors' hand-offs, and profiles the volumes you have indexed; **Chronology** lists a range of days, months or years, with their chart; **Word Cloud** draws a scope's cloud, each word sized by how often the scope uses it, with the ranked list beside it, whose words chart themselves in Corpus Analytics or open a search, and hide from this cloud, a lens or every cloud: the whole corpus, a subseries or a volume, from the clouds the server's own tagger counted once from the corpus (see [Language](#language)), and counted again from the index you serve when your settings are not the ones they were counted at; and a document, a collection, a tag, a saved search, a working corpus, a volume scope, a subject or a range of dates, which the server counts from the index with the same tagger, under your settings; a working corpus's cloud counts its documents in the volumes this server indexes, and says how many of them those are. Its lenses are the app's: All terms, Topics, Actions, Descriptors, Concepts and Sentiment, and People, Places and Organizations, which count the names the server's tagger finds (see [Language](#language)), from the index you serve for every scope, the corpus, a subseries and a volume too. A count of the corpus, a subseries or a subject runs as a job, which the page follows and Administration's **Jobs** lists; asking for another such count replaces the one you were waiting on, and the server keeps its latest counts for the next request while the index is served; **Series Maps** draws the app's three maps of the published series, one at a time as **Show** chooses, each under a header that says what it is drawn from, and each colored by region, era, whether this server serves its volume, or archival provenance, under a scope, which can be a president's term: the documents dated in it, in whatever volume. **Meaning** is the app's semantic map, every document where the app's map places it by the meaning of its language, with the regions' names; a region's card and a point's card, each document opening in the reader where the server serves it, and the regions' list over the map for the keyboard. With **Lasso** on, a drag around points gathers them, or a click at each corner of a shape and then at its first again, and **Save as Working Corpus** saves them, as a region's card saves its region; a point's card sets the two ends of an axis, its volume as **Axis: from here** or **…to here**, which lays the series out between the two volumes, with time up the side, until **Back to the map**, and lists the document's ten nearest in meaning among the volumes this server serves. **Timeline** draws every document dated to a single day from 1860 on, a row a decade and a column a day, each column's height the documents of its day against the series' busiest, with each decade's densest month shaded and its busiest day marked, and under a scope the series in grey beneath the scope's documents; the table beside it holds what it draws. A click on a decade opens the card of the nearest day with documents, as Enter on it opens its busiest day's: the day's documents, those in the scope first, each opening in the reader where the server serves it, and **Open in Chronology** around the day; the arrow keys move to the day before or after with documents, and Escape closes the card. **Cross-References** draws, over the map's points, a line for each reference from one document to another, those in footnotes apart from those in other text by their color, with the ten most cited named; a click on a document, or Enter on one of the ten, opens its card, with the documents it cites and those that cite it. **Meaning**, **Cross-References** and every network here move and zoom by the buttons above them as well as by a drag, the wheel or a pinch; the two maps also by keys, Shift with an arrow key to move and + and − to zoom. **Export** writes the shown map's CSV, with the app's method block, and its figure as PNG; and **About the Series** shows the four dashboards of the app's Research Guide: production and timeliness, geographic emphasis, archival sourcing and the administrations. On each of these but Chronology the scope is a button that opens its lists under a search field: type any words of a scope's name, or a volume's id, and only the scopes they match are listed, or open a folded list, such as **By Subject** or **By Volume**, in place. The reader's **Word Cloud**, beside **Cite**, opens the document's own cloud, and **Chronology**'s **Word Cloud for this range** the range's. **Size words by** **Distinctive** ranks a scope's words by how distinctive they are of it, the evidence that it uses them more than the corpus does, against the corpus reference the same tagger counted, each word with how many times more often it appears here and its two counts, the corpus, a subseries and a volume counted from the index you serve; it says why when it cannot rank, as when one of your Word Cloud settings makes the reference incomparable. **Settings ▸ Word Cloud** sets what the clouds count, as the app's pane does: the filters, the minimum word length and occurrences, and the hidden words of every cloud or of a lens, kept with your settings on the server, and the font and density, kept in this browser. A volume or a subseries the index holds none of shows the cloud counted from the corpus, your settings taking words out of it, and the page says which of yours it cannot show.
- **Citation Lookup**, from **Find by Citation** beside **Search syntax**, finds the documents a citation names, as the app's Citation Lookup does. **Paste Citation** takes a citation as it is written, in any of the app's own styles, a footnote's or an informal one (*FRUS 1961–63, vol. V, doc. 84*), or a history.state.gov link, and fills the **Parsed Fields** from it; you can change a field before you look it up, and **Return** in the citation looks it up. **Structured Entry** takes the fields as you type them. **Batch** takes a chapter's footnotes, split on their numbers, and lists each with what it found and a count of each kind above them, worst first with **Needs work first**, or as pasted; a note whose one answer is a document opens it. Each result says how it was matched, in the app's words: an exact match, by page, one of several documents on a page, or a best guess and why. A volume this server does not index is offered as a volume to download, as the app offers it: **View Volume** opens its page in **Browse**, which says what this server holds of it. Before an import, every volume a citation names is one of those. The form stays as you left it while you open documents from it, and in this browser tab.
- **Highlights**, as in the app: select text in a document and a bar above it offers the four colours, **Excerpt**, **Look Up in NARA** and **Note**; a colour makes a highlight, kept on the server, and **⇧⌘H** on a Mac, or **Ctrl+Shift+H** elsewhere, makes a yellow one, as the app's Highlight Selection ▸ Yellow does. **Alt+F10** moves into the bar, where the arrow keys choose a colour. Selecting text by keyboard needs the browser's caret browsing, **F7** in Chrome, Edge and Firefox; Safari has none. **Look Up in NARA**, in a footnote's bar too, which **Alt+F10** reaches there as well, reads the archival citations in the selection and the passage around it, as the app's sheet does: **Detected in This Passage** lists them, each with the series the bundled indexes already give it; choosing one fills the search, and **Search** asks the NARA Catalog, with a key as the **Sources** page asks it. **Central files identifier** lists NARA's finding aids for each filing period, with no key. Clicking a highlight asks **Remove Highlight**. A highlight made against an earlier version of the document's text is drawn in amber and answers no click, as in the app; the Research rail removes it.
- **Notes**, as in the app: **Note** in the bar, or **Add Note** in the Research rail, opens a new note on the document, and after you make a highlight the rail offers **Add Note to Highlight**, which links the note to it. The note's editor has the app's bold, italic, underline, text colour and link (**⌘B**, **⌘I**, **⌘U**, and **⌘K** for a link, or **Ctrl** elsewhere), and its **Formatting** switch, kept by this browser; its tags, its projects and the document's summaries, which **Insert into note** adds to it; and **Delete**, **Discard** (or **Escape**) and **Save**. A selection inside a footnote gets a bar with **Look Up in NARA** and **Note**. Notes keep their formatting as the Mac keeps it, so a note made on the Mac keeps its formatting here until you change its text.
- **Research**, at the top, opens the Research page, as the app's Research tab: every document you have annotated, with a note, a tag, a highlight, a collection, a summary or a place in a visit plan, under **All Research Documents**, then **Contains Notes**, and the documents of each collection, tag and highlight colour, each with its count. A document's row shows its volume, how long since you last annotated it, its summaries, its three newest highlights, its newest note, and its tags and collections; its title opens it. **Changed by an update**, there only while an update of a volume has changed a document you annotated, lists those you have not reviewed yet: each opens under a banner whose **Review…** shows what changed ([Standalone mode](#standalone-mode), Corrections). In a narrow window the categories come first, and **Categories** above a list goes back to them.
- **All Notes**, from the Research page, lists every note, newest first, filtered by project, tag or text, as in the app. A note opens its editor, and **Delete…** asks first.
- **Research**, beside **Cite**, opens the Research rail. Its **Summary** section shows the document's summaries, one at a time, newest first, with the app's arrows for older ones, each labelled AI summary, AI · edited or Yours; **Write a Summary** writes your own, which alone you can edit or delete. Its **Notes** section lists the document's notes, newest first, with **Add Note**; both are open until you close them, as in the app. Its **Highlights** section lists the document's highlights, each with its colour, which you can change there, as the app cannot, and **Remove…**, which asks as a click on the highlight does. Its **Tags** section, closed until you open it and then as you left it, as Highlights is, lists the document's tags: **×** takes one off, and **Add Tag** opens the tag picker. There **New Tag** makes a tag and switches it on, **Your Tags** switches the others on and off, **Done** gives the document the tags switched on, and **Cancel** deletes the tags you made there, as in the app. Its **Collections** section, closed until you open it, lists the collections that hold the document, each opening the collection's editor, and **Add to Collection** adds the document to the one you choose.
- **Settings**, at the top, lists your tags under **Tags**, and under **Data** counts what you have here under **Contents**, as the app's export sheet does, and offers **Export as JSON**, the file FRUS Explorer's own Export as JSON writes, and **Export Notes as Markdown**: one ZIP file of every note, each as the app's Markdown export writes it. **Data** also imports your research from the Mac: see [Bring your research from the Mac](#bring-your-research-from-the-mac) and [Take your research with you](#take-your-research-with-you). A tag opens its editor, to rename it, to merge it into another, which then carries its documents, or to delete it, which takes it off every document; **New Tag…** makes one. Tags are kept on the server, in its store in the Docker volume, so any browser on this machine sees the same ones; behind a proxy that signs people in, each person sees their own, from any browser they sign in from.
- **Settings ▸ Account**, on a server that signs people in, sets the name you show at the top of each page and among the members of each team you're in. Behind a proxy it is the name the proxy gives until you set one.
- **Teams**, once an admin or a manager has put you in one ([Administration](#administration)): a button in the header says where you are, **Your Own Space** or **Team:** and the team's name, and its menu lists both, with your role in each team. Choose one, and the same page opens there, once what you changed is saved. If something isn't saved or finished, the page stays open and says so: choose the space again to leave without it.
  - A team's space has the same screens, with what the team keeps in place of what you keep: its notes, tags, highlights, collections, projects and the rest. Every member reads them, and its editors and managers change them. A viewer's pages have no buttons for a change, and the header says **View only** after the team's name. What you keep in your own space stays yours alone.
  - Its pages have addresses of their own, under `/teams/`, so a link you send a teammate opens the same page for them, after they sign in. Someone outside the team is told that they aren't in it.
  - In a team, **Settings** lists the team's **Members**, **Tags**, **Projects** and **Data** first, then what is yours in every space. **Research ▸ History** stays yours alone, whichever space you read in.
  - **Members** lists who is in the team and what each can do, and has **Leave** for anyone but a team's only manager. There a manager also adds someone, by the name they sign in with, sets someone's role, and removes them. Behind a proxy, someone can be added before they first sign in; with accounts, they need one first. What a member added to a team stays in it when they go.
  - In the team's **Data** every member can save its notes as Markdown. A manager can also export and import its research as JSON, and erase it, after a question that names what it holds; the members stay in the team.
  - **Copy** puts a record of one space in another. **Copy to…** makes a copy in another of your spaces: your own, or a team's where you're an editor or a manager. **Send a Copy to…** sends one to someone in a team with you. A viewer can do both. They're in the **Copy** menu, or the record's own menu, of a note, a highlight, a summary, a tag, a collection, a saved collection template, a project, a saved search, a working corpus, a volume scope and an Archives Visit. What the record needs goes with it, and once the copy is made the app says what went along and what stayed. A collection's research notes stay unless you include them. After that, a change to one doesn't change the other.
  - **Inbox**, at the top of every page, has the copies teammates sent you. **Keep** adds one to your own space, and **Dismiss…** deletes it. A copy from a team goes, unless you've kept it, when you leave that team or it's deleted. You can't take back a copy you sent.
  - If you're removed from a team, or it's deleted, while one of its pages is open, the page says so. It shows nothing more of the team's, and keeps what you were writing, for you to copy before you leave the page or sign out. If your role changes, the page says what you can do now, once you've finished what you have open.

The address of every screen, search and document can be bookmarked or shared with another browser on this machine. Everything works from the keyboard, starting with **Skip to content**, the first stop of the Tab key. In Safari, Tab stops at links and buttons only once **Press Tab to highlight each item on a webpage** is on, under **Advanced** in Safari's settings; **Option-Tab** stops at them either way. What changes away from the keyboard's place, such as a page of results turned or a highlight made, is said to a screen reader. The app's text is as large as your browser is set to show it, and every screen fits a window 320 pixels wide, which is what one 1,280 pixels wide comes to at 400%; maps, tables, charts and the concordance's lines scroll within it.

### Bring your research from the Mac

Your notes, highlights, tags, summaries, projects, collections and the rest come from FRUS Explorer's JSON export, apart from the research database the server serves:

1. In FRUS Explorer, open **Settings ▸ System ▸ Data & Recovery** and turn on **Include AI-Generated Summaries** if you want your summaries too, then choose **Export as JSON**.
2. In the browser, open **Settings ▸ Data**, choose the file under **Import a JSON Export**, and press **Import**.

The import runs on the server and the pane follows it. Its report gives, for each kind of record, how many the file held, how many came in, how many replaced an older copy you had here, and how many were kept because the copy here was as new; and it says what a file from an older FRUS Explorer cannot carry. Each record keeps its id from the Mac, so importing the same file again changes nothing, and a later export brings only what changed. Nothing is deleted: a record you delete on the Mac stays here until you delete it here.

The server reads format versions 1 to 8. FRUS Explorer 1.1 writes version 8, which adds a collection's saved templates and its new settings, such as its citation style, and FRUS Explorer 1.0 (1861) writes version 7. A file of a later version is refused, and the server says which versions it reads.

The server imports by the rules FRUS Explorer's own Import from JSON… follows, the same code. A newer copy from an export of an earlier version replaces only what that version can carry, and what it cannot carry stays as you have it here, but for a note's formatting and a summary's author, which go with the text: an export before version 7 that replaces a note's text leaves the note plain text, since it cannot carry the new text's formatting, and an export before version 5 that replaces a summary's text leaves it an AI summary, since it cannot say who wrote it. Where such an export leaves the text as it was, the formatting and the author stay. The report counts each note and summary it changed so.

A research database exported with **Include My Notes, Summaries, and Tags** on brings less, and the server takes it only as a last resort: for each document one note, its notes joined into one block as the index keeps them, and its newest summary, with no prompt; and your tags, on the documents that carry them. The import's report, in `/api/v1/status`, counts them. The rail and All Notes say **From a research database** of each such note, and the Summary section of each such summary. A later export's block and summary replace the earlier ones, unless you changed the block here; a tag you have here keeps the name you have here; and what a JSON import already brought is not added again. A JSON import after a research database's brings your notes and summaries beside its blocks and summaries, which you can then delete: the summary's **Delete…** is offered for those, though you cannot edit them.

An export of format version 6, which FRUS Explorer wrote until the format reached version 7, and which the report names, carries no saved searches, working corpora, volume scopes, corrections, reviewed changes, Suggested Next leads or synced settings, no formatting of notes, and no structure of collections: a section heading, a note block or an apparatus block arrives as an entry the server keeps, which the collection's editor shows as an unsupported entry. A summary made with one of FRUS Explorer's own prompts arrives without its prompt's name, which the export does not carry.

### Take your research with you

**Settings ▸ Data ▸ Export as JSON** saves `frus-research-export.json`, the file FRUS Explorer's Export as JSON writes, at format version 8, which FRUS Explorer 1.1 writes, with what 1.1's collections add: everything you have here, each record under its id, with one key more, `frusExplorerLight`, which gives its own version and says whether the file holds your summaries and the server's corrections of its index. As on the Mac, the summaries come only with **Include AI-Generated Summaries** turned on, your own among them, but for a collection's headnotes, which come always. Imported into this server again, it changes nothing; imported into another, it brings everything it holds, but the corrections for someone who is not a curator there.

To bring your research back to FRUS Explorer, export it here, then in the app, 1.1 or later, on a Mac, iPhone or iPad, open **Settings ▸ System ▸ Data & Recovery ▸ Import from JSON…** and choose the file. FRUS Explorer 1.0 (1861) refuses a file at version 8: *This file was exported by a newer version of FRUS Explorer, at format version 8. Update the app to import it.* The app shows what it will add, what it will replace and what it already has, and what the file's `frusExplorerLight` key says, before it writes anything, and it imports by the same rules this server does: each record keeps its id, a record you have in both places keeps the newer copy, and nothing is deleted. Turn on **Include AI-Generated Summaries** here first to take your summaries with it.

### The API

Everything the browser shows comes from the API, which `curl` reaches too. A search takes the search box's text in `keywords`, with the app's query language, and answers with the exact count and the first page of results, best first:

```bash
curl -s 'http://localhost:8080/api/v1/search?keywords=NEAR(khrushchev+berlin,+10)&limit=5'
```

`curl -G --data-urlencode 'keywords=…'` writes the text safely. Each result's `snippet` marks the matches with `<b>` and is otherwise plain text, and `drawnDate` gives its date in words, which the browser shows for a result with no `dateline`. `sort=dateAscending` or `sort=dateDescending` pages the 7,500 results a search keeps by date. `/api/v1/search/inspect` takes the same parameters and shows what the query compiles to, with the Query Inspector's account of each term; `scopedCounts=true` counts each within the filters, and `emptyConjuncts=true` names the terms that match nothing. `/api/v1/search/timeline` counts by year the 7,500 results a search keeps, and `documents=true` lists each year's documents; `/api/v1/search/concordance` takes a search and its page, and gives each occurrence of its words on that page with the words either side, and the lines' order by each of the app's alignments.

The catalogue lists all 553 volumes, saying which the index holds and which have TEI in your folder, and each volume lists its documents in reading order:

```bash
curl -s 'http://localhost:8080/api/v1/volumes?subseries=1961-63&limit=3'
```

```bash
curl -s 'http://localhost:8080/api/v1/volumes/frus1961-63v06/documents?limit=5'
```

A volume's sections are in `structure` on `/api/v1/volumes/frus1961-63v06`, and `structureSource` says whether they came from the index or the TEI; `hasOwnText` marks a section whose own text the index holds. A section lists its documents, and that text's row in `ownText`:

```bash
curl -s 'http://localhost:8080/api/v1/volumes/frus1961-63v06/sections/comp1'
```

A document's page, as the reader renders it from the TEI folder, in `colorScheme` `light` or `dark`, `textSize` `small`, `medium`, `large` or `extraLarge`, and `readingWidth` `narrow`, `standard` (the default) or `wide`:

```bash
curl -s 'http://localhost:8080/api/v1/volumes/frus1961-63v06/documents/d1/html?colorScheme=dark' -o d1.html
```

The first document of a volume takes about half a second while the server parses the volume; the rest are immediate. The reader works without an index. Figure images come from FRUS Explorer's own folder of volumes, which holds them, and a collection's HTML and Word exports embed them; with a clone of HistoryAtState/frus, figures show a placeholder.

A document's citation, in `style` `historyAtState` (the default), `chicago` or `turabian`, as Markdown in `citation` and as plain text in `plainText`:

```bash
curl -s 'http://localhost:8080/api/v1/volumes/frus1961-63v06/documents/d1/citation?style=chicago'
```

What a link in a document's page leads to, given the link as the page writes it:

```bash
curl -s -G 'http://localhost:8080/api/v1/volumes/frus1961-63v06/documents/d1/link' --data-urlencode 'href=frusexplorer://person/p_KNS2'
```

Citation Lookup takes a citation's text, as Paste Citation does, and answers with the documents it may name, best first, each with the app's label for how it was matched:

```bash
curl -s -G 'http://localhost:8080/api/v1/citation-lookup' --data-urlencode 'text=FRUS, 1961–1963, vol. VI, doc. 1'
```

It takes Structured Entry's fields instead as `subseries`, `volumeNumber`, `partNumber`, `documentNumber` and `pageNumber`, and `/api/v1/citation-lookup/fields` shows what a text fills them with. A block of footnotes, sent as the form field `text`, is triaged note by note, up to 500 at a time:

```bash
curl -s 'http://localhost:8080/api/v1/citation-lookup/batch' --data-urlencode $'text=1. FRUS, 1961–1963, vol. VI, doc. 1.\n2. FRUS, 1961–1963, vol. V, doc. 84.'
```

Your tags, highlights, notes and summaries are under `/api/v1/me`. A change to them must carry the token `GET /api/v1/me` gives, in `X-CSRF-Token`, come from the server's own address, in `Origin`, and send JSON, as the browser does: a server with no sign-in is guarded so against other pages open in your browser. With the token in a variable:

```bash
token=$(curl -s http://localhost:8080/api/v1/me | sed -nE 's/.*"csrfToken":"([^"]+)".*/\1/p')
```

```bash
curl -s -X POST http://localhost:8080/api/v1/me/tags -H "X-CSRF-Token: $token" -H 'Origin: http://localhost:8080' -H 'Content-Type: application/json' --data '{"name": "Primary source"}'
```

`GET /api/v1/me/tags` lists them, and `PUT /api/v1/me/volumes/frus1961-63v06/documents/d1/tags` with `{"tagIds": [...]}` gives a document exactly those. `GET /api/v1/me/volumes/frus1961-63v06/documents/d1/highlights` lists a document's highlights, with the document's `renderingVersion`. A `POST` there with `{"startOffset", "endOffset", "colorTag", "renderingVersion"}` makes one over those offsets into the document's text, in that version of the text, and `PATCH` or `DELETE /api/v1/me/highlights/{id}` changes its `colorTag` or removes it. `GET /api/v1/me/notes` lists your notes, and `/api/v1/me/volumes/frus1961-63v06/documents/d1/notes` a document's, where a `POST` with `{"bodyText", "runs": null, "userTagIds": [], "projectIds": [], "selectedSummaryIds": []}` makes a plain one; `GET`, `PUT` and `DELETE /api/v1/me/notes/{id}` read, save and delete one, and `GET /api/v1/me/notes/export` gives every note as a ZIP of Markdown files. `GET /api/v1/me/volumes/frus1961-63v06/documents/d1/summaries` lists a document's summaries, where a `POST` with `{"responseText"}` writes your own. `GET /api/v1/search` searches your notes and summaries with the documents, unless `includeNotes=false` or `includeSummaries=false` says otherwise (`includeDocumentText=false` leaves the documents out), and with `userTagIds` keeps the documents that carry each of those tags of yours; each result's `userTagIds` are its tags. `GET /api/v1/me/search/tags`, with a search's fields, counts each of your tags over its results. `GET /api/v1/me/saved-searches` lists your saved searches, where a `POST` with `{"name", "search"}`, the search as `GET /api/v1/search`'s query string, saves one; `POST /api/v1/me/saved-searches/{id}/run` stamps a run of it and `POST …/{id}/freshness` says how many results it has gained since (`newResults`). `GET /api/v1/me/working-corpora` lists your working corpora, and `POST` there with `{"name", "search", "reviewed": []}` saves the results a search keeps as one; any search endpoint with `workingCorpusId` searches inside it. `GET /api/v1/me/volume-scopes` lists your scopes, where a `POST` with `{"name", "volumeIds"}` makes one and `PATCH /api/v1/me/volume-scopes/{id}` changes it. `GET /api/v1/me/projects` lists your projects and the one you work in, where a `POST` with `{"name"}` makes one, `PATCH` and `DELETE /api/v1/me/projects/{id}` change or delete one, its focus subjects among what a `PATCH` changes, `{"defaultSubjectTagIds": [...]}`, from the subjects `GET /api/v1/me/focus-subjects` lists, `PUT /api/v1/me/active-project` with `{"projectId"}` chooses the one you work in, null for none, and `GET /api/v1/me/projects/{id}/home` gives its Project Home. `GET /api/v1/me/collections` lists your collections, where a `POST` with `{"name"}` makes one; `GET`, `PATCH` and `DELETE /api/v1/me/collections/{id}` read, change and delete one, and `POST …/{id}/documents` with `{"documents": [{"volumeId", "documentId"}]}` adds documents at its end. `GET /api/v1/me/history` lists your trail, and `GET /api/v1/me/history/appendix?format=markdown` (or `csv`) gives the method appendix; `GET` and `PATCH /api/v1/me/preferences` read and set your synced settings, `{"researchLoggingEnabled": false}` among them. `GET /api/v1/search` with `reviewed`, each a result's `volumeId/documentId`, pages the results less those, as Checklist Mode does; a `POST` of the same query string as its body, `application/x-www-form-urlencoded`, takes a list longer than an address holds. A `POST /api/v1/me/import` with a JSON export as its body, `application/json`, imports it as a job and answers where to follow it, `GET /api/v1/me/import/{id}`, which gives the report once it is done. `GET /api/v1/me/export` gives the export, with `?includeGeneratedSummaries=true` your summaries too, and `GET /api/v1/me/export/contents` how many records of each kind it carries. A note's text may be 1 MiB, in a change of 4 MiB at most; an export 128 MiB; a working corpus's capture 1 MiB; any other change may be 64 KiB. The token lasts until the server restarts.

A team's research is under `/api/v1/spaces/{id}`, with the paths your own has under `/api/v1/me`, for its members alone, as the app's pages under `/teams/{id}/` ask for it. `GET /api/v1/me/spaces` lists the teams you're in, with your role in each, and `GET /api/v1/spaces/{id}` a team's members. A viewer reads; an editor also adds, changes and deletes, and refreshes Suggested Next; and a manager also makes a person a member or gives a member another role, `POST /api/v1/spaces/{id}/members` with `{"member", "role"}`, takes a member out, `DELETE /api/v1/spaces/{id}/members/{name}`, and exports, imports and erases the team's research, the last with `POST /api/v1/spaces/{id}/holdings/erase` and the counts that `GET /api/v1/spaces/{id}/holdings` gave, as `{"expected": {table: count}}`. A change to a member may also say how you last saw them, in `held`, their role or `none`, a removal as a parameter, and is refused if they have another role now. Any member but a team's only manager leaves it with `POST /api/v1/spaces/{id}/leave`. What one person reads, searches and exports there goes to their own history, and an import into a team leaves out what is one person's in the file, the history, the preferences and each saved search's last run, and the corrections of the index, and says so in its status's `leftOut`, which only the manager who made the import reads. Your history, preferences, keys, inbox and verdicts on semantic matches stay under `/api/v1/me`, whichever team you read in. `GET /api/v1/search`, the Word Cloud, Chronology and the other routes that read your own words read a team's instead when the request names the team in an `X-FRUS-Space` header.

`POST …/copies`, under `/api/v1/me` or `/api/v1/spaces/{id}`, copies a record of that space to another of yours, with `{"kind", "id", "space"}`: `space` is `me` or a team's id, and `kind` one of `note`, `highlight`, `summary`, `tag`, `collection`, `collectionTemplate`, `project`, `savedSearch`, `workingCorpus`, `volumeScope` and `visitPlan`. It answers with the copy's address, and with what became of all that the original holds or names. `POST …/sent-copies` with `{"kind", "id", "person"}` sends one to a teammate, by an `id` of `GET /api/v1/me/teammates`. A collection's notes go with either only where it says `"notes": true`. `GET /api/v1/me/inbox` lists what waits for you, `POST /api/v1/me/inbox/{id}/keep` adds a copy to your own space, and `DELETE /api/v1/me/inbox/{id}` dismisses it. `GET /api/v1/me/spaces` says how many wait, in `inbox`.

Each record an answer gives carries its `version`: a `number`, and who made the record and who changed it last, with when. A change that names the number it was made from, in an `X-FRUS-Record-Version` header, is refused if someone has changed the record since, you in another window among them: 409 `RECORD_CHANGED`, which says who and when, with the record's `version` as it now stands, and changes nothing. A change that names no version is made whatever the record's, as before. The app's pages name one, and keep what you wrote when theirs is refused. Neither a team's JSON export nor your own carries who made or changed a record.

An error names its cause in a `code`: `INDEX_NOT_READY` for a search before an import has finished, `EMPTY_QUERY` for a query with nothing left to search, `TEI_NOT_AVAILABLE` when the volume is not in your TEI folder, and `DOCUMENT_NOT_FOUND`, `SECTION_NOT_FOUND`, `VOLUME_NOT_FOUND`, `TAG_NOT_FOUND`, `HIGHLIGHT_NOT_FOUND`, `NOTE_NOT_FOUND` or `SUMMARY_NOT_FOUND` for an id the volume, the catalogue, your tags, highlights, notes or summaries lack, `SUMMARY_READ_ONLY` for a change to a summary you did not write here, `TOO_MANY_CITATIONS` for a block of more than 500 citations, `DOCUMENT_CHANGED` for a highlight asked for in a version of the document's text the server no longer has, `INVALID_EXPORT` for a file that is not a JSON export or whose records cannot be read, `UNSUPPORTED_FORMAT_VERSION` for an export newer than the server reads, `IMPORT_IN_PROGRESS` while another of your imports, or another into the same team, runs, or for the deletion of a team, or the erasure of its research, during one, `IMPORT_NOT_FOUND` for an import the server does not know, as after a restart, `BACKUP_NOT_FOUND` from `/api/v1/admin/backup` before the first backup, or with a PostgreSQL user store, and `ROLE_REQUIRED` for a request that needs a role the user does not hold, such as the admin's for a backup or anything else under `/api/v1/admin`, or a team's editor's for a change in it. `SPACE_NOT_FOUND` answers a team that doesn't exist and one you are no member of alike, `LAST_MANAGER` a change that would leave a team without a manager who can sign in, `MEMBER_CHANGED` a change made from a list of members that is out of date, `MEMBER_NOT_FOUND` the removal of someone who isn't in the team, and `ZOTERO_SEND_IN_PROGRESS` a team's deletion, or the erasure of its research, while a send to Zotero from it waits or runs. Of a copy, `RECORD_NOT_FOUND` says that the space has no such record, `SAME_SPACE` that the record is in that space already, `OTHER_SPACE_NOT_FOUND` and `OTHER_ROLE_REQUIRED` that you aren't in the team it was to go to, or are a viewer there, `TEMPLATE_REFUSED` that a template there has the same settings, `NOT_A_TEAMMATE` that the person is in no team with you, `INBOX_FULL` that 200 copies wait for them already, `COPY_TOO_LARGE` that one to send is over 16 MiB, and `INBOX_ITEM_NOT_FOUND` that nothing waits in your inbox under that id. Under `/api/v1/admin`, `JOB_NOT_FOUND`, `JOB_FINISHED` and `JOB_NOT_CANCELLABLE` refuse a cancel of a job the server does not know, one that has ended or one past the point where it can stop; `USER_NOT_FOUND`, `USER_EXISTS`, `LAST_ADMIN` and `ACCOUNTS_NOT_LOCAL` refuse a change to an account no one has, a name taken, a change that would leave no admin who can sign in, and any change but under `FRUS_AUTH=local`; and `RESEARCH_CHANGED` an erasure, or a team's deletion, whose counts are no longer what the user or the team holds, as it does the erasure a team's manager asks for under `/api/v1/spaces`. Under `/api/v1/me`, `/api/v1/spaces` and `/api/v1/admin` the guard refuses a request, read or change, that was not sent to the address in `FRUS_PUBLIC_URL` as `HOST_NOT_ALLOWED`, such as one to http://127.0.0.1:8081 for a server at http://localhost:8080; and a change without the current token as `CSRF_TOKEN_INVALID`, and from another page as `ORIGIN_NOT_ALLOWED`. Behind a proxy that signs people in, a request from anywhere but the proxy is `PROXY_NOT_TRUSTED`, and one under `/api/v1/me`, `/api/v1/spaces` or `/api/v1/admin` that names no one, or names two, `NOT_SIGNED_IN`. Where people sign in, a request that says in an `X-FRUS-Reader` header whose page it comes from, by the `userId` of `GET /api/v1/me`, percent-encoded, as the app's pages do, is refused as `READER_CHANGED` once anyone else is signed in at the browser. A request without the header acts for whoever is signed in.

## PDF export

**Export…**, in a collection's editor, saves a PDF while the server has its PDF service, as **Save as PDF** does in an Archives Visit's packet (below): Gotenberg, whose Chromium prints the collection's HTML export with its print styles, with an inch's margin, as FRUS Explorer lays out its own. It prints on the paper chosen under the PDF's card, **Paper size**, Letter or A4, which lays out the Word file too; until one is chosen, the PDF prints on Letter. The choice is kept in this browser, for every collection, where the app keeps it on the device. The PDF is titled with the collection's name and tagged for screen readers. Its outline, which a PDF reader lists beside the pages, holds the page's headings, each contents row leads to its place, and each page is numbered at its foot, as the app's are. Chromium breaks the pages, so they fall where the HTML export lets them rather than where the app's do; each document's notes print with its text, and **Collection settings ▸ Between documents** starts each document on a new page or runs them on. The service is `compose.yaml`'s `pdf` service, which runs only with the `pdf` profile; its first start downloads about 500 MB:

```bash
echo "COMPOSE_PROFILES=pdf" >> .env
```

```bash
docker compose up -d
```

Gotenberg starts Chromium with it, in a few seconds, and answers only once Chromium runs; Chromium then holds about 150 MB of memory. Once it answers, **Export…** offers **PDF** first and opens on it, as the app's sheet does; the file is named after the collection, with `.pdf`, and **Research ▸ History** lists it. The server asks the service whether it answers, at most every ten seconds, and offers PDF only while it does, so without the profile there is no PDF to choose. Its log, `docker compose logs frus`, says which from the first time it asks, as an editor opens, and again whenever the answer changes. While the server offers PDF,

```bash
curl -s http://localhost:8080/api/v1/pdf
```

answers `{"available":true}`, and `POST /api/v1/me/collections/{id}/export` with `{"format": "pdf"}` gives the file, as it gives the other formats with theirs; `"paperSize": "a4"` or `"letter"` lays the PDF and the Word file out on that paper.

An Archives Visit's packet is text, the app's own, with Markdown's marks: **Save as PDF**, beside **Save as Text** in the packet's sheet, prints that text as it is on US Letter at the app's three-quarter-inch margins, in DejaVu Sans Mono at 9 points, the face Menlo, the app's, was drawn from, which the service's image holds, named as the app names it, `Archives Visit — ` and the plan's name; `GET /api/v1/me/visits/{id}/packet/file?format=pdf` gives it. A packet's export is kept in no history, as the app keeps none.

**What the service sees:** each collection you export as PDF and each packet you save as PDF, which the server sends it, and nothing else. It is on a network of its own with the server alone, which reaches neither the internet nor the rest of this machine; its Chromium runs no script and fetches no address a collection names; and its root filesystem is read-only, with no Linux capabilities, its Chromium writing only to `/tmp` and its home, both held in memory and emptied when the service stops. A long collection takes longer to print, up to five minutes; behind a reverse proxy, one that waits less, as nginx's recipes below wait 60 seconds by default, ends the export first, so give a long collection's PDF a longer `proxy_read_timeout`. A PDF that cannot be made is refused in the sheet, which says why, and the other formats are made by the server itself, without the service.

To turn PDF off, remove `COMPOSE_PROFILES=pdf` from `.env`, then stop and remove the service:

```bash
docker compose rm -sf pdf
```

An analytics figure is saved as PNG or SVG; there is no PDF of one yet.

## Semantic

The image holds what searching by meaning needs from a server, where FRUS Explorer downloads it on a Mac: Google's EmbeddingGemma 2, the language model that turns a question into the numbers its search compares, the app's own file, `embeddinggemma-2-Q8_0.gguf`, 310 MB, under the Apache License 2.0; and llama.cpp's `llama-server`, built at the commit the app pins, which runs it. Nothing is downloaded once the server runs, and there is nothing to accept. The image's build fetches the model from the app's release and refuses a file of any other length or SHA-256 than the bundled vectors' index names, so that a question is embedded by the model the corpus was. Phase 4's sign-off held both to FRUS Explorer's own on a Mac: a hundred questions embedded by the server and by the app agree at a cosine of 0.9998 or more, and the server lists the nearest documents of 600 across the series exactly as the app does. The image's `NOTICE`, in `/usr/share/doc/frus-teams`, names the model, with llama.cpp's licences beside it.

**The encoder** is a process of the server's: `llama-server`, which the server starts at the first search by meaning, on 127.0.0.1 inside the container alone and with a key of its own each time, reading the model from the image and writing nothing. It is ready within a second or two of starting, and then embeds a question in a tenth of a second or less, on the server's own processor, so nothing a reader searches leaves the server. While it runs it holds about 450 MB of memory; the server stops it three minutes after the last search by meaning, as the app unloads its own, giving that memory back, and the next search starts it again. It stops with the server, and a search that finds it ended starts it again. A question of more than 2,048 tokens, several pages, is refused, in the app's words. **Search by** ▸ **Meaning**, in Search, asks it, and `GET /api/v1/search/meaning`, with a search's fields, its words the question, answers with the closest matches; Related Documents ranks by the vectors, as the next paragraph says.

**The vectors** are in the image too, every one, where FRUS Explorer downloads each volume's with the volume: the bundled tier the app ships, a few bits for each of the corpus's 314,616 documents, and the 553 shards, a file a volume, 162 MB in all, from the app's vectors' repository at the commit whose list of them is the app's own. The image's build refuses a shard of any other length or SHA-256 than that list names. The server reads them from `/usr/share/frus-teams/semantic/shards`, and the first time it opens a shard it checks it as the app does and holds it to the list again, using none it refuses. So a server holds every vector from its first start, offline too, and downloads none: there is nothing to download, remove or set. Related Documents' matches by meaning, its **Beyond your library** and Project Home's are read from them, as the app's are; a served volume whose vectors are missing has its documents left out of the matches by meaning, which the list says. The shards are in two layers of the image of their own, the same from one build to the next and on either architecture: those the vectors' current version first published, and a small one of those a later one has changed or added, so that an upgrade pulls the first only when the app moves to vectors of another model, and the second when it takes corrected or added volumes' vectors. A volume the Office of the Historian publishes or corrects has no vectors until the app's project makes them, on the web as in the app.

**Administration ▸ Semantic** opens with Search Model, FRUS Explorer's section in a server's words: the model in the image, its file, its size and its SHA-256, which the server reads once and holds to the bundled index's, its licence, the engine, and whether the encoder is on, and loaded, with the memory it holds and when it stops, or idle. Then Match Files, the app's section of that name, for the small file each volume needs to be matched by meaning: the version of the vectors in them, its model and how many documents and volumes it covers; how many of the 553 files the image holds, *553 of 553 — 162.4 MB of 162.4 MB on this server*; and its problems, any file the server refused, with why. Before it answers the first time, the server checks every file against the list, about a second's work, so where the app can say only what it has noticed, the server says what it checked. A server with `FRUS_USER_DATA=off` refuses Administration; there, the same report comes from the command line:

```bash
docker compose exec frus frus-teams semantic
```

**To turn the encoder off,** for a server it would crowd, set `FRUS_ENCODER=off` in `.env`, then `docker compose up -d`: the encoder never starts, and the server offers no search by meaning. The model stays in the image, which is the same for every install, so turning the encoder off saves its memory, not its disk. The model is in a layer of the image of its own, the same from one build to the next and on either architecture, so an upgrade pulls it only when the app moves to another model.

## Language

A server has no Apple NaturalLanguage, which FRUS Explorer counts its word clouds with, so the server carries a tagger of its own, for the word clouds, the Distinctive rankings and the collocates: a word splitter; a lexical-class tagger and a recognizer of the names of people, places and organizations, both trained from the Manually Annotated Sub-Corpus (MASC) of the American National Corpus; and WordNet 3.0's lemmas and names, about 4 MB compiled into the server, so there is nothing to download or set. The recognizer finds the names the People, Places and Organizations lenses count. It was taught by MASC's own hand-checked names, reading WordNet's names of people, places and groups beside them, not by FRUS Explorer's NaturalLanguage, so the two find many of the same names but not all of them, and the lenses' lists differ from the app's more than the other lenses' do. The image's `NOTICE` credits MASC and holds WordNet's licence. The Word Cloud's clouds of the corpus, its subseries and its volumes, and the corpus references Distinctive and the collocates rank against, were counted with this tagger, once, from the 553 volumes' TEI at one commit of the corpus, and are in the image, about 5 MB, so the server reads none of FRUS Explorer's own, and it counts every other cloud with the same tagger: every cloud is counted in one family, which the Word Cloud's page names. A server whose tagger is not the one they were counted by shows none of them, and says so. The People, Places and Organizations lenses are never in those files, as they are not in FRUS Explorer's: the server counts them from the index you serve, for every scope, and a lens over the corpus or a subseries is a job the page follows. To check the tagger on a server:

```bash
docker compose exec frus frus-teams language-selftest
```

It tags a fixed text, finds its names and prints the tagger's name and version, the digests of its two models and its lists, and the digest of what it made, which is the same on every architecture the image is built for.

## If an import is refused

A refused file stays in the drop zone. `/api/v1/status` says why, under `lastImport`; `/readyz` says so too while no index is being served. A refusal about the file itself is not retried until the file changes. A problem on the server's side, such as too little disk space, is retried every minute. `docker compose logs frus` shows the whole story, and `docker compose exec frus rm /data/import/<file>` clears a file from the drop zone.

| The server says | What to do |
| --- | --- |
| "This export is index version N; this server serves index version M" | Update FRUS Explorer or the server so they match, then export again. On the Mac, the line under **Export Research Database…** in **Settings ▸ System ▸ Data & Recovery** says which version a copy will carry, and after a copy the version it carries |
| "Let FRUS Explorer finish re-indexing, then export again" | Leave FRUS Explorer open until indexing ends |
| "This export includes your notes, summaries and tags, and this server keeps no research data" | The server runs with `FRUS_USER_DATA=off`. Export again with Include My Notes, Summaries, and Tags turned off. The refused copy holds your writing, so remove it from the drop zone with `docker compose exec frus rm /data/import/<file>` |
| "The server cannot read …" | The file kept permissions only you can read. Copy it again with `docker compose cp -a`, which gives it to the server's user; it is tried again within a minute |
| "needs about N GB free beside the index" | Free space for Docker; the import is tried again by itself. Removing your writing from an export made with it needs about twice the export's size more |
| "… is not a SQLite database" or "… is damaged" | Export again with Export Research Database… |
| "… arrived with a -wal file", or "a -journal file that may hold an unfinished transaction" | This is a copy of a database in use. First remove that file, with `docker compose exec frus rm /data/import/<file>-wal` (or `-journal`). Then export with Export Research Database… and copy the new export in. Keep that order: a new export copied while the side file is there is refused too, and removing the side file afterwards does not try it again |
| "… is a symbolic link, not an export" | `docker compose cp` copied the link, not the file. Run the same copy again with `docker compose cp -L`, which follows the link: the export replaces the link of the same name and is imported |

## Upgrading

```bash
docker compose pull && docker compose up -d
```

When the Compose file changes too, as it did when the daily backup's folder on this machine arrived, fetch it again first, as in [1. Get the Compose file](#1-get-the-compose-file). An older file still starts a newer server, but hands it none of the settings added since: without the lines for `FRUS_ENCODER`, which came with search by meaning, and `FRUS_BACKUP_REMOTE`, which came with backups to a remote, the encoder is on and no backup is sent, whatever `.env` says. A Standalone server has a second file, `compose.standalone.yaml`: fetch it again too, with the command under [Standalone mode](#standalone-mode). Your settings are in `.env`, which this leaves alone:

```bash
cd ~/frus-teams && curl -fsSLO https://raw.githubusercontent.com/joshbotts/FRUS-Explorer-Web-App/main/compose.yaml
```

A page left open in a browser is still the old app's until it is loaded again.

`edge` is the newest build of the project's main branch that passed its smoke test on both architectures. The index stays in the volume. If the new server serves a different index version, `/readyz` answers `index_version_mismatch`, naming both versions: export again from a matching FRUS Explorer build and copy it in. The first such change came with FRUS Explorer build 50, which moved the index from version 65 to 69, the second with 1.0 (build 1776), which moved it to 71, the third on 7 November 2026, when the server moved to the app's source ahead of its next release, at version 74, which TestFlight's 1.0 (1812) has indexed at since 10 November, the fourth with FRUS Explorer 1.0 (1861), the App Store release, which moved it to 75, the fifth in December 2026, when the server moved to the app's source ahead of its next release again, at version 78, at which FRUS Explorer 1.1 (1865) indexes, on the App Store since 13 December, and the sixth at the end of that month, with FRUS Explorer 1.1.1 (1867), which moved it to 81. An Import server on `edge` refuses an earlier build's export: one that serves an export from 1.1 (1865) stays on the release `:1.1-1865`, and one from 1.0 (1861) on `:1.0-1861`. [Releases](#releases) says where those two are. A Standalone server on `edge` indexes its volumes again at 81 at its first start, as [Standalone mode](#standalone-mode) says.

### Releases

A release is a build of the main branch that passed its smoke test and that the project's owner chose to publish, with notes. Each is named `<version>-<build>.<n>`, such as `1.1-1865.1`: the version and build of the FRUS Explorer app whose exports it serves, and its number among that build's releases. Its notes, on the project's [releases page](https://github.com/joshbotts/FRUS-Explorer-Web-App/releases), name the image's digest, the FRUS Explorer build to export from, the index version and whether it changed since the last release, and the pull requests it brings. Once an image is pulled, its labels give the build and the index version too:

```bash
docker image inspect --format '{{json .Config.Labels}}' ghcr.io/joshbotts/frus-explorer-for-teams:edge
```

Choose what to follow with `FRUS_IMAGE` in `.env`:

| `FRUS_IMAGE` | Follows |
| --- | --- |
| `ghcr.io/joshbotts/frus-explorer-for-teams:edge`, the default | Each build of the main branch that passes its smoke test |
| `ghcr.io/joshbotts/frus-explorer-for-teams:<version>-<build>` | Each release for that FRUS Explorer build. Once the server moves to a later build, it stays on this build's last release |
| `ghcr.io/joshbotts/frus-explorer-for-teams:<version>-<build>.<n>`, or the digest a release names, `ghcr.io/joshbotts/frus-explorer-for-teams@sha256:…` | One release, which never moves |
| `ghcr.io/joshbotts/frus-explorer-for-teams:sha-<commit>`, where `<commit>` is the first 7 characters of a commit on the main branch | One build of the main branch |

**The image's earlier name.** Until the project became FRUS Explorer for Teams, its image was `ghcr.io/joshbotts/frus-explorer-light`. The releases so far were published there: `1.0-1861.1`, for FRUS Explorer 1.0 (1861), and `1.1-1865.1`, for 1.1 (1865). So were their tags, such as `ghcr.io/joshbotts/frus-explorer-light:1.1-1865`, and each stays where it is, since that image gets no new build. In that image, the server's command is `frus-light`, where this guide says `frus-teams`. The image under its present name has no release yet, only `edge` and `sha-<commit>`.

**From one app build to the next.** An install that follows a release moves by its `.env`: set `FRUS_IMAGE` to the new build's tag, then run `docker compose pull && docker compose up -d`. If the [releases page](https://github.com/joshbotts/FRUS-Explorer-Web-App/releases) doesn't list a release for your app's build yet, follow `edge`.

Before releases began, `ghcr.io/joshbotts/frus-explorer-light:1.0-1776` moved with `edge`. It stopped on 23 October 2026, at a build from before the research layer, and stays there, since the server had moved on to a later FRUS Explorer by the first release, `1.0-1861.1`, published on 22 November 2026.

To hear of each release, watch the repository on GitHub for releases only (Watch, then Custom, then Releases), or follow its feed, `https://github.com/joshbotts/FRUS-Explorer-Web-App/releases.atom`. When a release's notes say the index version changed, an Import server needs a new export. Make it first, from the FRUS Explorer build they name, then upgrade, then copy it in as in [5. Import it](#5-import-it). Search is then gone only from the upgrade until the new export is served, while `/readyz` answers `index_version_mismatch`. A Standalone server needs none: it indexes its volumes again, as [Standalone mode](#standalone-mode) says.

## Backups and restore

Your research, the tags, highlights, notes and summaries you keep here and what you import from the Mac, is in the server's store, `/data/app/app.db` in the Docker volume, unless you keep it in PostgreSQL, as [A PostgreSQL user store](#a-postgresql-user-store) sets out. The server backs `app.db` up:

- **every day at 03:00**, in the time zone `TZ` names in `.env`, UTC unless you set one, such as `TZ=America/New_York`; and whenever the newest backup is more than a day old, which it checks every five minutes, so a Mac that slept through 03:00 backs up within minutes of waking. `FRUS_BACKUP_HOUR` sets another hour, from 0 to 23;
- **unless nothing has changed** since the newest backup, so seven backups can span more than a week. A store that holds no research yet is not backed up: the first backup comes within five minutes of your first import or tag;
- into **`/data/backups`** in the volume, which keeps the newest seven;
- and into **`backups` beside `compose.yaml`**, or the folder `FRUS_BACKUP_DIR` names in `.env`, which keeps its own seven. That folder outlives the Docker volume, which a reset of Docker Desktop removes, and your Mac's own backup, such as Time Machine, sees it with the rest of your files. If the server cannot write there, its log says so, and the backups stay in the volume alone.

Each backup is one SQLite file named for the time it was taken, in UTC, such as `app-20261027T070000Z.db`. `docker compose logs frus` names each one the server takes.

**Take a backup now,** for example before importing a large export. It says which file it wrote, or that nothing has changed since the newest:

```bash
docker compose exec frus frus-teams backup
```

**List the backups,** the copies in your folder, then those in the volume:

```bash
ls backups
```

```bash
docker compose exec frus ls /data/backups
```

`/data/backups` also keeps two other kinds of copy, until you remove them: the store as it was before an upgrade changed its layout, named `app-…-before-migration-….db`, and the store a restore replaced, `app-…-before-restore.db`, which goes to your folder too.

**Download the newest through the API,** as a script on this machine can:

```bash
curl -sOJ http://localhost:8080/api/v1/admin/backup
```

It saves `frus-teams-backup-<time>.tar`, holding the backup and `manifest.json`: the backup's name, size and SHA-256, the store's migration in it, the server's version, and every backup and copy the server keeps. `tar -xf` opens it, and a restore takes it as it is. It needs the admin role, which the one user of a server without sign-in holds, and behind a proxy that signs people in the users `FRUS_ADMIN_USERS` names, who download it at the proxy's address, signed in; and it answers only while the server keeps research data.

### Send the backups to a remote

The server can also send each daily backup off this machine, to a remote: a bucket of Amazon S3 or of another store that speaks its protocol, such as MinIO, a container of Azure Blob Storage, a folder on another machine over SFTP, or any other place [rclone](https://rclone.org/overview/), which the image holds, can write to. It sends nothing until you name a remote. Then each daily backup goes there once it is in `/data/backups` and your backups folder, with any the volume keeps that the remote has not taken, the newest first, so the first send takes every one the volume keeps. A send that fails loses nothing: the backup stays here, and the server tries again an hour later. The copies an upgrade or a restore keeps stay on this machine.

`FRUS_BACKUP_REMOTE` names the remote and a path in it, such as `offsite:frus-backups`, and rclone's own settings say what the remote is: a config file that `RCLONE_CONFIG` names, or `RCLONE_CONFIG_<NAME>_…` variables, the remote's name in capitals. A config file keeps the remote's keys out of the container's settings, which `docker inspect` shows. For an S3 bucket, make `rclone.conf` beside `compose.yaml`:

```ini
[offsite]
type = s3
provider = AWS
region = us-east-1
access_key_id = AKIA…
secret_access_key = …
no_check_bucket = true
```

and give it to the server in `compose.override.yaml`, as [A PostgreSQL user store](#a-postgresql-user-store) gives its password:

```yaml
services:
  frus:
    environment:
      FRUS_BACKUP_REMOTE: offsite:frus-backups
      RCLONE_CONFIG: /run/secrets/rclone_conf
    secrets: [rclone_conf]

secrets:
  rclone_conf:
    file: ./rclone.conf    # the remote's settings and its keys
```

On Linux the file must be readable by UID 10001, the server's user, and best by no one else: `sudo chown 10001 rclone.conf && sudo chmod 400 rclone.conf`. Then run `docker compose up -d`; the log's line on the daily backup ends `and sent to offsite:frus-backups`. rclone's page for each kind of remote, from [its documentation](https://rclone.org/docs/), names the settings it takes, and `rclone config`, on a machine with rclone, writes the file by asking for them. A server whose cloud gives it an identity of its own, as a managed deployment's may, needs no keys: define the remote with variables, `RCLONE_CONFIG_OFFSITE_TYPE: s3`, `RCLONE_CONFIG_OFFSITE_PROVIDER: AWS`, `RCLONE_CONFIG_OFFSITE_REGION: us-east-1` and `RCLONE_CONFIG_OFFSITE_ENV_AUTH: "true"`, and rclone takes the identity's.

- **The remote's keys need only list, add and read files.** `no_check_bucket = true` has rclone write to a bucket that is there without asking to make one. The server never replaces or removes a file in the remote.
- **Give each server a path of its own** in the remote, such as `offsite:frus-backups/research`: a restore lists every backup in the path, and would take another server's as readily as this one's.
- **The remote keeps the backups** for as long as you set it to, since the server removes none: turn on the bucket's versioning, and a rule that removes backups older than you need, such as 90 days. A folder over SFTP or SMB has no such rule, so remove old backups there yourself.
- **A send that fails** shows in three places: the server's log, Administration ▸ Status and Backups, and, for `frus-teams backup`, the line it prints and its exit status, 1. The server tries again an hour after a failure, and at once when it starts or `frus-teams backup` runs. The log names the backup and rclone's reason:

  ```text
  app-20261027T070000Z.db could not be sent to offsite:frus-backups, and is sent again in an hour: rclone: …
  ```

- **The server refuses a remote** beside a PostgreSQL store, whose backups are its database service's, and beside `FRUS_OFFLINE=true`, which sends nothing off this machine. `FRUS_BACKUP_REMOTE` names a remote and a path, never the remote's settings: a value that holds them, as rclone's `:s3,access_key_id=…:` form does, is refused, and the refusal does not repeat it.

`docker compose logs frus` names each backup it sends, `Sent app-20261027T070000Z.db to offsite:frus-backups`, and Administration ▸ Backups marks those the remote has taken.

### Restore a backup

A restore replaces the store with a backup, with the server stopped:

```bash
docker compose stop frus
```

```bash
docker compose run --rm frus restore app-20261027T070000Z.db
```

```bash
docker compose start frus
```

Name a backup in `/data/backups` or in your backups folder, or give a path, such as `/backups/frus-teams-backup-20261027T070000Z.tar` for an archive from the API saved into your backups folder, which the container sees as `/backups`. `docker compose run --rm frus restore` with no name lists the backups there are.

The restore checks the backup first: a whole SQLite file that passes SQLite's integrity check, holding this server's store, at a version of it this server knows, and for an archive, the file its manifest describes. Then it keeps the store it replaces, as `app-<time>-before-restore.db` in `/data/backups` and your backups folder, and puts the backup in its place. When it refuses, nothing has changed. A backup from an older server is brought up to date when the server starts, after a copy of it, as an upgrade's store is. While the server runs, a restore refuses and says to stop it.

A backup holds the keys people stored in Settings ▸ Keys, sealed, and never the key file that opens them, [The key file](#the-key-file) below. The restore says whether the key file in place opens the keys it restored. If it does not, put the copy of the key file you kept back before you start the server, as that section shows, or the server does not start.

**From the remote,** where `FRUS_BACKUP_REMOTE` names one ([Send the backups to a remote](#send-the-backups-to-a-remote)), the list ends with the remote's backups, and a name that neither folder here holds is fetched from the remote: the restore checks it as it checks a backup here, and keeps the store it replaces in the same way. To take the remote's copy of a backup this machine keeps too, name it by its place in the remote, the remote, a slash and the name: `offsite:frus-backups/app-20261027T070000Z.db`.

**A restore drill** shows that the remote gives back what it took, and loses nothing: take a backup now, which the server sends at once, then restore the remote's copy of it, which holds your research as it is.

```bash
docker compose exec frus frus-teams backup
```

It names the backup it took, or the newest when nothing has changed since, and the one it sent, `Sent app-20261208T150000Z.db to offsite:frus-backups.` Restore the remote's copy of the newest by its place:

```bash
docker compose stop frus
```

```bash
docker compose run --rm frus restore offsite:frus-backups/app-20261208T150000Z.db
```

```bash
docker compose start frus
```

Then open the app and look at your research. The store the drill replaced is kept, as `app-…-before-restore.db` in `/data/backups` and your backups folder, and a restore of that puts it back.

**After the volume is lost,** for example when Docker Desktop was reset, `docker compose up -d` makes a new, empty store, which takes no backup until it holds research, so your backups folder keeps the last seven. Restore the newest of them by its path in the container, then import the research database again, as in [5. Import it](#5-import-it):

```bash
docker compose stop frus
```

```bash
docker compose run --rm frus restore /backups/app-20261027T070000Z.db
```

If the restore says that the key file does not open the stored keys the backup carries, which it does on a new volume, put your copy of the key file back first:

```bash
docker compose run --rm -T --no-deps --entrypoint sh frus -c 'umask 077 && cat > /data/app/secret.key' < frus_secret_key
```

```bash
docker compose start frus
```

**After this machine is lost,** with its backups folder, a new install restores from the remote: install as before, with the same `compose.override.yaml` and `rclone.conf`, and restore as after a lost volume, naming the remote's newest, which `docker compose run --rm frus restore` lists, in place of the folder's.

### The key file

The keys people store in Settings ▸ Keys, their own NARA Catalog and Zotero keys, and an admin's NARA key for the whole server, are what the server asks the NARA Catalog and Zotero with, for the person who asks: the **Sources** page's NARA Catalog section and **Look Up in NARA**, and **Send to Zotero Library**. A person's own NARA key comes first, then the server's. Removing a Zotero key also forgets its owner's sends to Zotero that stopped part-way, as the app's Disconnect does. It stops a send of theirs that waits or runs too, which then keeps nothing to finish. They are kept in the store encrypted, each with AES-GCM under a key of its own, derived from one key file. The server makes that file at its first start, `/data/app/secret.key` in the volume: 32 random bytes that only the server's user can read. The app never shows a stored key again: Settings ▸ Keys says only whether each is stored, and the server alone uses one, to reach the service for the person who stored it.

No backup holds the key file, so that a backup alone never opens the keys. The archive from the API lists the stored keys in its `manifest.json`, under `secrets`: the table, how many keys it holds, and the id of the key file they were sealed under, with `keyFileIncluded` false. **Keep a copy of the key file**, once, somewhere safe and apart from your backups folder, which your Mac's backup copies with the rest of your files:

```bash
docker compose cp frus:/data/app/secret.key ./frus_secret_key
```

```bash
chmod 600 frus_secret_key
```

The server does not start while the store holds stored keys that its key file does not open, since a new key file would leave them unreadable and say nothing. Its log then gives one of these, with the number of keys and the ids it found:

```text
frus-teams: the user store holds 2 stored keys, and the key file that opens them, /data/app/secret.key, is missing. Put the key file back there, from the copy you kept, and start again. If no copy is left, run docker compose run --rm frus secrets forget --all, which removes them so that the server makes a new key file, and the people who had stored a key enter it again in Settings ▸ Keys.
```

```text
frus-teams: the user store holds 2 stored keys that the key file /data/app/secret.key does not open: they were sealed under another key file, id 9f3a6c0d51e27b48, and this one's id is 141c99669e6cf0cc. Put the key file they were sealed under there and start again. If it is lost, run docker compose run --rm frus secrets forget, which removes them, and the people who had stored a key enter it again in Settings ▸ Keys.
```

Put the copy back with the server stopped, as the server's own user, then start it:

```bash
docker compose stop frus
```

```bash
docker compose run --rm -T --no-deps --entrypoint sh frus -c 'umask 077 && cat > /data/app/secret.key' < frus_secret_key
```

```bash
docker compose start frus
```

If no copy is left, `docker compose run --rm frus secrets forget`, with the server stopped, removes the stored keys the key file in place does not open, and keeps the rest. With no key file in place it removes nothing, since a key file that is only not there yet is no key file lost, unless you add `--all`, which removes every stored key, after which the next start makes a new key file. Each person then enters their key again. Whoever runs the server holds the key file, and so can open every stored key, as they can read everything else it keeps.

A server outside this Compose file can be given a key file of its own, mounted as a secret is, by naming it in `FRUS_SECRET_KEY_FILE`, its whole path, such as `/run/secrets/frus_secret_key`; the server reads that file and never makes it, and does not start while it is missing:

```text
frus-teams: FRUS_SECRET_KEY_FILE names /run/secrets/frus_secret_key, and there is no file there. Mount the key file at that path, 32 random bytes, or leave the variable out, and the server makes one in its data directory.
```

Servers that share a PostgreSQL store need the same key file, named so: [A PostgreSQL user store](#a-postgresql-user-store) sets it out. A Compose install can be given one the same way, in `compose.override.yaml` as that section shows, if you would rather keep the key file out of the Docker volume; `compose.yaml` names none, so that its first start needs no file you make.

## Stopping and removing

| Command | Effect |
| --- | --- |
| `docker compose stop` | Stops the server, keeping everything |
| `docker compose down` | Removes the container, keeping the index in the volume |
| `docker compose down --volumes` | Removes the index and your research data too; you would import again, and restore your research from the backups folder, which stays |

## Behind a reverse proxy

Compose publishes the server on this machine's 127.0.0.1 only. A reverse proxy on the same machine, such as nginx, can give it an address others reach, with TLS: a host of its own, such as `https://frus.example.org/`, or a path of a site that serves other things, such as `https://example.org/frus-explorer/`. **Without sign-in,** anyone who can reach the proxy uses the server as you do, your tags and highlights included, which they can read and change: keep the proxy behind your own network rules, have it sign people in, as [Signing in through the proxy](#signing-in-through-the-proxy) sets out, or set `FRUS_USER_DATA=off` in `.env` for a read-only server, which keeps no tags or highlights and offers none.

Write the address people will open into `.env`, then make the container again, which keeps the index in the volume:

```bash
echo "FRUS_PUBLIC_URL=https://example.org/frus-explorer/" >> .env
```

```bash
docker compose up -d
```

With a path, the server answers the browser app, the reader and the API under it, and `/healthz` and `/readyz` both under it and at the root, so Docker's health check and a proxy's both work. Other paths at the root answer 404, apart from `/`, which leads to the path. The proxy forwards the path as it is, and does not strip it. The address may also end in no path, as `https://frus.example.org` does.

These are nginx `location` blocks, for the `server` block that serves the host with TLS. Each passes the host people used, which the server checks a change to their research data was sent to, and forwards to the port in `FRUS_HOST_PORT`, 8080 by default. Each raises nginx's own limit on a request's size, 1 MiB, to the 128 MiB an import of a Mac JSON export may send, the largest request the server takes, which holds every other request to its own smaller limit; another proxy needs a limit of 128 MiB or more too. A change must also come from a page at the address in `FRUS_PUBLIC_URL`, so set it to the address people open.

**At the root of its own host,** with `FRUS_PUBLIC_URL=https://frus.example.org`:

<!-- compose-smoke: nginx at the root -->
```nginx
location / {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    client_max_body_size 128m;
}
```

**Under a path,** with `FRUS_PUBLIC_URL=https://example.org/frus-explorer/`:

<!-- compose-smoke: nginx under a path -->
```nginx
location /frus-explorer/ {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    client_max_body_size 128m;
}
```

`proxy_pass` names no path, so nginx forwards `/frus-explorer/search` as it is, and it answers `/frus-explorer` with a redirect to `/frus-explorer/`. `scripts/compose-smoke` runs both recipes, and the browser suite through the second. With another proxy, forward the path unchanged in the same way: in Caddy, `handle /frus-explorer/*` with `reverse_proxy 127.0.0.1:8080`, not `handle_path`, which strips it; in Apache, `ProxyPass /frus-explorer/ http://127.0.0.1:8080/frus-explorer/`; in Traefik, a router with no StripPrefix middleware.

### Signing in through the proxy

A proxy that signs people in, with your organisation's single sign-on or another, can give each of them research of their own. It checks each request's session before it forwards it, and names the person to the server in a header, `X-Forwarded-User` unless `FRUS_AUTH_HEADER` names another, in place of any the browser sent. The server takes the header from the proxy alone: it refuses every request but `/healthz` and `/readyz` that does not come from an address in `FRUS_TRUSTED_PROXIES`, so no one who reaches it another way can name themselves. A person is made the first time the proxy names them, by the name it gives, which the app shows at the top of every page, and their tags, highlights, notes, summaries, imports and exports are theirs alone. A request through the proxy that names no one can read the documents, and nothing under `/api/v1/me`. `FRUS_ADMIN_USERS` names the admins, who, like the one user of a server with no sign-in, also import and export the corrections of the index that everyone shares.

A team's id, `team-` and a UUID, is no one's name: a request whose header names one, or any name of that form, is refused. A person shows the name the proxy gives until they set one of their own in **Settings ▸ Account**.

**Whoever runs the server can read everything it keeps,** everyone's research included: it is all in `app.db`, in the Docker volume, unencrypted, or in the database of [a PostgreSQL user store](#a-postgresql-user-store). The app's footer says so to everyone who signs in. Research kept before sign-in belongs to the one user of a server with no sign-in, `owner`: to keep it as your own, export it first from **Settings ▸ Data**, and import it once you have signed in. So does the writing in a research database exported with your notes, summaries and tags, whomever the proxy names: on a server that signs people in, export the database without them, as [step 4](#4-export-the-research-database-on-the-mac) advises, and bring each person's research with the JSON export once they have signed in.

A proxy on this machine reaches the server through the port Compose publishes, which the server sees as coming from the gateway of the Compose network, so that is the address to trust. With the server running, this prints it:

```bash
docker network inspect frus-teams_default --format '{{range .IPAM.Config}}{{.Gateway}} {{end}}'
```

Write it into `.env` in place of `172.18.0.1`, with the admins' names, then make the container again, which keeps the index and everyone's research in the volume:

```bash
printf 'FRUS_AUTH=header\nFRUS_TRUSTED_PROXIES=172.18.0.1\nFRUS_ADMIN_USERS=you@example.org\n' >> .env
```

```bash
docker compose up -d
```

Every program on this machine reaches the port from that address, so the server trusts the machine as it trusts the proxy: keep the machine to the people who run the server. When the proxy is refused, `docker compose logs frus` names the address the server refused, as after `docker compose down` makes the network again with another gateway. `FRUS_TRUSTED_PROXIES` takes several addresses, or CIDR ranges such as `10.0.0.0/8`, separated by commas.

This nginx recipe serves the app under a path, as the second recipe above does, and checks each request's session with [oauth2-proxy](https://oauth2-proxy.github.io/oauth2-proxy/), run on this machine at port 4180 with `--reverse-proxy` and `--set-xauthrequest`, which signs people in with an OpenID Connect provider and answers nginx's `auth_request` with the person's name in `X-Auth-Request-User`. Another check that answers `auth_request` in the same way, such as a SAML service provider's, can take its place, with its own header in `auth_request_set`. At the root of a host, drop `/frus-explorer` from the locations.

<!-- compose-smoke: nginx signing in -->
```nginx
location /oauth2/ {
    proxy_pass http://127.0.0.1:4180;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Auth-Request-Redirect $request_uri;
}

location = /oauth2/auth {
    proxy_pass http://127.0.0.1:4180;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header Content-Length "";
    proxy_pass_request_body off;
}

location /frus-explorer/ {
    auth_request /oauth2/auth;
    auth_request_set $frus_user $upstream_http_x_auth_request_user;
    error_page 401 = /oauth2/sign_in;
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-User $frus_user;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    client_max_body_size 128m;
}

location ~ ^/frus-explorer/(reader/|api/v1/volumes/[^/]+/figures/) {
    proxy_pass http://127.0.0.1:8080;
    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Forwarded-User "";
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
}
```

The reader shows a document in a sandboxed frame, and what the frame asks for, the reader's scripts and the document's figures, carries none of the cookies a browser keeps for the site alone, as a session's are (`SameSite=Lax` or `Strict`). So the last location forwards those without the check, and with no user: they are the same for everyone, and nothing under `/api/v1/me` answers without a user. Both of the app's locations set `X-Forwarded-User`, the last to nothing, which nginx then leaves out, so a header the browser sends never reaches the server. With another proxy, do the same: check the session everywhere under the path but those two, set the header from the session, and remove any the browser sent. Pass on the rest of what the browser sends, as nginx does: `X-FRUS-Space` says which team a page is in, and `X-FRUS-Reader` whose page it is. `scripts/compose-smoke` runs this recipe with a stand-in for oauth2-proxy, and the browser suite signs in through it.

## Accounts

The server can sign people in itself, each with an account of their own, a name and a password, in place of a proxy that signs them in. Each person's tags, highlights, notes, summaries, collections, imports and exports are theirs alone, and the app names them at the top of every page, with Sign Out. An admin makes the accounts; no one makes their own.

A password and the session's cookie need an address a browser trusts: an https address, behind a reverse proxy with TLS as [Behind a reverse proxy](#behind-a-reverse-proxy) sets out, with `FRUS_PUBLIC_URL` set to it, or this machine's own, `http://localhost:8080` by default. The server does not start with accounts at any other address. Behind a proxy, also name the proxy in `.env`, so that the server counts each person's failed sign-ins by their browser's address, which the recipes above pass in `X-Forwarded-For`, rather than the proxy's, which everyone shares. A proxy on this machine reaches the server from the gateway of the Compose network, whose address [Signing in through the proxy](#signing-in-through-the-proxy) shows how to find; write it in place of `172.18.0.1`:

```bash
echo "FRUS_TRUSTED_PROXIES=172.18.0.1" >> .env
```

Turn accounts on, start the server again, and make the first admin, whose password the command asks for twice, unseen:

```bash
echo "FRUS_AUTH=local" >> .env
```

```bash
docker compose up -d
```

```bash
docker compose exec frus frus-teams user add alice --role admin
```

The log says at each start how many accounts can sign in, and gives this command while none can. With the server stopped, `docker compose run --rm frus user add alice --role admin` does the same. A password must be at least 15 characters, as NIST asks of a password that is the only thing a sign-in checks; a phrase of a few words is one. To give it from a script instead, send it as a line of standard input, never as a word of the command, which the machine's process list shows:

```bash
printf '%s\n' "$PASSWORD" | docker compose exec -T frus frus-teams user add bob
```

| Command | What it does |
| --- | --- |
| `frus-teams user add <name> [--role reader\|curator\|admin] [--display-name <name>]` | Makes an account, a reader's unless `--role` says otherwise, named in the app by its display name, or by its name |
| `frus-teams user set-password <name>` | Gives it a new password, and signs it out everywhere |
| `frus-teams user set-role <name> reader\|curator\|admin` | Changes its role |
| `frus-teams user disable <name>` | Stops it signing in, and signs it out everywhere |
| `frus-teams user enable <name>` | Lets it sign in again |
| `frus-teams user list` | Lists every account with its role, whether it can sign in, and its last sign-in |

Each runs as `docker compose exec frus frus-teams user …` while the server runs. A change reaches someone already signed in within half a minute. Once the first admin can sign in, the accounts can be made and changed in the app too, in Administration ▸ Users ([Administration](#administration)), where a change reaches them at once. The roles: a **reader** keeps their own research; a **curator** can also import corrections of the index that everyone shares; an **admin** can also follow and stop the server's jobs, manage the accounts, take the research data's backup and the recovery actions, and later manage the library.

Every page of the app asks for a sign-in first, and opens once someone has signed in. A team's id, `team-` and a UUID, is no one's name: no account takes one, the `user` commands and Administration ▸ Users refuse it, and the accounts they list are people's alone. A session lasts fourteen days from its last use, and thirty from its sign-in. After five failed sign-ins for one name, or from one address, the next has to wait a second, and each further failure doubles the wait, up to fifteen minutes; a sign-in for that name clears its count. The documents need no account: the catalogue, search and the reader answer anyone who reaches the server, as they do behind a proxy that signs people in. The server keeps each session by a hash of its cookie, so a backup holds nothing that signs anyone in, and a restore signs everyone out.

**At a browser that people share,** Sign Out leaves nothing of yours on the page or in its tab. The address stays, so whoever signs in there next opens the same page with their own research, and the search or the document you left there isn't added to their history. Your pages in other tabs ask for a sign-in at once too. If you sign in again, each goes on where you left it, but for what you typed and hadn't saved in a form with a button of its own, such as your name in Settings ▸ Account. A page where a dialog is open, such as a note's, or where a field says that something typed isn't saved, stays as it was until you're done with that, so that you can sign in again and go on. Close those before you leave the browser to someone else.

A browser is signed in as one person in all its tabs. If someone else signs in while a page of yours is open, that page saves nothing as theirs and shows nothing of theirs. It says that someone else has signed in, and keeps what was on it, so that you can copy what you wrote, or sign in again and go on. Nothing more can be typed on it until you do. If anything typed there wasn't saved by then, the page doesn't save it by itself once you're back, since it may not be yours: the field says so, and saves once you type in it again. **Reload Page**, or any link on it, opens the app for whoever is there.

Behind a proxy that signs people in it's the same, but for signing out, which the proxy does and the app isn't told of. What you left on a page can be read there until someone goes on from it or loads it again, so close your pages when you sign out.

The store's own user, `owner`, whose research an export made with your writing brings ([5. Import it](#5-import-it)), is an admin with no password, and so cannot sign in until you give it one, which gives you that research back: `docker compose exec frus frus-teams user set-password owner`. A user a proxy signed in before has no password either. As the footer of every page says, whoever runs the instance can read everything it keeps for each person.

## A curator's corrections

FRUS's TEI sometimes tags a document as an editorial note that is a document, or the other way round, and the index sometimes keeps one person apart under two names, or two people together under one. A curator corrects both for everyone on the server, as FRUS Explorer's own controls correct them on the Mac: under `FRUS_AUTH=none` the one user is a curator, behind a proxy that signs people in those `FRUS_ADMIN_USERS` names, and with accounts each curator and admin (`frus-teams user set-role <name> curator`). Everyone else reads the classification and the people, and is refused any change.

- **A document's classification:** in the reader, **Research ▸ Classification** says what the index makes the document, an editorial note or a document, or, while a correction waits to be applied, what it will make it, saying that it waits; and for a curator offers **Reclassify as Document…** or **Reclassify as Editorial Note…**, after the app's question; a document reclassified says what FRUS's own TEI says, with **Restore FRUS’s Classification**. Search's document types, its facet and the reader follow the correction.
- **People:** in a person's sheet, **Merge with another person…** chooses another person, by name, to make one identity of the two, after the app's question; **Merge**, beside a person the index suggests may be the same, does so at once; and **Separate**, beside each record of an identity, makes that record a person of its own, unless a merge made here put it there: as on the Mac, a merge holds its records together, and is undone instead. **Corrections**, above the list, lists every merge and separation, with who made it and when, and **Undo**.

**When a correction takes effect.** On a Standalone server, at once: the server applies it to its index in a job, which **Jobs** lists, and keeps it through every indexing after. On a server that serves an export from the Mac, which it never writes, the correction is kept, says so, and is given to the next export you import, before it is served: import a new export from the Mac to apply what curators have corrected since the last. The Mac's own corrections come with its export; to keep its merges and separations of people when curators here correct people too, import the Mac's research file as a curator first (Settings ▸ Data), which brings them, since the server builds its people again from the corrections it keeps. Each correction is in the log an admin reads in **Admin ▸ Corrections**, which names who made it and when, and whether the index holds it yet.

## Administration

An admin finds **Admin** in the app's header, which opens Administration at its first pane. Under `FRUS_AUTH=none` the one user is an admin; behind a proxy that signs people in, those `FRUS_ADMIN_USERS` names; with accounts, those with the admin role. Everyone else is refused it, and so is every route under `/api/v1/admin`. A server with `FRUS_USER_DATA=off` keeps none of what it shows, and refuses it to everyone: use `frus-teams` on the server there.

- **Status** names the server's version, its mode and its sign-in; the index it serves, how many of the catalogue's volumes and their documents, its version and the export it came from; the research data's store and its migration; the daily backups and the newest, and where they are sent to a remote, its name, the newest it has taken and a send that failed; the key file the stored keys are sealed under, by its id, which says nothing of the key, and how many keys it holds; and the job running. On a Standalone server, the index's upkeep too: its size and what a compaction would give back, with **Compact the Index** and **Check the Index**, as [Standalone mode](#standalone-mode) sets out.
- **Jobs** lists the server's work, newest first, one job at a time: an index imported from `/data/import`, a JSON export imported into someone's research, an index reset, the library's downloads, indexing and removals, the index's compaction and check, the reviews and corrections the index records, an Import server's comparison with its TEI folder, and each person's sends to Zotero. Each says what it does as it goes, who asked for it, and when it was queued, started and finished, and why it failed. **Cancel…** stops one: a job waiting never begins, and one running stops before its next step, keeping nothing it had not finished, until it is past the point where it can stop, as an import making its new index live, which then runs to its end. An index import cancelled leaves its file in `/data/import`, not tried again until the file changes or the server restarts. The list outlives a restart; a job the server was running when it stopped is marked failed when it starts again, and an import runs again from its file. A send to Zotero that a cancel or a restart stops keeps what reached Zotero, for the person who sent it to finish. One that its person's Zotero key's removal stops keeps nothing.
- **Library** lists the catalogue's volumes, each with what the server holds of it: in Import mode the TEI folder's files and the index's volumes; in Standalone mode the volumes it downloads, as [Standalone mode](#standalone-mode) sets out, with **Keeping Current**, which checks the downloaded volumes for the Office of the Historian's corrections and updates them. **After an Update** counts, by volume, the documents an update changed and those that wait for someone to review them; on an Import server, what its comparison of the export with its TEI folder found changed.
- **Corrections** lists the corrections curators made, newest first: when, who, what, and whether the index holds it or it waits for a job or, on a server that serves an export, the next export ([A curator's corrections](#a-curators-corrections)).
- **Semantic** opens with Search Model: the model in the image, held to the bundled vectors' index, and whether search by meaning's encoder is on, loaded or idle; then Match Files: the 553 files in the image that match documents by meaning, each checked against the bundled list of them, and any refused, with why ([Semantic](#semantic)).
- **Users** lists the users, each with their role and last sign-in. With accounts, an admin adds one, with its first password, which you give the person, sets a role, disables or enables an account, and sets a new password, each as `frus-teams user` does: a disabled account and one given a new password are signed out at once. No change can leave the server without an admin who can sign in. Behind a proxy, the list alone: the proxy keeps the accounts.
- **Teams** lists the teams, each with its members and their roles, as Users lists the people. With accounts or behind a proxy, an admin makes a team, with a name no other team has and its first manager: an account the server holds, or, behind a proxy, a name the proxy gives, whom the server makes a user then if it holds none. An admin renames a team, and names another manager for it with **Add a Manager…**, as when its managers have gone or can't sign in; its managers do the rest, on its **Members** page. An admin deletes a team after a question that names what it holds, which takes everything the team keeps and none of its members' own research; nothing is deleted while an import into the team, or a send to Zotero from it, waits or runs: cancel it in Jobs first. An admin sees each team's name and members, and its records only as a member. With no sign-in there are no teams.
- **Backups** lists the backups the server keeps, and those a remote has taken where one is named, and downloads the newest, as [Backups and restore](#backups-and-restore) sets out.
- **Keys** keeps the server's own NARA Catalog key, which serves everyone who has none of their own, as Settings ▸ Keys keeps a person's ([The key file](#the-key-file)).

Two recovery actions ask first:

- **Erase Research…**, on a user's row, erases everything they keep here: their tags, highlights, notes, summaries, collections, projects, saved searches, history and settings, the keys they stored, their verdicts on semantic matches, their sends to Zotero that stopped part-way, the copies that wait in their inbox, and what they keep for themselves in each team they're in. The copies they sent from their own space, and that still wait for someone, go too. Its question names how many of each they hold, and nothing is erased if that changed meanwhile, or while an import of theirs, or a send of theirs to Zotero, waits or runs: cancel it in Jobs first. Their account, its role, its password and their sessions stay as they are, so they can go on, with nothing. The daily backups still hold what they had until each is replaced, a week or more, and a restore brings it back.
- **Reset the Index…**, in Status, stops serving the index and removes it, with the index the last import replaced, so that the server waits for an export in `/data/import`, as at its first start. Search stops until you import one; the reader keeps working from the TEI files, and nobody's research changes. It runs as a job, and is refused while an index import waits or runs; an export copied in after it is imported after it. On a Standalone server it empties the index and indexes the library into it again instead, as [Standalone mode](#standalone-mode) sets out.

## Standalone mode

A Standalone server keeps a library of volumes of its own, which it downloads, in place of a TEI folder of the Mac's: each volume from GitHub's copy of the Office of the Historian's TEI, `HistoryAtState/frus`, and its figure images from history.state.gov, as FRUS Explorer downloads them. They live in the Docker volume with everything else the server keeps, at `/data/volumes`, and the server indexes them itself, as FRUS Explorer does, into its own index at `/data/index/frus.db`, which search reads. An export from the Mac can seed that index instead, as in Import mode.

1. Beside `compose.yaml`, fetch the file that turns it to Standalone mode, and have Compose read both:

   ```bash
   curl -fsSLO https://raw.githubusercontent.com/joshbotts/FRUS-Explorer-Web-App/main/compose.standalone.yaml
   ```

   ```bash
   echo "COMPOSE_FILE=compose.yaml:compose.standalone.yaml" >> .env
   ```

   It sets `FRUS_MODE=standalone` and leaves out the read-only TEI folder, `FRUS_TEI_DIR`, so that the server can write `/data/volumes`; a Standalone server that cannot write it does not start, and its log says why. It needs Docker Compose 2.24.4 or later, for its `!override`. Compose reads `compose.override.yaml` only when `COMPOSE_FILE` is unset, so if you keep one, as A PostgreSQL user store and The key file have you do, name it last: `COMPOSE_FILE=compose.yaml:compose.standalone.yaml:compose.override.yaml`.
2. Start it, or start it again, with `docker compose up -d`. On Linux, make the backups folder first, as step 3 does. **A volume an Import server used before this release** holds a `/data/volumes` folder Docker made for the TEI mount, which belongs to root, so the server does not start, and its log gives this command, which gives the folder to the server's user once:

   ```bash
   docker compose run --rm --no-deps --user 0 --cap-add CHOWN --entrypoint chown frus 10001:10001 /data/volumes
   ```

   Then run `docker compose up -d` again.
3. In the browser app, **Admin ▸ Library** lists the catalogue's 553 volumes. **Download** fetches one, and **Download All** every volume not downloaded, about 3.3 GB of TEI and 141 MB of figure images for all of them. Each is a job, which **Jobs** follows, fetching the volumes one after another: Cancel… stops it between two volumes, keeping those it finished. A download a restart stops goes on when the server starts again, from the volume it was fetching. Once a download ends, the server indexes the volumes it brought, in a job of its own, which **Jobs** and **Status** follow, a volume at a time; Cancel… stops it before its next volume, or, within a volume, once its documents are stored, and the next indexing finishes that one. Search answers while a job writes the index, each volume found once it is stored, and the reader opens documents throughout. On a Mac with an M5, indexing all 553 volumes took about 25 minutes; a slower machine takes longer. With their files they take about 6.5 GB of disk. A volume that cannot be indexed is listed failed, with why; **Index** tries one again, and **Index All Waiting** every volume downloaded and not indexed.
4. To seed the index instead, copy an export into `/data/import`, as step 5 does: the server imports one at its index version, 81 on `edge` and 78 on the release `:1.1-1865` today, in place of the index it made, which it keeps as `frus.db.prev`, and the Library lists the export's volumes as indexed. Downloading a volume then brings its file, for the reader, and the server indexes the volume from it, whether the export held it or not.

What a download checks: GitHub's listing names each volume's size and its git blob SHA-1, the hash Git keeps a file by, and a file takes the place of the copy there only once it has that size and that hash; one that does not is left out, and the copy there stays. Just after the Office of the Historian corrects a volume, GitHub can serve the old file for a few minutes: the Library then says so, and Download asks again. A download leaves 64 MB free on the Docker volume, which your research shares, and stops when it cannot. **Remove…** deletes a downloaded volume's file and figure images, after a question; a volume the index holds leaves the index first, in a job, and is then gone from search, Browse and the reader. A volume the index holds is downloaded again by **Update**, once a check finds it corrected, as the Corrections bullet below sets out.

- **Side-load a volume.** **Admin ▸ Library ▸ Side-Load a Volume** takes a volume's TEI file of your own, of 64 MB at most, named after the volume, as `frus1969-76v99.xml`: a pre-release, say, or a corrected copy. The server checks it as FRUS Explorer's side-load does, keeps it in `/data/volumes` and indexes it. A name the catalogue lists makes the file that volume; any other volume is described by its own TEI header and listed after the catalogue's volumes, in Browse too, and in the Library, marked side-loaded, with no Download, since only its file brings it back; its citations say that this server cannot confirm it is published, with no history.state.gov link. A volume present already is refused: remove it first to replace it. The file is read with the XML parser's external entities off. From a shell, the same is one request, with an admin's token from `GET /api/v1/me`:

  ```bash
  curl -fsS -X POST -H 'Content-Type: application/xml' -H "Origin: http://localhost:8080" -H "X-CSRF-Token: <token>" --data-binary @frus1969-76v99.xml "http://localhost:8080/api/v1/admin/library/sideload?file=frus1969-76v99.xml"
  ```

- **The index's upkeep**, in **Admin ▸ Status**, each a job that **Jobs** follows. **Compact the Index** gives the disk back the room removed and re-indexed volumes left in the index, once the Docker volume has twice the index's live size and 64 MB more free, for SQLite's copy and its log: search waits while it runs, from seconds to minutes for the whole corpus, as fast as the disk writes the index's live data again. Status says how much a compaction would give back, as FRUS Explorer's Storage settings do. **Check the Index** runs SQLite's quick check and both full-text indexes' own while search answers. **Reset the Index…** empties the index and indexes every volume of the library into it again, which takes about as long as indexing them first did: search waits while the index is emptied, then answers over what is indexed, a volume at a time; nobody's research changes. A restart meanwhile goes on with it at the next start.
- **Corrections.** The Office of the Historian corrects volumes in place. **Admin ▸ Library ▸ Keeping Current ▸ Check for Corrections** compares each downloaded volume with GitHub's listing, as FRUS Explorer's Keeping Current does, and lists those changed since they were downloaded, a side-loaded copy among them; **Update**, or **Update All**, downloads the corrected file, which the server then indexes again, recording which documents the correction changed. Nobody's research changes: each user who annotated a changed document finds it on the Research page under **Changed by an update**, and a banner above it in the reader, whose **Review…** shows what changed, finds each highlight's words again and offers to move a highlight they no longer fit, and marks the document reviewed, for that user alone. **After an Update**, below, counts the changed documents by volume. A check reads GitHub's listing each time, once of its 60 readings an hour with no token.
- **Upgrading.** When a new release indexes at a later index version, the server re-indexes its volumes from their files at its first start, one after another, as FRUS Explorer does, while search answers over the index as it is; `/readyz` names the volumes still to go, and the Library says how many. A restart meanwhile begins the pass again at the next start. Nothing is downloaded again, so a volume the server has no file for, as one a seeding export brought, stays at the version it was indexed at until you download it or seed the index again with a new export. A release at the same index version starts on the index as it is: a Standalone server holding all 553 volumes, moved to a later build at index version 75, was ready six seconds after it started, with nothing indexed again. The index moved to version 78 with the first release for FRUS Explorer 1.1, in December 2026, and to 81 on `edge` at the end of that month, so a Standalone server moved to either from an earlier version indexes every volume again once. For all 553 volumes the move to 78 took 11 minutes on a Mac with an M5: search waited for the first two seconds, while the server opened the index, and then search and the reader answered throughout. The pass leaves room in the index where the rows it replaced were, 0.7 GB of 3.6 GB for the whole corpus; **Compact the Index** gives it back.

- **GitHub's limit.** GitHub lets an address with no token read its listing 60 times an hour. The server reads it once a download, and a download within five minutes of the last reading uses that reading. With a token, the limit is 5,000 an hour, and a reading of a listing that has not changed does not count; the server sends the token to GitHub's own API alone. A fine-grained token with no permissions reads a public repository.

  ```bash
  echo "FRUS_GITHUB_TOKEN=<token>" >> .env
  ```

- **No outbound traffic.** `FRUS_OFFLINE=true` in `.env` keeps the server from making any request outside: it serves what it holds, and the Library says that it downloads nothing.
- **A mirror.** `FRUS_LIBRARY_MIRROR=<url>` downloads from a server of your own in place of GitHub and history.state.gov: one folder served over http or https, holding each host's files under its name, `api.github.com/repos/HistoryAtState/frus/contents/volumes` (the listing, as GitHub's API gives it), `raw.githubusercontent.com/HistoryAtState/frus/master/volumes/<file>.xml` and `static.history.state.gov/frus/<volume>/<image>.png`. The Compose smoke test serves the fixtures so.
- **Behind a proxy for outbound traffic,** give the server `https_proxy`, and `no_proxy` for the hosts it reaches directly, in `compose.override.yaml`'s `environment` for `frus`: the server downloads through libcurl, which reads them.
- **Back to Import mode,** remove the `COMPOSE_FILE` line: the downloaded volumes stay in the Docker volume, under the TEI folder's mount, until you remove the volume.

## A PostgreSQL user store

The Compose install keeps your research data in `/data/app/app.db`, in the volume, and needs nothing else. A deployment that keeps it in a PostgreSQL database instead, as a managed database service runs one, sets `FRUS_USER_STORE` to the database's URL. At its first start the server makes the store's tables there, by the same numbered migrations as `app.db`'s, and from then on migrates them forward at each start, each migration in a transaction of its own. Search still reads FTS5: the server keeps a copy of what it reads, your notes' and summaries' text and your tags, in `/data/app/user-search.db`, made again from the database at each start and written beside each change. The image holds no PostgreSQL client tools; the server speaks PostgreSQL's protocol itself.

- **The database:** one of its own, on PostgreSQL 14 or later, in which the server's role can make tables, as in a database it owns: `CREATE ROLE frus LOGIN PASSWORD '…';` then `CREATE DATABASE frus OWNER frus;`. The tables go in the role's own search path, `public` for most roles.
- **The URL,** in the form PostgreSQL's own tools take: `postgres://frus@db.example.org:5432/frus`. Its connection uses TLS and checks the server's certificate and name against the system's trusted roots, `sslmode=verify-full`, unless the URL says otherwise: `sslrootcert=` names a PEM file of a provider's own roots, mounted into the container, for a service whose certificates the system does not trust; `sslmode=verify-ca` checks the certificate but not its name, `require` neither; `disable` is for a database on the same host or a private network only. The server refuses any other parameter.
- **The password** is best kept in a file named by `FRUS_POSTGRES_PASSWORD_FILE`, as a Compose secret mounts one, rather than in the URL, which `docker inspect` shows. The log names the URL without it.
- **The key file** for the keys people store in Settings ▸ Keys ([The key file](#the-key-file)) is one you make and name in `FRUS_SECRET_KEY_FILE`, the same for every server that opens the database, since each would otherwise make its own and none could open another's keys. Make it once, 32 random bytes, `head -c 32 /dev/urandom > frus-secret-key`, and keep a copy apart from the database's backups. Without it the server does not start:

  ```text
  frus-teams: the user store is a PostgreSQL database, which every server that shares it opens, so each needs the same key file for the stored keys, and FRUS_SECRET_KEY_FILE names none. Make one, 32 random bytes, give it to each server as a secret is mounted, readable by the server's user alone, and name it there by its whole path.
  ```
- **One server for each database,** for now: each server's copy for search follows its own writes alone, so a second server sharing the database would search what it had seen. A later phase adds the feed that keeps several in step.
- **Backups are the database service's,** with `pg_dump` and `pg_restore` or its own snapshots. The server takes none of a PostgreSQL store, `frus-teams backup` and `restore` refuse one, and `/api/v1/admin/backup` has none to give: the backups in `/data/backups` and your backups folder are of `app.db`.
- **To move your research** from `app.db` to PostgreSQL, export it with Settings ▸ Data ▸ Export as JSON, with Include AI-Generated Summaries on, start the server with the PostgreSQL store, and import the file in the same pane.

With Compose, give the settings to the server in `compose.override.yaml` beside `compose.yaml`, which Compose reads with it:

```yaml
services:
  frus:
    environment:
      FRUS_USER_STORE: postgres://frus@db.example.org:5432/frus
      FRUS_POSTGRES_PASSWORD_FILE: /run/secrets/postgres_password
      FRUS_SECRET_KEY_FILE: /run/secrets/frus_secret_key
    secrets: [postgres_password, frus_secret_key]

secrets:
  postgres_password:
    file: ./postgres-password    # the password alone
  frus_secret_key:
    file: ./frus-secret-key      # 32 random bytes
```

Compose mounts each file as it is on the host, so on Linux each must be readable by UID 10001, the server's user, as the TEI files must be, and best by no one else: `sudo chown 10001 postgres-password frus-secret-key && sudo chmod 400 postgres-password frus-secret-key`. Then run `docker compose up -d`. The log names the store as the server starts, and `FRUS_USER_STORE=sqlite`, or no setting, goes back to `app.db`, which the server leaves as it was.

## Settings

These go in `.env` beside `compose.yaml`. A PostgreSQL user store's go in `compose.override.yaml`, as A PostgreSQL user store sets out, and so do a backups remote's own settings, as Send the backups to a remote sets out, and `https_proxy` and `no_proxy`, for a Standalone server behind a proxy for outbound traffic.

| Setting | Default | Meaning |
| --- | --- | --- |
| `FRUS_TEI_DIR` | `./tei` | Folder of TEI volumes, mounted read-only |
| `FRUS_BACKUP_DIR` | `./backups` | Folder that receives a copy of each daily backup of your research, which keeps its own seven: see Backups and restore. On Linux it must be writable by UID 10001 |
| `FRUS_BACKUP_HOUR` | `3` | Hour of the daily backup, 0 to 23, in `TZ`'s time zone |
| `FRUS_BACKUP_REMOTE` | none | An rclone remote and a path in it, such as `offsite:frus-backups`, that receives each daily backup too, with the remote's own settings in `compose.override.yaml`: see [Send the backups to a remote](#send-the-backups-to-a-remote). Refused beside a PostgreSQL user store or `FRUS_OFFLINE=true` |
| `TZ` | `UTC` | The container's time zone, which the backup's hour is in, such as `America/New_York` |
| `FRUS_HOST_PORT` | `8080` | Port on this machine's 127.0.0.1 |
| `FRUS_PUBLIC_URL` | `http://localhost:8080`, on `FRUS_HOST_PORT` | The address people open. Behind a reverse proxy, its address, which may end in a path such as `/frus-explorer/`: see Behind a reverse proxy. A change to your research data is taken only from a page at this address; on this machine, `localhost`, `127.0.0.1` and `[::1]` at its port are one address |
| `FRUS_USER_DATA` | `on` | `off` makes a read-only server, which keeps no tags, highlights, notes or other research data and refuses any change |
| `FRUS_AUTH` | `none` | `local` signs people in with accounts of the server's own: see [Accounts](#accounts). `header` signs them in through the proxy, which names each in a header: see [Signing in through the proxy](#signing-in-through-the-proxy) |
| `FRUS_AUTH_HEADER` | `X-Forwarded-User` | With `FRUS_AUTH=header`, the header the proxy names the person in |
| `FRUS_TRUSTED_PROXIES` | none | With `FRUS_AUTH=header`, which it needs, the proxy's addresses or CIDR ranges, separated by commas. Every request from elsewhere is refused, but `/healthz` and `/readyz`. With `FRUS_AUTH=local`, the proxy in front, whose `X-Forwarded-For` names each browser, so that failed sign-ins are counted by the browser's address |
| `FRUS_ADMIN_USERS` | none | With `FRUS_AUTH=header`, the admins, by the names the proxy gives them, separated by commas |
| `FRUS_IMAGE` | `ghcr.io/joshbotts/frus-explorer-for-teams:edge` | The image to run: a release, or `edge` (see [Releases](#releases)) |
| `COMPOSE_PROFILES` | none | `pdf` starts Gotenberg, for a collection's PDF and an Archives Visit's packet's: see [PDF export](#pdf-export) |
| `COMPOSE_FILE` | `compose.yaml` | `compose.yaml:compose.standalone.yaml` runs a Standalone server, which keeps a library of its own: see [Standalone mode](#standalone-mode) |
| `FRUS_GITHUB_TOKEN` | none | In Standalone mode, a GitHub token, sent with the library's reading of GitHub's listing to GitHub's own API alone, which raises its limit of 60 readings an hour to 5,000 |
| `FRUS_LIBRARY_MIRROR` | none | In Standalone mode, a server of your own to download the volumes and their figure images from, in place of GitHub and history.state.gov: see [Standalone mode](#standalone-mode) |
| `FRUS_OFFLINE` | `false` | `true` keeps the server from making any request outside: a Standalone server serves what it holds and downloads nothing |
| `FRUS_NARA_API_KEY` | none | The server's own NARA Catalog key, which serves whoever has none of their own while an admin has stored none in Administration ▸ Keys, as a server with `FRUS_USER_DATA=off` can store none. Keep `.env` readable by you alone |
| `FRUS_ENCODER` | `on` | `off` keeps search by meaning's encoder from starting, and the server offers no search by meaning: see [Semantic](#semantic) |

## Notes

- **Only this machine can reach the server,** unless a reverse proxy on it forwards to it, as Behind a reverse proxy sets out. The server can sign people in with accounts of its own, as Accounts sets out, or a proxy can sign people in for it, as Signing in through the proxy sets out.
- **Keep `/data` in the Docker volume.** On a Mac, a folder shared from macOS is not a local filesystem to SQLite. On Linux, replacing the volume with a host folder in `compose.yaml` works if that folder is writable by UID 10001, the server's user.
- **On Linux,** the TEI files must be readable by UID 10001; a clone made with the usual umask is. The backups folder must be writable by it, as step 3 makes it. On a host with SELinux enforcing, add `,z` after `ro` in the TEI volume line of `compose.yaml`, and `:z` after `/backups` in the backups line. To run `docker` without `sudo`, your user must be in the `docker` group.
- **Backups** of your research data are daily, as Backups and restore sets out, and leave this machine only for a remote you name; the index is not among them, since it can always be imported again. An upgrade that changes the layout of the server's own store, `/data/app/app.db`, first copies it into `/data/backups`, and into your backups folder. If the change fails, the server leaves the store as it was and does not start, and its log names the copy; Compose starts it again, and it tries again without taking another copy.
- **Going back to an older server** after such an upgrade: the older server cannot open the changed store, and does not start. Restore the copy from before the upgrade first, with the newer server's image, and the server stopped. `docker compose run --rm frus restore` lists the copies; name the newest `app-…-before-migration-….db`:

  ```bash
  docker compose stop
  ```

  ```bash
  docker compose run --rm frus restore app-20261027T070000Z-before-migration-3.db
  ```

  Then set `FRUS_IMAGE` to the older server and run `docker compose up -d`. A server from before the daily backups has no `restore`, so restore with the newer image first, as here.
- **Podman and Colima** run the same Compose file; this guide has not been tested with them yet.
