// Corpus Analytics (PLAN's S24f), at /analytics/corpus: the app's `AnalyticsView` as a page, for one committed term.
// Its field and Search; its filter row's chips, the scope (`AnalyticsScopeBar`, By Subject among them), the
// year range with its Reset, Group by with its two sections, and the administration presets; its toolbar's
// Measure, Values, curve, colours and Export; the hand-off link with Search's count and the dispersion line;
// the occurrence notice; and the chart, drawn by Vega-Lite from the server's series, with its legend, caption,
// footnote and note of the whole decades it counts, and beside it the chart's table, the kit's. Every series, share,
// word and table is the kit's or the view's, from the server. The web's own: the chart and its table at once, where the
// app switches between them;
// the state in the address, so Back returns to a chart as it was; the measure, values and colours kept in this
// browser under the app's own keys, as the app keeps them on each device; the years typed and kept when the
// field is left; and a breakdown's bar opened from its row of the table by the keyboard.
import { useQuery } from '@tanstack/react-query';
import { getRouteApi, Link, useNavigate } from '@tanstack/react-router';
import { type FormEvent, lazy, type ReactNode, Suspense, useId, useMemo, useRef, useState } from 'react';
import {
  analyticsContextQuery,
  type AnalyticsAxis,
  type AnalyticsContext,
  type AnalyticsMeasure,
  type AnalyticsScope,
  type AnalyticsValues,
  corpusChartQuery,
  corpusCSV,
  corpusDocumentsQuery,
  corpusPlate,
  type CorpusAnswer,
  type CorpusAsk,
} from '../api/analytics';
import { counted as waitedFor } from '../api/changes';
import { ApiError, errorMessage } from '../api/client';
import { volumeScopesQuery } from '../api/searchSets';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { noIndexTitle } from '../noIndex';
import { announce, useAnswerSaid } from '../shell/announce';
import { useScheme } from '../shell/AppShell';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { MenuButton } from '../shell/MenuButton';
import { ScopePicker } from '../shell/ScopePicker';
import { saveFile } from '../shell/saveFile';
import { whose } from '../shell/space';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import {
  addressScope,
  axisSections,
  clampEnd,
  clampStart,
  type CorpusSearch,
  corpusSpec,
  figureSpec,
  isDateBased,
  scopeFields,
  scopeGroups,
  scopeValue,
  seriesColor,
  store,
  storageKeys,
  stored,
} from './analyticsRules';

const route = getRouteApi('/analytics/corpus');
const words = copy.corpusAnalytics;

/** Vega-Lite, which only the analytics pages draw with, loaded with them rather than with the app. */
const VegaChart = lazy(() => import('./VegaChart').then((module) => ({ default: module.VegaChart })));

/** The chart the address asks for, with the preferences this browser keeps where the address names none. */
function askOf(search: CorpusSearch, context: AnalyticsContext | undefined): CorpusAsk | undefined {
  if (!search.term) return undefined;
  const measure = search.measure ?? (stored(storageKeys.measure) === 'occurrences' ? 'occurrences' : 'documents');
  const values = search.values ?? (stored(storageKeys.values) === 'percentOfDocuments' ? 'percentOfDocuments' : 'raw');
  const kept = Number(stored(storageKeys.colors));
  const colors = search.colors ?? (Number.isInteger(kept) && kept >= 6 && kept <= 12 ? kept : (context?.defaultColors ?? 8));
  return {
    term: search.term,
    axis: search.axis ?? 'byYear',
    measure,
    values,
    from: search.from,
    to: search.to,
    colors,
    scope: addressScope(search),
  };
}

