// The Cross-References' rules (PLAN's S34e), each the app's: a footnote's line's weight at a view's density, rising with
// the square root of the magnification to the text's (L97); a drawing's density under a camera; each link's two ends
// gathered from the points, none where a link names a row the points lack; a scope's bytes read, refused where they are
// not the graph's; a label's alignment; a document's name's tail and its whole; a label carried with the graph; and a
// figure's line cut to its width. That the lines these hold are the app's is `SeriesMapsMirrorParityTests`'.
import { describe, expect, it } from 'vitest';
import type { SeriesGraphLabel } from '../api/seriesMaps';
import { cutToFit } from './seriesGraphFigure';
import {
  carriedLabel,
  cssColour,
  footnoteColour,
  footnoteLinkBaseWeight,
  footnoteLinkReferenceDensity,
  footnoteLinkWeight,
  graphScope,
  labelAlignment,
  labelTail,
  linkVertices,
  nameLabel,
  nameTail,
  pixelsPerUnit,
  textColour,
  textLinkWeight,
} from './seriesGraphRules';

describe('a link’s weight and colour', () => {
  it('weighs a footnote’s line at its base with the whole graph in a thousand pixels, rising to the text’s and no further', () => {
    expect(footnoteLinkWeight(footnoteLinkReferenceDensity)).toBeCloseTo(footnoteLinkBaseWeight, 12);
    // Less dense than the reference: never below the base.
    expect(footnoteLinkWeight(footnoteLinkReferenceDensity / 4)).toBeCloseTo(footnoteLinkBaseWeight, 12);
    // Twice the density: the base times the square root of two.
    expect(footnoteLinkWeight(footnoteLinkReferenceDensity * 2)).toBeCloseTo(footnoteLinkBaseWeight * Math.SQRT2, 12);
    // Far closer in: the text's weight, which a footnote's never passes.
    expect(footnoteLinkWeight(footnoteLinkReferenceDensity * 100)).toBe(textLinkWeight);
    // A density that cannot be read: the base.
    for (const density of [0, -1, Number.NaN, Number.POSITIVE_INFINITY]) expect(footnoteLinkWeight(density)).toBe(footnoteLinkBaseWeight);
  });

  it('reads a drawing’s density as its shorter side over the extent the camera keeps across it', () => {
    expect(pixelsPerUnit(1_600, 1_000, 30_000)).toBeCloseTo(1_000 / 60_000, 15);
    expect(pixelsPerUnit(1_000, 1_600, 30_000)).toBeCloseTo(1_000 / 60_000, 15);
    // A camera with no extent divides by the least normal single-precision number, not by zero.
    expect(Number.isFinite(pixelsPerUnit(800, 600, 0))).toBe(true);
  });

  it('gives a footnote’s blue-grey and the text’s amber in CSS', () => {
    expect(cssColour(footnoteColour)).toBe('rgb(140, 158, 199)');
    expect(cssColour(textColour)).toBe('rgb(255, 189, 77)');
  });
});

describe('the links’ ends', () => {
  /** Rows' places, six bytes a row: x, y, then a region. */
  function points(places: [number, number][]): ArrayBuffer {
    const view = new DataView(new ArrayBuffer(places.length * 6));
    places.forEach(([x, y], row) => {
      view.setInt16(row * 6, x, true);
      view.setInt16(row * 6 + 2, y, true);
      view.setUint16(row * 6 + 4, 0xffff, true);
    });
    return view.buffer;
  }
  function pairs(links: [number, number][]): ArrayBuffer {
    const view = new DataView(new ArrayBuffer(links.length * 8));
    links.forEach(([citing, cited], link) => {
      view.setUint32(link * 8, citing, true);
      view.setUint32(link * 8 + 4, cited, true);
    });
    return view.buffer;
  }

  it('gathers each link’s citing place and cited place, in the links’ order', () => {
    const vertices = linkVertices(
      points([
        [-30_000, 30_000],
        [5, -7],
        [29_999, -30_000],
      ]),
      pairs([
        [2, 0],
        [1, 2],
      ]),
    );
    expect([...vertices]).toEqual([29_999, -30_000, -30_000, 30_000, 5, -7, 29_999, -30_000]);
  });

  it('gathers none where a link names a row the points lack', () => {
    expect(linkVertices(points([[0, 0]]), pairs([[0, 1]]))).toHaveLength(0);
  });
});

