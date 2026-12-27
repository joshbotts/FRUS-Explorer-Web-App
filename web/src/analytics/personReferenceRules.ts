// Person and Cross-Reference Analytics' rules in the browser (PLAN's S24g): the two pages' addresses, the charts drawn by
// Vega-Lite from the server's series as the app's Swift Charts draw them, and what the app's canvases decide that the
// server's answer leaves to the page, each mirrored from the app's source and held to it by the mirror test: the
// co-mention network's layout (`PersonCoMentionGraphViewModel.runPhysics` and `rerunLayout`), its discs and edges, the
// comparison's colours and shapes in the order its people were added (`color(forRollupId:)`, `symbols`), and the heat
// matrix's shading (`heatColor(for:)`). The series, their words and tables are the kit's, computed on the server. The web's
// own is how an address keeps a person, by their number and their name, so that a link stays with the same people (S42a).
import type { CrossReferenceAnswer } from '../api/crossReferenceAnalytics';
import type { AskedPersonAnswer, NetworkAnswer, PersonAnswer } from '../api/personAnalytics';
import { type ChartSpec, chartPalette, config, decadeBar, keyColumns, nameLimit, numberedAxis, shareAxis } from './analyticsRules';

// ─── The addresses ──────────────────────────────────────────────────────────

/** The scope's fields, as Corpus Analytics' address names them. */
export interface ScopeSearch {
  subseries?: string;
  volume?: string;
  topic?: string;
  subtopic?: string;
  volumes?: string[];
  scopeLabel?: string;
}

/** Person Analytics' address: the mode, the years, the scope, the people compared, the decade switch, the values and the
 *  network's focus. Each person is kept by `keptPerson`. */
export interface PeopleSearch extends ScopeSearch {
  mode?: 'network';
  from?: number;
  to?: number;
  people?: string[];
  decade?: 'on';
  values?: 'percentOfDocuments';
  focus?: string;
  /** The people the network was centred on before, which its Back walks, the last the most recent. */
  trail?: string[];
}

/** A person an address keeps: the number the index had for them, and their name, which an address made before S42a lacks. */
export interface KeptPerson {
  rollupId: number;
  name?: string;
}

/**
 * A person as the address keeps them, `25 Kissinger, Henry A.`. The index numbers everyone again as its volumes and its
 * people change, and the server finds them by both, as it finds a search's person; by a number alone it finds whoever has it.
 */
export function keptPerson({ rollupId, name }: KeptPerson): string {
  return name === undefined ? String(rollupId) : `${rollupId} ${name}`;
}

/** The person `kept` keeps. */
export function personKept(kept: string): KeptPerson {
  const space = kept.indexOf(' ');
  return space < 0 ? { rollupId: Number(kept) } : { rollupId: Number(kept.slice(0, space)), name: kept.slice(space + 1) };
}

/** Whether two are one person, by the number and the name an index has for them. Without a name, one is whoever has the number. */
export function samePerson(one: KeptPerson, other: KeptPerson): boolean {
  return one.rollupId === other.rollupId && (one.name === undefined || other.name === undefined || one.name === other.name);
}

/**
 * The people compared: as the index has them now, where the answer on show is for those `asked`, less anyone it does not
 * hold; and as the address keeps them while it is still the last answer.
 */
export function comparedPeople(asked: string[], answer: Pick<AskedPersonAnswer, 'asked'> & { comparison: Pick<PersonAnswer['comparison'], 'people'> }): KeptPerson[] {
  return asked.join('\n') === answer.asked.join('\n') ? answer.comparison.people : asked.map(personKept);
}

/** Cross-Reference Analytics' address: the years, the scope and the references documents make beside those they receive. */
export interface CrossReferenceSearch extends ScopeSearch {
  from?: number;
  to?: number;
  outDegree?: 'on';
}

function text(value: unknown): string | undefined {
  const single = Array.isArray(value) ? value[0] : value;
  return typeof single === 'string' && single !== '' ? single : typeof single === 'number' ? String(single) : undefined;
}

function year(value: unknown): number | undefined {
  const raw = text(value);
  return raw !== undefined && /^\d{4}$/.test(raw) ? Number(raw) : undefined;
}

function list(value: unknown): string[] {
  return (Array.isArray(value) ? value : value === undefined ? [] : [value])
    .map((each) => (typeof each === 'number' ? String(each) : each))
    .filter((each): each is string => typeof each === 'string' && each !== '');
}

