// Chronology (PLAN's S24f), at /chronology: the app's `ChronologyView` as a page. Its range, From and To, opening
// on the corpus's last year and loaded by Show; the summary with Search in this range; the toolbar's chart, order
// and colours; the chart pane, the legend whose entries filter the list, its banner with Show all, and the
// distribution chart, drawn by Vega-Lite from the kit's buckets; the chips for the documents that span more than a
// year and those whose dates reach past the range, each opening its section; and the sections, each with its
// count, density bar and line, a dense one showing its first 25 rows until Show all, its rows opening the
// documents. The rows, sections, chart, chips, summary and lines are the kit's or the view's, from the server. The
// web's own: the range, order, colours, legend filter and hidden chart in the address, so Back returns to a range
// as it was; the chart's table beside it, its CSV with the kit's method block, and its figure, which the app's
// Chronology does not export; and a bar of the chart, chosen, bringing its section into view, as the app's tap
// scrolls to it.
//
// Since PLAN's S34c the toolbar has the app's This Range menu (FRUS-Explorer#2051, L56): Search in this range and Word
// Cloud for this range, which the summary line keeps offering, and Save as Working Corpus…, where the server keeps user
// data. The save takes every document of the range the screen loaded, by the kit's rule on the server, and asks first,
// with the kit's sentence in the question's place where the range cannot be saved; the legend's filter does not narrow
// it, and the question says so while one is on. A viewer of a team (S39c) has the menu without its save.
import { useQuery } from '@tanstack/react-query';
import { getRouteApi, Link } from '@tanstack/react-router';
import { type FormEvent, lazy, Suspense, useEffect, useId, useMemo, useRef, useState } from 'react';
import {
  analyticsContextQuery,
  type ChronologyAnswer,
  type ChronologyApart,
  type ChronologyAsk,
  chronologyCorpusQuestion,
  chronologyCSV,
  chronologyPlate,
  chronologyQuery,
  type ChronologyRow,
  saveChronologyCorpus,
} from '../api/analytics';
import { counted as waitedFor } from '../api/changes';
import { ApiError, errorMessage } from '../api/client';
import type { EditorClient } from '../api/roles';
import { meQuery } from '../api/userData';
import { useCaptureSave } from '../browse/CaptureSave';
import { copy } from '../copy';
import { noIndexTitle } from '../noIndex';
import { useAnswerSaid } from '../shell/announce';
import { useScheme } from '../shell/AppShell';
import { handBack } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { MenuButton } from '../shell/MenuButton';
import { useEditorClient } from '../shell/role';
import { saveFile } from '../shell/saveFile';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { type ChronologySearch, chronologySpec, figureSpec, seriesColor, store, storageKeys, stored } from './analyticsRules';
import { Empty } from './CorpusAnalyticsScreen';

const route = getRouteApi('/chronology');
const words = copy.chronology;
const exportWords = copy.corpusAnalytics;

const VegaChart = lazy(() => import('./VegaChart').then((module) => ({ default: module.VegaChart })));

/** `ChronologyView.denseThreshold`: the rows a section shows before its Show all. */
const denseThreshold = 25;

/**
 * Whether a load holds a document dated inside its range, the app's `!groups.isEmpty`, which counts before the legend's
 * filter. The server's groups are the filtered ones, so under a filter it reads the range's count, which counts the dated
 * documents alone.
 */
function holdsDatedDocument(answer: ChronologyAnswer): boolean {
  return answer.filter ? answer.totalShown > 0 : answer.groups.length > 0;
}

