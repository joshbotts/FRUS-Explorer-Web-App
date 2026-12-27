// The line over the screen that says what was typed in a field that saves itself and has gone, and why it wasn't saved (S39c's
// follow-up): what it says and when it is heard, the words to be copied, the question before they are given up, and where the focus
// goes as a line does. Which fields it is of, and for how long, is in unsaved.test.ts; each field's own screen, in savedFields.test.tsx.
import { act, cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { copy } from '../copy';
import { hearing } from '../test/access';
import { framesPass } from '../test/held';
import { saving } from '../test/saving';
import { WordsLeft } from './WordsLeft';

const words = copy.wordsLeft;

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

/** The line over a screen, with what it says heard in order. */
function shown() {
  render(
    <>
      <main>
        <WordsLeft />
        <h1 tabIndex={-1}>Browse</h1>
      </main>
      <div className="announcer" />
    </>,
  );
  return hearing();
}
/** A field of “Berlin” that has gone from the page with these words in it, by what the page calls it. */
function gone(...field: Parameters<typeof saving>) {
  let made!: ReturnType<typeof saving>;
  act(() => {
    made = saving(...field);
  });
  return { becomes: (then: Parameters<typeof made.becomes>[0]) => act(() => made.becomes(then)) };
}
const region = () => screen.queryByRole('region', { name: words.region });
/** What each line says, in their order. */
const lines = () => [...(region()?.querySelectorAll('p') ?? [])].map((each) => each.textContent);
const discard = (label: string) => screen.getByRole('button', { name: words.discardNamed(words.field(label, 'Berlin')) });
const question = () => screen.queryByRole('alertdialog', { name: words.discardTitle });
const answers = (button: string) => fireEvent.click(within(question()!).getByRole('button', { name: button }));
/** Presses a button as a reader does, who has the focus on it. */
const press = (button: HTMLElement) => {
  act(() => button.focus());
  fireEvent.click(button);
};

describe('the line over the screen', () => {
  it('names the field, its record and why, the newest first, and is heard once for each', async () => {
    const heard = shown();
    expect(region()).toBeNull();
    const note = gone('Note', 'Vienna', { why: 'Busy.' });
    await framesPass();
    gone('Title', 'Laos', { why: 'Changed.' });
    await framesPass();
    expect(lines()).toEqual(['Title in “Berlin”: Changed.', 'Note in “Berlin”: Busy.']);
    expect(heard).toEqual(['Note in “Berlin”: Busy.', 'Title in “Berlin”: Changed.']);
    // For another reason, it is heard again, where it stands.
    note.becomes({ why: 'Deleted.' });
    await framesPass();
    expect(lines()).toEqual(['Title in “Berlin”: Changed.', 'Note in “Berlin”: Deleted.']);
    expect(heard.slice(2)).toEqual(['Note in “Berlin”: Deleted.']);
    note.becomes({ onPage: true });
    expect(lines()).toEqual(['Title in “Berlin”: Changed.']);
  });

  it('comes into view, though its reader has gone down past the others to an older one', () => {
    shown();
    for (const label of ['One', 'Two', 'Three']) gone(label, label);
    region()!.scrollTop = 80;
    gone('Four', 'Four');
    expect(region()!.scrollTop).toBe(0);
  });

  it('has the words to be copied, by themselves', async () => {
    const copied: string[] = [];
    vi.stubGlobal('navigator', Object.assign(Object.create(window.navigator) as Navigator, { clipboard: { writeText: async (text: string) => void copied.push(text) } }));
    shown();
    gone('Note', 'Vienna,\nand after');
    fireEvent.click(screen.getByText(words.typed));
    const text = screen.getByRole<HTMLTextAreaElement>('textbox', { name: words.field('Note', 'Berlin') });
    expect(text.value).toBe('Vienna,\nand after');
    // The line has just named them, so what they are isn't shown again.
    expect(text.labels![0]!.className).toBe('visually-hidden');
    fireEvent.click(screen.getByRole('button', { name: copy.spaces.goneCopy(words.field('Note', 'Berlin')) }));
    expect(await screen.findByText(copy.cite.copied)).toBeTruthy();
    expect(copied).toEqual(['Vienna,\nand after']);
    // They are to be saved still, in their field.
    expect(lines()).toHaveLength(1);
  });

  it.each([
    ['someone else may have typed them', 'Vienna', { inDoubt: true }],
    ['the field was emptied', '', {}],
  ])('has none to be copied where %s', (_what, typed, as) => {
    shown();
    gone('Note', typed, as);
    expect(lines()).toHaveLength(1);
    expect(screen.queryByText(words.typed)).toBeNull();
    expect(discard('Note')).toBeTruthy();
  });

  it('asks before the words are given up, and goes back to its button where they aren’t', async () => {
    shown();
    gone('Note', 'Vienna');
    press(discard('Note'));
    expect(question()!.textContent).toContain(words.discardBody(words.field('Note', 'Berlin')));
    answers(copy.admin.cancel);
    expect(question()).toBeNull();
    expect([lines().length, document.activeElement]).toEqual([1, discard('Note')]);
    press(discard('Note'));
    fireEvent(question()!, new Event('cancel', { cancelable: true }));
    expect([question(), lines().length, document.activeElement]).toEqual([null, 1, discard('Note')]);
  });

  it('goes once they are, the focus to the next line’s button, the last’s, or the screen’s heading', async () => {
    shown();
    for (const label of ['One', 'Two', 'Three']) gone(label, label);
    const gives = (label: string) => {
      press(discard(label));
      answers(words.discard);
      return document.activeElement;
    };
    // They are Three, Two, One, down the page.
    expect(gives('Two')).toBe(discard('One'));
    expect(gives('One')).toBe(discard('Three'));
    expect(gives('Three')).toBe(screen.getByRole('heading', { level: 1 }));
    expect(region()).toBeNull();
  });

  it('gives the focus on where a line goes by itself, and leaves it with one who has gone on', async () => {
    shown();
    const [one, two] = ['One', 'Two'].map((label) => gone(label, label));
    act(() => screen.getByRole('textbox', { name: words.field('Two', 'Berlin'), hidden: true }).focus());
    two!.becomes({ words: null });
    expect(document.activeElement).toBe(discard('One'));
    act(() => screen.getByRole('heading', { level: 1 }).focus());
    one!.becomes({ words: null });
    expect([region(), document.activeElement]).toEqual([null, screen.getByRole('heading', { level: 1 })]);
  });

  it('asks no more about words that are saved while it does, and gives up none that are typed since', async () => {
    shown();
    const note = gone('Note', 'Vienna');
    press(discard('Note'));
    note.becomes({ words: null });
    expect([question(), region()]).toEqual([null, null]);
    expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 }));
    // Refused again, it is another line, which no one has been asked about.
    note.becomes({ words: 'Vienna, 1961' });
    await waitFor(() => expect(lines()).toHaveLength(1));
    expect(question()).toBeNull();
  });
});