/** The people of an address's field, each their number, with their name after it where the address has one. */
function people(value: unknown): string[] {
  return list(value).flatMap((raw) => {
    const [, number, name] = /^(\d{1,15})(?:\s+(\S.{0,199}))?$/.exec(raw.trim()) ?? [];
    return number === undefined ? [] : [keptPerson({ rollupId: Number(number), name })];
  });
}

function scopeSearch(raw: Record<string, unknown>): ScopeSearch {
  const volumes = list(raw.volumes);
  return {
    subseries: text(raw.subseries),
    volume: text(raw.volume),
    topic: text(raw.topic),
    subtopic: text(raw.subtopic),
    volumes: volumes.length > 0 ? volumes : undefined,
    scopeLabel: text(raw.scopeLabel),
  };
}

/** The address's fields, each checked; what does not fit is dropped, and the comparison keeps its first five, once each. */
export function validatePeopleSearch(raw: Record<string, unknown>): PeopleSearch {
  const compared = [...new Set(people(raw.people))].slice(0, maxComparisonPeople);
  const trail = people(raw.trail).slice(-50);
  return {
    ...scopeSearch(raw),
    mode: text(raw.mode) === 'network' ? 'network' : undefined,
    from: year(raw.from),
    to: year(raw.to),
    people: compared.length > 0 ? compared : undefined,
    decade: text(raw.decade) === 'on' ? 'on' : undefined,
    values: text(raw.values) === 'percentOfDocuments' ? 'percentOfDocuments' : undefined,
    focus: people(raw.focus)[0],
    trail: trail.length > 0 ? trail : undefined,
  };
}

export function validateCrossReferenceSearch(raw: Record<string, unknown>): CrossReferenceSearch {
  return {
    ...scopeSearch(raw),
    from: year(raw.from),
    to: year(raw.to),
    outDegree: text(raw.outDegree) === 'on' ? 'on' : undefined,
  };
}

/** The comparison's cap, the app's `maxComparisonPeople`. */
export const maxComparisonPeople = 5;
/** The search results the add field and the focus search show (`searchResults.prefix(6)`). */
export const shownMatches = 6;

/** A person's colour, by their place in the comparison (`color(forRollupId:)`, `ChartSeriesPalette.color(at:)`). */
export function personColor(people: { rollupId: number }[], rollupId: number): string {
  const index = Math.max(0, people.findIndex((person) => person.rollupId === rollupId));
  return chartPalette[index % chartPalette.length] ?? '#007AFF';
}

/** The mark of each person's line, in the order they were added, one for each of the comparison's five (`symbols`): Vega has
 *  no pentagon, whose outline is here. */
export const personShapes = ['circle', 'square', 'triangle-up', 'diamond', 'M0,-1L0.951,-0.309L0.588,0.809L-0.588,0.809L-0.951,-0.309Z'];

// ─── The charts ─────────────────────────────────────────────────────────────

const schema = 'https://vega.github.io/schema/vega-lite/v6.json';

function ink(dark: boolean) {
  return dark ? '#64a8ff' : '#007AFF';
}

function faint(dark: boolean) {
  return dark ? '#bbbbbb' : '#6e6e73';
}

/** A ranking as horizontal bars, the first at the top, each labelled with its count (`rankingChartBody`, `CrossReferenceRankingChart`). */
function rankingBars(
  rows: { key: string; label: string; count: number; index: number; dimmed?: boolean }[],
  titles: { y: string; x: string },
  description: string,
  dark: boolean,
  clickable: boolean,
): ChartSpec {
  return {
    $schema: schema,
    description,
    width: 'container',
    height: Math.max(240, rows.length * 30 + 40),
    autosize: { type: 'fit-x', contains: 'padding' },
    config: config(dark),
    data: { values: rows },
    encoding: {
      y: { field: 'label', type: 'nominal', sort: null, title: titles.y, axis: { labelLimit: nameLimit(260), maxExtent: 300 } },
      x: { field: 'count', type: 'quantitative', title: titles.x, ...numberedAxis(rows.map((row) => row.count)) },
    },
    layer: [
      {
        mark: { type: 'bar', color: ink(dark), cursor: clickable ? 'pointer' : 'default', tooltip: true },
        // A bar of someone not compared dims while anyone is, as the app's do.
        encoding: { opacity: { condition: { test: 'datum.dimmed', value: 0.5 }, value: 1 } },
      },
      { mark: { type: 'text', align: 'left', dx: 4, color: faint(dark) }, encoding: { text: { field: 'count', type: 'quantitative', format: ',d' } } },
    ],
  };
}

