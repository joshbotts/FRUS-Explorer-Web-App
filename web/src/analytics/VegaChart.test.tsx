// A chart as wide as its column (PLAN's S36c), drawn by Vega itself in jsdom, where the column's width is the test's to say:
// the chart is laid out again as the column changes, to the width its plot already has among them.
import { act, cleanup, render, waitFor } from '@testing-library/react';
import { afterEach, describe, expect, it, vi } from 'vitest';
import type { ChartSpec } from './analyticsRules';
import { VegaChart } from './VegaChart';

let width = 700;
/** Who watches the column: the chart, and Vega itself. */
let watching: (() => void)[] = [];
const changed = () => watching.forEach((each) => each());

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
  vi.unstubAllGlobals();
});

const spec: ChartSpec = {
  $schema: 'https://vega.github.io/schema/vega-lite/v6.json',
  width: 'container',
  height: 80,
  autosize: { type: 'fit-x', contains: 'padding' },
  data: { values: [{ label: 'Records of the Policy Planning Staff', count: 9 }, { label: 'Whitman File', count: 4 }] },
  mark: 'bar',
  encoding: { y: { field: 'label', type: 'nominal' }, x: { field: 'count', type: 'quantitative' } },
};

describe('a chart as wide as its column', () => {
  /** The chart drawn in a column 700 pixels wide, whose watchers are told of another width by `changed`. */
  async function inColumn700() {
    width = 700;
    vi.spyOn(HTMLElement.prototype, 'clientWidth', 'get').mockImplementation(() => width);
    vi.stubGlobal(
      'ResizeObserver',
      class {
        constructor(private readonly told: () => void) {}
        observe() {
          watching.push(this.told);
        }
        disconnect() {
          watching = watching.filter((each) => each !== this.told);
        }
      },
    );
    const { container } = render(<VegaChart spec={spec} label="Documents" />);
    const drawn = () => Number(container.querySelector('svg')?.getAttribute('width') ?? 0);
    const plot = () => Number(/h([\d.]+)v/.exec(container.querySelector('.role-frame.root path.background')?.getAttribute('d') ?? '')?.[1] ?? 0);
    await waitFor(() => expect(drawn()).toBe(700));
    return { drawn, plot };
  }

  it('is laid out again as the column changes, to the width its plot had in the last one too', async () => {
    const { drawn, plot } = await inColumn700();
    for (const next of [Math.round(plot()), 320, 900]) {
      expect(next).not.toBe(drawn());
      width = next;
      act(changed);
      await waitFor(() => expect(drawn(), `in a column of ${next}`).toBe(next));
    }
  });

  // While the browser tells of sizes, a chart laid out again changes the one it tells of, which each browser calls an error.
  it('is laid out again in a frame of its own, not as the browser tells of the sizes', async () => {
    const { drawn, plot } = await inColumn700();
    let frame: FrameRequestCallback | undefined;
    vi.spyOn(window, 'requestAnimationFrame').mockImplementation((drawing) => {
      frame = drawing;
      return 1;
    });
    // The width Vega's own watcher changes nothing for.
    width = Math.round(plot());
    act(changed);
    await act(() => new Promise<void>((resolve) => setTimeout(resolve, 30)));
    expect(drawn()).toBe(700);
    act(() => frame?.(0));
    await waitFor(() => expect(drawn()).toBe(width));
  });
});