export function CorpusAnalyticsScreen() {
  const search = route.useSearch();
  const navigate = route.useNavigate();
  const context = useQuery(analyticsContextQuery);
  const me = useQuery(meQuery);
  const scopes = useQuery({ ...volumeScopesQuery, enabled: me.data?.userData === true });
  const ask = askOf(search, context.data);
  const chart = useQuery({ ...corpusChartQuery(ask ?? { term: '', axis: 'byYear', measure: 'documents', values: 'raw' }), enabled: ask !== undefined });
  const answer = ask && chart.data?.term === ask.term ? chart.data : undefined;
  useAnswerSaid(
    JSON.stringify({ ...ask, colors: undefined }),
    chart.isPlaceholderData || !answer ? undefined : (answer.stateTitle ?? answer.notice?.title ?? answer.figureTitle),
  );
  const counted = answer?.state === 'chart' && ask !== undefined;
  const documents = useQuery({ ...corpusDocumentsQuery(ask ?? { term: '', axis: 'byYear', measure: 'documents', values: 'raw' }), enabled: counted });
  const scheme = useScheme();
  useDocumentTitle(words.title);
  useHeadingReady(!context.isPending);

  const [termInput, setTermInput] = useState(search.term ?? '');
  // A term the address commits elsewhere, as Back to an earlier chart does, is the field's.
  const [shownTerm, setShownTerm] = useState(search.term);
  if (shownTerm !== search.term) {
    setShownTerm(search.term);
    setTermInput(search.term ?? '');
  }
  const [exportError, setExportError] = useState<string | undefined>(undefined);
  const fitLine = search.fit !== 'off';
  const termId = useId();

  /** A change of the chart's state, as a new entry of the address. */
  function change(fields: Partial<CorpusSearch>) {
    void navigate({ search: (previous) => ({ ...previous, ...fields }) });
  }

  function commit(event: FormEvent) {
    event.preventDefault();
    // `addTerm()` trims the field's spaces, and an empty field commits nothing.
    const term = termInput.trim();
    if (term === '') return;
    change({ term });
  }

  async function exportCSV() {
    if (!ask) return;
    setExportError(undefined);
    try {
      const file = await corpusCSV(ask);
      saveFile(file.blob, file.name);
    } catch (error) {
      setExportError(errorMessage(error));
    }
  }

  async function exportFigure(format: 'png' | 'svg') {
    if (!ask || !answer) return;
    setExportError(undefined);
    try {
      const [{ renderFigure }, plate] = await waitedFor(() => Promise.all([import('./VegaChart'), corpusPlate(ask, fitLine)]));
      const legend = answer.series.map((series, index) => ({
        title: series.title,
        label: `${series.title}  ${series.totalLabel}`,
        color: seriesColor(series.key, index),
      }));
      const spec = figureSpec(corpusSpec(answer, { fitLine, dark: false }), plate, legend);
      saveFile(await waitedFor(() => renderFigure(spec, format, plate)), `${plate.fileName}.${format}`);
    } catch (error) {
      setExportError(error instanceof ApiError ? errorMessage(error) : words.renderError);
    }
  }

  return (
    <div className="analytics-page">
      <h1 tabIndex={-1} data-loading={context.isPending ? 'true' : undefined}>
        {words.title}
      </h1>
      <form className="analytics-term" role="search" aria-label={words.title} onSubmit={commit}>
        <label htmlFor={termId} className="visually-hidden">
          {words.term}
        </label>
        <input
          id={termId}
          type="search"
          autoComplete="off"
          value={termInput}
          placeholder={words.termPlaceholder}
          onChange={(event) => setTermInput(event.target.value)}
        />
        <HeldButton type="submit" className="primary" off={termInput.trim() === ''}>
          {words.search}
        </HeldButton>
      </form>
      {context.error ? (
        <Empty failed title={noIndexTitle(context.error, words.preparing) ?? words.errorTitle} detail={errorMessage(context.error)} />
      ) : !ask ? (
        <Empty title={words.promptTitle} detail={words.promptDetail} />
      ) : (
        <>
          {context.data && (
            <Filters ask={ask} answer={answer} context={context.data} scopes={scopes.data?.items} onChange={change} />
          )}
          <Options
            ask={ask}
            answer={answer}
            busy={chart.isPlaceholderData}
            colorCounts={context.data?.colorCounts ?? [6, 7, 8, 9, 10, 11, 12]}
            fitLine={fitLine}
            onChange={change}
            onExport={(format) => (format === 'csv' ? void exportCSV() : void exportFigure(format))}
          />
          {exportError && (
            <div className="analytics-alert" role="alert">
              <strong>{words.exportFailed}</strong> {exportError}
            </div>
          )}
          {/* Search's count once taken, and until then the chart's own (`handoffHasDocuments`). */}
          {answer && (documents.data ? documents.data.count > 0 : answer.matchedDocumentCount > 0) && (
            <p className="analytics-handoff">
              {documents.data ? (
                <Link to="/search" search={{ ...documents.data.search, includeNotes: false, includeSummaries: false }} title={words.handoffHelp}>
                  {documents.data.linkTitle} <span aria-hidden="true">↗</span>
                </Link>
              ) : (
                <span>{words.viewDocuments}</span>
              )}
              {documents.data?.dispersion && <span className="analytics-dispersion">{documents.data.dispersion}</span>}
            </p>
          )}
          {chart.error ? (
            <Empty failed title={words.errorTitle} detail={errorMessage(chart.error)} />
          ) : !answer ? (
            <p className="analytics-loading" role="status">
              {words.loading}
            </p>
          ) : answer.state !== 'chart' ? (
            <Empty title={answer.stateTitle ?? ''} detail={answer.stateDetail ?? ''} />
          ) : (
            <Chart answer={answer} ask={ask} fitLine={fitLine} dark={scheme === 'dark'} busy={chart.isPlaceholderData} />
          )}
        </>
      )}
    </div>
  );
}

