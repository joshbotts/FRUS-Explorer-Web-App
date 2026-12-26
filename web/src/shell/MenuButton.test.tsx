// The menu button a screen's toolbar disables as a whole (PLAN's S34c): one disabled is read as unavailable, keeps its
// place for the keyboard and opens nothing, and one disabled while it is open closes, with the keyboard back on the
// button, so that it is never open again with nothing focused when it is offered again. An item's second line, which
// describes it (S38a). An item that opens another page is a link, and one of a choice says whether it is chosen (S39a). And
// where a menu is drawn when the window has no room for it from its button's edge (S36c).
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { MenuButton } from './MenuButton';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

function menu(disabled: boolean, onSelect = vi.fn()) {
  return <MenuButton label="Save As" hint="Save the graph" disabled={disabled} entries={[{ kind: 'item', label: 'Working Corpus…', onSelect }]} />;
}

describe('a menu the screen disables', () => {
  it('is read as unavailable, keeps its place for the keyboard, and opens nothing', () => {
    const onSelect = vi.fn();
    render(menu(true, onSelect));
    const button = screen.getByRole('button', { name: 'Save As' });
    expect(button.getAttribute('aria-disabled')).toBe('true');
    expect(button.getAttribute('title')).toBe('Save the graph');
    button.focus();
    expect(document.activeElement).toBe(button);
    fireEvent.click(button);
    fireEvent.keyDown(button, { key: 'ArrowDown' });
    expect(screen.queryByRole('menu')).toBeNull();
    expect(button.getAttribute('aria-expanded')).toBe('false');
    expect(onSelect).not.toHaveBeenCalled();
  });

  it('closes when it is disabled while open, the keyboard back on its button, and stays closed when offered again', () => {
    const { rerender } = render(menu(false));
    const button = screen.getByRole('button', { name: 'Save As' });
    button.focus();
    fireEvent.keyDown(button, { key: 'ArrowDown' });
    expect(document.activeElement).toBe(screen.getByRole('menuitem', { name: 'Working Corpus…' }));
    expect(button.getAttribute('aria-expanded')).toBe('true');

    rerender(menu(true));
    expect(screen.queryByRole('menu')).toBeNull();
    expect(button.getAttribute('aria-expanded')).toBe('false');
    expect(button.getAttribute('aria-controls')).toBeNull();
    expect(document.activeElement).toBe(button);

    rerender(menu(false));
    expect(screen.queryByRole('menu')).toBeNull();
    expect(button.getAttribute('aria-expanded')).toBe('false');
    // Offered again, it opens as before.
    fireEvent.keyDown(button, { key: 'ArrowDown' });
    expect(document.activeElement).toBe(screen.getByRole('menuitem', { name: 'Working Corpus…' }));
  });
});

describe('an item that opens another page (S39a)', () => {
  const page = (onSelect = vi.fn()) => (
    <MenuButton
      label="Your Own Space"
      entries={[
        { kind: 'item', label: 'Your Own Space', href: '/browse', chosen: true, onSelect },
        { kind: 'item', label: 'Cuba Desk', href: '/teams/cuba/browse', chosen: false, onSelect },
      ]}
    />
  );

  it('is a link, which a plain press or a key opens by the page, and says which of the choice is chosen', () => {
    const onSelect = vi.fn();
    render(page(onSelect));
    const button = screen.getByRole('button', { name: 'Your Own Space' });
    button.focus();
    fireEvent.keyDown(button, { key: 'ArrowDown' });
    const items = screen.getAllByRole('menuitemradio');
    expect(items.map((item) => [item.tagName, item.getAttribute('href'), item.getAttribute('aria-checked')])).toEqual([
      ['A', '/browse', 'true'],
      ['A', '/teams/cuba/browse', 'false'],
    ]);
    expect(document.activeElement).toBe(items[0]);
    fireEvent.keyDown(items[0]!, { key: 'ArrowDown' });
    expect(document.activeElement).toBe(items[1]);
    // Space presses it as it does a button; Enter is the browser's own press of a link.
    expect(fireEvent.keyDown(items[1]!, { key: ' ' })).toBe(false);
    expect(onSelect).toHaveBeenCalledTimes(1);
    expect(screen.queryByRole('menu')).toBeNull();
    fireEvent.click(button);
    expect(fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }))).toBe(false);
    expect(onSelect).toHaveBeenCalledTimes(2);
  });

  it('is the browser’s to open in a tab or a window of its own', () => {
    const onSelect = vi.fn();
    render(page(onSelect));
    for (const held of ['metaKey', 'ctrlKey', 'shiftKey']) {
      fireEvent.click(screen.getByRole('button', { name: 'Your Own Space' }));
      let left = false;
      // Whether the page left the press to the browser, which jsdom, having no tabs, is kept from taking.
      const after = (event: Event) => {
        left = !event.defaultPrevented;
        event.preventDefault();
      };
      document.addEventListener('click', after, { once: true });
      fireEvent.click(screen.getByRole('menuitemradio', { name: 'Cuba Desk' }), { [held]: true });
      expect(left, held).toBe(true);
      expect(onSelect, held).not.toHaveBeenCalled();
      expect(screen.queryByRole('menu'), held).toBeNull();
    }
  });
});

