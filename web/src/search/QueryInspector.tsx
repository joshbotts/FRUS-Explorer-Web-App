// The Query Inspector (SPEC, Search): what the text in the search box compiles to and what each of
// its terms matches, shown as the Mac's strip shows it while the reader types, between the filters
// and the results; and the search window's view of a search that found nothing, which names the term
// responsible. The server runs the kit's QueryInspector over the served index: its cheap pass each
// time the text or a filter settles, each term counted within the filters when the reader asks, and,
// for a search that found nothing, each term searched alone.
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { useEffect, useId, useRef, useState } from 'react';
import { inspectQuery } from '../api/endpoints';
import type { FormValue } from '../api/form';
import type { InspectedTerm, QueryInspection, SearchOperand, UserTag } from '../api/types';
import { copy } from '../copy';
import { useAnswerSaid } from '../shell/announce';
import { filterFields, type SearchState } from './searchState';
import { searchFailure } from './tagRules';

/** How long the strip waits for the text or a filter to settle before it asks again, as the Mac's controller waits. */
export const inspectorDelay = 300;

/**
 * The inspector's fields for a search with `text` in the box: the search's filters, and the text
 * trimmed, left out when nothing is left, as the Mac reads its field for the inspector and for the
 * search that ran.
 */
export function inspectorFields(state: SearchState, text: string): Record<string, FormValue> {
  const trimmed = text.trim();
  return { ...filterFields(state), keywords: trimmed === '' ? undefined : trimmed };
}

/** Whether `fields` hold anything to inspect: text, or a filter that might run without it. */
function holdsAnything(fields: Record<string, FormValue>): boolean {
  return Object.values(fields).some((value) => value !== undefined);
}

/** `value`, once it has stood for `delay` milliseconds. */
function useSettled(value: string, delay: number): string {
  const [settled, setSettled] = useState(value);
  useEffect(() => {
    if (value === settled) return;
    const timer = setTimeout(() => setSettled(value), delay);
    return () => clearTimeout(timer);
  }, [value, settled, delay]);
  return settled;
}

/**
 * The strip, for the search the box and the filters say now. It appears when the kit has something
 * to say: an expression, a search of filters alone, or a refusal. The account on show stays while the
 * next is asked for, though not one from before the box was emptied, and the scoped counts go when
 * the text or a filter changes, as on the Mac.
 */
export function QueryInspectorStrip({
  fields,
  tagIds,
  userTags,
  expanded,
  onExpandedChange,
}: {
  fields: Record<string, FormValue>;
  /** The tags the search filters by, and the space's, while they are known: counts refused for one that's gone say so. */
  tagIds: readonly string[] | undefined;
  userTags: readonly UserTag[] | undefined;
  /** Whether the term detail is shown, which the search entry keeps from search to search. */
  expanded: boolean;
  onExpandedChange: (expanded: boolean) => void;
}) {
  const settled = useSettled(JSON.stringify(fields), inspectorDelay);
  const asked = JSON.parse(settled) as Record<string, FormValue>;
  const anything = holdsAnything(asked);
  const cheap = useQuery({ ...inspectQuery(asked), enabled: anything, placeholderData: keepPreviousData });
  // An emptied box hides the strip, and the account it hid does not stand in for the next query's.
  const [emptied, setEmptied] = useState(!anything);
  if (!anything && !emptied) setEmptied(true);
  if (anything && emptied && cheap.data !== undefined && !cheap.isPlaceholderData) setEmptied(false);
  const [countedFor, setCountedFor] = useState<string | null>(null);
  if (countedFor !== null && countedFor !== settled) setCountedFor(null);
  const counting = countedFor === settled;
  const counted = useQuery({ ...inspectQuery(asked, { scopedCounts: true }), enabled: anything && counting });
  const toggle = useRef<HTMLButtonElement>(null);
  const detailId = useId();
  useAnswerSaid(countedFor ?? '', counting && counted.isSuccess ? copy.said.counted : undefined);

  const shown = emptied && cheap.isPlaceholderData ? undefined : cheap.data?.inspection;
  const inspection = (counting ? counted.data?.inspection : undefined) ?? shown;
  if (!anything || !inspection?.showsStrip) return null;
  const toggleLabel = expanded ? copy.inspector.hideDetail : copy.inspector.showDetail;

  function countInScope() {
    // Asked again after a count that failed; otherwise asked for the first time.
    if (counting) void counted.refetch();
    else setCountedFor(settled);
    // The offer goes once it is taken, so focus stays in the strip.
    toggle.current?.focus();
  }

  return (
    <section className="query-inspector" aria-label={copy.inspector.label}>
      <div className="inspector-head">
        <Expression inspection={inspection} />
        <button
          ref={toggle}
          type="button"
          className="inspector-toggle"
          aria-expanded={expanded}
          aria-controls={expanded ? detailId : undefined}
          aria-label={toggleLabel}
          title={toggleLabel}
          onClick={() => onExpandedChange(!expanded)}
        >
          <span aria-hidden="true">{expanded ? '▴' : '▾'}</span>
        </button>
      </div>
      {expanded && (
        <div id={detailId} className="inspector-detail">
          {inspection.showsTermRows && (
            <>
              <ul className="inspector-terms">
                {inspection.operands.map((term, index) => (
                  <TermRow key={`term-${index}`} term={term} />
                ))}
                {inspection.notApplied.map((operand, index) => (
                  <NotAppliedRow key={`left-out-${index}`} operand={operand} detail={inspection.words.notAppliedDetail} />
                ))}
              </ul>
              <p className="caption" role="status">
                {counting && counted.isFetching ? copy.inspector.counting : ''}
              </p>
              {counting && counted.isError && !counted.isFetching && (
                <p className="error" role="alert">
                  {searchFailure(counted.error, tagIds, userTags)}
                </p>
              )}
              {!(counting && counted.isFetching) && inspection.hasUncountedOperands && (
                <button type="button" className="link-button" onClick={countInScope}>
                  {copy.inspector.countInScope}
                </button>
              )}
            </>
          )}
          <p className="caption">{inspection.words.denominator}</p>
        </div>
      )}
    </section>
  );
}

