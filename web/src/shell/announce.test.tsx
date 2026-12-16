// What a screen reader is told without the focus moving (PLAN's S36c): by the shell's live region, or by the open dialog's,
// since the page around a modal dialog is unread; again where the words are the last ones; a screen's answer once it has
// stood a moment, and what changed by itself between two readings; and, where the link pressed stays, the new screen's
// heading.
import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { useState } from 'react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { copy } from '../copy';
import { said } from '../test/access';
import { announce, useAnswerSaid, useChangeSaid, useMatchesSaid } from './announce';
import { requestHeadingFocus, takeHeadingFocus } from './headingFocus';
import { Modal } from './Modal';

beforeEach(() => {
  vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'requestAnimationFrame', 'cancelAnimationFrame'] });
});
afterEach(() => {
  cleanup();
  vi.useRealTimers();
});

const pass = (milliseconds: number) => act(() => vi.advanceTimersByTime(milliseconds));
/** The shell's own live region, which the shell draws in the app. */
const Shell = ({ children }: { children?: React.ReactNode }) => (
  <>
    <main>{children}</main>
    <div className="announcer" aria-live="polite" />
  </>
);
const shellSays = () => document.querySelector('body > div > .announcer')?.textContent;

describe('an announcement', () => {
  it('writes a place in a long list as the rest of the app writes a number', () => {
    expect(copy.said.movedTo(1_204, 12_345)).toBe('Moved to 1,204 of 12,345.');
  });

  it('comes after the region has emptied, so that the same words are said again, and goes in a while', () => {
    render(<Shell />);
    announce('Saved Berlin.');
    expect(said()).toBe('');
    pass(20);
    expect(said()).toBe('Saved Berlin.');
    announce('Saved Berlin.');
    expect(said(), 'emptied first').toBe('');
    pass(20);
    expect(said()).toBe('Saved Berlin.');
    pass(10_000);
    expect(said()).toBe('');
  });

  it('goes from the page in its time, though a dialog has said something since', () => {
    render(
      <Shell>
        <Modal labelledBy="heading" onCancel={() => {}} onClose={() => {}}>
          <h2 id="heading">Export</h2>
        </Modal>
      </Shell>,
    );
    const dialog = document.querySelector('dialog')!;
    dialog.removeAttribute('open');
    announce('Removed the tag Berlin.');
    pass(20);
    expect(shellSays()).toBe('Removed the tag Berlin.');
    dialog.setAttribute('open', '');
    pass(5_000);
    announce('2 matches found.');
    pass(20);
    expect([shellSays(), dialog.querySelector('.announcer')?.textContent]).toEqual(['Removed the tag Berlin.', '2 matches found.']);
    pass(5_000);
    expect([shellSays(), dialog.querySelector('.announcer')?.textContent]).toEqual(['', '2 matches found.']);
    pass(5_000);
    expect(dialog.querySelector('.announcer')?.textContent).toBe('');
  });

  it('is the open dialog’s to say, the page around it being unread', () => {
    render(
      <Shell>
        <Modal labelledBy="heading" onCancel={() => {}} onClose={() => {}}>
          <h2 id="heading">Export</h2>
        </Modal>
      </Shell>,
    );
    announce('2 matches found.');
    pass(20);
    expect(screen.getByRole('dialog').querySelector('.announcer')?.textContent).toBe('2 matches found.');
    expect(shellSays()).toBe('');
  });

  it('is the shell’s to say once the dialog has closed, though it stands in the page until it is drawn away', () => {
    render(
      <Shell>
        <Modal labelledBy="heading" onCancel={() => {}} onClose={() => {}}>
          <h2 id="heading">Rename Working Corpus</h2>
        </Modal>
      </Shell>,
    );
    const dialog = screen.getByRole<HTMLDialogElement>('dialog');
    dialog.close();
    announce('Renamed to Berlin.');
    pass(20);
    expect(dialog.isConnected).toBe(true);
    expect(shellSays()).toBe('Renamed to Berlin.');
    expect(dialog.querySelector('.announcer')?.textContent).toBe('');
  });

  it('is dropped where nothing can say it', () => {
    render(<main />);
    expect(() => announce('Saved.')).not.toThrow();
  });
});

