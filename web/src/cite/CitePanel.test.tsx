import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { cleanup, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { DocumentCitation } from '../api/types';
import { resetPreferences } from '../settings/preferences';
import { citationNodes, CitePanel } from './CitePanel';
import { heldOff, hearing, said } from '../test/access';
import { me, sent } from '../test/notes';
import { stubServer } from '../test/renderRoute';
import { preferences } from '../test/research';

const styles = [
  { style: 'historyAtState', name: 'History at State (Recommended)', shortName: 'history.state.gov' },
  { style: 'chicago', name: 'Chicago', shortName: 'Chicago' },
  { style: 'turabian', name: 'Turabian', shortName: 'Turabian' },
] as const;

function citation(style: DocumentCitation['style']): DocumentCitation {
  return {
    volumeId: 'frus1961-63v06',
    documentId: 'd1',
    style,
    citation: `_Foreign Relations of the United States_, ${style}, Document 1.`,
    plainText: `Foreign Relations of the United States, ${style}, Document 1.`,
    canonicalURL: 'https://history.state.gov/historicaldocuments/frus1961-63v06/d1',
    documentNumber: '1',
    documentLabel: 'Doc 1',
    numberSource: 'index',
    publicationYear: '1996',
    publicationYearSource: 'tei',
    bibtex: '@incollection{frus1961-63v06_d1,\n  title     = {d1}\n}',
    ris: 'TY  - CHAP\nTI  - d1\nER  - ',
    styles: [...styles],
  };
}

function renderPanel(onClose = () => {}) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  return render(
    <QueryClientProvider client={client}>
      <CitePanel volumeId="frus1961-63v06" documentId="d1" autoFocus onClose={onClose} />
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  window.localStorage.clear();
  resetPreferences();
  vi.stubGlobal(
    'fetch',
    vi.fn(async (url: string) => {
      const style = new URL(url, 'http://localhost').searchParams.get('style') as DocumentCitation['style'];
      return new Response(JSON.stringify(citation(style)), { headers: { 'content-type': 'application/json' } });
    }),
  );
});
afterEach(() => {
  cleanup();
  vi.unstubAllGlobals();
});

describe('citationNodes', () => {
  it('turns the formatter’s emphasis into <em> and keeps the rest as text', () => {
    const { container } = render(<p>{citationNodes('_Foreign Relations_, 1894, *Nicaragua* <b>x</b>')}</p>);
    expect(container.querySelectorAll('em')).toHaveLength(2);
    expect(container.querySelector('b')).toBeNull();
    expect(container.textContent).toBe('Foreign Relations, 1894, Nicaragua <b>x</b>');
  });
});

