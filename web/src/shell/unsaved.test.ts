// The words a page holds that are saved nowhere (PLAN's S39c): those typed in a field that is sent only with its form, against
// what the reader found in it, those a field or an editor of formatted text says are unsaved, and those a field was still to
// save as it went. And when a field that saves its words says so, and what it shows as its record changes.
import { act, cleanup, renderHook } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { forgetWords, unsavedWords, useDraft, useUnsaved, watchTyping, wordsLeft, writingHere } from './unsaved';

let stop: () => void;

beforeEach(() => {
  stop = watchTyping();
});

afterEach(() => {
  cleanup();
  stop();
  forgetWords();
  document.body.replaceChildren();
});

/** Puts `html` on the page, and gives the field `at` the focus. */
function shown(html: string, at = 'textarea, input'): HTMLInputElement {
  document.body.replaceChildren(...new DOMParser().parseFromString(html, 'text/html').body.childNodes);
  const field = document.querySelector<HTMLInputElement>(at)!;
  field.focus();
  return field;
}
const type = (field: HTMLInputElement, text: string) => {
  field.value = text;
  field.dispatchEvent(new Event('input', { bubbles: true }));
};

describe('the words that are saved nowhere', () => {
  it.each(['<textarea></textarea>', '<input>', '<input type="text">', '<input type="url">'])('are those typed in %s', (html) => {
    const field = shown(`<dialog open>${html}</dialog>`);
    expect([unsavedWords(), writingHere()]).toEqual([[], false]);
    type(field, 'Who proposed it?');
    expect([unsavedWords(), writingHere()]).toEqual([['Who proposed it?'], true]);
    field.blur();
    expect([unsavedWords(), writingHere()]).toEqual([['Who proposed it?'], false]);
  });

  it('are none that the reader found in a field, or that the page put in it', () => {
    const field = shown('<textarea>As it was</textarea>');
    expect(unsavedWords()).toEqual([]);
    field.value = 'Read again';
    expect(unsavedWords()).toEqual([]);
    type(field, 'As it was, and more');
    expect(unsavedWords()).toEqual(['As it was, and more']);
    type(field, 'As it was');
    expect(unsavedWords()).toEqual([]);
    type(field, '  ');
    expect(unsavedWords()).toEqual([]);
  });

  it.each(['<input type="search">', '<input type="password">', '<input type="date">', '<textarea readonly></textarea>'])('are none in %s, which holds nothing being written', (html) => {
    type(shown(html), '1962-10-22');
    expect([unsavedWords(), writingHere()]).toEqual([[], false]);
  });

  it('are what a field that saves them says, whatever was typed in it', () => {
    const field = shown('<textarea data-unsaved="false"></textarea>');
    type(field, 'Saved');
    expect([unsavedWords(), writingHere()]).toEqual([[], false]);
    field.dataset['unsaved'] = 'true';
    expect([unsavedWords(), writingHere()]).toEqual([['Saved'], true]);
  });

  it('are an editor’s of formatted text by its paragraphs, each field’s by itself, in their order on the page', () => {
    shown(
      '<input id="name"><div data-unsaved="true"><button>Bold</button><div contenteditable="true"><p>One <strong>and</strong> two</p><p><br></p><p>Three</p></div></div>' +
        '<div data-unsaved="false"><div contenteditable="true"><p>Saved</p></div></div><textarea></textarea>',
      'textarea',
    );
    type(document.querySelector('textarea') as unknown as HTMLInputElement, 'Last');
    type(document.querySelector('#name')!, 'First');
    expect(unsavedWords()).toEqual(['First', 'One and two\n\nThree', 'Last']);
  });

  it('are a paragraph’s that shows them, where the editor they were typed in is closed', () => {
    shown('<input><p data-unsaved="true">Read these\ntogether.</p><p data-unsaved="false">Saved</p>', 'input');
    expect([unsavedWords(), writingHere()]).toEqual([['Read these\ntogether.'], true]);
  });

  it('are those a field was still to save as it went, after the page’s own, until a record has them', () => {
    const field = (same?: (one: string, other: string) => boolean) => renderHook(() => useUnsaved(same));
    const [title, note] = [field(), field()];
    act(() => title.result.current.typed('Vienna'));
    act(() => note.result.current.typed('Read these\ntogether.'));
    title.unmount();
    note.unmount();
    // The first is on the page again, as its own field breaks its lines, and is told once.
    shown('<input id="name"><div data-unsaved="true"><div contenteditable="true"><p>Read these</p><p>together.</p></div></div>', '#name');
    type(document.querySelector('#name')!, 'Berlin');
    expect(unsavedWords()).toEqual(['Berlin', 'Read these\ntogether.', 'Vienna']);
    expect(writingHere()).toBe(true);
    document.body.replaceChildren();
    expect([wordsLeft(), writingHere()]).toEqual([['Vienna', 'Read these\ntogether.'], false]);
    // Its save is answered though the field has gone; an answer to less than was typed is no answer to the rest.
    title.result.current.taken('Vien');
    expect(wordsLeft()).toHaveLength(2);
    title.result.current.taken('Vienna');
    expect(wordsLeft()).toEqual(['Read these\ntogether.']);
    // Typed once more elsewhere, and saved.
    const again = field();
    act(() => again.result.current.typed('Read these together. '));
    act(() => again.result.current.taken('Read these together. '));
    expect(unsavedWords()).toEqual([]);
  });

  it('are none once they are another’s to read', () => {
    const { result, unmount } = renderHook(() => useUnsaved());
    act(() => result.current.typed('Vienna'));
    unmount();
    forgetWords();
    expect(unsavedWords()).toEqual([]);
  });
});

describe('a field that saves its words', () => {
  const trimmed = (one: string, other: string) => one.trim() === other.trim();
  const field = (held: string) => {
    const { result, rerender } = renderHook(({ held }) => useDraft(held, trimmed), { initialProps: { held } });
    return {
      shows: () => [result.current.draft, result.current.unsaved],
      type: (text: string) => act(() => result.current.type(text)),
      taken: (text: string) => act(() => result.current.taken(text)),
      putBack: () => act(() => result.current.putBack()),
      recordReads: (text: string) => rerender({ held: text }),
    };
  };

  it('shows its record’s, as they change, and none of them is unsaved', () => {
    const name = field('Berlin');
    expect(name.shows()).toEqual(['Berlin', false]);
    name.recordReads('Vienna');
    expect(name.shows()).toEqual(['Vienna', false]);
  });

  it('keeps those typed over a change of the record’s, unsaved until they are taken', () => {
    const name = field('Berlin');
    name.type('Berlin, 1961');
    name.recordReads('Vienna');
    expect(name.shows()).toEqual(['Berlin, 1961', true]);
    // An answer to what was sent before the last of them were typed.
    name.taken('Berlin, 19');
    expect(name.shows()).toEqual(['Berlin, 1961', true]);
    name.taken('Berlin, 1961');
    expect(name.shows()).toEqual(['Berlin, 1961', false]);
  });

  it('has none unsaved once a name is taken without the space typed at its end, and follows the record from then on', () => {
    const name = field('Berlin');
    name.type('Vienna ');
    name.recordReads('Vienna');
    name.taken('Vienna ');
    // The space stays, since the reader may be about to type after it.
    expect(name.shows()).toEqual(['Vienna ', false]);
    name.recordReads('Laos');
    expect(name.shows()).toEqual(['Laos', false]);
  });

  it('shows its record’s again once they are put back', () => {
    const name = field('Berlin');
    name.type(' ');
    name.putBack();
    expect(name.shows()).toEqual(['Berlin', false]);
  });
});