/**
 * An empty state's title and words, as the app's `ContentUnavailableView`. A failure, which comes once the page has opened
 * or a choice was made on it, is said as it comes, and one under a section's heading is a heading below it (PLAN's S36c).
 */
export function Empty({
  title,
  detail,
  failed,
  level = 2,
  again,
}: {
  title: string;
  detail: ReactNode;
  failed?: boolean;
  level?: 2 | 3 | 4;
  /** Its Try Again (TryAgain.tsx), where what failed may come the next time. */
  again?: ReactNode;
}) {
  const Title = `h${level}` as const;
  return (
    <div className="analytics-empty" role={failed ? 'alert' : undefined}>
      <Title>{title}</Title>
      <p>{detail}</p>
      {again && <p>{again}</p>}
    </div>
  );
}

/** The filter row (`filterRow`): the scope, the years with their Reset, Group by, and the presets. */
function Filters({
  ask,
  answer,
  context,
  scopes,
  onChange,
}: {
  ask: CorpusAsk;
  answer: CorpusAnswer | undefined;
  context: AnalyticsContext;
  scopes: Parameters<typeof scopeGroups>[1];
  onChange: (fields: Partial<CorpusSearch>) => void;
}) {
  // The scope with nothing narrowed is the volumes indexed, "All indexed volumes", as the app's bar names it here
  // (`wholeScope: .indexed`, FRUS-Explorer#2187).
  const groups = useMemo(() => scopeGroups(context, scopes, 'indexed'), [context, scopes]);
  const chosen = scopeValue(ask.scope);
  const options = groups.flatMap((group) => group.options);
  const categorical = !isDateBased(ask.axis);
  // The years asked for, the server's defaults where the address names none: never a chart still on show.
  const start = ask.from ?? context.floorYear;
  const end = ask.to ?? context.corpusMaxYear;
  const isCustom = start !== context.floorYear || end !== context.corpusMaxYear;
  const axisId = useId();

  function chooseScope(value: string) {
    const option = options.find((each) => each.value === value);
    if (!option || option.disabled) return;
    onChange(scopeFields(option.scope as AnalyticsScope | undefined));
  }

  return (
    <div className="analytics-filters">
      <ScopePicker
        label={words.scope}
        lists={groups}
        value={chosen}
        unlisted={answer?.scope.label ?? words.allIndexed}
        hint={whose(words.scopeHelp, copy.spaces.teams.countScopeHelp)}
        onChoose={chooseScope}
      />
      <YearRange
        start={start}
        end={end}
        context={context}
        disabled={categorical}
        isCustom={isCustom}
        onChange={(from, to) => onChange({ from, to })}
      />
      <div className="analytics-field">
        <label htmlFor={axisId}>{words.groupBy}</label>
        <select id={axisId} value={ask.axis} title={words.groupByHelp} onChange={(event) => onChange({ axis: event.target.value as AnalyticsAxis })}>
          {axisSections().map((section) => (
            <optgroup key={section.label} label={section.label}>
              {section.axes.map((axis) => (
                <option key={axis} value={axis}>
                  {words.axes[axis]}
                </option>
              ))}
            </optgroup>
          ))}
        </select>
      </div>
      {context.presets.length > 0 &&
        (categorical ? (
          <button type="button" disabled title={words.administrationHelp}>
            {words.administration}
          </button>
        ) : (
          <MenuButton
            label={words.administration}
            entries={context.presets.map((preset) => ({
              kind: 'item' as const,
              label: preset.label,
              onSelect: () => onChange({ from: preset.start, to: preset.end }),
            }))}
          />
        ))}
      {categorical && <p className="analytics-note">{words.categoricalNote}</p>}
    </div>
  );
}

