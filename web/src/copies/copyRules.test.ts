// What a reader is told of a copy (PLAN's S39b), read here in whole sentences, as the page puts them together from the server's
// counts and names; where a copy may go; and the page that shows each kind.
import { describe, expect, it } from 'vitest';
import type { CopyCount, CopyKind, CopyOutcome, InboxItem } from '../api/copies';
import type { TeamSpace } from '../api/spaces';
import { heldLine, keptAs, namesOf, outcomeLines, pageOf, placesFor, sentLine, sentLines, takes, titled } from './copyRules';

const team = (id: string, name: string, role: TeamSpace['role']): TeamSpace => ({ id, name, kind: 'team', role });
const cuba = team('team-1', 'Cuba Desk', 'editor');
const berlin = team('team-2', 'Berlin Desk', 'viewer');
const laos = team('team-3', 'Laos Desk', 'manager');

const outcome = (fields: Partial<CopyOutcome> & Pick<CopyOutcome, 'kind'>): CopyOutcome => ({
  id: 'NEW',
  joined: false,
  with: [],
  tagsFound: [],
  tagsMade: [],
  projectsLeft: [],
  notesLeft: 0,
  ...fields,
});

const every: CopyKind[] = [
  'note',
  'highlight',
  'tag',
  'collection',
  'collectionTemplate',
  'project',
  'savedSearch',
  'workingCorpus',
  'volumeScope',
  'visitPlan',
  'summary',
];

describe('where a copy may go', () => {
  it('is to the teams the reader may add to, and from a team to their own space first', () => {
    expect(placesFor([berlin, cuba, laos], null).map(({ id, name }) => [id, name])).toEqual([
      ['team-1', 'Cuba Desk'],
      ['team-3', 'Laos Desk'],
    ]);
    expect(placesFor([berlin, cuba, laos], 'team-1').map(({ id, name, said }) => [id, name, said])).toEqual([
      [null, 'Your Own Space', 'your own space'],
      ['team-3', 'Laos Desk', 'Laos Desk'],
    ]);
    expect(placesFor([berlin], null)).toEqual([]);
  });

  it('tells two teammates of one name apart, and no others', () => {
    const named = namesOf([
      { id: 'erin', name: 'Erin' },
      { id: 'ed.1', name: 'Ed' },
      { id: 'ed.2', name: 'Ed' },
    ]).map(({ name }) => name);
    expect(named[0]).toBe('Erin');
    expect(new Set(named).size).toBe(3);
    expect(named[1]).toContain('ed.1');
    expect(named[2]).toContain('ed.2');
  });
});

describe('what the dialog calls a record', () => {
  it('is its name, or the kind of thing it is', () => {
    expect(titled({ kind: 'collection', id: 'A', name: 'Briefing book' })).toBe('“Briefing book”');
    expect(titled({ kind: 'note', id: 'A' })).toBe('the Note');
  });

  it('says of every kind what goes with it, and of a smart collection what is not in it', () => {
    for (const kind of every) expect(takes({ kind, id: 'A' }), kind).toMatch(/^The copy .+\.$/);
    expect(takes({ kind: 'collection', id: 'A', smart: true })).not.toBe(takes({ kind: 'collection', id: 'A' }));
  });
});

