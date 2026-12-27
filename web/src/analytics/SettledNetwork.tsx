// A network settled around the one at its centre, drawn by Cytoscape.js: the canvas the co-mention network (PLAN's S24g,
// NetworkCanvas.tsx) and a volume's connections (S42d, ../graph/VolumeCanvas.tsx) share, as the app's two views share their
// rules. Each node is drawn where the app's spring layout settles it (`settledLayout`), the one shown larger and ringed. The
// canvas is hidden from screen readers, as the app's is: the list box the page lays over it (NetworkList.tsx) is the
// keyboard's way through it, and the table beside it its numbers. A click on a partner is the page's to act on; a drag pans
// and the wheel zooms, between a quarter and four times, as the app's pinch does, and so do the page's buttons (`viewRef`).
import cytoscape, { type Core, type ElementDefinition, type StylesheetJson } from 'cytoscape';
import { type RefObject, useEffect, useRef, useState } from 'react';
import { type MoveView, moveView } from './networkView';
import type { NetworkPoint } from './personReferenceRules';

export interface CanvasSize {
  width: number;
  height: number;
}

/** A network as the canvas draws it, by the rules of the graph it is of. Another one is drawn afresh. */
export interface DrawnNetwork<Id> {
  /** Drawn in this order, the last on top; the one at the centre has the class `focus`, and each other `partner`. */
  nodes: readonly { id: Id; label: string; classes: string }[];
  edges: readonly { a: Id; b: Id; width: number; opacity: number; classes: string }[];
  /** Where each node is, on a canvas of a size. */
  places: (size: CanvasSize, reducedMotion: boolean) => Map<Id, NetworkPoint>;
  /** A node's radius, while `shown` is the one the page shows. */
  radius: (id: Id, shown?: Id) => number;
  /** The labels drawn, and where each goes: over its disc or under it, and how far to the side. Every one is drawn under its
   *  disc where a network has no rule. */
  labels?: (places: ReadonlyMap<Id, NetworkPoint>, size: CanvasSize, shown?: Id, active?: Id) => Map<Id, { above: boolean; aside: number }>;
}

/** What a page gives its canvas. */
export interface CanvasProps<Id> {
  /** The partner the dock shows, and the one the keyboard is on. */
  shown?: Id;
  active?: Id;
  /** Changed to put the view back where it was laid out. */
  resetToken: number;
  /** Where the canvas leaves what moves its view, for the page's buttons. */
  viewRef: RefObject<MoveView | null>;
  reducedMotion: boolean;
  onPartner: (id: Id) => void;
  /** The partner the pointer has come over, or none as it leaves one. What is shown then is the page's to say. */
  onHover?: (id: Id | undefined) => void;
  /** A click on the canvas where no partner is. */
  onEmpty?: () => void;
}

/** The theme's colours, read from the page's tokens as each theme sets them. */
function tokens() {
  const css = getComputedStyle(document.documentElement);
  const read = (name: string, fallback: string) => css.getPropertyValue(name).trim() || fallback;
  return {
    accent: read('--accent', '#0a58b8'),
    teal: read('--tone-teal', '#0a6563'),
    blue: read('--tone-blue', '#0a58b8'),
    orange: read('--tone-orange', '#8a4b00'),
    secondary: read('--tone-secondary', '#555559'),
    text: read('--text', '#1d1d1f'),
    textSecondary: read('--text-secondary', '#555559'),
    bg: read('--bg', '#ffffff'),
    focus: read('--focus', '#0a58b8'),
  };
}

export type CanvasTheme = ReturnType<typeof tokens>;

/** The font the labels are drawn in, which a network that places its own measures them in. */
export const labelFont = 'Helvetica Neue, Helvetica, sans-serif';

/** The style both networks share, then the network's own. */
function stylesheet(own: (theme: CanvasTheme) => StylesheetJson): StylesheetJson {
  const t = tokens();
  return [
    {
      selector: 'node',
      style: {
        width: 'data(size)',
        height: 'data(size)',
        'background-opacity': 0.6,
        label: 'data(text)',
        'text-valign': 'bottom',
        'text-halign': 'center',
        'text-margin-y': 2,
        'font-family': labelFont,
        'font-size': 8,
        color: t.textSecondary,
        'text-background-color': t.bg,
        'text-background-opacity': 0.85,
        'text-background-padding': '1px',
        'border-width': 0,
      },
    },
    { selector: 'node.focus', style: { 'background-color': t.accent, 'background-opacity': 1, 'font-size': 9, 'font-weight': 'bold', color: t.text, 'border-width': 2, 'border-color': t.bg } },
    { selector: 'node.shown', style: { 'background-opacity': 1, 'border-width': 1.5, 'border-color': t.bg } },
    { selector: 'node.active', style: { 'outline-width': 3, 'outline-color': t.focus, 'outline-offset': 2, 'outline-opacity': 1 } },
    {
      selector: 'edge',
      style: { width: 'data(width)', 'line-color': t.secondary, 'line-opacity': (edge) => Number(edge.data('opacity')), 'curve-style': 'straight' },
    },
    ...own(t),
  ] as StylesheetJson;
}

/** The id of the stylesheet Cytoscape would otherwise add to the page. */
const cytoscapeStylesheetId = '__________cytoscape_stylesheet';

