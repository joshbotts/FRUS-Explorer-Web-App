// A chart drawn by Vega with no screen, to read what its axes and its key write and where (PLAN's S36c). jsdom has no
// canvas, so Vega takes a text's width from its length: the places are near those a browser draws, not the same.
import { parse, View } from 'vega';
import { compile, type TopLevelSpec } from 'vega-lite';
import { type ChartSpec, inColumn } from '../analytics/analyticsRules';

export interface AxisText {
  text: string;
  left: number;
  right: number;
  top: number;
  bottom: number;
}

/** One axis: its names, without those Vega leaves out for want of room, and its title. */
export interface DrawnAxis {
  names: AxisText[];
  title: AxisText | undefined;
}

interface Drawn {
  marktype?: string;
  role?: string;
  items?: Drawn[];
  opacity?: number;
  text?: string | string[];
  tooltip?: Record<string, string>;
  x?: number;
  y?: number;
  bounds?: { x1: number; y1: number; x2: number; y2: number };
}

/** What `spec` draws at `width`: the scene's root, which Vega's types leave out. */
async function scene(spec: ChartSpec, width: number): Promise<{ view: View; root: Drawn }> {
  const view = new View(parse(compile(inColumn({ ...spec, width }, width) as unknown as TopLevelSpec).spec), { renderer: 'none' });
  await view.runAsync();
  return { view, root: (view.scenegraph() as unknown as { root: Drawn }).root };
}

/** Where each name of `spec`'s key starts at `width`, from the key's left and its top. */
export async function drawnKey(spec: ChartSpec, width: number): Promise<{ text: string; left: number; top: number }[]> {
  const { view, root } = await scene(spec, width);
  const names: { text: string; left: number; top: number }[] = [];
  const read = (mark: Drawn, left: number, top: number) => {
    for (const item of mark.items ?? []) {
      if (mark.role === 'legend-label') names.push({ text: String(item.text), left: left + (item.x ?? 0), top: top + (item.y ?? 0) });
      else item.items?.forEach((inner) => read(inner, left + (item.x ?? 0), top + (item.y ?? 0)));
    }
  };
  read(root, 0, 0);
  view.finalize();
  return names;
}

/** A bar or a dot: its place across, and what pointing at it says, by each fact's title. */
export interface DrawnMark {
  left: number;
  right: number;
  says: Record<string, string> | undefined;
}

/** What `spec` draws of its data at `width`: each unbroken line as its points, and the bars and the dots. */
export async function drawnShapes(spec: ChartSpec, width: number): Promise<{ lines: { x: number; y: number }[][]; marks: DrawnMark[] }> {
  const { view, root } = await scene(spec, width);
  const lines: { x: number; y: number }[][] = [];
  const marks: DrawnMark[] = [];
  const read = (mark: Drawn) => {
    if (mark.role === 'mark' && mark.marktype === 'line') {
      lines.push((mark.items ?? []).map((item) => ({ x: Math.round(item.x ?? 0), y: Math.round(item.y ?? 0) })));
    } else if (mark.role === 'mark' && (mark.marktype === 'rect' || mark.marktype === 'symbol')) {
      marks.push(...(mark.items ?? []).map((item) => ({ left: Math.round(item.bounds!.x1), right: Math.round(item.bounds!.x2), says: item.tooltip })));
    } else {
      for (const item of mark.items ?? []) item.items?.forEach(read);
    }
  };
  read(root);
  view.finalize();
  return { lines, marks };
}

/** The axes `spec` draws at `width`. */
export async function drawnAxes(spec: ChartSpec, width: number): Promise<DrawnAxis[]> {
  const { view, root } = await scene(spec, width);
  const texts = (axis: Drawn, role: string): AxisText[] =>
    (axis.items ?? [])
      .filter((mark) => mark.role === role)
      .flatMap((mark) => mark.items ?? [])
      .filter((item) => item.opacity !== 0 && item.bounds)
      .map((item) => ({ text: String(item.text), left: item.bounds!.x1, right: item.bounds!.x2, top: item.bounds!.y1, bottom: item.bounds!.y2 }));
  const axes: DrawnAxis[] = [];
  const read = (mark: Drawn) => {
    for (const item of mark.items ?? []) {
      if (mark.role !== 'axis') {
        item.items?.forEach(read);
        continue;
      }
      const names = texts(item, 'axis-label');
      // The grid is an axis of its own, with no words.
      if (names.length > 0) axes.push({ names, title: texts(item, 'axis-title')[0] });
    }
  };
  read(root);
  view.finalize();
  return axes;
}

/** The numbers written beside `spec`'s marks at `width`, each with where it starts, in a drawing as wide as `wide`. */
export async function drawnNumbers(spec: ChartSpec, width: number): Promise<{ numbers: { text: string; left: number }[]; wide: number; plot: number }> {
  const { view } = await scene(spec, width);
  const svg = new DOMParser().parseFromString(await view.toSVG(), 'image/svg+xml').documentElement;
  const left = (element: Element | null): number =>
    element === null || element === svg ? 0 : left(element.parentElement) + Number(/translate\(([-\d.]+)/.exec(element.getAttribute('transform') ?? '')?.[1] ?? 0);
  const numbers = [...svg.querySelectorAll('.mark-text.role-mark text')]
    .map((each) => ({ text: each.textContent, left: left(each) }))
    .filter(({ text }) => /^[\d,]+$/.test(text));
  const drawn = { numbers, wide: Number(svg.getAttribute('width')), plot: view.width() };
  view.finalize();
  return drawn;
}

/** The numbers `spec` writes past its edge at `width`: one beside a bar, or one of the axis's own, past the plot's end. */
export async function cutOff(spec: ChartSpec, width: number): Promise<string[]> {
  const { numbers, wide, plot } = await drawnNumbers(spec, width);
  const names = (await drawnAxes(spec, width)).flatMap((axis) => axis.names);
  // A digit of the 11 pixels' text beside a bar is between six and seven wide.
  return [...numbers.filter(({ text, left }) => left + text.length * 7 > wide), ...names.filter((name) => name.right > plot + 1)].map(({ text }) => text);
}

/** Whether two of an axis's texts are drawn over each other. */
export function overlap(one: AxisText, other: AxisText): boolean {
  return one.left < other.right && other.left < one.right && one.top < other.bottom && other.top < one.bottom;
}
