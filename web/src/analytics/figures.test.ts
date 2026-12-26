// A figure is a file the page makes itself, which the way to another space waits for as it does for one the server makes
// (PLAN's S39a, shell/leaving.ts): every analytics page's asks for the figure's words and draws it as something under way.
import { describe, expect, it } from 'vitest';

const pages = import.meta.glob<string>('./*Screen.tsx', { query: '?raw', import: 'default', eager: true });

describe('the figures the analytics pages draw', () => {
  it('are waited for, from when they are asked for until they are drawn', () => {
    let figures = 0;
    for (const [name, source] of Object.entries(pages)) {
      const drawings = source.match(/\S+ render\w*Figure\(/g) ?? [];
      const asked = source.match(/\S+ Promise\.all\(\[\s*import\(/g) ?? [];
      expect(drawings, name).toEqual(drawings.map(() => expect.stringMatching(/^=> /)));
      expect(source.match(/waitedFor\(\(\) => render\w*Figure\(/g) ?? [], name).toHaveLength(drawings.length);
      expect(source.match(/waitedFor\(\(\) => Promise\.all\(\[\s*import\(/g) ?? [], name).toHaveLength(asked.length);
      expect(asked, name).toHaveLength(drawings.length);
      figures += drawings.length;
    }
    expect(figures).toBe(9);
  });
});
