import { act, cleanup, render, screen } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { useReducedMotion } from './useMediaQuery';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

function Motion() {
  return <p>{useReducedMotion() ? 'less' : 'as drawn'}</p>;
}

describe('whether the system asks for less motion (S36c)', () => {
  it('is followed while the page is open', () => {
    let less = false;
    const listeners = new Set<() => void>();
    vi.stubGlobal('matchMedia', (media: string) => ({
      get matches() {
        return less && media === '(prefers-reduced-motion: reduce)';
      },
      addEventListener: (_: string, listener: () => void) => listeners.add(listener),
      removeEventListener: (_: string, listener: () => void) => listeners.delete(listener),
    }));
    render(<Motion />);
    expect(screen.getByText('as drawn')).toBeTruthy();
    act(() => {
      less = true;
      for (const listener of listeners) listener();
    });
    expect(screen.getByText('less')).toBeTruthy();
    cleanup();
    expect(listeners.size).toBe(0);
  });

  it('is not asked for where the browser cannot say', () => {
    vi.stubGlobal('matchMedia', undefined);
    render(<Motion />);
    expect(screen.getByText('as drawn')).toBeTruthy();
  });
});
