// What an exported figure's own file says of it, as the app's `AnalyticsFigureMetadata` writes it (decision 633,
// FRUS-Explorer#2201): the figure's title, its whole method, which the short plate points to, and the app that wrote
// it, so the method travels with the image as far as the image is passed on whole. A PNG keeps the three in its text
// chunks, as the app's does, each an international text chunk, since the method's quotation marks and dashes are not
// Latin-1. An SVG, which the web writes where the app writes a PDF, keeps them as the PDF's Title, Subject and Creator
// are kept in XMP: its title, its description, and its metadata's creator tool.
import type { AnalyticsPlate } from '../api/analytics';

/** The three fields a figure's file carries. */
export interface FigureFile {
  /** The figure's title, as its plate's title line prints it (`figureTitle`). */
  title: string;
  /** The figure's whole method, the CSV's preamble without its `#` marks (`methodText(for:)`). */
  method: string;
  /** The app and the version that wrote the file (`appCredit(for:)`). */
  software: string;
}

/** The fields of a figure exported with `plate`: its title line, and the method and the app the server sends. */
export function figureFile(plate: AnalyticsPlate): FigureFile {
  return {
    title: plate.lines.find((line) => line.role === 'title')?.text ?? '',
    method: plate.method,
    software: plate.software,
  };
}

/** The PNG's text chunks, keyword and text, as the app's `pngProperties` names them. */
export function pngText(file: FigureFile): [string, string][] {
  return [
    ['Title', file.title],
    ['Description', file.method],
    ['Software', file.software],
  ];
}

const signature = [137, 80, 78, 71, 13, 10, 26, 10];

/** A PNG's bytes with `entries` as international text chunks after its header chunk, or a throw where it is none. */
export function withPngText(png: Uint8Array, entries: [string, string][]): Uint8Array<ArrayBuffer> {
  if (png.length < 33 || !signature.every((byte, index) => png[index] === byte)) {
    throw new Error('The figure could not be rendered.');
  }
  // The signature, then the header chunk: its length and type, its data and its CRC.
  const headerEnd = 8 + 8 + new DataView(png.buffer, png.byteOffset, png.byteLength).getUint32(8) + 4;
  const chunks = entries.map(([keyword, text]) => textChunk(keyword, text));
  const out = new Uint8Array(png.length + chunks.reduce((sum, chunk) => sum + chunk.length, 0));
  out.set(png.subarray(0, headerEnd), 0);
  let at = headerEnd;
  for (const chunk of chunks) {
    out.set(chunk, at);
    at += chunk.length;
  }
  out.set(png.subarray(headerEnd), at);
  return out;
}

/**
 * One `iTXt` chunk: the keyword and its null, the compression flag and method, both nought, an empty language tag and
 * translated keyword, each with its null, and the text in UTF-8.
 */
function textChunk(keyword: string, text: string): Uint8Array {
  const encoder = new TextEncoder();
  const key = encoder.encode(keyword);
  const body = encoder.encode(text);
  const length = key.length + 5 + body.length;
  const chunk = new Uint8Array(12 + length);
  const view = new DataView(chunk.buffer);
  view.setUint32(0, length);
  chunk.set(encoder.encode('iTXt'), 4);
  chunk.set(key, 8);
  chunk.set(body, 8 + key.length + 5);
  view.setUint32(8 + length, crc32(chunk.subarray(4, 8 + length)));
  return chunk;
}

const crcTable = Array.from({ length: 256 }, (_, n) => {
  let c = n;
  for (let k = 0; k < 8; k += 1) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});

/** The CRC a PNG chunk ends with, over its type and data (ISO 3309). */
export function crc32(bytes: Uint8Array): number {
  let crc = 0xffffffff;
  for (const byte of bytes) crc = (crcTable[(crc ^ byte) & 0xff] ?? 0) ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

/** An SVG's text with the figure's title, description and creator tool as the first children of its root. */
export function withSvgMetadata(svg: string, file: FigureFile): string {
  const open = svg.indexOf('<svg');
  const end = open < 0 ? -1 : svg.indexOf('>', open);
  if (end < 0) throw new Error('The figure could not be rendered.');
  const metadata =
    `<title>${escaped(file.title)}</title><desc>${escaped(file.method)}</desc>` +
    '<metadata><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:xmp="http://ns.adobe.com/xap/1.0/">' +
    `<rdf:Description rdf:about="" xmp:CreatorTool="${escaped(file.software)}"/></rdf:RDF></metadata>`;
  return svg.slice(0, end + 1) + metadata + svg.slice(end + 1);
}

function escaped(text: string): string {
  return text.replace(/[&<>"]/g, (character) => `&#${character.charCodeAt(0)};`);
}
