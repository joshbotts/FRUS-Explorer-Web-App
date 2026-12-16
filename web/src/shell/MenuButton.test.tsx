// The menu button a screen's toolbar disables as a whole (PLAN's S34c): one disabled is read as unavailable, keeps its
// place for the keyboard and opens nothing, and one disabled while it is open closes, with the keyboard back on the
// button, so that it is never open again with nothing focused when it is offered again. And where a menu is drawn when the
// window has no room for it from its button's edge (S36c).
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