export function SettledNetwork<Id extends string | number>({
  network,
  style,
  shown,
  active,
  resetToken,
  viewRef,
  reducedMotion,
  onPartner,
  onHover,
  onEmpty,
}: CanvasProps<Id> & {
  network: DrawnNetwork<Id>;
  /** The network's own style, one function for the canvas's life. */
  style: (theme: CanvasTheme) => StylesheetJson;
}) {
  const container = useRef<HTMLDivElement>(null);
  const cy = useRef<Core | null>(null);
  const handlers = useRef({ onPartner, onHover, onEmpty });
  const placed = useRef<Map<Id, NetworkPoint>>(new Map());
  const [size, setSize] = useState<CanvasSize | undefined>(undefined);
  useEffect(() => {
    handlers.current = { onPartner, onHover, onEmpty };
  }, [onPartner, onHover, onEmpty]);

  // One instance for the page's life, restyled when the theme changes.
  useEffect(() => {
    if (!container.current) return;
    // Cytoscape prepends a <style> giving its container `position: relative` unless an element with this id is in the
    // page; the server's policy refuses an inline style, and app.css positions the container already.
    if (!document.getElementById(cytoscapeStylesheetId)) {
      const marker = document.createElement('meta');
      marker.id = cytoscapeStylesheetId;
      document.head.append(marker);
    }
    const instance = cytoscape({
      container: container.current,
      style: stylesheet(style),
      layout: { name: 'preset' },
      minZoom: 0.25,
      maxZoom: 4,
      autoungrabify: true,
      autounselectify: true,
      boxSelectionEnabled: false,
    });
    instance.on('tap', (event) => {
      if (event.target !== instance && event.target.is('.partner')) handlers.current.onPartner(event.target.data('key') as Id);
      else handlers.current.onEmpty?.();
    });
    instance.on('mouseover', 'node.partner', (event) => handlers.current.onHover?.(event.target.data('key') as Id));
    // As it leaves a disc, a line or, too fast for the disc to have been told, the canvas.
    instance.on('mouseout', () => handlers.current.onHover?.(undefined));
    cy.current = instance;
    viewRef.current = (move) => moveView(instance, move);
    const theme = new MutationObserver(() => instance.style(stylesheet(style)));
    theme.observe(document.documentElement, { attributes: true, attributeFilter: ['data-theme'] });
    // The canvas's size, which the layout is computed for, as the app's `onCanvasSizeChanged` reruns it.
    const observer = new ResizeObserver(([entry]) => {
      if (!entry) return;
      const { width, height } = entry.contentRect;
      if (width > 0 && height > 0) setSize((last) => (last && last.width === width && last.height === height ? last : { width, height }));
    });
    observer.observe(container.current);
    return () => {
      observer.disconnect();
      theme.disconnect();
      instance.destroy();
      cy.current = null;
      viewRef.current = null;
    };
  }, [style, viewRef]);

  // The network drawn afresh at its settled places whenever it or the canvas's size changes.
  useEffect(() => {
    const instance = cy.current;
    if (!instance || !size) return;
    const places = network.places(size, reducedMotion);
    placed.current = places;
    const elements: ElementDefinition[] = [];
    for (const node of network.nodes) {
      const place = places.get(node.id);
      if (!place) continue;
      elements.push({
        group: 'nodes',
        data: { id: `n${node.id}`, key: node.id, text: node.label, size: 2 * network.radius(node.id) },
        position: { x: place.x, y: place.y },
        classes: node.classes,
      });
    }
    for (const edge of network.edges) {
      if (!places.has(edge.a) || !places.has(edge.b)) continue;
      elements.push({
        group: 'edges',
        data: { id: `e${edge.a}-${edge.b}`, source: `n${edge.a}`, target: `n${edge.b}`, width: edge.width, opacity: edge.opacity },
        classes: edge.classes,
        selectable: false,
      });
    }
    instance.batch(() => {
      instance.elements().remove();
      instance.add(elements);
    });
    instance.resize();
    instance.viewport({ zoom: 1, pan: { x: 0, y: 0 } });
  }, [network, size, reducedMotion]);

  // The partner shown and the keyboard's, as classes, with the shown disc larger, and the labels where they go with it.
  useEffect(() => {
    const instance = cy.current;
    if (!instance || !size) return;
    const labels = network.labels?.(placed.current, size, shown, active);
    instance.batch(() => {
      instance.nodes().removeClass('shown active');
      for (const node of network.nodes) {
        const drawn = instance.getElementById(`n${node.id}`);
        if (drawn.empty()) continue;
        drawn.data('size', 2 * network.radius(node.id, shown));
        if (!labels) continue;
        const label = labels.get(node.id);
        drawn.data({ text: label ? node.label : '', aside: label?.aside ?? 0 });
        drawn.toggleClass('above', label?.above === true);
      }
      if (shown !== undefined) instance.getElementById(`n${shown}`).addClass('shown');
      if (active !== undefined) instance.getElementById(`n${active}`).addClass('active');
    });
  }, [network, shown, active, size, reducedMotion]);

  useEffect(() => {
    if (resetToken > 0) cy.current?.viewport({ zoom: 1, pan: { x: 0, y: 0 } });
  }, [resetToken]);

  return <div ref={container} className="network-cy" aria-hidden="true" />;
}
