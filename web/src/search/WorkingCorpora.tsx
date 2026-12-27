// Working corpora and volume scopes in Search (S17e), as the Mac's window has them: Save as Working
// Corpus, the sheet that names a capture of the rows the search shows and says what it is, as the server
// counts it (`SaveWorkingCorpusSheet`); the banner over a search inside a corpus, whose ✕ leaves it; and
// the filter's My Working Corpora and My Volume Scopes, each row with what this server reaches of it,
// a corpus applied as the search's document gate, a scope filling the volume filter with its indexed
// members, and either refused with a warning, never searching unscoped, when the server holds none of it.
import { useQuery } from '@tanstack/react-query';
import { useId, useRef, useState } from 'react';
import type { EditorClient } from '../api/roles';
import {
  previewCapture,
  saveCorpus,
  volumeScopesQuery,
  workingCorporaQuery,
  type WorkingCorpus,
} from '../api/searchSets';
import type { UserTag } from '../api/types';
import { copy } from '../copy';
import { announce } from '../shell/announce';
import { HeldButton } from '../shell/HeldButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useEditorClient } from '../shell/role';
import { whose } from '../shell/space';
import { filterFields, type SearchState } from './searchState';
import { searchFailure } from './tagRules';

/** A corpus's name in a list, or Untitled Corpus, as `CorporaAxis.displayName` gives it. */
export function corpusName(corpus: Pick<WorkingCorpus, 'name'>): string {
  return corpus.name === '' ? copy.corpora.untitled : corpus.name;
}

/** The Save Working Corpus sheet, over what the server would capture of the search's rows less `reviewed`. */
export function SaveCorpusDialog({
  editor: client,
  state,
  userTags,
  reviewed,
  engine = 'keywords',
  within,
  onClose,
}: {
  editor: EditorClient;
  state: SearchState;
  /** The space's tags, while they are known: a search refused for one that's gone is said to be. */
  userTags: readonly UserTag[] | undefined;
  reviewed: readonly string[];
  /** The engine the rows were found through: a search by meaning's list is saved as its own capture (S27d). */
  engine?: 'keywords' | 'meaning';
  /** The list a layer's rows ran inside, which the capture saves (S27e). */
  within?: string;
  onClose: () => void;
}) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const body = useRef<HTMLDivElement>(null);
  const [name, setName] = useState('');
  const [busy, setBusy] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const preview = useQuery({
    queryKey: ['capturePreview', filterFields(state), reviewed, engine, within],
    queryFn: () => previewCapture(client, state, reviewed, engine, within),
    staleTime: 0,
    retry: false,
  });
  const corpora = useQuery(workingCorporaQuery);
  const trimmed = name.trim();
  // A warning, not a block: names are not unique, as the Mac's are not.
  const duplicate = trimmed !== '' && (corpora.data?.items ?? []).some((corpus) => corpus.name === trimmed);
  const captured = preview.data;
  const canSave = trimmed !== '' && captured !== undefined && captured.documentCount > 0 && !busy;

  function close() {
    body.current?.closest('dialog')?.close();
  }

  async function save() {
    if (!canSave) return;
    setBusy(true);
    setFailure(null);
    try {
      await saveCorpus(client, trimmed, state, reviewed, engine, within);
      closeAtOnce(close);
      announce(copy.said.saved(trimmed));
    } catch (error) {
      setBusy(false);
      setFailure(searchFailure(error, state.userTagIds, userTags));
    }
  }

  return (
    <Modal className="save-corpus" labelledBy={headingId} initial={field} onCancel={close} onClose={onClose}>
      <div ref={body}>
        <h2 id={headingId} tabIndex={-1}>
          {copy.corpora.saveTitle}
        </h2>
        <form
          onSubmit={(event) => {
            event.preventDefault();
            void save();
          }}
        >
          <h3>{copy.corpora.nameHeader}</h3>
          <input
            ref={field}
            type="text"
            value={name}
            aria-label={copy.corpora.nameHeader}
            placeholder={copy.corpora.namePlaceholder}
            onChange={(event) => setName(event.target.value)}
          />
          {duplicate && <p className="warning">{whose(copy.corpora.duplicate, copy.spaces.teams.corpusDuplicate)}</p>}
        </form>
        <h3>{copy.corpora.captured}</h3>
        {preview.isError ? (
          <p className="error" role="alert">
            {searchFailure(preview.error, state.userTagIds, userTags)}
          </p>
        ) : captured === undefined ? (
          <p role="status">{copy.corpora.preparing}</p>
        ) : (
          <>
            <dl className="captured">
              <dt>{copy.corpora.documents}</dt>
              <dd>{captured.documentCount.toLocaleString('en-US')}</dd>
              {captured.sourceQuery && (
                <>
                  <dt>{copy.corpora.from}</dt>
                  <dd>{captured.sourceQuery}</dd>
                </>
              )}
              {captured.narrowing.length > 0 && (
                <>
                  <dt>{copy.corpora.narrowedBy}</dt>
                  <dd>{captured.narrowing.join('; ')}</dd>
                </>
              )}
              <dt>{copy.corpora.indexedNow}</dt>
              <dd>{captured.indexedVolumeCount.toLocaleString('en-US')}</dd>
            </dl>
            {captured.truncationWarning && <p className="warning">⚠ {captured.truncationWarning}</p>}
            {captured.checklistWarning && <p className="warning">{captured.checklistWarning}</p>}
          </>
        )}
        <p className="note">{copy.corpora.footer}</p>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.corpora.cancel}
          </button>
          <HeldButton type="button" off={!canSave} onClick={() => void save()}>
            {copy.corpora.saveButton}
          </HeldButton>
        </div>
      </div>
    </Modal>
  );
}

