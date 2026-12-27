// Where the keyboard's focus goes once what held it has gone (PLAN's S36c): handed back in the task of the press that took
// it away, given back after a request only to one whose place it took, kept in a list that is read again, and held by a
// button that turns itself off; and a dialog that has closed is gone before the next key, though its close event comes later.
import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { useRef, useState } from 'react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { heldOff } from '../test/access';
import { focusIsLost, handBack, noteFocus, restoreFocus, useKeptFocus } from './focus';
import { requestHeadingFocus } from './headingFocus';
import { HeldButton } from './HeldButton';
import { closeAtOnce, Modal } from './Modal';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

const button = (name: string) => screen.getByRole('button', { name });
/** A frame drawn after the tasks queued before it, as the focus waits for it. */
const frame = () => act(() => new Promise<void>((done) => setTimeout(() => requestAnimationFrame(() => done()))));

describe('the focus handed on', () => {
  /** A row whose own button deletes it, and the button the focus goes on to. */
  function Rows({ later = false }: { later?: boolean }) {
    const [there, setThere] = useState(true);
    const next = useRef<HTMLButtonElement>(null);
    return (
      <>
        {there && (
          <button
            onClick={() => {
              setThere(false);
              if (!later) handBack(() => next.current);
            }}
          >
            Delete
          </button>
        )}
        <button ref={next}>Next</button>
        <button onClick={() => restoreFocus(() => next.current)}>Answered</button>
      </>
    );
  }

  it('goes on in the task of the press that took its place away, before another key can', () => {
    render(<Rows />);
    button('Delete').focus();
    fireEvent.click(button('Delete'));
    expect(screen.queryByRole('button', { name: 'Delete' })).toBeNull();
    expect(document.activeElement).toBe(button('Next'));
  });

  it('is given back after an answer only to a reader whose place it took', () => {
    render(<Rows later />);
    button('Answered').focus();
    fireEvent.click(button('Answered'));
    expect(document.activeElement, 'a reader who has gone on keeps their place').toBe(button('Answered'));
    button('Delete').focus();
    fireEvent.click(button('Delete'));
    expect(document.activeElement).toBe(document.body);
    act(() => restoreFocus(() => screen.queryByRole('button', { name: 'Next' })));
    expect(document.activeElement).toBe(button('Next'));
  });

  it('is an answer’s to give only where the press it answers left it, or where that has gone', () => {
    render(<Rows later />);
    button('Delete').focus();
    const unmoved = noteFocus();
    expect(unmoved()).toBe(true);
    button('Next').focus();
    expect(unmoved(), 'the reader has gone on').toBe(false);
    button('Delete').focus();
    fireEvent.click(button('Delete'));
    expect(document.activeElement).toBe(document.body);
    expect(unmoved(), 'what held it has gone').toBe(true);
    // A browser that gives a pressed button no focus notes the page itself, which a reader who has gone on has left.
    const atThePage = noteFocus();
    expect(atThePage()).toBe(true);
    button('Next').focus();
    expect(atThePage()).toBe(false);
  });

  // WebKit gives a pressed button no focus, on Apple's platforms: it goes to the nearest thing round it that can take one.
  it('counts as nowhere the main region or a dialog that a pointer’s press has left it at, and not one that shows it', () => {
    render(
      <main tabIndex={-1}>
        <dialog open tabIndex={-1} aria-label="A dialog" />
      </main>,
    );
    for (const place of [screen.getByRole('main'), screen.getByRole('dialog')]) {
      place.focus();
      // Whether the browser draws the focus there, as it does once the Skip link has given it.
      let drawn = true;
      vi.spyOn(place, 'matches').mockImplementation((selector) => (selector === ':focus-visible' ? drawn : Element.prototype.matches.call(place, selector)));
      expect(focusIsLost()).toBe(false);
      drawn = false;
      expect(focusIsLost()).toBe(true);
    }
  });

  it('waits for what is to have it to take it', async () => {
    render(<button disabled>Not yet</button>);
    const late = button('Not yet') as HTMLButtonElement;
    act(() => handBack(() => late));
    expect(document.activeElement).toBe(document.body);
    late.disabled = false;
    await frame();
    expect(document.activeElement).toBe(late);
  });
});

describe('the focus given back after an answer', () => {
  it('waits for the task the answer is drawn in, however many frames the browser draws before it', async () => {
    vi.spyOn(window, 'requestAnimationFrame').mockImplementation((drawn) => {
      queueMicrotask(() => drawn(0));
      return 0;
    });
    const { container } = render(
      <div>
        <button>Going</button>
        <button>Next</button>
      </div>,
    );
    const going = button('Going');
    going.focus();
    // As the query client tells the page of an answer: in a task of its own, queued before the focus is looked after.
    setTimeout(() => going.remove());
    restoreFocus(() => button('Next'));
    await new Promise((done) => setTimeout(done, 20));
    expect(document.activeElement).toBe(button('Next'));
    expect(container.contains(going)).toBe(false);
  });
});