/** The year range (`AnalyticsYearRangeBar`): two fields, each clamped as the app's are, kept when left. */
export function YearRange({
  start,
  end,
  context,
  disabled,
  isCustom,
  resetsVolumes = false,
  onChange,
  onReset,
}: {
  start: number;
  end: number;
  context: AnalyticsContext;
  disabled: boolean;
  isCustom: boolean;
  /** Whether `onReset` clears the page's volumes as well, as it does on three of the About the Series pages: Reset then says so. */
  resetsVolumes?: boolean;
  onChange: (from: number, to: number) => void;
  /** What Reset does, where it does more than restore the years (S24h's About the Series resets the scope too). */
  onReset?: () => void;
}) {
  const [draftStart, setDraftStart] = useState(String(start));
  const [draftEnd, setDraftEnd] = useState(String(end));
  // The field being edited keeps what is typed in it when the years change, as a preset or Back changes them.
  const [editing, setEditing] = useState<'start' | 'end' | undefined>(undefined);
  const [shown, setShown] = useState(`${start}-${end}`);
  if (shown !== `${start}-${end}`) {
    setShown(`${start}-${end}`);
    if (editing !== 'start') setDraftStart(String(start));
    if (editing !== 'end') setDraftEnd(String(end));
  }
  const startId = useId();
  const endId = useId();
  const range = useRef<HTMLFieldSetElement>(null);

  function keep() {
    const typedStart = Number.parseInt(draftStart, 10);
    const typedEnd = Number.parseInt(draftEnd, 10);
    const nextStart = Number.isFinite(typedStart) ? clampStart(typedStart, end, context.earliestYear) : start;
    const nextEnd = Number.isFinite(typedEnd) ? clampEnd(typedEnd, nextStart, context.corpusMaxYear) : end;
    setDraftStart(String(nextStart));
    setDraftEnd(String(nextEnd));
    if ((Number.isFinite(typedStart) && typedStart !== nextStart) || (Number.isFinite(typedEnd) && typedEnd !== nextEnd)) {
      announce(copy.said.yearsKept(nextStart, nextEnd));
    }
    if (nextStart !== start || nextEnd !== end) onChange(nextStart, nextEnd);
  }

  return (
    <fieldset ref={range} className="analytics-years" disabled={disabled} tabIndex={-1}>
      <legend>{words.yearRange}</legend>
      <label htmlFor={startId} className="visually-hidden">
        {words.startYear}
      </label>
      <input
        id={startId}
        type="number"
        inputMode="numeric"
        min={context.earliestYear}
        max={end}
        value={draftStart}
        onChange={(event) => setDraftStart(event.target.value)}
        onFocus={() => setEditing('start')}
        onBlur={() => {
          setEditing(undefined);
          keep();
        }}
        onKeyDown={(event) => {
          if (event.key === 'Enter') keep();
        }}
      />
      <span aria-hidden="true">–</span>
      <label htmlFor={endId} className="visually-hidden">
        {words.endYear}
      </label>
      <input
        id={endId}
        type="number"
        inputMode="numeric"
        min={start}
        max={context.corpusMaxYear}
        value={draftEnd}
        onChange={(event) => setDraftEnd(event.target.value)}
        onFocus={() => setEditing('end')}
        onBlur={() => {
          setEditing(undefined);
          keep();
        }}
        onKeyDown={(event) => {
          if (event.key === 'Enter') keep();
        }}
      />
      {isCustom && (
        <button
          type="button"
          className="link"
          title={resetsVolumes ? words.resetHelpVolumes : words.resetHelp}
          onClick={() => {
            // The button goes with the years it resets: the keyboard stays with the range, not in a field, which would keep
            // what is in it.
            range.current?.focus();
            if (onReset) onReset();
            else onChange(context.floorYear, context.corpusMaxYear);
          }}
        >
          {words.reset}
        </button>
      )}
    </fieldset>
  );
}