/**
 * The expression row, which never collapses: MATCH and the expression, with the caption for one
 * narrower than typed and the one for documents and the reader's own writing searched with
 * different expressions, as Search in's chips can make them; or, with no expression, the one line
 * that says why. Each sentence is the kit's, as the server sends it by the Mac's rules.
 */
function Expression({ inspection }: { inspection: QueryInspection }) {
  const displayed = inspection.expression?.displayed;
  const { noExpression, approximateCaption, expressionsDiffer } = inspection.words;
  if (displayed !== undefined) {
    return (
      <div className="inspector-expression">
        <p>
          <MicroTag>{copy.inspector.matchTag}</MicroTag> <code>{displayed}</code>
        </p>
        {approximateCaption !== undefined && <p className="caption">{approximateCaption}</p>}
        {expressionsDiffer !== undefined && <p className="caption">{expressionsDiffer}</p>}
      </div>
    );
  }
  return noExpression === undefined ? null : <p className="inspector-expression caption">{noExpression}</p>;
}

/** A term the search uses: its text and tags, what the index counts of it, and a warning when its stem widens it. */
function TermRow({ term }: { term: InspectedTerm }) {
  const { operand } = term;
  return (
    <li>
      <span className="inspector-term">{operand.text}</span>
      {operand.isNegated && (
        <>
          {' '}
          <MicroTag>{copy.inspector.excludedTag}</MicroTag>
        </>
      )}
      {operand.isExactApplied && (
        <>
          {' '}
          <MicroTag>{copy.inspector.exactTag}</MicroTag>
        </>
      )}
      {term.showsStructuredTag && (
        <>
          {' '}
          <MicroTag>{copy.inspector.structuredTag}</MicroTag>
        </>
      )}{' '}
      <span className="caption inspector-line">{term.countLine}</span>
      {term.stemWarning !== undefined && (
        <>
          {' '}
          <span className="inspector-warning inspector-line">
            <span aria-hidden="true">⚠ </span>
            {term.stemWarning}
          </span>
        </>
      )}
    </li>
  );
}

/** A term the query typed that the search leaves out: an exclusion with nothing to exclude from. */
function NotAppliedRow({ operand, detail }: { operand: SearchOperand; detail: string }) {
  return (
    <li className="inspector-left-out">
      <span className="inspector-term">{operand.text}</span> <MicroTag>{copy.inspector.notAppliedTag}</MicroTag>{' '}
      <span className="caption inspector-line">{detail}</span>
    </li>
  );
}

function MicroTag({ children }: { children: string }) {
  return <span className="micro-tag">{children}</span>;
}

/**
 * The view of a search that found nothing, in place of its results: the term that matched nothing
 * in the reader's scope, or why else nothing did, from each term of the search that ran, searched
 * alone under its filters. The sentences are the kit's (`ZeroResultCopy`, L122), as the server
 * words them from those counts; while the answer is on its way, or where the app gives no sentence,
 * the heading stands without one, and where the count fails, the web says so.
 */
export function ZeroResult({ state }: { state: SearchState }) {
  const blame = useQuery(inspectQuery(inspectorFields(state, state.keywords ?? ''), { emptyConjuncts: true }));
  const words = blame.data?.zeroResult;
  return (
    <div className="zero-result" aria-busy={blame.isFetching}>
      <h3>{copy.zeroResult.title}</h3>
      {words?.explanation !== undefined && <p>{words.explanation}</p>}
      {words?.denominator !== undefined && <p className="caption">{words.denominator}</p>}
      {words === undefined && blame.isError && !blame.isFetching && (
        <p className="error" role="alert">
          {copy.zeroResult.failed}
        </p>
      )}
    </div>
  );
}