describe('the focus kept in a list read again', () => {
  function List({ rows }: { rows: string[] }) {
    const area = useRef<HTMLDivElement>(null);
    useKeptFocus(
      area,
      (element) => element.dataset.row,
      () => area.current?.querySelector('button'),
    );
    return (
      <>
        <div ref={area}>
          {rows.map((row) => (
            <button key={row} data-row={row}>
              {row}
            </button>
          ))}
        </div>
        <button>Elsewhere</button>
      </>
    );
  }

  it('goes to what stands for the row that went, and leaves a reader who has gone on', () => {
    const { rerender } = render(<List rows={['one', 'two', 'three']} />);
    button('two').focus();
    rerender(<List rows={['one', 'three']} />);
    expect(document.activeElement).toBe(button('one'));
    button('three').focus();
    button('Elsewhere').focus();
    rerender(<List rows={['one']} />);
    expect(document.activeElement).toBe(button('Elsewhere'));
  });

  it('goes on from where the row stands by then, not from where it was as the focus came to it', () => {
    function Places({ rows }: { rows: string[] }) {
      const area = useRef<HTMLDivElement>(null);
      const buttons = () => [...(area.current?.querySelectorAll('button') ?? [])];
      useKeptFocus(
        area,
        (element) => buttons().findIndex((each) => each === element),
        (place) => buttons()[place],
      );
      return (
        <div ref={area}>
          {rows.map((row) => (
            <button key={row}>{row}</button>
          ))}
        </div>
      );
    }
    const { rerender } = render(<Places rows={['one', 'two', 'three', 'four']} />);
    button('three').focus();
    rerender(<Places rows={['two', 'three', 'four']} />);
    expect(document.activeElement).toBe(button('three'));
    rerender(<Places rows={['two', 'four']} />);
    expect(document.activeElement).toBe(button('four'));
  });
});

describe('a button its own press turns off', () => {
  it('keeps the focus, is read as unavailable, and takes no press, nor its form’s Return', () => {
    const pressed = vi.fn();
    const sent = vi.fn((event: { preventDefault: () => void }) => event.preventDefault());
    const { rerender } = render(
      <form onSubmit={sent}>
        <HeldButton off={false} onClick={pressed}>
          Save
        </HeldButton>
      </form>,
    );
    button('Save').focus();
    fireEvent.click(button('Save'));
    expect(pressed).toHaveBeenCalledTimes(1);
    expect(sent).toHaveBeenCalledTimes(1);
    rerender(
      <form onSubmit={sent}>
        <HeldButton off onClick={pressed}>
          Save
        </HeldButton>
      </form>,
    );
    expect(heldOff(button('Save'))).toBe(true);
    expect(document.activeElement).toBe(button('Save'));
    fireEvent.click(button('Save'));
    expect(pressed).toHaveBeenCalledTimes(1);
    expect(sent).toHaveBeenCalledTimes(1);
  });
});

describe('a dialog that stands after Escape, while what it asked for is under way', () => {
  it('answers the next one itself, on which a browser would close it whatever the page says', () => {
    const cancelled = vi.fn();
    render(
      <Modal labelledBy="heading" onCancel={cancelled} onClose={() => {}}>
        <h2 id="heading">A dialog</h2>
        <button>Save</button>
        <input type="search" aria-label="Find" defaultValue="berlin" />
      </Modal>,
    );
    const escape = (at: HTMLElement) => fireEvent.keyDown(at, { key: 'Escape' });
    const asked = () => fireEvent(screen.getByRole('dialog'), new Event('cancel', { cancelable: true }));
    // The first is the browser's, whose own question the page may refuse once.
    expect(escape(button('Save'))).toBe(true);
    expect(cancelled).not.toHaveBeenCalled();
    expect(asked()).toBe(false);
    expect(cancelled).toHaveBeenCalledTimes(1);
    expect(escape(button('Save')), 'kept from the browser').toBe(false);
    expect(cancelled).toHaveBeenCalledTimes(2);
    // A search field's own, which empties it.
    expect(escape(screen.getByRole('searchbox', { name: 'Find' }))).toBe(true);
    expect(cancelled).toHaveBeenCalledTimes(2);
  });
});

