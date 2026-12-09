// The menu button a screen's toolbar disables as a whole (PLAN's S34c): one disabled is read as unavailable, keeps its
// place for the keyboard and opens nothing, and one disabled while it is open closes, with the keyboard back on the
// button, so that it is never open again with nothing focused when it is offered again.
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { MenuButton } from './MenuButton';

afterEach(() => {
  cleanup();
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
