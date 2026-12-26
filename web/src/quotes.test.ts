// The cases `ServerWordsParityTests` reads the kit's rule and the server's by.
import { describe, expect, it } from 'vitest';
import { insideQuotes } from './quotes';

describe('insideQuotes', () => {
  it.each([
    ['Saved “Berlin”.', 'Saved “Berlin.”'],
    ['Saved as “Berlin”. Find it under Working Corpora.', 'Saved as “Berlin.” Find it under Working Corpora.'],
    ['The linked document is in “Berlin”, which isn’t here.', 'The linked document is in “Berlin,” which isn’t here.'],
    ['Saved “Who Lost China?”.', 'Saved “Who Lost China?”'],
    ['In “Who Lost China?”, which isn’t here.', 'In “Who Lost China?” which isn’t here.'],
    ['Saved “Relations with the U.S.S.R.”.', 'Saved “Relations with the U.S.S.R.”'],
    ['In “Relations with the U.S.S.R.”, which isn’t here.', 'In “Relations with the U.S.S.R.,” which isn’t here.'],
    ['Saved “The “Berlin” note”.', 'Saved “The “Berlin” note.”'],
    ['Saved “Berlin”', 'Saved “Berlin”'],
    ['Saved “Berlin” here.', 'Saved “Berlin” here.'],
    ['Nothing is quoted here.', 'Nothing is quoted here.'],
  ])('%s', (sentence, set) => {
    expect(insideQuotes(sentence)).toBe(set);
  });
});