/** Most-Mentioned People: the dated documents that name each person, keyed by the chart's own label for them, the bars of
 *  people not compared dimmed while anyone is (`rankingChartBody(showsSelection:)`; a figure passes none). */
export function personRankingSpec(
  answer: PersonAnswer,
  labels: { person: string; documents: string; description: string },
  dark: boolean,
  compared: KeptPerson[] = [],
): ChartSpec {
  return rankingBars(
    answer.ranking.rows.map((row, index) => ({
      key: String(row.rollupId),
      label: row.axisLabel,
      count: row.documents,
      index,
      dimmed: compared.length > 0 && !compared.some((person) => samePerson(person, row)),
    })),
    { y: labels.person, x: labels.documents },
    labels.description,
    dark,
    true,
  );
}

/** Mention Trajectories: for each person compared, coloured in the order they were added, a line and a mark for each year,
 *  or decade, with documents that name them (`trajectoryChart`). The line stands at zero where a document could have named
 *  the person and none does, and breaks where the editors tagged no one: a stretch is drawn apart from the next. A share's
 *  axis writes its numbers in full, under 1% to two or three figures (`axisShare`). */
export function trajectorySpec(answer: PersonAnswer, labels: { person: string; description: string }, dark: boolean): ChartSpec {
  const comparison = answer.comparison;
  const people = comparison.people;
  const percent = comparison.isNormalized;
  const plotted = <Point extends { value: number }>(point: Point) => ({ ...point, plotted: percent ? point.value * 100 : point.value });
  const names = people.map((person) => person.name);
  // Under the plot, as the app's is, which beside it would leave a narrow column little of one.
  const legend = { orient: 'bottom', direction: 'horizontal', columns: keyColumns(names, 3) };
  return {
    $schema: schema,
    description: labels.description,
    width: 'container',
    height: 300,
    autosize: { type: 'fit-x', contains: 'padding' },
    config: config(dark),
    encoding: {
      x: {
        field: 'period',
        type: 'quantitative',
        title: comparison.xAxisLabel,
        scale: { domain: [answer.chartYears.start, answer.chartYears.end], nice: false },
        axis: { format: 'd', tickMinStep: comparison.byDecade ? 10 : 1 },
      },
      y: {
        field: 'plotted',
        type: 'quantitative',
        title: comparison.valueAxisLabel,
        axis: percent ? shareAxis : { format: ',d', tickMinStep: 1 },
      },
      color: {
        field: 'name',
        type: 'nominal',
        title: labels.person,
        legend,
        scale: { domain: names, range: people.map((person) => personColor(people, person.rollupId)) },
      },
    },
    layer: [
      {
        data: { values: comparison.lines.map(plotted) },
        mark: { type: 'line' },
        encoding: { detail: { field: 'stretch', type: 'nominal' } },
      },
      {
        data: { values: comparison.points.map(plotted) },
        mark: { type: 'point', filled: true, size: 50, opacity: 1, tooltip: true },
        encoding: {
          shape: {
            field: 'name',
            type: 'nominal',
            title: labels.person,
            legend,
            scale: { domain: names, range: names.map((_, index) => personShapes[index % personShapes.length]) },
          },
        },
      },
    ],
  };
}

/** Relationship Dynamics: the dated documents tagging both people, a bar a year or a decade (`relationshipChart`), a decade's
 *  about its first year, where its label is. */
export function relationshipSpec(answer: PersonAnswer, description: string, dark: boolean): ChartSpec {
  const relationship = answer.relationship;
  const decade = answer.comparison.byDecade;
  const values = (relationship?.points ?? []).map((point) => {
    const [from, to] = decade ? decadeBar(point.period) : [point.period, point.period + 1];
    return { ...point, from, to };
  });
  return {
    $schema: schema,
    description,
    width: 'container',
    height: 220,
    autosize: { type: 'fit-x', contains: 'padding' },
    config: config(dark),
    data: { values },
    mark: { type: 'bar', color: ink(dark), tooltip: true },
    encoding: {
      x: {
        field: 'from',
        type: 'quantitative',
        title: relationship?.xAxisLabel,
        // A year's bar runs to the next year, the last's past the years asked.
        scale: { domain: [answer.chartYears.start, answer.chartYears.end + (decade ? 0 : 1)], nice: false },
        axis: { format: 'd', tickMinStep: decade ? 10 : 1 },
      },
      x2: { field: 'to' },
      y: { field: 'coMentions', type: 'quantitative', title: relationship?.valueAxisLabel, axis: { format: ',d', tickMinStep: 1 } },
      tooltip: [
        { field: 'period', type: 'quantitative', title: answer.comparison.periodLabel, format: 'd' },
        { field: 'coMentions', type: 'quantitative', title: relationship?.valueAxisLabel, format: ',d' },
      ],
    },
  };
}