describe('an item with a second line', () => {
  it('shows it under the label, and is read by its label with the line as its description', () => {
    render(
      <MenuButton
        label="Sort"
        entries={[
          { kind: 'item', label: 'Within Each Section', detail: 'Documents stay in their sections', onSelect: vi.fn() },
          { kind: 'item', label: 'By Name', onSelect: vi.fn() },
        ]}
      />,
    );
    fireEvent.click(screen.getByRole('button', { name: 'Sort' }));
    const item = screen.getByRole('menuitem', { name: 'Within Each Section', description: 'Documents stay in their sections' });
    expect([...item.children].map((line) => line.textContent)).toEqual(['Within Each Section', 'Documents stay in their sections']);
    // An item without one is its label alone.
    const plain = screen.getByRole('menuitem', { name: 'By Name', description: '' });
    expect(plain.innerHTML).toBe('By Name');
  });
});

describe('a menu with no room from its button’s edge', () => {
  /** A menu opened in a window 320 pixels wide, drawn from `left` to `right`, and how far it was moved. */
  function moved(left: number, right: number): string {
    vi.spyOn(document.documentElement, 'clientWidth', 'get').mockReturnValue(320);
    vi.spyOn(HTMLDivElement.prototype, 'getBoundingClientRect').mockReturnValue(new DOMRect(left, 0, right - left, 100));
    render(menu(false));
    fireEvent.click(screen.getByRole('button', { name: 'Save As' }));
    return screen.getByRole('menu').style.translate;
  }

  it('is moved in from the right, and from the left, to 8 pixels from the edge', () => {
    expect(moved(90, 346)).toMatch(/^-34px\b/);
    cleanup();
    expect(moved(-20, 236)).toMatch(/^28px\b/);
  });

  it('starts at the left edge where it is as wide as the window, and stays where there is room', () => {
    expect(moved(40, 344)).toMatch(/^-32px\b/);
    cleanup();
    expect(moved(20, 276)).toBe('');
  });

  /** Whether a menu 100 pixels high, under a button at `top`, opens upward in a box that scrolls, `foot` pixels high. */
  function upward(top: number, foot: number): boolean {
    vi.spyOn(HTMLElement.prototype, 'getBoundingClientRect').mockImplementation(function rect(this: HTMLElement) {
      if (this.dataset.scrolls) return new DOMRect(0, 0, 200, foot);
      return this.getAttribute('role') === 'menu' ? new DOMRect(20, top + 24, 80, 100) : new DOMRect(20, top, 40, 20);
    });
    render(
      <div data-scrolls="true" style={{ overflowY: 'auto' }}>
        {menu(false)}
      </div>,
    );
    fireEvent.click(screen.getByRole('button', { name: 'Save As' }));
    return screen.getByRole('menu').style.bottom !== '';
  }

  it('opens upward at the foot of a box that scrolls, where the box has the room', () => {
    expect(upward(250, 300)).toBe(true);
    cleanup();
    expect(upward(150, 300)).toBe(false);
    cleanup();
    // A short box, as a list of two rows makes, scrolls to its menu instead.
    expect(upward(40, 80)).toBe(false);
  });
});