/** The toolbar's chart controls: Measure and Values on the axes they apply to, the curve, the colours, Export. */
function Options({
  ask,
  answer,
  busy,
  colorCounts,
  fitLine,
  onChange,
  onExport,
}: {
  ask: CorpusAsk;
  answer: CorpusAnswer | undefined;
  /** Whether the chart on show is the last one, while the one asked for is computed. */
  busy: boolean;
  colorCounts: number[];
  fitLine: boolean;
  onChange: (fields: Partial<CorpusSearch>) => void;
  onExport: (format: 'csv' | 'png' | 'svg') => void;
}) {
  // By Year and By Decade only, the axes with a per-period series (`measureApplies`, `normalizationApplies`).
  const periodic = ask.axis === 'byYear' || ask.axis === 'byDecade';
  const dated = isDateBased(ask.axis);
  const canExport = answer?.state === 'chart';
  // A figure draws the chart on show, so it waits for the one asked for; the CSV is the server's, of the request.
  const canDraw = canExport && !busy;
  const colorsId = useId();

  function measure(value: AnalyticsMeasure) {
    store(storageKeys.measure, value);
    onChange({ measure: value });
  }

  function values(value: AnalyticsValues) {
    store(storageKeys.values, value);
    onChange({ values: value });
  }

  return (
    <div className="analytics-options">
      {periodic && (
        <Segmented
          legend={words.measure}
          help={words.measureHelp}
          name="measure"
          value={ask.measure}
          disabled={answer !== undefined && !answer.measure.available}
          choices={[
            { value: 'documents', label: words.documents },
            { value: 'occurrences', label: words.occurrences },
          ]}
          onChange={(value) => measure(value as AnalyticsMeasure)}
        />
      )}
      {periodic && (
        <Segmented
          legend={words.values}
          help={words.valuesHelp}
          name="values"
          value={ask.values}
          disabled={answer !== undefined && !answer.values.enabled}
          choices={[
            { value: 'raw', label: words.raw },
            { value: 'percentOfDocuments', label: words.percent },
          ]}
          onChange={(value) => values(value as AnalyticsValues)}
        />
      )}
      {/* By Day draws a point for each day, where the other charts over time draw bars (`curveHelp(_:)`). */}
      <label className="analytics-check" title={ask.axis === 'byDay' ? words.fitLineHelpPoints : words.fitLineHelp}>
        <input type="checkbox" checked={fitLine} disabled={!dated} onChange={(event) => onChange({ fit: event.target.checked ? undefined : 'off' })} />
        {words.fitLine}
      </label>
      <div className="analytics-field">
        <label htmlFor={colorsId}>{words.colors}</label>
        <select
          id={colorsId}
          value={ask.colors}
          disabled={!dated}
          title={words.colorsHelp}
          onChange={(event) => {
            store(storageKeys.colors, event.target.value);
            onChange({ colors: Number(event.target.value) });
          }}
        >
          {colorCounts.map((count) => (
            <option key={count} value={count}>
              {count}
            </option>
          ))}
        </select>
      </div>
      <MenuButton
        label={words.export}
        accessibleLabel={words.export}
        hint={words.exportHelp}
        entries={[
          { kind: 'item', label: words.exportCSV, onSelect: () => onExport('csv'), disabled: !canExport },
          // The app exports a figure of the date axes alone (`canExportFigure`).
          { kind: 'item', label: words.exportPNG, onSelect: () => onExport('png'), disabled: !canDraw || !dated },
          { kind: 'item', label: words.exportSVG, onSelect: () => onExport('svg'), disabled: !canDraw || !dated },
        ]}
      />
    </div>
  );
}

