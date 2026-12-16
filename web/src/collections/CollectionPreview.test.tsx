// The editor's preview and the keyboard (PLAN's S36c): a page built again takes nothing from a reader whose keyboard is in
// it, and is built once they leave it; and one built again is said, unless the reader is typing or a sheet stands over it.
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { act, cleanup, fireEvent, render, screen } from '@testing-library/react';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import type { CollectionDetail } from '../api/collections';
import { copy } from '../copy';
import { said } from '../test/access';
import { CollectionPreview } from './CollectionPreview';
import { previewSettleMilliseconds } from './exportRules';

beforeEach(() => {
  vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'requestAnimationFrame', 'cancelAnimationFrame'] });
});
afterEach(() => {
  cleanup();
  vi.useRealTimers();
});

const detail = (name: string): CollectionDetail =>
  ({ id: 'C1', name, takesHandAddedEntries: true, documentCount: 1, entries: [] }) as unknown as CollectionDetail;

const pass = (milliseconds: number) => act(() => vi.advanceTimersByTimeAsync(milliseconds));

/** The preview in a page with a name to type and a button, its frame's pages counted and loaded by the test. */
function previewed() {
  const client = new QueryClient();
  const page = (shown: CollectionDetail) => (
    <QueryClientProvider client={client}>
      <input aria-label="Name" type="text" />
      <button>Elsewhere</button>
      <CollectionPreview detail={shown} renderAll={false} onRenderAll={() => {}} />
      <div className="announcer" aria-live="polite" />
    </QueryClientProvider>
  );
  const { rerender } = render(page(detail('Berlin')));
  const frame = screen.getByTitle(copy.collectionPreview.frameTitle) as HTMLIFrameElement;
  const replace = vi.fn();
  Object.defineProperty(frame, 'contentWindow', { value: { location: { replace } } });
  return { frame, replace, show: (name: string) => rerender(page(detail(name))), loaded: () => fireEvent.load(frame) };
}

describe('the preview built again', () => {
  it('waits for a reader whose keyboard is in its page, and is built once they leave it', async () => {
    const { frame, replace, show, loaded } = previewed();
    await pass(10);
    expect(replace).toHaveBeenCalledTimes(1);
    loaded();
    act(() => frame.focus());
    expect(document.activeElement).toBe(frame);
    show('Berlin, 1961');
    await pass(previewSettleMilliseconds * 3);
    expect(replace, 'the page the keyboard is in stays').toHaveBeenCalledTimes(1);
    act(() => screen.getByRole('button', { name: 'Elsewhere' }).focus());
    await pass(10);
    expect(replace).toHaveBeenCalledTimes(2);
    // Left once, it is built once.
    act(() => screen.getByRole('textbox', { name: 'Name' }).focus());
    await pass(10);
    expect(replace).toHaveBeenCalledTimes(2);
  });

  it('is said when it has come, not the first time, nor over what is being typed', async () => {
    const { replace, show, loaded } = previewed();
    await pass(10);
    loaded();
    await pass(20);
    expect(said(), 'the first page is what the editor opens with').toBe('');
    show('Berlin, 1961');
    await pass(previewSettleMilliseconds + 10);
    expect(replace).toHaveBeenCalledTimes(2);
    loaded();
    await pass(20);
    expect(said()).toBe(copy.said.previewUpdated);
    await pass(10_000);
    act(() => screen.getByRole('textbox', { name: 'Name' }).focus());
    show('Berlin, 1962');
    await pass(previewSettleMilliseconds + 10);
    expect(replace).toHaveBeenCalledTimes(3);
    loaded();
    await pass(20);
    expect(said()).toBe('');
  });
});