/** Most-Referenced Documents: the references each document receives, labelled as its row is, told apart where two read alike. */
export function referenceRankingSpec(answer: CrossReferenceAnswer, labels: { document: string; inDegree: string; description: string }, dark: boolean): ChartSpec {
  return rankingBars(
    answer.ranking.rows.map((row, index) => ({
      key: `${row.document.volumeId}/${row.document.documentId}`,
      label: row.axisLabel,
      count: row.inDegree,
      index,
    })),
    { y: labels.document, x: labels.inDegree },
    labels.description,
    dark,
    true,
  );
}

/** References per Document: how many documents receive each number of references, beside how many make it while References
 *  made is on, in the buckets' order (`distributionChart`). */
export function distributionSpec(
  answer: CrossReferenceAnswer,
  labels: { degree: string; documents: string; direction: string; inDegree: string; outDegree: string; description: string },
  dark: boolean,
): ChartSpec {
  const distribution = answer.distribution;
  const order = distribution.inDegree.map((bucket) => bucket.label);
  for (const bucket of distribution.outDegree) if (!order.includes(bucket.label)) order.push(bucket.label);
  const values = [
    ...distribution.inDegree.map((bucket) => ({ ...bucket, direction: labels.inDegree })),
    ...(distribution.showsOutDegree ? distribution.outDegree.map((bucket) => ({ ...bucket, direction: labels.outDegree })) : []),
  ];
  return {
    $schema: schema,
    description: labels.description,
    width: 'container',
    height: 260,
    autosize: { type: 'fit-x', contains: 'padding' },
    config: config(dark),
    data: { values },
    mark: { type: 'bar', tooltip: true },
    encoding: {
      x: { field: 'label', type: 'ordinal', sort: order, title: labels.degree, axis: { labelAngle: 0 } },
      xOffset: { field: 'direction', type: 'nominal', sort: [labels.inDegree, labels.outDegree] },
      y: { field: 'documentCount', type: 'quantitative', title: labels.documents, axis: { format: ',d' } },
      color: {
        field: 'direction',
        type: 'nominal',
        title: labels.direction,
        scale: { domain: [labels.inDegree, labels.outDegree], range: [ink(dark), dark ? '#ffb340' : '#FF9500'] },
        legend: distribution.showsOutDegree ? { orient: 'top' } : null,
      },
    },
  };
}

/**
 * A heat cell's shade (`heatColor(for:)`): none for no references, else the accent at 15% to 95% of its strength by its
 * share of the matrix's largest count.
 */
export function heatOpacity(count: number, maxCount: number): number {
  if (count <= 0 || maxCount <= 0) return 0;
  return 0.15 + 0.8 * (count / maxCount);
}

/** The legend's five swatches (`matrixLegend`). */
export const heatLegendSteps = [0.15, 0.35, 0.55, 0.75, 0.95];