/** The applied working corpus, named over the results it governs, with the ✕ that leaves it. */
export function CorpusBanner({ state, onLeave }: { state: SearchState; onLeave: () => void }) {
  const corpora = useQuery(workingCorporaQuery);
  if (state.workingCorpusId === undefined) return null;
  const corpus = corpora.data?.items.find((item) => item.id === state.workingCorpusId);
  return (
    <div className="corpus-banner" role="group" aria-label={whose(copy.corpora.filterTitle, copy.spaces.teams.corpora)}>
      <span aria-hidden="true">▤ </span>
      <span className="name">{corpus ? copy.corpora.inside(corpusName(corpus)) : copy.corpora.insideUnknown}</span>
      <button type="button" className="chip" title={copy.corpora.leaveHelp} aria-label={copy.corpora.leave} onClick={onLeave}>
        ×
      </button>
    </div>
  );
}

/**
 * My Working Corpora, among the filters: each of the user's corpora, by name, with what this server
 * reaches of it and where it came from, applied by a click, or refused with a warning when the server
 * holds none of it, as an empty gate would read as no matches; the applied one checked, and Clear.
 */
export function CorpusFilter({
  state,
  update,
  onCleared,
}: {
  state: SearchState;
  update: (changes: Partial<SearchState>) => void;
  /** Called when Clear has left the corpus, and so removed itself. */
  onCleared: () => void;
}) {
  const editor = useEditorClient();
  const corpora = useQuery(workingCorporaQuery);
  const [warning, setWarning] = useState<string | null>(null);
  const items = [...(corpora.data?.items ?? [])].sort((a, b) => a.name.localeCompare(b.name, 'en-US'));
  if (items.length === 0) return null;
  const applied = items.find((corpus) => corpus.id === state.workingCorpusId);
  const summary = applied
    ? [copy.corpora.inside(corpusName(applied)), applied.sourceDescription].filter(Boolean).join(' · ')
    : copy.search.myTagsSummary(0);
  return (
    <details className="corpus-filter">
      <summary>
        {whose(copy.corpora.filterTitle, copy.spaces.teams.corpora)} <span className="count">{summary}</span>
      </summary>
      <ul>
        {items.map((corpus) => {
          const isApplied = corpus.id === state.workingCorpusId;
          return (
            <li key={corpus.id}>
              <button
                type="button"
                aria-pressed={isApplied}
                onClick={() => {
                  // Refused rather than an empty gate, which would read as no matches for the query.
                  if (corpus.coverage && corpus.coverage.indexedCount === 0) {
                    setWarning(corpus.id);
                    return;
                  }
                  setWarning(null);
                  update({ workingCorpusId: corpus.id });
                }}
              >
                <span className="name">
                  {corpusName(corpus)}
                  {isApplied && <span aria-hidden="true"> ✓</span>}
                </span>
                {corpus.coverage && (
                  <span className={corpus.coverage.isComplete ? 'caption' : 'caption warning'}>
                    {copy.corpora.coverage(corpus.coverage.indexedCount, corpus.coverage.totalCount)}
                  </span>
                )}
                {corpus.sourceDescription && <span className="caption">{corpus.sourceDescription}</span>}
              </button>
              {warning === corpus.id && (
                <p className="warning" role="alert">
                  ⚠ {copy.corpora.noneIndexed(corpusName(corpus))}
                </p>
              )}
            </li>
          );
        })}
      </ul>
      {state.workingCorpusId !== undefined && (
        <button
          type="button"
          className="destructive"
          onClick={() => {
            update({ workingCorpusId: undefined });
            onCleared();
          }}
        >
          {copy.corpora.clear}
        </button>
      )}
      <p className="caption">{editor ? copy.corpora.filterFooter : copy.spaces.viewer.corporaFilterFooter}</p>
    </details>
  );
}

/**
 * My Volume Scopes, among the filters: each of the user's scopes, by name, with how many of its
 * volumes this server indexes, applied by a click, which fills the volume filter with those, as the
 * kit resolves a scope; or refused with a warning when the server indexes none of them.
 */
export function ScopeFilter({ update }: { update: (changes: Partial<SearchState>) => void }) {
  const editor = useEditorClient();
  const scopes = useQuery(volumeScopesQuery);
  const [warning, setWarning] = useState<string | null>(null);
  const items = [...(scopes.data?.items ?? [])].sort((a, b) => a.name.localeCompare(b.name, 'en-US'));
  if (items.length === 0) return null;
  return (
    <details className="scope-filter">
      <summary>
        {whose(copy.scopes.filterTitle, copy.spaces.teams.scopes)} <span className="count">{copy.search.myTagsSummary(items.length)}</span>
      </summary>
      <ul>
        {items.map((scope) => {
          const name = scope.name === '' ? copy.scopes.untitled : scope.name;
          return (
            <li key={scope.id}>
              <button
                type="button"
                title={copy.scopes.applyHint}
                onClick={() => {
                  if (scope.indexedResolution === 'resolved' && scope.indexedVolumeIds) {
                    setWarning(null);
                    update({ volumeIds: scope.indexedVolumeIds });
                  } else {
                    setWarning(scope.id);
                  }
                }}
              >
                <span className="name">{name}</span>
                <span className="caption">
                  {scope.indexedVolumeIds
                    ? copy.scopes.indexedOf(scope.indexedVolumeIds.length, scope.volumeIds.length)
                    : copy.scopes.noneIndexedRow}
                </span>
              </button>
              {warning === scope.id && (
                <p className="warning" role="alert">
                  ⚠ {copy.scopes.noneIndexed(name)}
                </p>
              )}
            </li>
          );
        })}
      </ul>
      <p className="caption">{editor ? copy.scopes.filterFooter : copy.spaces.viewer.scopesFilterFooter}</p>
    </details>
  );
}
