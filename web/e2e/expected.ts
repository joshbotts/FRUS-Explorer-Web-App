// What the suite expects of the synthetic export (scripts/synthetic-export --own-text), fixtures/tei
// and fixtures/own-text/frus1969-76v01.xml.

/** The two documents the synthetic export's index finds for "treaties", from its rows. */
export const treatiesResults = ['1. Telegram From the Embassy in the Soviet Union', '2. Memorandum of Conversation'];

/**
 * The words for their dates, which the kit's `SearchResultDate` writes from the export's rows. The
 * rows print no dateline, so each draws its day, as the Mac's window draws a section's.
 */
export const treatiesDates = ['November 9, 1960', 'November 10, 1960'];

/** A sentence of frus1961-63v06 d1's text, from its TEI. */
export const d1Text = 'Allow me to congratulate you on the occasion of your election';

/**
 * frus1961-63v06 d1 in Chicago style, as the kit's formatter writes it from the manifest's entry
 * for the volume and the synthetic export's row: since FRUS-Explorer#2053, the note the Chicago
 * Manual of Style gives, which opens with the document's heading. A pin move that changes the entry
 * or the formatter changes this, as it would a golden file;
 * Tests/FRUSLightServerTests/CitationAndWebClientTests.swift holds the same note cited with no
 * index, which begins at the volume.
 */
export const d1Chicago =
  'Telegram From the Embassy in the Soviet Union, in Foreign Relations of the United States, 1961–1963, ed. Glenn W. LaFantasie, vol. 6, Kennedy-Khrushchev Exchanges, ed. Charles S. Sampson (Government Printing Office, 1996), doc. 1.';

/**
 * frus1961-63v06 d1's BibTeX and RIS records, as the kit's exporters write them for the synthetic
 * export's row: its header for a title, the TEI's number and the year the TEI header states.
 * Tests/FRUSLightServerTests/CitationAndWebClientTests.swift holds the same text.
 */
export const d1BibTeX = [
  '@incollection{frus1961-63v06_d1,',
  '  title     = {1. Telegram From the Embassy in the Soviet Union},',
  '  booktitle = {Foreign Relations of the United States, 1961--1963, Volume VI, Kennedy-Khrushchev Exchanges},',
  '  editor    = {Charles S. Sampson},',
  '  publisher = {Government Printing Office},',
  '  address   = {Washington, D.C.},',
  '  year      = {1996},',
  '  note      = {Document 1},',
  '  url       = {https://history.state.gov/historicaldocuments/frus1961-63v06/d1}',
  '}',
].join('\n');
export const d1RIS = [
  'TY  - CHAP',
  'TI  - 1. Telegram From the Embassy in the Soviet Union',
  'T2  - Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges',
  'A3  - Charles S. Sampson',
  'PB  - Government Printing Office',
  'CY  - Washington, D.C.',
  'PY  - 1996',
  'UR  - https://history.state.gov/historicaldocuments/frus1961-63v06/d1',
  'M2  - FRUS Document 1',
  'ER  - ',
].join('\n');

/** frus1961-63v06 as the catalogue names it, and its compilation's heading. */
export const v06Title = 'Foreign Relations of the United States, 1961–1963, Volume VI, Kennedy-Khrushchev Exchanges';
export const v06Compilation = 'Kennedy-Khrushchev Exchanges';

/** d2 as the synthetic export's index names it; its footnote names Document 1. */
export const d2Header = '2. Memorandum of Conversation';
export const d2Text = 'I am most appreciative of your courtesy in sending me a message';

/** p_KNS2, from frus1961-63v06's list of names (fixtures/tei/frus1961-63v06.xml). */
export const khrushchev = { name: 'Khrushchev, Nikita S.', description: 'Chairman of the Council of Ministers of the Soviet Union' };

/**
 * frus1969-76v01 here is the kit's fixture for a section's own text (fixtures/own-text), under the id
 * the kit's tests give it: the export holds the own text of its conference, which holds only
 * sections, and of the conference's first meeting, with the meeting's two documents.
 */
export const ownText = {
  volumeId: 'frus1969-76v01',
  volumeTitle: 'Foreign Relations of the United States, 1969–1976, Volume I, Foundations of Foreign Policy, 1969–1972',
  conference: 'The Conference',
  meeting: 'First Meeting',
  /** The sentence under the row, the app's. */
  note: 'The text this section prints outside the documents and sections it holds.',
  /** Words of the meeting's own text, its list of those present, and of the conference's. */
  meetingText: 'Marshall and Brooke',
  conferenceText: 'Synopsis of the conference.',
  /** The meeting's first document, which the reader's order puts after its own text. */
  firstDocument: '1. Minutes',
};
