// The Timeline's drawing (PLAN's S34d), pure: the app's `SeriesChronologyRaster`, a bitmap a decade, a pixel a day,
// each day's column on the series' square-root scale with the lens's slots stacked from the bottom, the decade's
// densest month shaded behind the bars and a faint line at each new year; and under a scope the series' columns as grey
// ground with the scope's stacked over them. The counts, the columns' heights and the labels are the kit's, from the
// server (`SeriesChronology`, `barFraction`); what is mirrored here is what the app's views do with them, each line held
// to the app's by `SeriesMapsMirrorParityTests`: the colours, the stack, a click's day and the rows' measures.
import type { SeriesTimelineRow } from '../api/seriesMaps';
import { type Rgba, tapRadius } from './semanticMapRules';

/** The ground the strips are drawn on: the semantic map's clear colour, so the views share one ground. */
export const ground: readonly [number, number, number] = [0.06, 0.07, 0.09];

/** A strip's width in pixels, the longest decade's days, and its height, two pixels a point of the strip drawn. */
export const stripWidth = 3_653;
export const stripHeight = 96;

/** The kit's slots a day's documents are counted in (`SeriesChronology.slots`). */
export const slots = 16;

/** The rows' measures, in CSS pixels (`SeriesChronologyRows`): the decade names' column, the space beside it, a strip's
 *  height, the lane between a row's labels and its strip, and the busiest day's mark, its lift and its size. */
export const labelColumn = 52;
export const spacing = 8;
export const rowStripHeight = 48;
export const labelSpacing = 10;
export const markerLift = 5;
export const markerSize = 6;

/** A strip's width given the rows' own (`stripWidth(forRowsWidth:)`). */
export function stripWidthForRows(width: number): number {
  return Math.max(0, width - labelColumn - spacing);
}

/** The rows' height, for a figure (`height(rows:)`). */
export function rowsHeight(rows: number): number {
  return rows * (rowStripHeight + labelSpacing + 30) + 8;
}

/** One day of a decade the counts' answer sends: its offset in the decade, the series' column's height and the
 *  scope's in the strip's pixels, and the documents shown in each slot, as slot and count pairs in slot order. */
export interface TimelineDay {
  offset: number;
  whole: number;
  scoped: number;
  counts: number[];
}

/** The counts' answer read, decade by decade, as the server writes it (`SeriesTimelineCounts.encode`). Throws where the
 *  bytes end before the decades do or run on after them. */
export function decodeCounts(bytes: Uint8Array, decades: number): TimelineDay[][] {
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  let at = 0;
  const rows: TimelineDay[][] = [];
  for (let decade = 0; decade < decades; decade += 1) {
    const days = view.getUint32(at, true);
    at += 4;
    const row: TimelineDay[] = [];
    for (let index = 0; index < days; index += 1) {
      const offset = view.getUint16(at, true);
      const whole = view.getUint8(at + 2);
      const scoped = view.getUint8(at + 3);
      const mask = view.getUint16(at + 4, true);
      at += 6;
      const counts: number[] = [];
      for (let slot = 0; slot < slots; slot += 1) {
        if ((mask & (1 << slot)) === 0) continue;
        counts.push(slot, view.getUint16(at, true));
        at += 2;
      }
      row.push({ offset, whole, scoped, counts });
    }
    rows.push(row);
  }
  if (at !== bytes.byteLength) throw new Error(`The Timeline's counts run ${bytes.byteLength - at} bytes past its decades.`);
  return rows;
}

const float = Math.fround;

/** A colour as a pixel's bytes: each channel clamped and rounded to 0–255, as the app packs one (`pack`). */
export function pack(colour: readonly [number, number, number]): [number, number, number] {
  const byte = (value: number) => Math.round(float(Math.min(Math.max(float(value), 0), 1) * 255));
  return [byte(colour[0]), byte(colour[1]), byte(colour[2])];
}

/** The ground lifted by `amount` on each channel, in the app's single precision. */
function lifted(amount: number): [number, number, number] {
  return [float(float(ground[0]) + float(amount)), float(float(ground[1]) + float(amount)), float(float(ground[2]) + float(amount))];
}

/** The lens's colours as the bars draw them (`opaqueColours`): opaque, each composited over the ground at its own alpha
 *  with a floor, so the dimmest slot still draws a bar; a slot past the palette is light grey. */
export function opaqueColours(palette: readonly Rgba[]): [number, number, number][] {
  return Array.from({ length: slots }, (_, slot) => {
    const colour = palette[slot];
    if (!colour) return pack([0.8, 0.8, 0.8]);
    const alpha = float(Math.max(float(colour[3]), 0.55));
    const channel = (index: 0 | 1 | 2) =>
      float(float(float(ground[index]) * float(1 - alpha)) + float(float(colour[index]) * alpha));
    return pack([channel(0), channel(1), channel(2)]);
  });
}

