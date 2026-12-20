// The shell behind a proxy that signs people in (PLAN's S14e): its header names the user, and its
// footer says that whoever runs the instance can read what it keeps for them, as SPEC's Privacy
// asks; a server with no sign-in, whose one user runs it, shows neither.
import { act, cleanup, fireEvent, screen, waitFor, within } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { copy } from '../copy';
import { me } from '../test/notes';
import { ProblemAnswer, ready, renderAt, stubServer } from '../test/renderRoute';

afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

/** Lets the stubbed server's answers settle. */
const settle = () => act(() => new Promise<void>((resolve) => setTimeout(resolve, 20)));

describe('the shell', () => {
  it('says that search waits for an index in a place the page has had from the first, which is read when its words come (S36c)', async () => {
    let answer: (value: unknown) => void = () => {};
    stubServer({ '/readyz': () => new Promise((resolve) => (answer = resolve)), '/api/v1/me': me });
    renderAt('/settings/tags');
    await screen.findByRole('heading', { level: 1 });
    const places = [...document.querySelectorAll('[aria-live="polite"]')];
    await act(async () => answer({ ready: false, step: 'waiting_for_export', detail: 'No index has been imported.' }));
    const line = await screen.findByText('Search waits for an index. No index has been imported.');
    expect(places).toContain(line.closest('[aria-live="polite"]'));
  });

  // As Firefox does it with caret browsing on: its caret goes to the start of what a script gives the focus, and from inside a
  // heading its next Tab starts again at the page's first control, where Shift+Tab stays.
  it('puts Firefox’s caret just before what takes the focus, where it isn’t a control (S36c)', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': me });
    renderAt('/settings/tags');
    const heading = await screen.findByRole('heading', { level: 1 });
    const skip = screen.getByRole('link', { name: copy.app.skipToContent });
    const main = screen.getByRole('main');
    const held = getSelection()!;
    for (const [element, give] of [
      [main, () => fireEvent.click(skip)],
      [heading, () => heading.focus()],
    ] as const) {
      give();
      expect(document.activeElement).toBe(element);
      held.collapse(element, 0);
      await settle();
      expect(held.anchorNode).toBe(element.parentNode);
      expect(element.parentNode!.childNodes[held.anchorOffset]).toBe(element);
    }
    // A caret the reader has put at a letter of the heading stays, as one in a control does.
    for (const [element, node, letter] of [
      [skip, skip, 0],
      [heading, heading.firstChild!, 3],
    ] as const) {
      element.focus();
      held.collapse(node, letter);
      await settle();
      expect(held.anchorNode).toBe(node);
      expect(held.anchorOffset).toBe(letter);
    }
  });

  it('names the user the proxy signed in, and says that whoever runs the instance can read what it keeps for them', async () => {
    stubServer({ '/readyz': ready, '/api/v1/me': { ...me, userId: 'alice@example.org', displayName: 'alice@example.org', auth: 'header', roles: ['reader'] } });
    renderAt('/no-such-page');
    const banner = await screen.findByRole('banner');
    expect(await within(banner).findByText('Signed in as alice@example.org')).toBeTruthy();
    expect(within(screen.getByRole('contentinfo')).getByText(copy.app.operatorReads)).toBeTruthy();
    expect(within(screen.getByRole('contentinfo')).getByText(copy.app.footer)).toBeTruthy();
  });

  it('names no one on a server with no sign-in, or when the server names no one', async () => {
    for (const answer of [me, new ProblemAnswer(403, 'NOT_SIGNED_IN', 'This request named no one.')]) {
      const fetch = stubServer({ '/readyz': ready, '/api/v1/me': answer });
      renderAt('/no-such-page');
      await waitFor(() => expect(fetch.mock.calls.map(([url]) => String(url))).toContain('/api/v1/me'));
      await settle();
      expect(screen.queryByText(/^Signed in as/)).toBeNull();
      expect(screen.queryByText(copy.app.operatorReads)).toBeNull();
      expect(within(screen.getByRole('contentinfo')).getByText(copy.app.footer)).toBeTruthy();
      expect(within(screen.getByRole('contentinfo')).getByText(copy.app.notTeamsApp)).toBeTruthy();
      cleanup();
      vi.unstubAllGlobals();
    }
  });
});