/** Volume Citation Heat Matrix: a cell for each pair, rows citing columns, shaded by count, a diagonal cell greyed. */
export function matrixSpec(answer: CrossReferenceAnswer, labels: { citing: string; cited: string; references: string; description: string }, dark: boolean, counts = false): ChartSpec {
  const matrix = answer.matrix;
  const rowLabel = (volume: (typeof matrix.volumes)[number]) => (volume.topic ? `${volume.topic} · ${volume.tag}` : volume.tag);
  const values = matrix.volumes.flatMap((source, row) =>
    matrix.volumes.map((target, column) => {
      const cell = matrix.rows[row]?.[column];
      const count = cell?.count ?? 0;
      const diagonal = source.id === target.id;
      // A cell with references in the accent at its shade; one without in the secondary grey at 6%, the diagonal's
      // greyed further, as the app's overlay greys it.
      const shaded = count > 0 && !diagonal && matrix.maxCount > 0;
      return {
        source: rowLabel(source),
        target: target.code,
        count,
        fill: shaded ? ink(dark) : faint(dark),
        shade: shaded ? heatOpacity(count, matrix.maxCount) : diagonal ? 0.18 : 0.06,
        diagonal,
        help: cell?.help ?? '',
      };
    }),
  );
  // On screen a cell of 34 points, and in the figure of 44, each with its point of spacing (`matrixCellSize`, the figure's).
  const size = counts ? 44 : 34;
  return {
    $schema: schema,
    description: labels.description,
    width: matrix.volumes.length * (size + 1),
    height: matrix.volumes.length * (size + 1),
    config: config(dark),
    data: { values },
    encoding: {
      x: { field: 'target', type: 'ordinal', sort: matrix.volumes.map((v) => v.code), title: labels.cited, axis: { orient: 'top', labelAngle: -45, labelLimit: 120 } },
      y: { field: 'source', type: 'ordinal', sort: matrix.volumes.map(rowLabel), title: labels.citing, axis: { labelLimit: 260, maxExtent: 300 } },
    },
    layer: [
      {
        mark: { type: 'rect', cornerRadius: 2, tooltip: { content: 'data' }, stroke: dark ? '#1c1c1e' : '#ffffff', strokeWidth: 1 },
        encoding: {
          color: { field: 'fill', type: 'nominal', scale: null, legend: null },
          opacity: { field: 'shade', type: 'quantitative', scale: null, legend: null },
          tooltip: [{ field: 'help', type: 'nominal', title: labels.references }],
        },
      },
      ...(counts
        ? [{
            transform: [{ filter: 'datum.count > 0 && !datum.diagonal' }],
            mark: { type: 'text', fontSize: 11, color: '#000000', opacity: 0.85 },
            encoding: { text: { field: 'count', type: 'quantitative', format: ',d' } },
          }]
        : []),
    ],
  };
}

// ─── The co-mention network, and the layout it shares with a volume's connections ───

export interface NetworkPoint {
  x: number;
  y: number;
}

/** How many passes the app's animated layout publishes before it rests, each of twenty iterations (`layoutSteps`). */
export const layoutSteps = 15;

/**
 * The app's spring-repulsion layout with the focus pinned at the canvas's centre (`runPhysics`): a spring along every
 * edge, a repulsion between every pair, damped, each partner kept 48 points inside the canvas.
 */
export function runPhysics<Id>(
  ids: readonly Id[],
  centralId: Id,
  edges: readonly { a: Id; b: Id }[],
  positions: ReadonlyMap<Id, NetworkPoint>,
  size: { width: number; height: number },
  iterations: number,
): Map<Id, NetworkPoint> {
  const kS = 0.008;
  const restLength = 150;
  const kR = 6_000;
  const damping = 0.82;
  const pad = 48;
  const center = { x: size.width / 2, y: size.height / 2 };
  const pos = new Map([...positions].map(([id, point]) => [id, { ...point }]));
  const vel = new Map(ids.map((id) => [id, { dx: 0, dy: 0 }]));
  for (let step = 0; step < iterations; step += 1) {
    const forces = new Map(ids.map((id) => [id, { dx: 0, dy: 0 }]));
    // Attractive spring along every edge.
    for (const edge of edges) {
      const ps = pos.get(edge.a);
      const pt = pos.get(edge.b);
      if (!ps || !pt) continue;
      const dx = pt.x - ps.x;
      const dy = pt.y - ps.y;
      const d = Math.max(Math.hypot(dx, dy), 1);
      const f = kS * (d - restLength);
      const ux = dx / d;
      const uy = dy / d;
      const fa = forces.get(edge.a);
      const fb = forces.get(edge.b);
      if (fa) {
        fa.dx += ux * f;
        fa.dy += uy * f;
      }
      if (fb) {
        fb.dx -= ux * f;
        fb.dy -= uy * f;
      }
    }
    // Repulsion between every node pair.
    for (let i = 0; i < ids.length; i += 1) {
      for (let j = i + 1; j < ids.length; j += 1) {
        const idI = ids[i];
        const idJ = ids[j];
        if (idI === undefined || idJ === undefined) continue;
        const pa = pos.get(idI);
        const pb = pos.get(idJ);
        if (!pa || !pb) continue;
        const dx = pa.x - pb.x;
        const dy = pa.y - pb.y;
        const d = Math.max(Math.hypot(dx, dy), 1);
        const f = kR / (d * d);
        const ux = dx / d;
        const uy = dy / d;
        const fi = forces.get(idI);
        const fj = forces.get(idJ);
        if (fi) {
          fi.dx += ux * f;
          fi.dy += uy * f;
        }
        if (fj) {
          fj.dx -= ux * f;
          fj.dy -= uy * f;
        }
      }
    }
    for (const id of ids) {
      if (id === centralId) {
        pos.set(id, { ...center });
        vel.set(id, { dx: 0, dy: 0 });
        continue;
      }
      const v = vel.get(id);
      const p = pos.get(id);
      const f = forces.get(id);
      if (!v || !p || !f) continue;
      v.dx = (v.dx + f.dx) * damping;
      v.dy = (v.dy + f.dy) * damping;
      p.x = Math.max(pad, Math.min(size.width - pad, p.x + v.dx));
      p.y = Math.max(pad, Math.min(size.height - pad, p.y + v.dy));
    }
  }
  return pos;
}

