// A collection's settings as a viewer of a team reads them (PLAN's S39c): the sentences an editor's step rows say, the saved
// search a smart collection follows, or what has become of it, with nothing about what an editor can do; and a section's title
// with the body depth it sets for its documents.
import { cleanup, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it } from 'vitest';
import type { CollectionDetail, CollectionEntry } from '../api/collections';
import { copy } from '../copy';
import { HeadingReading } from './EntryRows';
import { SettingsReading } from './SettingsReading';

afterEach(cleanup);

const words = copy.collectionSettings;
const reading = (fields: Partial<CollectionDetail>) => {
  render(<SettingsReading detail={{ documentsSummary: 'Like Briefing · 1 differs', apparatusSummary: 'Contents, Bibliography', ...fields } as CollectionDetail} />);
  const section = screen.getByRole('region', { name: words.title });
  expect(section.querySelector('button, a, input, select')).toBeNull();
  return [...section.querySelectorAll('dt')].map((term) => [term.textContent, term.nextElementSibling!.textContent]);
};
const steps = [
  [words.documents, 'Like Briefing · 1 differs'],
  [words.apparatus, 'Contents, Bibliography'],
];

describe('a collection’s settings, for a viewer', () => {
  it('are what its two steps come to', () => {
    expect(reading({})).toEqual(steps);
  });

  it.each([
    ['the search it follows', { savedSearchName: 'Letters' }, 'Letters'],
    ['one that is gone', {}, `${words.smartMissing}${copy.spaces.viewer.smartMissing}`],
    ['one by a tag that is gone', { savedSearchName: 'Letters', savedSearchTagDeleted: true }, `Letters${copy.spaces.viewer.smartDeletedTag}`],
  ])('are, of a smart one, %s', (_, fields, said) => {
    expect(reading({ savedSearchId: 'S1', ...fields })).toEqual([...steps, [words.smartHeader, said]]);
  });
});

describe('a section’s title, for a viewer', () => {
  const heading = (fields: Partial<CollectionEntry>) =>
    render(<HeadingReading entry={{ id: 'H1', kind: 'heading', depth: 1, ...fields } as CollectionEntry} collapsed={false} hiddenCount={0} onToggle={() => {}} />).container.textContent;

  it('says the body depth the section sets, if it sets one', () => {
    expect(heading({ text: 'Vienna', bodyDepthOverride: 'summaryOnly' })).toContain(`Vienna${words.bodyDepth}: Summary only`);
    cleanup();
    expect(heading({ text: 'Vienna', bodyDepthFollows: 'Follow the collection: Full document' })).not.toContain(words.bodyDepth);
  });

  it('is what the app calls a section with none', () => {
    expect(heading({ text: ' ' })).toContain(copy.collectionEditor.untitledSection);
  });
});
