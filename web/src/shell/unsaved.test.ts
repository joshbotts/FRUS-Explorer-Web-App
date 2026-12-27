// The words a page holds that are saved nowhere (PLAN's S39c): those typed in a field that is sent only with its form, against
// what the reader found in it, and those a field or an editor of formatted text says are unsaved.
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { unsavedWords, watchTyping, writingHere } from './unsaved';

let stop: () => void;

beforeEach(() => {
  stop = watchTyping();
});

afterEach(() => {
  stop();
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
});
