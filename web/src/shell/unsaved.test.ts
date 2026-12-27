// The words a page holds that are saved nowhere (PLAN's S39c): those typed in a field that is sent only with its form, against
// what the reader found in it, those a field or an editor of formatted text says are unsaved, and those a field was still to
// save as it went; and what is told of these.
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { saving } from '../test/saving';
import {
  fieldKey,
  fieldsGone,
  forgetFields,
  forgetWords,
  letGoWords,
  onWordsToTell,
  unsavedField,
  unsavedWords,
  watchTyping,
  wordsLeft,
  wordsToTell,
  writingHere,
} from './unsaved';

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
    const title = saving('title', 'Vien');
    title.becomes({ words: 'Vienna' });
    saving('note', 'Read these\ntogether.');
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
    // Copied, they are let go in whatever field they were typed, but not from one that is on the page.
    const again = saving('again', 'Read these together. ', { onPage: true });
    letGoWords('Read these together. ');
    expect(unsavedWords()).toEqual(['Read these together. ']);
    again.becomes({ words: null });
    expect(unsavedWords()).toEqual([]);
  });

  it('are none while someone else may have typed them, of a field that has gone too, until they are typed again', () => {
    const field = saving('title', 'Vienna');
    saving('note', 'Berlin');
    expect(wordsLeft()).toEqual(['Vienna', 'Berlin']);
    field.becomes({ inDoubt: true });
    expect([wordsLeft(), unsavedWords()]).toEqual([['Berlin'], ['Berlin']]);
    field.becomes({ inDoubt: false });
    expect(wordsLeft()).toEqual(['Vienna', 'Berlin']);
  });

  it('are none once they are another’s to read, nor of a field that was emptied', () => {
    saving('title', 'Vienna');
    saving('note', ' ');
    expect(unsavedWords()).toEqual(['Vienna']);
    forgetWords();
    expect(unsavedWords()).toEqual([]);
  });
});

describe('a field that saves itself', () => {
  it('is known by its name for as long as it has something that its record hasn’t, on the page or gone from it', () => {
    expect(fieldKey('collection', 'c1', 'note')).toBe('collection/C1/note');
    const note = saving(fieldKey('collection', 'c1', 'note'), 'Vienna', { onPage: true });
    expect([unsavedField('collection/C1/note'), unsavedField('collection/C1/name')]).toEqual([note.field, undefined]);
    note.becomes({ onPage: false });
    expect([unsavedField('collection/C1/note') === note.field, fieldsGone()]).toEqual([true, [note.field]]);
    // What is on its way is still to be saved, though nothing else is.
    note.becomes({ words: null, sent: true });
    expect(unsavedField('collection/C1/note')).toBe(note.field);
    note.becomes({ sent: false });
    expect(unsavedField('collection/C1/note')).toBeUndefined();
  });

  it('is the one of its name that has something typed in it, though another is drawn with nothing', () => {
    const typed = saving('note', 'Vienna', { onPage: true });
    saving('note', null, { onPage: true });
    expect(unsavedField('note')).toBe(typed.field);
  });

  it('gives up what was typed in it once its reader has deleted what it was of, and nothing else does', () => {
    const [heading, note, other] = ['collection/C1/entry/E1/text', 'collection/C1/note', 'collection/C10/note'].map((key) => saving(key, key));
    forgetFields(fieldKey('collection', 'c1', 'entry/E1/'));
    expect(fieldsGone()).toEqual([note!.field, other!.field]);
    forgetFields(fieldKey('collection', 'c1'));
    expect(fieldsGone()).toEqual([other!.field]);
    expect(heading!.field.words()).toBeNull();
  });
});

describe('what is told of words whose field has gone', () => {
  const told = () => wordsToTell().map(({ called, why, words }) => [called.key, why, words]);

  it('is why they weren’t saved, once that is known, until they are or the field is back', () => {
    const heard = vi.fn();
    const stops = onWordsToTell(heard);
    const note = saving('note', 'Vienna', { onPage: true, why: 'Busy.' });
    expect([told(), heard.mock.calls.length]).toEqual([[], 0]);
    note.becomes({ onPage: false });
    expect([told(), heard.mock.calls.length]).toEqual([[['note', 'Busy.', 'Vienna']], 1]);
    // It is what it was, for one who asks again.
    const before = wordsToTell();
    note.becomes({});
    expect([wordsToTell() === before, heard.mock.calls.length]).toEqual([true, 1]);
    note.becomes({ onPage: true });
    expect([told(), heard.mock.calls.length]).toEqual([[], 2]);
    note.becomes({ onPage: false });
    note.becomes({ words: null });
    expect([told(), heard.mock.calls.length]).toEqual([[], 4]);
    stops();
    saving('title', 'Berlin');
    expect([told().length, heard.mock.calls.length]).toEqual([1, 4]);
  });

  it('waits for the answer to a save that is on its way as the field goes, and stays as it is while they are tried again', () => {
    const note = saving('note', 'Vienna', { sent: true, why: 'Busy.' });
    expect(told()).toEqual([]);
    note.becomes({ sent: false });
    const [line] = wordsToTell();
    note.becomes({ sent: true });
    note.becomes({ sent: false });
    expect(wordsToTell()).toEqual([line]);
    expect(wordsToTell()[0]).toBe(line);
    // Refused for something else, it is another line, to be said.
    note.becomes({ why: 'Changed.' });
    expect([told(), wordsToTell()[0] === line]).toEqual([[['note', 'Changed.', 'Vienna']], false]);
  });

  it('is nothing of a field that nothing has refused, and not the words where someone else may have typed them', () => {
    saving('name', 'Laos', { why: null });
    const note = saving('note', 'Vienna', { inDoubt: true });
    expect(told()).toEqual([['note', 'Not saved.', null]]);
    note.becomes({ inDoubt: false });
    expect(told()).toEqual([['note', 'Not saved.', 'Vienna']]);
  });
});