describe('what became of what the original held', () => {
  it('has nothing to say of a record that went whole', () => {
    expect(outcomeLines(outcome({ kind: 'workingCorpus', name: 'Berlin' }), 'Cuba Desk')).toEqual([]);
  });

  it('says what went along, what was there already, which tags are new there, and what stayed', () => {
    const lines = outcomeLines(
      outcome({
        kind: 'collection',
        name: 'Briefing book',
        // In an order that isn't the one they are said in, as the server might send them.
        with: [
          { what: 'summary', count: 1, found: 0 },
          { what: 'highlight', count: 1_204, found: 2 },
          { what: 'prompt', count: 1, found: 1 },
        ],
        tagsFound: ['Berlin', 'Who Lost China?', 'Laos'],
        tagsMade: ['Cuba'],
        projectsLeft: ['Missiles', 'Turkey'],
        notesLeft: 3,
      }),
      'your own space',
    );
    expect(lines).toEqual([
      'The copy took 1,202 highlights and 1 summary with it.',
      'The copy uses 2 highlights and 1 prompt that your own space already had.',
      'The tags “Berlin,” “Who Lost China?” and “Laos” were already in your own space.',
      'The tag “Cuba” is new in your own space.',
      'The copy isn’t filed under “Missiles” or “Turkey,” projects that your own space doesn’t have.',
      'The copy leaves out 3 research notes that go with the original.',
    ]);
  });

  it('says of a tag which documents it’s on, and that it joined the one there', () => {
    const on = (count: number, found: number, joined = false) =>
      outcomeLines(outcome({ kind: 'tag', name: 'Berlin', joined, with: [{ what: 'document', count, found }] }), 'Cuba Desk');
    expect(on(3, 0)).toEqual(['The tag is on the same 3 documents.']);
    expect(on(1, 0)).toEqual(['The tag is on the same document.']);
    expect(on(3, 1, true)).toEqual([
      'The copy joined the tag “Berlin,” which Cuba Desk already had.',
      'The tag is on the same 3 documents, and was already on 1 of them.',
    ]);
    expect(on(1, 1, true)[1]).toBe('The tag was already on the same document.');
  });

  it('says that a highlight’s note stayed, and where a template or a search is listed', () => {
    const sent = (kind: CopyKind, notesLeft: number, counts: CopyCount[] = []) => sentLines({ record: { kind, with: counts, tags: [] }, notesLeft }).slice(1);
    expect(sent('highlight', 1)).toEqual(['The note linked to the highlight isn’t in the copy. A copy of the note takes both.']);
    expect(sent('collection', 1, [{ what: 'summary', count: 1, found: 0 }, { what: 'prompt', count: 1, found: 0 }])).toEqual([
      'The copy took 1 summary and 1 prompt with it.',
      'The copy leaves out 1 research note that goes with the original.',
    ]);
    expect(sent('collection', 0)).toEqual([]);
    expect(outcomeLines(outcome({ kind: 'collectionTemplate', name: 'Seminar' }), 'Cuba Desk')).toEqual([
      'The template is in the settings of every collection there.',
    ]);
    expect(outcomeLines(outcome({ kind: 'savedSearch', name: 'Berlin' }), 'Cuba Desk')).toEqual(['The search is in Search, under Saved searches.']);
  });
});

describe('the page that shows a copy', () => {
  it('is its own, or that of the document or the list it’s in', () => {
    const on = { volumeId: 'frus1961-63v06', documentId: 'd1' };
    expect(every.map((kind) => [kind, pageOf(outcome({ kind, ...(['note', 'highlight', 'summary'].includes(kind) ? on : {}) }))])).toEqual([
      ['note', 'doc/frus1961-63v06/d1?rail=research&researchNote=NEW'],
      ['highlight', 'doc/frus1961-63v06/d1?rail=research'],
      ['tag', 'settings/tags'],
      ['collection', 'collections/NEW'],
      ['collectionTemplate', 'collections'],
      ['project', 'projects/NEW'],
      ['savedSearch', 'search'],
      ['workingCorpus', 'browse/corpora/NEW'],
      ['volumeScope', 'browse/scopes/NEW'],
      ['visitPlan', 'visits/NEW'],
      ['summary', 'doc/frus1961-63v06/d1?rail=research'],
    ]);
  });
});

describe('what the inbox says of a copy', () => {
  const item = (fields: Partial<InboxItem>): InboxItem => ({ id: 'I', kind: 'copy', from: { id: 'erin', name: 'Erin' }, ...fields });
  const sent = (fields: Partial<NonNullable<InboxItem['copy']>> & { kind: CopyKind }) => item({ copy: { with: [], tags: [], ...fields }, documentTitle: '1. Telegram' });

  it('is who sent it, and what it is by its name or its document', () => {
    expect(sentLine(sent({ kind: 'collection', name: 'Briefing book' }))).toBe('Erin sent you a collection, “Briefing book.”');
    expect(sentLine(sent({ kind: 'savedSearch', name: 'Who Lost China?' }))).toBe('Erin sent you a saved search, “Who Lost China?”');
    expect(sentLine(sent({ kind: 'note', opening: 'A note.' }))).toBe('Erin sent you a research note on “1. Telegram.”');
  });

  it('holds for a sender the server no longer knows, and for a copy it can’t read', () => {
    expect(sentLine({ ...sent({ kind: 'tag', name: 'Berlin' }), from: undefined })).toBe('Someone who is no longer on this server sent you a tag, “Berlin.”');
    expect(sentLine(item({}))).toBe('Erin sent you a copy that this server can’t read. You can only dismiss it.');
  });

  it('says what it holds and what comes with it', () => {
    expect(heldLine({ kind: 'collection', documents: 12, with: [{ what: 'highlight', count: 2, found: 0 }, { what: 'summary', count: 1, found: 0 }], tags: [] })).toBe(
      '12 documents · 2 highlights and 1 summary',
    );
    expect(heldLine({ kind: 'volumeScope', volumes: 1, with: [], tags: [] })).toBe('1 volume');
    expect(heldLine({ kind: 'note', with: [], tags: [] })).toBe('');
  });

  it('calls a kept one by its name, or the kind of thing it is', () => {
    expect(keptAs({ kind: 'tag', name: 'Berlin' })).toBe('“Berlin”');
    expect(keptAs({ kind: 'highlight' })).toBe('The highlight');
  });
});