describe('a scope’s bytes', () => {
  const bytes = (rows: number, links: number, body: number[]) =>
    new Uint8Array([rows & 0xff, rows >> 8, 0, 0, links & 0xff, links >> 8, 0, 0, ...body]);

  it('reads the flags, a byte a row, and each link’s state twice, once for each end', () => {
    const scope = graphScope(bytes(3, 4, [0, 1, 0, 0, 1, 2, 3]), 3, 4);
    expect([...(scope?.flags ?? [])]).toEqual([0, 1, 0]);
    expect([...(scope?.states ?? [])]).toEqual([0, 0, 1, 1, 2, 2, 3, 3]);
  });

  it('refuses bytes counted for another graph, or cut short, or too long', () => {
    expect(graphScope(bytes(3, 4, [0, 1, 0, 0, 1, 2, 3]), 4, 4)).toBeUndefined();
    expect(graphScope(bytes(3, 4, [0, 1, 0, 0, 1, 2, 3]), 3, 5)).toBeUndefined();
    expect(graphScope(bytes(3, 4, [0, 1, 0, 0, 1, 2]), 3, 4)).toBeUndefined();
    expect(graphScope(bytes(3, 4, [0, 1, 0, 0, 1, 2, 3, 0]), 3, 4)).toBeUndefined();
    expect(graphScope(new Uint8Array(7), 0, 0)).toBeUndefined();
  });

  it('reads bytes that start part of the way into their buffer', () => {
    const whole = new Uint8Array([9, 9, ...bytes(1, 1, [1, 3])]);
    const scope = graphScope(whole.subarray(2), 1, 1);
    expect([...(scope?.flags ?? [])]).toEqual([1]);
    expect([...(scope?.states ?? [])]).toEqual([3, 3]);
  });
});

describe('a label', () => {
  const label: SeriesGraphLabel = {
    ranks: [1, 4],
    rows: [12, 40],
    anchors: [
      [100, 100],
      [104, 98],
    ],
    frame: { x: 116, y: 87, width: 180, height: 54 },
    leaderEnd: [116, 100],
  };

  it('sits against the side its lines meet, or centred above its document', () => {
    expect(labelAlignment(label)).toBe('leading');
    // Within half a point of the box's leading side is at it.
    expect(labelAlignment({ ...label, frame: { ...label.frame, x: 115.5 } })).toBe('leading');
    expect(labelAlignment({ ...label, frame: { ...label.frame, x: 115 } })).toBe('trailing');
    expect(labelAlignment({ ...label, leaderEnd: [296, 100] })).toBe('trailing');
    expect(labelAlignment({ frame: label.frame })).toBe('center');
  });

  it('names a document by its topic, then its tail with the separator, which is never cut', () => {
    expect(nameTail('Berlin Crisis', '1961–63, XIV')).toBe(' · 1961–63, XIV');
    expect(nameTail('', 'frus1961-63v14')).toBe('frus1961-63v14');
    expect(nameLabel('Berlin Crisis', '1961–63, XIV')).toBe('Berlin Crisis · 1961–63, XIV');
    expect(nameLabel('', 'frus1961-63v14')).toBe('frus1961-63v14');
    expect(labelTail('1961–63, XIV', 'd45')).toBe('1961–63, XIV · d45');
  });

  it('is carried with the graph, its box and its lines’ end moved as its first document moves', () => {
    const from = { camera: { centre: [0, 0] as [number, number], halfExtent: 1_000 }, size: { width: 800, height: 600 } };
    const to = { camera: { centre: [100, 0] as [number, number], halfExtent: 1_000 }, size: { width: 800, height: 600 } };
    const moved = carriedLabel(label, from, to);
    // A hundred grid units to the right of the camera is thirty pixels at 600 pixels for 2,000 units.
    expect(moved.anchors.map(([x, y]) => [Math.round(x), Math.round(y)])).toEqual([
      [70, 100],
      [74, 98],
    ]);
    expect(moved.frame.x).toBeCloseTo(86, 9);
    expect(moved.frame.y).toBeCloseTo(87, 9);
    expect(moved.leaderEnd?.[0]).toBeCloseTo(86, 9);
    expect(moved.ranks).toEqual([1, 4]);
    expect(carriedLabel({ ...label, leaderEnd: undefined }, from, to).leaderEnd).toBeUndefined();
  });
});

describe('a figure’s line', () => {
  /** A context whose text is six pixels a character. */
  const context = { measureText: (text: string) => ({ width: text.length * 6 }) as TextMetrics };

  it('stays whole where it fits, and is cut at its end with an ellipsis where it does not', () => {
    expect(cutToFit(context, 'Berlin Crisis', 78)).toBe('Berlin Crisis');
    expect(cutToFit(context, 'Berlin Crisis', 60)).toBe('Berlin Cr…');
    // A cut at a space leaves no space before the ellipsis.
    expect(cutToFit(context, 'Berlin Crisis', 48)).toBe('Berlin…');
    expect(cutToFit(context, 'Berlin Crisis', 5)).toBe('');
  });
});
