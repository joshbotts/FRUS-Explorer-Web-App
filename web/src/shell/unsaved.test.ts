// The words a page holds that are saved nowhere (PLAN's S39c): those typed in a field that is sent only with its form, against
// what the reader found in it, those a field or an editor of formatted text says are unsaved, and those a field was still to
// save as it went.
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { forgetWords, holdWords, letGoWords, unsavedWords, watchTyping, wordsLeft, writingHere } from './unsaved';

let stop: () => void;

beforeEach(() => {
  stop = watchTyping();
});

afterEach(() => {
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
    const [title, note, again] = [{}, {}, {}];
    holdWords(title, 'Vien');
    holdWords(title, 'Vienna');
    holdWords(note, 'Read these\ntogether.');
    // The first is on the page again, as its own field breaks its lines, and is told once.
    shown('<input id="name"><div data-unsaved="true"><div contenteditable="true"><p>Read these</p><p>together.</p></div></div>', '#name');
    type(document.querySelector('#name')!, 'Berlin');
    expect(unsavedWords()).toEqual(['Berlin', 'Read these\ntogether.', 'Vienna']);
    expect(writingHere()).toBe(true);
    document.body.replaceChildren();
    expect([wordsLeft(), writingHere()]).toEqual([['Vienna', 'Read these\ntogether.'], false]);
    letGoWords('Vien');
    expect(wordsLeft()).toHaveLength(2);
    letGoWords('Vienna');
    expect(wordsLeft()).toEqual(['Read these\ntogether.']);
    // Typed once more elsewhere, and saved.
    holdWords(again, 'Read these together. ');
    letGoWords('Read these together. ');
    expect(unsavedWords()).toEqual([]);
  });

  it('are none while someone else may have typed them, of a field that has gone too, until they are typed again', () => {
    const field = {};
    let inDoubt = false;
    holdWords(field, 'Vienna', () => inDoubt);
    holdWords({}, 'Berlin');
    expect(wordsLeft()).toEqual(['Vienna', 'Berlin']);
    inDoubt = true;
    expect([wordsLeft(), unsavedWords()]).toEqual([['Berlin'], ['Berlin']]);
    inDoubt = false;
    expect(wordsLeft()).toEqual(['Vienna', 'Berlin']);
  });

  it('are none once they are another’s to read, nor of a field that was emptied', () => {
    holdWords({}, 'Vienna');
    holdWords({}, ' ');
    expect(unsavedWords()).toEqual(['Vienna']);
    forgetWords();
    expect(unsavedWords()).toEqual([]);
  });
});