/** A network to settle: the one at its centre, those around it in the order the starting circle takes them, and its lines. */
export interface Network<Id> {
  focus: Id;
  partners: readonly Id[];
  edges: readonly { a: Id; b: Id }[];
}

/**
 * A network's settled places (`rerunLayout`): the focus at the centre and its partners on a circle of 35% of the
 * canvas's shorter side, then the physics: three hundred iterations at once under Reduce Motion or for three nodes or
 * fewer, else the animated layout's fifteen passes of twenty, each starting at rest, whose last pass is where it settles.
 * The network of people and a volume's connections (PLAN's S42d) are both laid out by it, as the app's two views are.
 */
export function settledLayout<Id>(
  answer: Network<Id>,
  size: { width: number; height: number },
  reducedMotion: boolean,
): Map<Id, NetworkPoint> {
  const { focus, partners } = answer;
  const ids = [focus, ...partners];
  const cx = size.width / 2;
  const cy = size.height / 2;
  let current = new Map<Id, NetworkPoint>([[focus, { x: cx, y: cy }]]);
  if (ids.length <= 1) return current;
  const r = Math.min(size.width, size.height) * 0.35;
  partners.forEach((id, i) => {
    const angle = (2 * Math.PI * i) / partners.length;
    current.set(id, { x: cx + r * Math.cos(angle), y: cy + r * Math.sin(angle) });
  });
  if (reducedMotion || ids.length <= 3) return runPhysics(ids, focus, answer.edges, current, size, 300);
  for (let step = 0; step < layoutSteps; step += 1) current = runPhysics(ids, focus, answer.edges, current, size, 20);
  return current;
}

/** The co-mention network's settled places. */
export function networkLayout(answer: NetworkAnswer, size: { width: number; height: number }, reducedMotion: boolean): Map<number, NetworkPoint> {
  const partners = answer.nodes.filter((node) => !node.isFocus).map((node) => node.rollupId);
  return settledLayout({ focus: answer.focus.rollupId, partners, edges: answer.edges }, size, reducedMotion);
}

/** The focus's disc radius (`focusRadius`). */
export const focusRadius = 26;

/** A node's disc radius (`nodeRadius(for:)`): the focus's 26, a partner's 12 to 22 by its shared documents with the focus,
 *  3 more while it is the one shown. */
export function nodeRadius(answer: NetworkAnswer, rollupId: number, displayed?: number): number {
  if (rollupId === answer.focus.rollupId) return focusRadius;
  const partners = answer.nodes.filter((node) => !node.isFocus);
  const maxShared = Math.max(1, ...partners.map((node) => node.sharedWithFocus));
  const shared = partners.find((node) => node.rollupId === rollupId)?.sharedWithFocus ?? 0;
  const base = 12 + 10 * (shared / maxShared);
  return displayed === rollupId ? base + 3 : base;
}

/** An edge's weight, its shared documents over the network's largest (`maxEdgeWeight`), and its line's width and opacity
 *  (`drawEdge`). */
export function edgeStyle(answer: NetworkAnswer, sharedDocuments: number): { width: number; opacity: number } {
  const maxWeight = Math.max(1, ...answer.edges.map((edge) => edge.sharedDocuments));
  const weight = sharedDocuments / maxWeight;
  return { width: 0.5 + weight * 3.5, opacity: 0.2 + weight * 0.5 };
}
