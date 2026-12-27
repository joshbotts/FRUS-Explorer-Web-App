import { configure } from '@testing-library/dom';
import { afterAll, afterEach } from 'vitest';
import { forgetAddresses } from '../api/addresses';
import { forgetTheReader } from '../api/reader';
import { forgetWords } from '../shell/unsaved';

// The announcer says some of a page's own lines again, half a second after the page shows them (shell/announce.ts), so a
// look for a line by its text would find one or two, as the machine is quick or slow. It finds the page's alone, and a test
// reads what is said with `said` and `hearing` (access.ts).
configure({ defaultIgnore: 'script, style, .announcer' });

// A page is one person's for as long as it lives (api/reader.ts), and each test's page is another, which the module outlives, and
// the document too, which shows nothing and takes nothing once its page has given way to the next (shell/leaving.ts).
afterEach(() => {
  forgetTheReader();
  forgetAddresses();
  forgetWords();
  if (typeof document === 'undefined') return;
  document.documentElement.classList.remove('undrawn');
  document.body.removeAttribute('inert');
});

// What looks after the focus goes on for two frames once an answer has come (shell/focus.ts), which may be after the last
// test of a file is done: its page stays until then.
if (typeof requestAnimationFrame !== 'undefined') {
  afterAll(async () => {
    for (let left = 3; left > 0; left -= 1) await new Promise<void>((done) => setTimeout(() => requestAnimationFrame(() => done())));
  });
}

// jsdom leaves <dialog>'s showModal and close out, so unit tests get the part of them the app uses, as a browser does it
// (PLAN's S36c): open toggles; close gives the focus back to what had it as the dialog opened, and the close event comes
// after what called it has finished, by when the page may have been drawn again; and while a dialog is open over the page
// nothing outside it takes the focus, the page being inert, so that a focus handed back too soon is lost here too, as it is in
// what the app itself makes inert (shell/leaving.ts).
if (typeof HTMLDialogElement !== 'undefined' && !HTMLDialogElement.prototype.showModal) {
  const modal = new WeakSet<Element>();
  const openers = new WeakMap<Element, Element | null>();
  const focus = HTMLElement.prototype.focus;
  HTMLElement.prototype.focus = function focusUnlessInert(this: HTMLElement, options?: FocusOptions) {
    const over = [...document.querySelectorAll('dialog[open]')].filter((dialog) => modal.has(dialog)).at(-1);
    if ((!over || over.contains(this)) && !this.closest('[inert]')) focus.call(this, options);
  };
  HTMLDialogElement.prototype.showModal = function showModal(this: HTMLDialogElement) {
    openers.set(this, document.activeElement);
    this.setAttribute('open', '');
    modal.add(this);
  };
  HTMLDialogElement.prototype.close = function close(this: HTMLDialogElement) {
    if (!this.hasAttribute('open')) return;
    this.removeAttribute('open');
    const opener = openers.get(this);
    if (opener instanceof HTMLElement && opener.isConnected) opener.focus();
    // In a task of its own, by when the reader can have pressed a key.
    setTimeout(() => this.dispatchEvent(new Event('close')));
  };
}

// jsdom lays nothing out, so it leaves out a range's rectangles and the element at a point, which the
// note editor's ProseMirror asks for when it scrolls the selection into view: nothing is anywhere.
if (typeof Range !== 'undefined' && !Range.prototype.getClientRects) {
  Range.prototype.getClientRects = function getClientRects() {
    return Object.assign([], { item: () => null }) as unknown as DOMRectList;
  };
  Range.prototype.getBoundingClientRect = function getBoundingClientRect() {
    return new DOMRect();
  };
}
if (typeof document !== 'undefined' && !document.elementFromPoint) {
  document.elementFromPoint = () => null;
}