/** The strip's own colours: the densest month's band, a year's line, the series' ground column and the baseline. */
const band = pack(lifted(0.045));
const yearLine = pack(lifted(0.022));
const ghost = pack([0.24, 0.24, 0.24]);
const baseline = pack(lifted(0.1));
const groundPixel = pack(ground);

/**
 * Draws one decade into `pixels`, a strip's RGBA bytes (`strip(whole:scoped:peak:colours:)`): the ground, the densest
 * month's band, a line at each new year, each day's column, and the baseline as long as the decade.
 */
export function drawStrip(pixels: Uint8ClampedArray, row: SeriesTimelineRow, days: readonly TimelineDay[], isScoped: boolean,
                          colours: readonly (readonly [number, number, number])[]): void {
  const width = stripWidth;
  const height = stripHeight;
  const set = (x: number, y: number, colour: readonly [number, number, number]) => {
    const at = (y * width + x) * 4;
    pixels[at] = colour[0];
    pixels[at + 1] = colour[1];
    pixels[at + 2] = colour[2];
    pixels[at + 3] = 255;
  };
  const column = (x: number, top: number, bottom: number, colour: readonly [number, number, number]) => {
    if (x < 0 || x >= width) return;
    for (let y = Math.max(0, top); y < Math.min(height, bottom); y += 1) set(x, y, colour);
  };
  for (let y = 0; y < height; y += 1) for (let x = 0; x < width; x += 1) set(x, y, groundPixel);
  // The decade's densest month, shaded behind the bars: the scope's, under a scope.
  if (row.densestMonth) {
    const [start, next] = row.densestMonth;
    for (let x = start - row.firstDay; x < next - row.firstDay; x += 1) column(x, 0, height, band);
  }
  // A faint line at each new year.
  for (const year of row.years) column(year - row.firstDay, 0, height - 1, yearLine);
  for (const day of days) {
    let total = 0;
    for (let index = 1; index < day.counts.length; index += 2) total += day.counts[index] ?? 0;
    if (!isScoped) {
      stack(pixels, day.counts, total, day.whole, day.offset, colours);
      continue;
    }
    // Under a scope the series' column is ground, and the scope's stands on it.
    column(day.offset, height - 1 - day.whole, height - 1, ghost);
    if (total > 0) stack(pixels, day.counts, total, Math.max(1, day.scoped), day.offset, colours);
  }
  // The baseline, as long as the decade.
  for (let x = 0; x < row.dayCount; x += 1) set(x, height - 1, baseline);
}

/** Stacks one day's documents by slot, the first slot at the bottom, each slot's share of the column in proportion to
 *  its documents (`stack`). */
function stack(pixels: Uint8ClampedArray, counts: readonly number[], total: number, height: number, x: number,
               colours: readonly (readonly [number, number, number])[]): void {
  const base = stripHeight - 1;
  let below = 0;
  let drawn = 0;
  for (let index = 0; index < counts.length; index += 2) {
    const slot = counts[index] ?? 0;
    const count = counts[index + 1] ?? 0;
    if (count <= 0) continue;
    below += count;
    const top = Math.round((below / total) * height);
    if (top > drawn) {
      const colour = colours[slot] ?? groundPixel;
      for (let y = base - top; y < base - drawn; y += 1) {
        if (y < 0) continue;
        const at = (y * stripWidth + x) * 4;
        pixels[at] = colour[0];
        pixels[at + 1] = colour[1];
        pixels[at + 2] = colour[2];
        pixels[at + 3] = 255;
      }
      drawn = top;
    }
  }
}

/** Where a day sits across its strip, as a fraction of the strip's width: the middle of its column. */
export function dayFraction(day: number, row: SeriesTimelineRow): number {
  return (day - row.firstDay + 0.5) / stripWidth;
}

/** Whether `day` is one of the decade's days. */
export function inDecade(day: number, row: SeriesTimelineRow): boolean {
  return day >= row.firstDay && day - row.firstDay < row.dayCount;
}

/** A click's column on a strip `width` pixels wide and its reach in columns, the map's reach for a pointer turned into
 *  days (`selectDay(decade:x:stripWidth:)`); the kit finds the day nearest it with documents. */
export function clickedColumn(x: number, width: number): { column: number; reach: number } {
  const columnsPerPoint = stripWidth / width;
  const column = Math.floor(x * columnsPerPoint);
  const reach = Math.ceil(tapRadius * columnsPerPoint);
  return { column: Math.min(Math.max(column, 0), stripWidth - 1), reach: Math.min(reach, stripWidth) };
}