export function ChronologyScreen() {
  const search = route.useSearch();
  const navigate = route.useNavigate();
  const context = useQuery(analyticsContextQuery);
  const scheme = useScheme();
  const kept = Number(stored(storageKeys.colors));
  const colors = search.colors ?? (Number.isInteger(kept) && kept >= 6 && kept <= 12 ? kept : (context.data?.defaultColors ?? 8));
  const ask: ChronologyAsk | undefined =
    search.from && search.to ? { from: search.from, to: search.to, newest: search.order === 'newest', colors, series: search.series } : undefined;
  const loaded = useQuery({ ...chronologyQuery(ask ?? { from: '', to: '' }), enabled: ask !== undefined });
  // No range shown, no answer, though the query keeps its last for the next range.
  const answer = ask ? loaded.data : undefined;
  useDocumentTitle(words.title);
  useHeadingReady(!context.isPending);

  // The fields hold the range the address shows, or the corpus's last year until one is shown
  // (`seedDefaultsAndApply`); a field emptied while a date is typed stays empty until it holds one.
  const defaults = context.data ? { from: context.data.chronologyFrom, to: context.data.chronologyTo } : undefined;
  const address = `${search.from ?? ''}|${search.to ?? ''}|${defaults ? 'seeded' : ''}`;
  const [draftFrom, setDraftFrom] = useState(search.from ?? defaults?.from ?? '');
  const [draftTo, setDraftTo] = useState(search.to ?? defaults?.to ?? '');
  const [shown, setShown] = useState(address);
  if (shown !== address) {
    setShown(address);
    setDraftFrom(search.from ?? defaults?.from ?? '');
    setDraftTo(search.to ?? defaults?.to ?? '');
  }
  const from = draftFrom;
  const to = draftTo;
  const [expanded, setExpanded] = useState<Set<string>>(new Set());
  const [open, setOpen] = useState<{ spanning: boolean; overflow: boolean }>({ spanning: false, overflow: false });
  const [exportError, setExportError] = useState<string | undefined>(undefined);
  const fromId = useId();
  const toId = useId();
  const permitted = useEditorClient();
  const me = useQuery(meQuery);
  const editor = me.data?.userData === true ? permitted : null;
  const bar = useRef<HTMLDivElement>(null);
  // The question closes onto This Range, from which the save was chosen; it and the line are of the range loaded.
  const saving = useCaptureSave(
    () => bar.current?.querySelector<HTMLElement>('.range-menu > button')?.focus(),
    answer ? `${answer.from}..${answer.to}` : '',
  );

  function change(fields: Partial<ChronologySearch>) {
    void navigate({ search: (previous) => ({ ...previous, ...fields }) });
  }

  /** Show: loads the range, every reload clearing the legend's filter (`reload()`). */
  function show(event: FormEvent) {
    event.preventDefault();
    if (!from || !to) return;
    setExpanded(new Set());
    change({ from, to, series: undefined });
  }

  async function exportCSV() {
    if (!ask) return;
    setExportError(undefined);
    try {
      const file = await chronologyCSV(ask);
      saveFile(file.blob, file.name);
    } catch (error) {
      setExportError(errorMessage(error));
    }
  }

  async function exportFigure(format: 'png' | 'svg') {
    if (!ask || !answer) return;
    setExportError(undefined);
    try {
      const [{ renderFigure }, plate] = await waitedFor(() => Promise.all([import('./VegaChart'), chronologyPlate(ask)]));
      const legend = answer.series.map((series, index) => ({
        title: series.title,
        label: `${series.title}  ${series.total.toLocaleString('en-US')}`,
        color: seriesColor(series.key, index),
      }));
      saveFile(await waitedFor(() => renderFigure(figureSpec(chronologySpec(answer, { dark: false }), plate, legend), format, plate)), `${plate.fileName}.${format}`);
    } catch (error) {
      setExportError(error instanceof ApiError ? errorMessage(error) : exportWords.renderError);
    }
  }

  /**
   * Save as Working Corpus… (`saveRangeAsWorkingCorpus()`): every document of the range the screen loaded, the question
   * saying while the legend's filter is on that it does not narrow the save.
   */
  function saveRange(editor: EditorClient, shown: ChronologyAnswer) {
    const range = { from: shown.from, to: shown.to };
    void saving.ask({
      question: () => chronologyCorpusQuestion(range, shown.filter !== undefined),
      save: () => saveChronologyCorpus(editor, range),
    });
  }

  useAnswerSaid(
    JSON.stringify([ask?.from, ask?.to, ask?.series]),
    !answer || loaded.isPlaceholderData ? undefined : answer.state === 'noDocuments' ? words.emptyTitle : (answer.filter?.banner ?? answer.summary),
  );

  const hasChart = answer !== undefined && answer.buckets.length > 0;
  return (
    <div className="chronology-page">
      <h1 tabIndex={-1} data-loading={context.isPending ? 'true' : undefined}>
        {words.title}
      </h1>
      {context.error ? (
        <Empty failed title={noIndexTitle(context.error, words.preparing) ?? words.errorTitle} detail={errorMessage(context.error)} />
      ) : (
        <>
          <form className="chronology-range" onSubmit={show}>
            <label htmlFor={fromId}>{words.from}</label>
            <input id={fromId} type="date" value={from} max={to || undefined} required onChange={(event) => setDraftFrom(event.target.value)} />
            <span aria-hidden="true">–</span>
            <label htmlFor={toId}>{words.to}</label>
            <input id={toId} type="date" value={to} min={from || undefined} required onChange={(event) => setDraftTo(event.target.value)} />
            <button type="submit" className="primary">
              {words.show}
            </button>
          </form>
          {/* The summary line and its two hand-offs, as the app's view draws them (FRUS-Explorer#2051): once a load holds a
              document dated inside the range, before the legend's filter, so a load of documents spanning more than a year
              or reaching past it alone draws neither; and kept while the next range loads, its hand-offs then not offered
              (`rangeHandOffsAvailable`), since the line still counts the range before. */}
          {answer && answer.state === 'loaded' && holdsDatedDocument(answer) && (
            <p className="chronology-summary">
              <span>{answer.summary}</span>{' '}
              {loaded.isPlaceholderData ? (
                <a role="link" aria-disabled="true">{words.searchRange}</a>
              ) : (
                <Link to="/search" search={{ dateRangeEarliest: answer.from, dateRangeLatest: answer.to }}>
                  {words.searchRange}
                </Link>
              )}{' '}
              {/* From S29e, the app's Word Cloud for this range: the range's documents counted live. */}
              {loaded.isPlaceholderData ? (
                <a role="link" aria-disabled="true" title={words.wordCloudHelp}>{words.wordCloud}</a>
              ) : (
                <Link to="/cloud" search={{ scope: `daterange:${answer.from}..${answer.to}` }} title={words.wordCloudHelp}>
                  {words.wordCloud}
                </Link>
              )}
            </p>
          )}
          {answer && answer.state === 'loaded' && (
            <div ref={bar} className="analytics-options">
              <button type="button" title={words.chartToggleHelp} disabled={!hasChart}
                onClick={() => change({ chart: search.chart === 'hidden' ? undefined : 'hidden' })}>
                {search.chart === 'hidden' ? words.showChart : words.hideChart}
              </button>
              <button type="button" title={words.sortHelp} onClick={() => change({ order: search.order === 'newest' ? undefined : 'newest' })}>
                {search.order === 'newest' ? words.newestFirst : words.oldestFirst}
              </button>
              <ColorsPicker colors={colors} counts={context.data?.colorCounts ?? [6, 7, 8, 9, 10, 11, 12]} disabled={!hasChart}
                onChange={(count) => {
                  store(storageKeys.colors, String(count));
                  change({ colors: count });
                }} />
              {/* The app's This Range (L56): offered once a load holds a document of any kind and not while the next
                  loads; its two hand-offs once it holds one dated inside the range, as the summary line's links are. */}
              <MenuButton
                label={words.rangeMenu}
                className="range-menu"
                hint={editor ? words.rangeMenuHelp : copy.spaces.viewer.rangeMenuHelp}
                disabled={loaded.isPlaceholderData}
                entries={[
                  {
                    kind: 'item',
                    label: words.searchRange,
                    disabled: !holdsDatedDocument(answer),
                    onSelect: () => void navigate({ to: '/search', search: { dateRangeEarliest: answer.from, dateRangeLatest: answer.to } }),
                  },
                  {
                    kind: 'item',
                    label: words.wordCloud,
                    hint: words.wordCloudHelp,
                    disabled: !holdsDatedDocument(answer),
                    onSelect: () => void navigate({ to: '/cloud', search: { scope: `daterange:${answer.from}..${answer.to}` } }),
                  },
                  ...(editor
                    ? [
                        {
                          kind: 'item' as const,
                          label: words.saveCorpus,
                          hint: words.saveCorpusHelp,
                          disabled: saving.busy,
                          onSelect: () => saveRange(editor, answer),
                        },
                      ]
                    : []),
                ]}
              />
              <MenuButton
                label={exportWords.export}
                entries={[
                  { kind: 'item', label: exportWords.exportCSV, onSelect: () => void exportCSV(), disabled: !hasChart },
                  // A figure draws the chart on show, so it waits for the range asked for.
                  { kind: 'item', label: exportWords.exportPNG, onSelect: () => void exportFigure('png'), disabled: !hasChart || loaded.isPlaceholderData },
                  { kind: 'item', label: exportWords.exportSVG, onSelect: () => void exportFigure('svg'), disabled: !hasChart || loaded.isPlaceholderData },
                ]}
              />
            </div>
          )}
          {/* What the save did, or why there was nothing to ask, as the app's toast says it. */}
          {editor && saving.view}
          {exportError && (
            <div className="analytics-alert" role="alert">
              <strong>{exportWords.exportFailed}</strong> {exportError}
            </div>
          )}
          {!ask ? (
            <Empty title={words.promptTitle} detail={words.promptDetail} />
          ) : loaded.error ? (
            <Empty failed title={words.errorTitle} detail={errorMessage(loaded.error)} />
          ) : !answer ? (
            <p className="analytics-loading" role="status">
              {words.loading}
            </p>
          ) : answer.state === 'noDocuments' ? (
            <Empty title={words.emptyTitle} detail={words.emptyDetail} />
          ) : (
            <Loaded
              answer={answer}
              busy={loaded.isPlaceholderData}
              dark={scheme === 'dark'}
              showChart={search.chart !== 'hidden'}
              expanded={expanded}
              onExpand={(key) => setExpanded((previous) => new Set(previous).add(key))}
              open={open}
              onToggle={(part) => setOpen((previous) => ({ ...previous, [part]: !previous[part] }))}
              onFilter={(key) => change({ series: answer.filter?.key === key ? undefined : key })}
            />
          )}
        </>
      )}
    </div>
  );
}