describe('CitePanel', () => {
  it('copies the plain text of the chosen style and says so', async () => {
    const writeText = vi.fn(async () => {});
    vi.stubGlobal('navigator', { ...navigator, clipboard: { writeText } });
    renderPanel();
    await userEvent.click(await screen.findByRole('radio', { name: 'Chicago' }));
    await screen.findByText(/chicago, Document 1/);
    await userEvent.click(screen.getByRole('button', { name: 'Copy Citation' }));
    expect(writeText).toHaveBeenCalledWith('Foreign Relations of the United States, chicago, Document 1.');
    expect(screen.getByRole('status').textContent).toBe('Copied');
    await userEvent.click(screen.getByRole('button', { name: 'Copy URL' }));
    expect(writeText).toHaveBeenLastCalledWith('https://history.state.gov/historicaldocuments/frus1961-63v06/d1');
    expect(window.localStorage.getItem('frus.citationStyle')).toBe('chicago');
  });

  it('copies the BibTeX and RIS records, and saves the BibTeX as a file, as the Mac’s popover does', async () => {
    const writeText = vi.fn(async () => {});
    vi.stubGlobal('navigator', { ...navigator, clipboard: { writeText } });
    renderPanel();
    await userEvent.click(await screen.findByRole('button', { name: 'Copy BibTeX' }));
    expect(writeText).toHaveBeenLastCalledWith('@incollection{frus1961-63v06_d1,\n  title     = {d1}\n}');
    expect(screen.getByRole('status').textContent).toBe('Copied');
    await userEvent.click(screen.getByRole('button', { name: 'Copy RIS' }));
    expect(writeText).toHaveBeenLastCalledWith('TY  - CHAP\nTI  - d1\nER  - ');
    const save = screen.getByRole('link', { name: 'Save as .bib' });
    expect(save.getAttribute('href')).toBe('/api/v1/volumes/frus1961-63v06/documents/d1/citation.bib');
    expect(save.hasAttribute('download')).toBe(true);
  });

  it('empties its status before each copy, so a second "Copied" is announced again', async () => {
    let finish = () => {};
    const writeText = vi.fn(async () => {});
    vi.stubGlobal('navigator', { ...navigator, clipboard: { writeText } });
    renderPanel();
    await userEvent.click(await screen.findByRole('button', { name: 'Copy BibTeX' }));
    expect(screen.getByRole('status').textContent).toBe('Copied');
    writeText.mockImplementationOnce(() => new Promise<void>((resolve) => (finish = resolve)));
    await userEvent.click(screen.getByRole('button', { name: 'Copy RIS' }));
    expect(screen.getByRole('status').textContent).toBe('');
    finish();
    await waitFor(() => expect(screen.getByRole('status').textContent).toBe('Copied'));
  });

  it('keeps the style choices and their focus while another style loads, and copies only a loaded one', async () => {
    let release = () => {};
    const chicagoLoaded = new Promise<void>((resolve) => (release = resolve));
    vi.stubGlobal(
      'fetch',
      vi.fn(async (url: string) => {
        const style = new URL(url, 'http://localhost').searchParams.get('style') as DocumentCitation['style'];
        if (style === 'chicago') await chicagoLoaded;
        return new Response(JSON.stringify(citation(style)), { headers: { 'content-type': 'application/json' } });
      }),
    );
    renderPanel();
    const region = document.body.appendChild(Object.assign(document.createElement('div'), { className: 'announcer' }));
    const chicago = await screen.findByRole('radio', { name: 'Chicago' });
    await userEvent.click(chicago);
    // The history.state.gov citation stays on screen, but Copy Citation waits for Chicago's.
    expect(document.activeElement).toBe(chicago);
    expect(heldOff(screen.getByRole('button', { name: 'Copy Citation' }))).toBe(true);
    expect(document.querySelector('.citation')?.getAttribute('data-style')).toBe('historyAtState');
    release();
    await waitFor(() => expect(document.querySelector('.citation')?.getAttribute('data-style')).toBe('chicago'));
    expect(document.activeElement).toBe(screen.getByRole('radio', { name: 'Chicago' }));
    expect(heldOff(screen.getByRole('button', { name: 'Copy Citation' }))).toBe(false);
    // The citation it makes is said, the focus staying on the style (S36c).
    await waitFor(() => expect(said()).toBe(citation('chicago').plainText));
    region.remove();
  });

  it('says the citation of a style chosen here, and nothing when the reader’s own style is read after it opens (S36c)', async () => {
    let answer: (given: unknown) => void = () => {};
    stubServer({
      '/api/v1/me': me,
      '/api/v1/me/preferences': () => new Promise((resolve) => (answer = resolve)),
      'PATCH /api/v1/me/preferences': (_: URL, init?: RequestInit) => ({ ...preferences, ...sent(init).body }),
      '/api/v1/volumes/frus1961-63v06/documents/d1/citation': (url: URL) => citation(url.searchParams.get('style') as DocumentCitation['style']),
    });
    renderPanel();
    const region = document.body.appendChild(Object.assign(document.createElement('div'), { className: 'announcer' }));
    const heard = hearing();
    const shown = () => document.querySelector('.citation')?.getAttribute('data-style');
    await waitFor(() => expect(shown()).toBe('historyAtState'));
    answer({ ...preferences, citationStyle: 'turabian' });
    await waitFor(() => expect(shown()).toBe('turabian'));
    await new Promise((resolve) => setTimeout(resolve, 700));
    expect(heard).toEqual([]);
    await userEvent.click(screen.getByRole('radio', { name: 'Chicago' }));
    await waitFor(() => expect(heard).toEqual([citation('chicago').plainText]), { timeout: 2_000 });
    region.remove();
  });

  it('takes focus to its heading when it opens, and closes', async () => {
    const onClose = vi.fn();
    renderPanel(onClose);
    expect(document.activeElement).toBe(screen.getByRole('heading', { name: 'Cite' }));
    await userEvent.click(screen.getByRole('button', { name: 'Close' }));
    expect(onClose).toHaveBeenCalledOnce();
  });

  it('shows the text selected to copy by hand when the browser refuses', async () => {
    vi.stubGlobal('navigator', { ...navigator, clipboard: { writeText: vi.fn(async () => Promise.reject(new Error('denied'))) } });
    renderPanel();
    await userEvent.click(await screen.findByRole('button', { name: 'Copy Citation' }));
    const field = await screen.findByRole('textbox', { name: 'Text to copy' });
    expect((field as HTMLTextAreaElement).value).toBe('Foreign Relations of the United States, historyAtState, Document 1.');
    // The keyboard is in it, all of it selected, so that ⌘C or Ctrl+C copies it (S36c).
    expect(document.activeElement).toBe(field);
    expect([(field as HTMLTextAreaElement).selectionStart, (field as HTMLTextAreaElement).selectionEnd]).toEqual([0, (field as HTMLTextAreaElement).value.length]);
    await waitFor(() => expect(screen.getByRole('status').textContent).toMatch(/did not allow copying/));
  });
});
