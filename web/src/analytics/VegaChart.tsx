// A chart drawn by Vega-Lite (PLAN's S24f), loaded with the analytics pages rather than with the app, and the
// figure it exports, PNG or SVG, drawn in the browser. The app's policy runs no script it did not load and applies
// no style a page writes inline, so Vega runs as its expression interpreter (`ast`), adds no style sheet of its own
// and no actions menu, and shows a mark's values through its own title, the browser's tooltip.
import { useEffect, useEffectEvent, useRef } from 'react';
import embed, { type EmbedOptions, type Result, type VisualizationSpec } from 'vega-embed';
import type { AnalyticsPlate } from '../api/analytics';
import { type ChartSpec, inColumn } from './analyticsRules';
import { figureFile, pngText, withPngText, withSvgMetadata } from './figureFile';

const options: EmbedOptions = {
  mode: 'vega-lite',
  renderer: 'svg',
  ast: true,
  actions: false,
  defaultStyle: false,
  tooltip: false,
};

/** A datum of the mark the reader chose, as its specification wrote it. */
export type ChartDatum = Record<string, unknown>;

export function VegaChart({
  spec,
  label,
  onChoose,
}: {
  spec: ChartSpec;
  /** What the chart is, for a screen reader, which reads its numbers in the table beside it. */
  label: string;
  /** A mark chosen with the pointer: a bar's datum, as the app's chart opens what a bar stands for. */
  onChoose?: (datum: ChartDatum) => void;
}) {
  const frame = useRef<HTMLDivElement>(null);
  const choose = useEffectEvent((datum: ChartDatum) => onChoose?.(datum));
  useEffect(() => {
    const element = frame.current;
    if (!element) return;
    let result: Result | undefined;
    let ended = false;
    // A chart as wide as its column is laid out again as the column's width changes, its key and its names told of it (S36c).
    // Vega follows the column too, but its width is the plot's own once the names beside it have taken their room, and to be
    // given the width it holds already changes nothing: so it is given another first, or a column that came to be just as
    // wide as the last one's plot would be drawn past its edge. A chart of a fixed width, as the heat matrix, keeps it.
    let width = element.clientWidth;
    const fit = () => {
      if (!result || spec.width !== 'container' || element.clientWidth === width || element.clientWidth === 0) return;
      width = element.clientWidth;
      void result.view.signal('columnWidth', width).width(width + 1).width(width).runAsync();
    };
    // In a frame of its own: a chart laid out again while the browser is telling of sizes changes the one it tells of, which it
    // then calls an error of the page's ("ResizeObserver loop completed…").
    let waiting = 0;
    const column =
      typeof ResizeObserver === 'undefined'
        ? undefined
        : new ResizeObserver(() => {
            cancelAnimationFrame(waiting);
            waiting = requestAnimationFrame(fit);
          });
    column?.observe(element);
    embed(element, inColumn(spec, width) as VisualizationSpec, options)
      .then((made) => {
        if (ended) {
          made.finalize();
          return;
        }
        result = made;
        fit();
        made.view.addEventListener('click', (_event, item) => {
          const datum = (item as { datum?: ChartDatum } | null | undefined)?.datum;
          if (datum) choose(datum);
        });
      })
      .catch(() => {
        // A chart that cannot be drawn leaves its table beside it, which holds every number.
      });
    return () => {
      ended = true;
      cancelAnimationFrame(waiting);
      column?.disconnect();
      result?.finalize();
    };
  }, [spec]);
  // An image to a screen reader, named by the page: Vega's marks inside it are its presentation alone. Vega writes a
  // role and a label of its own onto the element it draws into, so that element is inside the one the page names.
  return (
    <div className="analytics-chart" role="img" aria-label={label}>
      <div ref={frame} className="analytics-canvas" />
    </div>
  );
}

/**
 * A figure drawn apart from the page, at its own width, as a PNG twice its size or as SVG text, its file carrying the
 * plate's title, the whole method and the app that wrote it (decision 633, `AnalyticsFigureMetadata`).
 */
export async function renderFigure(spec: ChartSpec, format: 'png' | 'svg', plate: AnalyticsPlate): Promise<Blob> {
  const holder = document.createElement('div');
  const made = await embed(holder, spec as VisualizationSpec, options);
  const file = figureFile(plate);
  try {
    if (format === 'svg') return new Blob([withSvgMetadata(await made.view.toSVG(), file)], { type: 'image/svg+xml' });
    const canvas = await made.view.toCanvas(2);
    const png = await new Promise<Blob>((resolve, reject) =>
      canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error('The figure could not be rendered.'))), 'image/png'),
    );
    return new Blob([withPngText(new Uint8Array(await png.arrayBuffer()), pngText(file))], { type: 'image/png' });
  } finally {
    made.finalize();
  }
}
