import { act, cleanup, render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { type Appearance, resetPreferences, useCitationStyle, useResolvedScheme } from './preferences';

function Style() {
  const [style, setStyle] = useCitationStyle();
  return (
    <button type="button" onClick={() => setStyle('chicago')}>
      {style}
    </button>
  );
}

beforeEach(() => resetPreferences());
afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

describe('preferences', () => {
  it('keep a choice for the page, shared by every reader, when storage refuses', () => {
    vi.spyOn(Storage.prototype, 'getItem').mockImplementation(() => {
      throw new DOMException('blocked', 'SecurityError');
    });
    vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => {
      throw new DOMException('blocked', 'SecurityError');
    });
    const first = render(<Style />);
    expect(screen.getByRole('button').textContent).toBe('historyAtState');
    act(() => screen.getByRole('button').click());
    expect(screen.getByRole('button').textContent).toBe('chicago');
    // A panel closed and opened again reads the same choice.
    first.unmount();
    render(<Style />);
    expect(screen.getByRole('button').textContent).toBe('chicago');
  });

  it('keep a choice in storage for later pages', () => {
    window.localStorage.removeItem('frus.citationStyle');
    render(<Style />);
    act(() => screen.getByRole('button').click());
    expect(window.localStorage.getItem('frus.citationStyle')).toBe('chicago');
  });
});

describe('the scheme shown', () => {
  /** A system with the queries given true, until told otherwise. */
  function system(...matching: string[]) {
    const listeners = new Set<() => void>();
    vi.stubGlobal('matchMedia', (media: string) => ({
      media,
      get matches() {
        return matching.includes(media);
      },
      addEventListener: (_: string, listener: () => void) => listeners.add(listener),
      removeEventListener: (_: string, listener: () => void) => listeners.delete(listener),
    }));
    return (...now: string[]) => {
      matching = now;
      for (const listener of listeners) listener();
    };
  }
  const dark = '(prefers-color-scheme: dark)';
  const forced = '(forced-colors: active)';
  const Scheme = ({ appearance }: { appearance: Appearance }) => <p>{useResolvedScheme(appearance)}</p>;
  const shown = () => [screen.getByRole('paragraph').textContent, document.documentElement.dataset.theme];

  afterEach(() => {
    vi.unstubAllGlobals();
    delete document.documentElement.dataset.theme;
  });

  it('is the viewer’s choice, or the system’s where they leave it to the system', () => {
    system(dark);
    const { rerender } = render(<Scheme appearance="system" />);
    expect(shown()).toEqual(['dark', 'dark']);
    rerender(<Scheme appearance="light" />);
    expect(shown()).toEqual(['light', 'light']);
  });

  it('is the system’s, whatever was chosen, while the system forces its colours', () => {
    const turns = system(dark);
    render(<Scheme appearance="light" />);
    expect(shown()).toEqual(['light', 'light']);
    act(() => turns(dark, forced));
    expect(shown(), 'a dark contrast theme').toEqual(['dark', 'dark']);
    act(() => turns(forced));
    expect(shown(), 'a light one').toEqual(['light', 'light']);
    act(() => turns(dark));
    expect(shown(), 'and the choice again once it has gone').toEqual(['light', 'light']);
  });
});
