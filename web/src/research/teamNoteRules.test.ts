import { describe, expect, it } from 'vitest';
import type { RecordStamp } from '../api/types';
import { openingOf, teamNoteAddress, writtenBy } from './teamNoteRules';

const [maren, eli] = [{ id: 'maren', name: 'Maren' }, { id: 'eli', name: 'Eli' }];
const stamp = (madeBy: RecordStamp['madeBy'], changedBy: RecordStamp['changedBy']): RecordStamp => ({ number: 1, madeBy, madeAt: null, changedBy, changedAt: null });

describe('who wrote a team’s note', () => {
  it.each([
    ['its writer', stamp(maren, maren), 'Maren'],
    ['its writer, whom no one is known to have followed', stamp(maren, null), 'Maren'],
    ['its writer, and whoever changed it last', stamp(maren, eli), 'Maren, changed by Eli'],
    ['two who show one name', stamp(maren, { id: 'maren-2', name: 'Maren' }), 'Maren, changed by Maren'],
    ['whoever changed it, where no one is known to have written it', stamp(null, eli), 'Changed by Eli'],
    ['no one, where none is known', stamp(null, null), 'Writer not known'],
  ])('is %s', (_what, version, line) => {
    expect(writtenBy(version)).toBe(line);
  });
});

describe('a long note’s opening', () => {
  // Of eleven characters with the space, of which the opening's 360 hold no whole number.
  const words = (count: number) => Array.from({ length: count }, (_, at) => `passage${String(at).padStart(3, '0')}`).join(' ');

  it('is there only where enough of the note would wait to be worth a press', () => {
    expect(openingOf('')).toBeNull();
    expect(openingOf('a'.repeat(480))).toBeNull();
    expect(openingOf(Array(10).fill('line').join('\n'))).toBeNull();
    // What ends it says nothing.
    expect(openingOf(`One line.${'\n'.repeat(40)}`)).toBeNull();
    expect(openingOf('a'.repeat(481))).not.toBeNull();
    expect(openingOf(Array(11).fill('line').join('\n'))).toBe(`${Array(8).fill('line').join('\n')}…`);
  });

  it('ends at the end of a word, and is a part of the note as it is', () => {
    const text = words(100);
    const opening = openingOf(text)!;
    expect(opening).toMatch(/ passage\d{3}…$/);
    expect(opening.length).toBeGreaterThan(340);
    expect(opening.length).toBeLessThanOrEqual(361);
    expect(text.startsWith(opening.slice(0, -1))).toBe(true);
  });

  it('ends at the end of a letter where a word is longer than that, and never within one', () => {
    // A family of four, one letter of eleven code units, and a line with no spaces.
    const family = '\u{1F469}\u{200D}\u{1F469}\u{200D}\u{1F467}\u{200D}\u{1F466}';
    for (const text of [family.repeat(60), 'x'.repeat(900), '\u{6587}\u{4EF6}'.repeat(400), `a${'\u{1D5D4}'.repeat(300)}`]) {
      const opening = openingOf(text)!.slice(0, -1);
      expect(text.startsWith(opening)).toBe(true);
      expect(opening.length).toBeGreaterThan(300);
      expect(opening.length).toBeLessThanOrEqual(360);
      const letters = [...new Intl.Segmenter('en-US', { granularity: 'grapheme' }).segment(text)].map(({ index }) => index);
      expect(letters).toContain(opening.length);
    }
  });
});

describe('a team’s note’s address', () => {
  it('is the document’s in the team’s space, its rail open, with the note named, and whatever is in an id kept in it', () => {
    const team = 'team-6f1d2c3b-4a59-4687-9a0b-1c2d3e4f5061';
    const note = 'A0000000-0000-4000-8000-000000000000';
    expect(teamNoteAddress(team, 'frus1961-63v06', 'd1', note)).toBe(`/teams/${team}/doc/frus1961-63v06/d1?rail=research&researchNote=${note}`);
    expect(teamNoteAddress(team, 'a/b', 'c?d', note)).toBe(`/teams/${team}/doc/a%2Fb/c%3Fd?rail=research&researchNote=${note}`);
  });
});
