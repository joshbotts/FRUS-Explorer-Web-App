// The Timeline's drawing (PLAN's S34d): the counts' answer read decade by decade and refused where it runs on; the
// lens's colours made opaque over the ground as the app's bars draw them; a strip's pixels, the series' columns stacked by
// slot, under a scope the series' column grey with the scope's over it, the densest month's band, the years' lines and
// the baseline; a click's column and reach; how far the rows scroll to show a decade; and the figure's rows, each
// strip over its own line.
import { describe, expect, it } from 'vitest';
import type { SeriesTimelineRow } from '../api/seriesMaps';
import { rowPlace } from './seriesTimelineFigure';
import {
  clickedColumn,
  decodeCounts,
  drawStrip,
  opaqueColours,
  pack,
  rowsHeight,
  rowStripHeight,
  scrollToShow,
  stripHeight,
  stripWidth,
  stripWidthForRows,
} from './seriesTimelineRules';

/** The counts' answer for decades of days, each day its offset, heights and slot counts. */
function encode(decades: { offset: number; whole: number; scoped: number; counts: [number, number][] }[][]): Uint8Array {
  const bytes: number[] = [];
  const u16 = (value: number) => bytes.push(value & 0xff, value >> 8);
  for (const days of decades) {
    bytes.push(days.length & 0xff, (days.length >> 8) & 0xff, (days.length >> 16) & 0xff, days.length >>> 24);
    for (const day of days) {
      u16(day.offset);
      bytes.push(day.whole, day.scoped);
      u16(day.counts.reduce((mask, [slot]) => mask | (1 << slot), 0));
      for (const [, count] of [...day.counts].sort((a, b) => a[0] - b[0])) u16(count);
    }
  }
  return new Uint8Array(bytes);
}

const row: SeriesTimelineRow = {
  decade: 1960,
  name: '1960s',
  firstDay: -3653,
  dayCount: 3653,
  documents: 3,
  labels: ['Densest month: January 1961 (3)', 'Busiest day: January 21, 1961 (3)'],
  accessibilityLabel: '1960s: 3 documents. Densest month: January 1961 (3). Busiest day: January 21, 1961 (3)',
  busiestDays: [-3267],
  densestMonth: [-3287, -3256],
  years: [-3287],
};

function pixel(pixels: Uint8ClampedArray, x: number, y: number): number[] {
  const at = (y * stripWidth + x) * 4;
  return [pixels[at] ?? -1, pixels[at + 1] ?? -1, pixels[at + 2] ?? -1, pixels[at + 3] ?? -1];
}