describe('a dialog that closes', () => {
  /**
   * As a browser closes one: the focus goes back to the opener at once, the task that closed it ends, and the close event comes
   * in a later one, when the function this returns is called. A key the reader presses can come between the two.
   */
  async function asABrowserCloses(dialog: HTMLDialogElement, opener: HTMLElement) {
    dialog.removeAttribute('open');
    opener.focus();
    await Promise.resolve();
    return () => fireEvent(dialog, new Event('close'));
  }
  /** What a dialog's parent does with the focus as it closes: most hand it back, and some only give it. */
  const give = (target: () => HTMLElement | null) => target()?.focus();
  function Opener({ back = handBack }: { back?: typeof give }) {
    const [open, setOpen] = useState(false);
    const opener = useRef<HTMLButtonElement>(null);
    return (
      <>
        <button ref={opener} onClick={() => setOpen(true)}>
          Open
        </button>
        <button>After</button>
        {open && (
          <Modal
            labelledBy="heading"
            onCancel={() => {}}
            onClose={() => {
              setOpen(false);
              back(() => opener.current);
            }}
          >
            <h2 id="heading" tabIndex={-1}>
              A dialog
            </h2>
          </Modal>
        )}
      </>
    );
  }

  it('gives the focus back to what opened it', async () => {
    render(<Opener />);
    button('Open').focus();
    fireEvent.click(button('Open'));
    const dialog = screen.getByRole('dialog', { name: 'A dialog' }) as HTMLDialogElement;
    expect(document.activeElement).toBe(screen.getByRole('heading', { name: 'A dialog' }));
    const closed = await asABrowserCloses(dialog, button('Open'));
    expect(dialog.isConnected).toBe(false);
    expect(document.activeElement).toBe(button('Open'));
    closed();
    expect(document.activeElement).toBe(button('Open'));
  });

  it('undoes no Tab pressed between its closing and its close event', async () => {
    render(<Opener />);
    button('Open').focus();
    fireEvent.click(button('Open'));
    const dialog = screen.getByRole('dialog', { name: 'A dialog' }) as HTMLDialogElement;
    const closed = await asABrowserCloses(dialog, button('Open'));
    expect(dialog.isConnected).toBe(false);
    button('After').focus();
    closed();
    expect(document.activeElement).toBe(button('After'));
    await frame();
    await frame();
    expect(document.activeElement).toBe(button('After'));
  });

  // Found by the browser suite on a busy machine: Escape and then Enter on Delete Corpus, whose dialog didn't come (S36c's follow-up).
  it.each([
    ['handed back', handBack],
    ['given', give],
  ])('opens again at a press between its closing and its close event, the focus %s', async (_, back) => {
    render(<Opener back={back} />);
    button('Open').focus();
    fireEvent.click(button('Open'));
    const first = screen.getByRole<HTMLDialogElement>('dialog', { name: 'A dialog' });
    const closed = await asABrowserCloses(first, button('Open'));
    fireEvent.click(button('Open'));
    closed();
    const second = screen.getByRole<HTMLDialogElement>('dialog', { name: 'A dialog' });
    expect(second).not.toBe(first);
    expect(second.open).toBe(true);
    expect(document.activeElement).toBe(screen.getByRole('heading', { name: 'A dialog' }));
  });

  it('says so once, to a parent that opens it again before its close event comes, as the note editor does over changes', async () => {
    const said = vi.fn();
    render(
      <>
        <button>Open</button>
        <Modal labelledBy="heading" onCancel={() => {}} onClose={said}>
          <h2 id="heading">A dialog</h2>
        </Modal>
      </>,
    );
    const dialog = screen.getByRole<HTMLDialogElement>('dialog');
    said.mockImplementation(() => dialog.showModal());
    const closed = await asABrowserCloses(dialog, button('Open'));
    expect(said).toHaveBeenCalledTimes(1);
    expect(dialog.open).toBe(true);
    closed();
    await Promise.resolve();
    expect(said).toHaveBeenCalledTimes(1);
    expect(dialog.open).toBe(true);
  });

  it('says nothing where it goes, still open, with what drew it', async () => {
    const said = vi.fn();
    const { unmount } = render(
      <Modal labelledBy="heading" onCancel={() => {}} onClose={said}>
        <h2 id="heading">A dialog</h2>
      </Modal>,
    );
    unmount();
    await frame();
    expect(said).not.toHaveBeenCalled();
  });

  // Found by running the browser suite in WebKit, which CI doesn't: a collection just made opened with nothing read.
  it('leaves the next screen’s heading free to take the focus in WebKit, which goes on refusing it until the page’s style is worked out again', () => {
    function Screens() {
      const [made, setMade] = useState(false);
      const [open, setOpen] = useState(true);
      return (
        <main>
          <button
            onClick={() => {
              closeAtOnce(() => setOpen(false));
              setMade(true);
            }}
          >
            Create
          </button>
          <h1 key={String(made)} tabIndex={-1}>
            {made ? 'The new collection' : 'Collections'}
          </h1>
          {open && (
            <Modal labelledBy="heading" onCancel={() => {}} onClose={() => {}}>
              <h2 id="heading" tabIndex={-1}>
                New Collection
              </h2>
            </Modal>
          )}
        </main>
      );
    }
    render(<Screens />);
    // WebKit's rule, as measured: a dialog taken out while open leaves the page covered until a style or a place is read.
    let covered = true;
    vi.spyOn(document.body, 'offsetHeight', 'get').mockImplementation(() => {
      if (!document.querySelector('dialog[open]')) covered = false;
      return 0;
    });
    const focus = HTMLElement.prototype.focus;
    vi.spyOn(HTMLElement.prototype, 'focus').mockImplementation(function (this: HTMLElement, options) {
      if (!covered) focus.call(this, options);
    });
    fireEvent.click(button('Create'));
    act(() => requestHeadingFocus());
    expect(document.activeElement).toBe(screen.getByRole('heading', { name: 'The new collection' }));
  });
});
