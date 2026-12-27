// Which labels a volume's graph draws, and where (PLAN's S42d), by the kit's rule: the centre's always, under its disc, and
// each later one, in order, under its own or over it, on the canvas, and only clear of every label and every other disc.
import { describe, expect, it } from 'vitest';
import { clearance, type LabelRequest, placeLabels, spacing } from './labelPlacement';

const label = (id: string, x: number, y: number, width = 60): LabelRequest<string> => ({ id, center: { x, y }, radius: 18, size: { width, height: 10 } });

describe('a label', () => {
  it('goes under its disc, centred on it', () => {
    expect([...placeLabels([label('centre', 200, 200), label('a', 400, 200)], 600)]).toEqual([
      ['centre', { x: 170, y: 200 + 18 + spacing, width: 60, height: 10 }],
      ['a', { x: 370, y: 200 + 18 + spacing, width: 60, height: 10 }],
    ]);
  });

  it('goes over its disc where another’s label or disc is in the way under it, and isn’t drawn where both are', () => {
    // b's own disc is where a's label would go below, and c's where it would go above.
    const below = label('b', 100, 145);
    const above = label('c', 100, 55);
    const a = label('a', 100, 100);
    const centre = label('centre', 400, 300);
    expect(placeLabels([centre, a, below], 600).get('a')).toEqual({ x: 70, y: 100 - 18 - spacing - 10, width: 60, height: 10 });
    expect(placeLabels([centre, a, above], 600).get('a')).toEqual({ x: 70, y: 100 + 18 + spacing, width: 60, height: 10 });
    expect(placeLabels([centre, a, below, above], 600).has('a')).toBe(false);
  });

  it('gives way to the labels before it in the order given, and is drawn again where there is room for both', () => {
    // Side by side, with labels wider than the discs: the second goes over its disc, and a third has no place left.
    const row = [label('centre', 400, 300), label('a', 100, 100, 70), label('b', 145, 100, 70), label('c', 190, 100, 70)];
    const placed = placeLabels(row, 600);
    expect(placed.get('a')!.y).toBeGreaterThan(100);
    expect(placed.get('b')!.y).toBeLessThan(100);
    expect(placed.get('c')!.y).toBeGreaterThan(100);
    // Closer, the third is in the way of both of its neighbours' labels.
    const crowded = placeLabels([row[0]!, label('a', 100, 100, 120), label('b', 140, 100, 120), label('c', 180, 100, 120)], 600);
    expect([...crowded.keys()]).toEqual(['centre', 'a', 'b']);
  });

  it('is the centre’s always, under its disc, whatever it lies over', () => {
    const placed = placeLabels([label('centre', 100, 100), label('a', 100, 130)], 600);
    expect(placed.get('centre')).toEqual({ x: 70, y: 100 + 18 + spacing, width: 60, height: 10 });
  });

  it('is moved sideways to stay on the canvas, its left edge first where it is wider', () => {
    const placed = placeLabels([label('centre', 300, 300), label('left', 20, 100, 90), label('right', 590, 100, 90)], 600);
    expect(placed.get('left')!.x).toBe(0);
    expect(placed.get('right')!.x).toBe(510);
    expect(placeLabels([label('centre', 50, 50, 300)], 100).get('centre')!.x).toBe(0);
  });

  it('keeps its distance from another label, by a hair and no less', () => {
    const at = (gap: number) => placeLabels([label('centre', 100, 100), label('a', 160 + gap, 100)], 600).get('a')!.y;
    expect(at(clearance)).toBe(100 + 18 + spacing);
    expect(at(clearance - 0.5)).toBe(100 - 18 - spacing - 10);
  });
});