describe('The Timeline’s rules', () => {
  it('reads the counts decade by decade, each slot in order, and refuses bytes past the decades', () => {
    const bytes = encode([[{ offset: 386, whole: 95, scoped: 0, counts: [[3, 1], [0, 2]] }], []]);
    expect(decodeCounts(bytes, 2)).toEqual([[{ offset: 386, whole: 95, scoped: 0, counts: [0, 2, 3, 1] }], []]);
    expect(() => decodeCounts(new Uint8Array([...bytes, 0]), 2)).toThrow();
    expect(() => decodeCounts(bytes.slice(0, 6), 2)).toThrow();
  });

  it('makes the lens’s colours opaque over the ground, with a floor on their alpha, and light grey past the palette', () => {
    const colours = opaqueColours([[1, 0, 0, 1], [0, 0, 1, 0.2]]);
    expect(colours[0]).toEqual([255, 0, 0]);
    // An alpha of 0.2 is drawn at 0.55: 0.45 of the ground's 0.06, 0.07, 0.09, and 0.55 of blue.
    expect(colours[1]).toEqual(pack([0.06 * 0.45, 0.07 * 0.45, 0.09 * 0.45 + 0.55]));
    expect(colours[2]).toEqual([204, 204, 204]);
    expect(colours).toHaveLength(16);
  });

  it('stacks a day’s slots from the bottom, the first slot lowest, over the band, the year’s line and the baseline', () => {
    const pixels = new Uint8ClampedArray(stripWidth * stripHeight * 4);
    const colours = opaqueColours([[1, 0, 0, 1], [0, 1, 0, 1]]);
    // Two documents in slot 0 and one in slot 1, the series' busiest day: the whole column.
    drawStrip(pixels, row, [{ offset: 386, whole: 95, scoped: 0, counts: [0, 2, 1, 1] }], false, colours);
    expect(pixel(pixels, 386, 94)).toEqual([255, 0, 0, 255]);
    // round(2/3 × 95) = 63 rows of red from the baseline up, then green to the top.
    expect(pixel(pixels, 386, 95 - 63)).toEqual([255, 0, 0, 255]);
    expect(pixel(pixels, 386, 95 - 64)).toEqual([0, 255, 0, 255]);
    expect(pixel(pixels, 386, 0)).toEqual([0, 255, 0, 255]);
    // The baseline, the band of January 1961, the line at 1961's first day, and the ground.
    expect(pixel(pixels, 386, 95)).toEqual([...pack([0.16, 0.17, 0.19]), 255]);
    expect(pixel(pixels, 370, 10)).toEqual([...pack([0.105, 0.115, 0.135]), 255]);
    expect(pixel(pixels, 366, 10)).toEqual([...pack([0.06 + 0.022, 0.07 + 0.022, 0.09 + 0.022]), 255]);
    expect(pixel(pixels, 1000, 10)).toEqual([...pack([0.06, 0.07, 0.09]), 255]);
  });

  it('under a scope draws the series’ column grey and the scope’s stack over it, at least a pixel high', () => {
    const pixels = new Uint8ClampedArray(stripWidth * stripHeight * 4);
    const colours = opaqueColours([[1, 0, 0, 1]]);
    drawStrip(pixels, { ...row, densestMonth: undefined, years: [] }, [{ offset: 10, whole: 40, scoped: 0, counts: [0, 1] }], true, colours);
    expect(pixel(pixels, 10, 94)).toEqual([255, 0, 0, 255]);
    expect(pixel(pixels, 10, 93)).toEqual([...pack([0.24, 0.24, 0.24]), 255]);
    expect(pixel(pixels, 10, 95 - 40)).toEqual([...pack([0.24, 0.24, 0.24]), 255]);
    expect(pixel(pixels, 10, 95 - 41)).toEqual([...pack([0.06, 0.07, 0.09]), 255]);
  });

  it('turns a click into a column and the map’s reach in days, and lays the rows out as the app does', () => {
    // Two columns a pixel: the map's 22 pixels' reach is 44 days.
    expect(clickedColumn(193, 1826.5)).toEqual({ column: 386, reach: 44 });
    expect(clickedColumn(-4, 1826.5).column).toBe(0);
    expect(clickedColumn(2000, 1826.5).column).toBe(3652);
    expect(stripWidthForRows(1120)).toBe(1060);
    expect(rowsHeight(17)).toBe(17 * 88 + 8);
  });

  it('draws each decade’s line in the figure under its own strip, nearer it than the next, and inside the figure', () => {
    const rows = Array.from({ length: 14 }, (_, index) => rowPlace(index));
    rows.forEach(({ stripTop, baseline }, index) => {
      const under = baseline - (stripTop + rowStripHeight);
      expect(under).toBeGreaterThan(0);
      const next = rows[index + 1];
      if (next) expect(next.stripTop - baseline).toBeGreaterThan(under);
    });
    // The figure's rows stand 12 points in from its edges.
    expect(rows.at(-1)!.baseline).toBeLessThan(12 + rowsHeight(rows.length));
  });

  it('scrolls the rows as little as shows a decade whole, and not at all where it is in view', () => {
    const frame = { top: 100, bottom: 700 };
    expect(scrollToShow({ top: 100, bottom: 185 }, frame)).toBe(0);
    expect(scrollToShow({ top: 615, bottom: 700 }, frame)).toBe(0);
    expect(scrollToShow({ top: 40, bottom: 125 }, frame)).toBe(-60);
    expect(scrollToShow({ top: 690, bottom: 775 }, frame)).toBe(75);
    // A row that cannot be shown whole, from its top.
    expect(scrollToShow({ top: 150, bottom: 235 }, { top: 100, bottom: 160 })).toBe(50);
  });
});