describe('a screen’s answer', () => {
  interface Asked {
    asked: string;
    answer?: string;
    fromTheFirst?: boolean;
    of?: string;
  }
  function Results({ asked, answer, ...options }: Asked) {
    useAnswerSaid(asked, answer, options);
    return null;
  }
  const shown = (props: Asked) => (
    <Shell>
      <Results {...props} />
    </Shell>
  );

  it('is said once what was asked has changed and its answer has stood a moment, not as the screen opens', () => {
    const { rerender } = render(shown({ asked: '', answer: '40 people' }));
    pass(2_000);
    expect(said()).toBe('');
    // A word typed letter by letter is answered once.
    rerender(shown({ asked: 'k', answer: '9 people' }));
    pass(200);
    rerender(shown({ asked: 'kh', answer: undefined }));
    pass(2_000);
    expect(said()).toBe('');
    rerender(shown({ asked: 'kh', answer: '1 person' }));
    pass(520);
    expect(said()).toBe('1 person');
    // A list read again by itself is not.
    announce('');
    pass(20);
    rerender(shown({ asked: 'kh', answer: '2 people' }));
    pass(2_000);
    expect(said()).toBe('');
  });

  it('is said from the first for what the reader asked for by opening it', () => {
    const { rerender } = render(shown({ asked: 'timeline', answer: undefined, fromTheFirst: true }));
    pass(2_000);
    expect(said()).toBe('');
    rerender(shown({ asked: 'timeline', answer: 'Results by year', fromTheFirst: true }));
    pass(520);
    expect(said()).toBe('Results by year');
  });

  it('is nothing where there is nothing to say of it, which leaves what another has said, and the next is said', () => {
    const { rerender } = render(shown({ asked: 'Berlin', answer: 'Covers 3 documents.' }));
    announce('Copied.');
    pass(20);
    rerender(shown({ asked: '', answer: '' }));
    pass(2_000);
    expect(said()).toBe('Copied.');
    // Back to the one the screen opened on, which is not the last one answered.
    rerender(shown({ asked: 'Berlin', answer: 'Covers 3 documents.' }));
    pass(520);
    expect(said()).toBe('Covers 3 documents.');
  });

  it('is not said of another thing the same screen goes on to, as of one it opens on', () => {
    const { rerender } = render(shown({ asked: 'volume', answer: 'The list is updated.', of: 'd1' }));
    rerender(shown({ asked: '', answer: 'The list is updated.', of: 'd2' }));
    pass(2_000);
    expect(said()).toBe('');
    rerender(shown({ asked: 'volume', answer: 'The list is updated.', of: 'd2' }));
    pass(520);
    expect(said()).toBe('The list is updated.');
  });
});

describe('what a search finds', () => {
  function Search({ text, count }: { text: string; count?: number }) {
    useMatchesSaid(text, count);
    return null;
  }
  const shown = (text: string, count?: number) => (
    <Shell>
      <Search text={text} count={count} />
    </Shell>
  );

  it('is said once it is known, and nothing is of the whole list a search emptied shows again', () => {
    const { rerender } = render(shown('', 40));
    rerender(shown('kh'));
    pass(2_000);
    expect(said()).toBe('');
    rerender(shown('kh', 1));
    pass(520);
    expect(said()).toBe('1 match found.');
    pass(10_000);
    rerender(shown('', 40));
    pass(2_000);
    expect(said()).toBe('');
    rerender(shown('kh', 1));
    pass(520);
    expect(said(), 'the same search again').toBe('1 match found.');
  });
});

describe('what changes by itself', () => {
  function Jobs({ reading }: { reading?: { running: boolean } }) {
    useChangeSaid(reading, (now, before) => (before.running && !now.running ? 'No job is running.' : undefined));
    return null;
  }
  const shown = (reading?: { running: boolean }) => (
    <Shell>
      <Jobs reading={reading} />
    </Shell>
  );

  it('is said between two readings, the first saying nothing', () => {
    const { rerender } = render(shown());
    rerender(shown({ running: true }));
    pass(20);
    expect(said()).toBe('');
    rerender(shown({ running: true }));
    pass(20);
    expect(said()).toBe('');
    rerender(shown({ running: false }));
    pass(20);
    expect(said()).toBe('No job is running.');
  });
});

describe('a new screen', () => {
  function Documents() {
    const [document, setDocument] = useState('The first letter');
    return (
      <Shell>
        <h1 tabIndex={-1}>{document}</h1>
        <button
          onClick={() => {
            setDocument(document === 'The first letter' ? 'The second letter' : 'The first letter');
          }}
        >
          Next
        </button>
      </Shell>
    );
  }

  it('says its heading where the link pressed is on it too and keeps the focus, and gives its heading the focus otherwise', () => {
    render(<Documents />);
    const next = screen.getByRole('button', { name: 'Next' });
    next.focus();
    fireEvent.click(next);
    act(() => requestHeadingFocus());
    expect(document.activeElement).toBe(next);
    pass(20);
    expect(said()).toBe('The second letter');
    next.blur();
    act(() => requestHeadingFocus());
    expect(document.activeElement).toBe(screen.getByRole('heading', { level: 1 }));
    pass(20);
    expect(said(), 'read for the focus it has').toBe('The second letter');
    pass(10_020);
    expect(said()).toBe('');
  });

  it('says its heading where the last screen’s, which has the focus, is the same one with other words', () => {
    render(<Documents />);
    const heading = screen.getByRole('heading', { level: 1 });
    act(() => requestHeadingFocus());
    expect(document.activeElement).toBe(heading);
    // Back, by the browser's own key, which moves no focus.
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    act(() => requestHeadingFocus());
    pass(20);
    expect(document.activeElement).toBe(heading);
    expect(said()).toBe('The second letter');
  });

  it('does not say a heading that took the focus by itself, which is read for it, and says the next', () => {
    render(<Documents />);
    const heading = screen.getByRole('heading', { level: 1 });
    act(() => takeHeadingFocus(heading));
    act(() => requestHeadingFocus());
    pass(20);
    expect(document.activeElement).toBe(heading);
    expect(said()).toBe('');
    fireEvent.click(screen.getByRole('button', { name: 'Next' }));
    act(() => requestHeadingFocus());
    pass(20);
    expect(said()).toBe('The second letter');
  });
});
