// The figure's file metadata (decision 633): the PNG's text chunks and the SVG's title, description and creator tool.
import { describe, expect, it } from 'vitest';
import type { AnalyticsPlate } from '../api/analytics';
import { crc32, figureFile, pngText, withPngText, withSvgMetadata } from './figureFile';

const plate: AnalyticsPlate = {
  fileName: 'FRUS-Analytics-Semantic-map-2026-12-13',
  lines: [
    { role: 'title', text: 'Semantic map' },
    { role: 'facts', text: 'All indexed volumes · Colored by semantic-map region · FRUS Explorer for Teams 0.1 · Dec 13, 2026' },
    { role: 'dataPointer', text: 'The full method is in the CSV export and the exported image’s metadata.' },
  ],
  method: 'FRUS Explorer — analytics export\n\nFigure: Semantic map\nScope: “Berlin” & <others>',
  software: 'FRUS Explorer for Teams 0.1',
};

function chunk(type: string, data: Uint8Array): Uint8Array {
  const out = new Uint8Array(12 + data.length);
  const view = new DataView(out.buffer);
  view.setUint32(0, data.length);
  out.set(new TextEncoder().encode(type), 4);
  out.set(data, 8);
  view.setUint32(8 + data.length, crc32(out.subarray(4, 8 + data.length)));
  return out;
}

/** The smallest PNG's frame: its signature, a header chunk and an end chunk. */
function smallPng(): Uint8Array {
  const parts = [new Uint8Array([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', new Uint8Array(13)), chunk('IEND', new Uint8Array())];
  const out = new Uint8Array(parts.reduce((sum, part) => sum + part.length, 0));
  let at = 0;
  for (const part of parts) {
    out.set(part, at);
    at += part.length;
  }
  return out;
}

/** Each chunk's type and data, its CRC checked. */
function chunks(png: Uint8Array): { type: string; data: Uint8Array }[] {
  const view = new DataView(png.buffer, png.byteOffset, png.byteLength);
  const found: { type: string; data: Uint8Array }[] = [];
  for (let at = 8; at < png.length; ) {
    const length = view.getUint32(at);
    const type = new TextDecoder().decode(png.subarray(at + 4, at + 8));
    expect(view.getUint32(at + 8 + length), type).toBe(crc32(png.subarray(at + 4, at + 8 + length)));
    found.push({ type, data: png.subarray(at + 8, at + 8 + length) });
    at += 12 + length;
  }
  return found;
}

describe('the figure’s file', () => {
  it('takes its title from the plate’s title line and its method and app from the server', () => {
    expect(figureFile(plate)).toEqual({ title: 'Semantic map', method: plate.method, software: plate.software });
    expect(pngText(figureFile(plate)).map(([keyword]) => keyword)).toEqual(['Title', 'Description', 'Software']);
  });

  it('computes the CRC a PNG chunk ends with', () => {
    expect(crc32(new TextEncoder().encode('123456789'))).toBe(0xcbf43926);
    expect(crc32(new TextEncoder().encode('IEND'))).toBe(0xae426082);
  });

  it('writes each field as an international text chunk after the header, in UTF-8', () => {
    const written = chunks(withPngText(smallPng(), pngText(figureFile(plate))));
    expect(written.map((each) => each.type)).toEqual(['IHDR', 'iTXt', 'iTXt', 'iTXt', 'IEND']);
    const text = written.filter((each) => each.type === 'iTXt').map(({ data }) => {
      const keyEnd = data.indexOf(0);
      // The keyword's null, the compression flag and method, and the empty language tag's and translated keyword's nulls.
      expect([...data.subarray(keyEnd, keyEnd + 5)]).toEqual([0, 0, 0, 0, 0]);
      return [new TextDecoder().decode(data.subarray(0, keyEnd)), new TextDecoder().decode(data.subarray(keyEnd + 5))];
    });
    expect(text).toEqual(pngText(figureFile(plate)));
  });

  it('refuses bytes that are not a PNG', () => {
    expect(() => withPngText(new Uint8Array(40), [])).toThrow();
  });

  it('puts the title, the method and the app first in an SVG’s root, escaped', () => {
    const svg = withSvgMetadata('<svg xmlns="http://www.w3.org/2000/svg" width="10"><g/></svg>', figureFile(plate));
    const root = new DOMParser().parseFromString(svg, 'image/svg+xml').documentElement;
    expect(root.querySelector('parsererror')).toBeNull();
    expect([...root.children].map((child) => child.localName)).toEqual(['title', 'desc', 'metadata', 'g']);
    expect(root.children[0]?.textContent).toBe('Semantic map');
    expect(root.children[1]?.textContent).toBe(plate.method);
    expect(root.children[2]?.innerHTML).toContain('xmp:CreatorTool="FRUS Explorer for Teams 0.1"');
  });
});
