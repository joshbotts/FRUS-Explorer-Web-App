// How a note's text colour is drawn on the dark theme (PLAN's S15d), the editor's mark and a viewer's reading of a note alike:
// its own where it can be read there, and lighter where it can't, the web's own.

/** The page under the note's text in the dark theme, app.css's `--bg` there. */
const darkPage = [0x1c, 0x1c, 0x1e];

/** WCAG's relative luminance of an sRGB colour, its channels 0 to 255. */
function luminance(channels: readonly number[]): number {
  const [r = 0, g = 0, b = 0] = channels.map((channel) => {
    const value = channel / 255;
    return value <= 0.04045 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4;
  });
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

/**
 * The colour a note's text is drawn in on the dark theme: its own when it is at 4.5:1 or more on the
 * dark page (WCAG 1.4.3), else mixed with white just enough to be, the web's own. The Mac draws a
 * stored colour as it is in either appearance, so one picked on a light page can be unreadable on a
 * dark one; the note keeps its own colour either way.
 */
export function darkThemeColor(hex: string): string {
  const channels = [0, 2, 4].map((at) => Number.parseInt(hex.slice(at, at + 2), 16));
  const page = luminance(darkPage);
  let mixed = channels;
  for (let white = 0; white <= 100; white++) {
    mixed = channels.map((channel) => Math.round(channel + ((255 - channel) * white) / 100));
    if ((luminance(mixed) + 0.05) / (page + 0.05) >= 4.5) break;
  }
  return `#${mixed.map((channel) => channel.toString(16).padStart(2, '0')).join('')}`.toUpperCase();
}