function ColorsPicker({ colors, counts, disabled, onChange }: { colors: number; counts: number[]; disabled: boolean; onChange: (count: number) => void }) {
  const id = useId();
  return (
    <div className="analytics-field">
      <label htmlFor={id}>{words.colors}</label>
      <select id={id} value={colors} disabled={disabled} title={words.colorsHelp} onChange={(event) => onChange(Number(event.target.value))}>
        {counts.map((count) => (
          <option key={count} value={count}>
            {count}
          </option>
        ))}
      </select>
    </div>
  );
}

/** The loaded range: the chart pane and its table, the chips and their sections, and the date sections. */
function Loaded({
  answer,
  busy,
  dark,
  showChart,
  expanded,
  onExpand,
  open,
  onToggle,
  onFilter,
}: {
  answer: ChronologyAnswer;
  /** Whether the range on show is the last one, while the one asked for loads. */
  busy: boolean;
  dark: boolean;
  showChart: boolean;
  expanded: Set<string>;
  onExpand: (key: string) => void;
  open: { spanning: boolean; overflow: boolean };
  onToggle: (part: 'spanning' | 'overflow') => void;
  onFilter: (key: string) => void;
}) {
  const spec = useMemo(() => chronologySpec(answer, { dark }), [answer, dark]);
  const maxCount = Math.max(1, ...answer.groups.map((group) => group.count));
  const spanningId = useId();
  const overflowId = useId();
  // A chip opens its section and brings it into view, its heading taking the focus, as the app's scrolls to it.
  const [opened, setOpened] = useState<string | undefined>(undefined);
  useEffect(() => {
    if (!opened) return;
    const heading = document.getElementById(`${opened}-h`);
    heading?.scrollIntoView({ block: 'start' });
    heading?.focus({ preventScroll: true });
  }, [opened]);
  function toggle(part: 'spanning' | 'overflow', id: string) {
    setOpened(open[part] ? undefined : id);
    onToggle(part);
  }
  return (
    <div className="chronology-loaded" aria-busy={busy || undefined}>
      {showChart && answer.buckets.length > 0 && (
        <section className="analytics-pane chronology-chart" aria-label={words.chartDescription}>
          <div className="analytics-figure">
            <ul className="analytics-legend chronology-legend" aria-label={words.legend}>
              {answer.series.map((series, index) => (
                <li key={series.key}>
                  <button
                    type="button"
                    aria-pressed={answer.filter?.key === series.key}
                    title={words.legendHint}
                    className={answer.filter && answer.filter.key !== series.key ? 'dimmed' : undefined}
                    onClick={() => onFilter(series.key)}
                  >
                    <span className="swatch" style={{ background: seriesColor(series.key, index) }} aria-hidden="true" />
                    <span className="name">{series.title}</span>{' '}
                    <span className="total" aria-hidden="true">{series.total.toLocaleString('en-US')}</span>
                    <span className="visually-hidden">, {series.totalPhrase}</span>
                  </button>
                </li>
              ))}
            </ul>
            {answer.filter && (
              <p className="chronology-filter">
                <span>{answer.filter.banner}</span>{' '}
                <button
                  type="button"
                  className="link"
                  onClick={(event) => {
                    // The button goes with the filter: the keyboard goes back to the legend's, which was pressed for it.
                    event.currentTarget.closest('.analytics-figure')?.querySelector<HTMLElement>('.chronology-legend button[aria-pressed="true"]')?.focus();
                    onFilter(answer.filter?.key ?? '');
                  }}
                >
                  {words.showAll}
                </button>
              </p>
            )}
            <Suspense fallback={<div className="analytics-chart" aria-hidden="true" />}>
              <VegaChart
                spec={spec}
                label={words.chartDescription}
                onChoose={(datum) => document.getElementById(sectionId(String(datum.bucket ?? '')))?.scrollIntoView({ block: 'start' })}
              />
            </Suspense>
          </div>
          <div className="analytics-table" tabIndex={0} role="region" aria-label={words.table}>
            <table>
              <caption>{words.table}</caption>
              <thead>
                <tr>
                  {answer.table.columns.map((column) => (
                    <th key={column} scope="col">
                      {column}
                    </th>
                  ))}
                </tr>
              </thead>
              <tbody>
                {answer.table.rows.map((row, index) => (
                  <tr key={`${row[0]}-${row[1]}-${index}`}>
                    {row.map((cell, column) => (
                      <td key={column}>{cell}</td>
                    ))}
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>
      )}
      {answer.spanning && <Chip part={answer.spanning} open={open.spanning} controls={spanningId} onToggle={() => toggle('spanning', spanningId)} />}
      {answer.overflow && <Chip part={answer.overflow} open={open.overflow} controls={overflowId} onToggle={() => toggle('overflow', overflowId)} />}
      <div className="chronology-sections">
        {answer.groups.map((group) => {
          const visible = expanded.has(group.key) ? group.rows : group.rows.slice(0, denseThreshold);
          return (
            <section key={group.key} id={sectionId(group.key)} className="chronology-section" aria-labelledby={`${sectionId(group.key)}-h`}>
              <header>
                <h2 id={`${sectionId(group.key)}-h`}>
                  {group.label} <span className="count">{group.count.toLocaleString('en-US')}</span>
                </h2>
                <span className="density" aria-hidden="true">
                  <span style={{ width: `${Math.max(3, (56 * group.count) / maxCount)}px` }} />
                </span>
                <p>{group.aggregate}</p>
              </header>
              <ul>
                {visible.map((row) => (
                  <Row key={`${row.volumeId}/${row.documentId}`} row={row} />
                ))}
              </ul>
              {group.showAll && !expanded.has(group.key) && (
                <button
                  type="button"
                  className="link"
                  onClick={(event) => {
                    const rows = event.currentTarget.previousElementSibling;
                    onExpand(group.key);
                    // The button goes: the keyboard goes on to the first of the documents it has shown.
                    handBack(() => rows?.children[denseThreshold]?.querySelector('a'));
                  }}
                >
                  {group.showAll}
                </button>
              )}
            </section>
          );
        })}
        {answer.spanning && open.spanning && <ApartSection id={spanningId} part={answer.spanning} />}
        {answer.overflow && open.overflow && <ApartSection id={overflowId} part={answer.overflow} />}
        {answer.totalShown > 0 && <p className="analytics-caption">{words.undatedNote}</p>}
      </div>
    </div>
  );
}

/** A section's id among the page's, from its bucket's key. */
function sectionId(key: string): string {
  return `chronology-${key}`;
}

/** A chip under the chart that opens its section of documents set apart. */
function Chip({ part, open, controls, onToggle }: { part: ChronologyApart; open: boolean; controls: string; onToggle: () => void }) {
  return (
    <button type="button" className="chronology-chip" aria-expanded={open} aria-controls={controls} aria-label={part.chipAccessibilityLabel} onClick={onToggle}>
      <span aria-hidden="true">↔ </span>
      <span>{part.chipTitle}</span>
      {part.chipBreakdown && <span className="breakdown"> {part.chipBreakdown}</span>}
    </button>
  );
}

function ApartSection({ id, part }: { id: string; part: ChronologyApart }) {
  return (
    <section id={id} className="chronology-section" aria-labelledby={`${id}-h`}>
      <header>
        <h2 id={`${id}-h`} tabIndex={-1}>
          {part.header}
        </h2>
      </header>
      <ul>
        {part.rows.map((row) => (
          <Row key={`${row.volumeId}/${row.documentId}`} row={row} />
        ))}
      </ul>
      <p className="analytics-caption">{part.footer}</p>
    </section>
  );
}

/**
 * A document's row (`ChronologyRowView`): its summary or head, to three lines as the app's `lineLimit(3)` draws it, since a
 * reader's own summary can be long, its volume, its dateline or span, its badges.
 */
function Row({ row }: { row: ChronologyRow }) {
  return (
    <li className="chronology-row">
      <Link to="/doc/$volumeId/$documentId" params={{ volumeId: row.volumeId, documentId: row.documentId }}>
        <span className="chronology-snippet">{row.snippet}</span>
      </Link>
      <span className="volume">{row.volumeTitle}</span>
      <span className="details">
        {row.spanLabel ? <span>{row.spanLabel}</span> : row.dateline ? <span className="dateline">{row.dateline}</span> : null}
        {row.approximate && <span className="badge">{words.approximate}</span>}
        {row.isEditorialNote && <span className="badge">{words.editorialNote}</span>}
        {row.isFrontMatter && <span className="badge">{words.frontMatter}</span>}
      </span>
    </li>
  );
}