/** A segmented control, a group of radios, as the app's segmented pickers are to a screen reader. */
export function Segmented({
  legend,
  help,
  name,
  value,
  disabled,
  choices,
  onChange,
}: {
  legend: string;
  help: string;
  name: string;
  value: string;
  disabled: boolean;
  choices: { value: string; label: string }[];
  onChange: (value: string) => void;
}) {
  return (
    <fieldset className="segmented" disabled={disabled} title={help}>
      <legend>{legend}</legend>
      {choices.map((choice) => (
        <label key={choice.value}>
          <input type="radio" name={name} value={choice.value} checked={value === choice.value} onChange={() => onChange(choice.value)} />
          {choice.label}
        </label>
      ))}
    </fieldset>
  );
}

/** The chart and its table, beside each other, with the legend, the footnote and the notes. */
function Chart({ answer, ask, fitLine, dark, busy }: { answer: CorpusAnswer; ask: CorpusAsk; fitLine: boolean; dark: boolean; busy: boolean }) {
  const navigate = useNavigate();
  const spec = useMemo(() => corpusSpec(answer, { fitLine, dark }), [answer, fitLine, dark]);
  const categorical = answer.axis === 'bySubseries' || answer.axis === 'byVolume';
  const headingId = useId();

  /** A breakdown's bar opens its documents in Search, with the notes and summaries off (#1306). */
  function searchOf(volumeIds: string[]) {
    return { keywords: ask.term, volumeIds, includeNotes: false as const, includeSummaries: false as const };
  }

  return (
    <section className="analytics-result" aria-labelledby={headingId} aria-busy={busy || undefined}>
      {answer.measure.notice && (
        <p className="analytics-notice" role="note">
          <span aria-hidden="true">ⓘ </span>
          {answer.measure.notice}
        </p>
      )}
      <h2 id={headingId}>{answer.figureTitle}</h2>
      <div className="analytics-pane">
        <div className="analytics-figure">
          {answer.series.length > 0 && (
            <ul className="analytics-legend" aria-label={words.legend}>
              {answer.series.map((series, index) => (
                <li key={series.key}>
                  <span className="swatch" style={{ background: seriesColor(series.key, index) }} aria-hidden="true" />
                  <span className="name">{series.title}</span> <span className="total">{series.totalLabel}</span>
                </li>
              ))}
            </ul>
          )}
          {answer.notice ? (
            <div className="analytics-empty">
              <h3>{answer.notice.title}</h3>
              <p>{answer.notice.detail}</p>
            </div>
          ) : (
            <Suspense fallback={<div className="analytics-chart" aria-hidden="true" />}>
              <VegaChart
                spec={spec}
                label={words.chartDescription(answer.figureTitle)}
                onChoose={
                  categorical
                    ? (datum) => {
                        const bar = answer.bars[Number(datum.index)];
                        if (bar) void navigate({ to: '/search', search: searchOf(bar.volumeIds) });
                      }
                    : undefined
                }
              />
            </Suspense>
          )}
          {answer.normalizationCaption && <p className="analytics-caption">{answer.normalizationCaption}</p>}
          {categorical && <p className="analytics-caption">{words.drillHint}</p>}
          {answer.footnote && (
            <p className="analytics-footnote">
              {answer.footnote}
              {answer.allYearsTotal && <span className="analytics-total"> · {answer.allYearsTotal}</span>}
            </p>
          )}
          {answer.wholeDecades && <p className="analytics-caption">{answer.wholeDecades}</p>}
        </div>
        {/* A region the keyboard reaches, since a long table scrolls within it. */}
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
                <tr key={`${row[1]}-${index}`}>
                  {row.map((cell, column) => (
                    <td key={column}>
                      {column === 1 && categorical && answer.bars[index] ? (
                        <Link to="/search" search={searchOf(answer.bars[index].volumeIds)}>
                          {cell}
                        </Link>
                      ) : (
                        cell
                      )}
                    </td>
                  ))}
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      </div>
    </section>
  );
}
