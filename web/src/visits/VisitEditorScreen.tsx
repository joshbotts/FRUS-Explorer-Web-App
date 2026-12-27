// An Archives Visit's editor (PLAN's S30c), at /visits/$planId, as the app's `ArchiveVisitEditorView` draws it: its name,
// committed on Return or on leaving the field, never at each key, an empty one put back; About research targets; the More
// menu's Priority Tiers…, Duplicate, Re-seed from Project while the plan's project exists, and Delete; and its two tabs.
// Targets: the kit's count of what derives, a warning when this server lacks some of the documents, the four filters, then
// each repository's section with its verified links, "Still at the Department of State" with what it says of its records,
// and "Confirm before you travel", each target's lines, its tier's control and its menu, Edit Note… and Include or Exclude,
// its seedings under a disclosure, eight of each list until its Show all button is pressed, and the stored targets a change
// has orphaned or another row is shown over, each with Remove Stored Target, which asks first. Documents: each seed with its
// two switches, or the caption where a half is absent, Open Document and Remove. The tiers' sheet adds, renames, moves by a
// step and deletes tiers. Every write is the server's, by the kit's rules, and answers the plan as it then stands. From
// PLAN's S30d the toolbar's Export packet, disabled for a plan with no documents, opens the packet's sheet over the plan
// (PacketSheet.tsx).
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { getRouteApi, Link, useNavigate } from '@tanstack/react-router';
import { type ReactNode, useEffect, useId, useRef, useState } from 'react';
import { ApiError, errorMessage } from '../api/client';
import {
  addTier,
  deleteTier,
  duplicateVisit,
  editVisit,
  moveTier,
  relabelTier,
  removeSeed,
  removeStoredTarget,
  reseedVisit,
  targetSeedingsQuery,
  visitQuery,
  writeSeed,
  writeTarget,
  type VisitPlan,
  type VisitSection,
  type VisitSeed,
  type VisitStoredTarget,
  type VisitTarget,
  type VisitTier,
} from '../api/visits';
import { copy } from '../copy';
import { insideQuotes } from '../quotes';
import { announce, useAnswerSaid } from '../shell/announce';
import { focusIsLost, handBack, restoreFocus } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { MenuButton, type MenuEntry } from '../shell/MenuButton';
import { useSentOnLeaving } from '../shell/leaving';
import { closeAtOnce, Modal } from '../shell/Modal';
import { useVersionRead } from '../shell/recordChanged';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { refusalOfWords, useWhoseWords } from '../shell/whoseWords';
import { PacketSheet } from './PacketSheet';
import { DeleteVisitDialog } from './VisitsScreen';
import {
  citationRuns,
  citationText,
  claimCountsLine,
  freshFilters,
  hasActiveFilters,
  noFilters,
  noTargetsExplanation,
  planCoverage,
  removeStoredMessage,
  seedHalves,
  seedingList,
  seedingRowLimit,
  shownSeedings,
  tierName,
  visibleSections,
  type ClaimFilter,
  type SeedHalf,
  type SeedingKind,
  type TargetFilters,
} from './visitRules';

const editorRoute = getRouteApi('/visits/$planId');

type Dialog =
  | { kind: 'note'; key: string; label: string; note: string }
  | { kind: 'removeStored'; key: string; label: string; partOf: string | null }
  | { kind: 'delete' }
  | { kind: 'tiers' }
  | { kind: 'topic'; question: string; current: string }
  | { kind: 'packet' };

/** The targets' lists the reader has asked for whole (`SeedingLists`), each by its `seedingList` name, and what adds one. */
interface WholeLists {
  has: (list: string) => boolean;
  add: (list: string) => void;
}

export function VisitEditorScreen() {
  const { planId } = editorRoute.useParams();
  const client = useQueryClient();
  const navigate = useNavigate();
  const query = useQuery(visitQuery(planId));
  const plan = query.data;
  const gone = query.error instanceof ApiError && query.error.code === 'VISIT_NOT_FOUND';
  useDocumentTitle(plan ? plan.displayName : copy.visits.editorTitle);
  useHeadingReady(!query.isPending);
  const [tab, setTab] = useState<'targets' | 'documents'>('targets');
  const [filters, setFilters] = useState<TargetFilters>(noFilters);
  const [failure, setFailure] = useState<string | null>(null);
  const [status, setStatus] = useState<string | null>(null);
  const [dialog, setDialog] = useState<Dialog | null>(null);
  const [showInfo, setShowInfo] = useState(false);
  // A list opened whole stays so while the editor is open, through its row's closing and a filter that hides it.
  const [opened, setOpened] = useState<ReadonlySet<string>>(() => new Set());
  const whole: WholeLists = { has: (list) => opened.has(list), add: (list) => setOpened((lists) => new Set([...lists, list])) };
  const returnFocus = useRef<{ button: HTMLElement; place: number } | null>(null);
  /** The target whose control a write was chosen from, whose row the answer may move or a filter may hide. */
  const restore = useRef<{ key: string; control: 'tier' | 'menu' } | null>(null);
  const tabsName = useId();
  const infoId = useId();

  // A write's answer can sort its target elsewhere, which moves its row and drops the focus it held, or hide it under a
  // filter: focus goes back to the control it was chosen from, wherever the row now sits, else to the filters.
  useEffect(() => {
    const wanted = restore.current;
    if (!wanted || !plan) return;
    restore.current = null;
    const active = document.activeElement;
    if (active && active !== document.body && active.isConnected) return;
    const row = [...document.querySelectorAll<HTMLElement>('li[data-target]')].find((item) => item.dataset.target === wanted.key);
    const control = row?.querySelector<HTMLElement>(wanted.control === 'tier' ? '.visit-tier-menu > button' : '.visit-target-menu > button');
    (control ?? document.querySelector<HTMLElement>('.visit-filters select') ?? document.querySelector<HTMLElement>('main h1'))?.focus();
  }, [plan]);

  // Filters can go stale between answers: a deleted tier, a repository that no longer derives (the app's reset).
  const fresh = plan ? freshFilters(filters, plan) : filters;
  if (fresh !== filters) setFilters(fresh);

  /** Says `text` in the line under the toolbar, again when it is what it last said. */
  function tell(text: string) {
    setStatus(null);
    requestAnimationFrame(() => setStatus(text));
  }

  /** Runs one of the editor's writes, saying why when it fails, as `says` has it. */
  async function run(write: () => Promise<unknown>, refused?: (error: unknown) => void, says = errorMessage) {
    setFailure(null);
    try {
      await write();
    } catch (error) {
      restore.current = null;
      refused?.(error);
      setFailure(says(error));
    }
  }

  /** A target's write, chosen from its `control`, to which focus goes back once the answer has drawn the list. */
  function writeTo(key: string, write: { tierId: string | null } | { included: boolean }, control: 'tier' | 'menu') {
    restore.current = { key, control };
    return run(() => writeTarget(client, planId, key, write));
  }

  /** The stored targets' menus, in their order. */
  const storedMenus = () => [...document.querySelectorAll<HTMLElement>('.visit-stored .visit-target-menu > button')];

  function open(next: Dialog) {
    const button = document.activeElement instanceof HTMLElement ? document.activeElement : null;
    returnFocus.current = button && { button, place: storedMenus().indexOf(button) };
    setDialog(next);
  }

  function closeDialog() {
    setDialog(null);
    const back = returnFocus.current;
    returnFocus.current = null;
    // A stored target removed has taken its row's menu with it: the next one's takes the focus, or the one before it, else
    // the filters.
    handBack(() => {
      if (back?.button.isConnected) return back.button;
      const menus = storedMenus();
      const place = back?.place ?? -1;
      return (
        menus[place] ??
        menus[place - 1] ??
        document.querySelector<HTMLElement>('.visit-filters select') ??
        document.querySelector<HTMLElement>('main h1')
      );
    });
  }

  if (gone) {
    return (
      <section className="screen research visit-editor">
        <h1 tabIndex={-1}>{copy.visits.editorTitle}</h1>
        <p className="error" role="alert">
          {copy.visits.gone}
        </p>
        <BackToList />
      </section>
    );
  }

  const tierEntries = (onTier: (tierId: string | null) => void): MenuEntry[] =>
    plan
      ? [
          { kind: 'item', label: copy.visits.unprioritized, onSelect: () => onTier(null) },
          ...plan.tiers.map((tier): MenuEntry => ({ kind: 'item', label: tier.displayName, onSelect: () => onTier(tier.id) })),
          { kind: 'separator' },
          { kind: 'item', label: copy.visits.tiers, onSelect: () => open({ kind: 'tiers' }) },
        ]
      : [];

  return (
    <section className="screen research visit-editor">
      <nav className="breadcrumb" aria-label={copy.visits.title}>
        <BackToList />
      </nav>
      <h1 tabIndex={-1}>{copy.visits.editorTitle}</h1>
      {query.isError ? (
        <p className="error" role="alert">
          {errorMessage(query.error)}
        </p>
      ) : !plan ? (
        <p role="status">{copy.visits.deriving}</p>
      ) : (
        <>
          <NameField
            plan={plan}
            onRename={(name, version, refused) => run(() => editVisit(client, plan.id, { name }, version), refused, refusalOfWords)}
            onHeld={() => setFailure(copy.whosePage.keptTyped)}
          />
          <div className="visit-toolbar">
            {/* Every Export packet control reads one rule: a plan with no documents has nothing to export. */}
            <HeldButton type="button" title={copy.visits.exportPacketHelp} off={plan.documents.length === 0} onClick={() => open({ kind: 'packet' })}>
              {copy.visits.exportPacket}
            </HeldButton>
            <button
              type="button"
              aria-expanded={showInfo}
              aria-controls={infoId}
              title={copy.visits.aboutHelp}
              onClick={() => setShowInfo((shown) => !shown)}
            >
              {copy.visits.about}
            </button>
            <MenuButton
              label={copy.visits.more}
              entries={[
                { kind: 'item', label: copy.visits.tiers, onSelect: () => open({ kind: 'tiers' }) },
                {
                  kind: 'item',
                  label: copy.visits.duplicate,
                  onSelect: () =>
                    void run(async () => {
                      const copied = await duplicateVisit(client, plan.id);
                      tell(copy.visits.duplicated(copied.displayName));
                    }),
                },
                ...(plan.project
                  ? [
                      {
                        kind: 'item' as const,
                        label: copy.visits.reseed,
                        onSelect: () =>
                          void run(async () => {
                            const answer = await reseedVisit(client, plan.id);
                            if (answer.topic === 'filled') tell(copy.visits.topicFilled);
                            else if (answer.topic === 'needsConfirmation') {
                              open({ kind: 'topic', question: answer.question ?? '', current: answer.current ?? '' });
                            } else announce(copy.said.reseeded);
                          }),
                      },
                    ]
                  : []),
                { kind: 'separator' },
                { kind: 'item', label: copy.visits.delete, destructive: true, onSelect: () => open({ kind: 'delete' }) },
              ]}
            />
          </div>
          {showInfo && <AboutTargets id={infoId} plan={plan} />}
          <p className="note visit-status" role="status">
            {status}
          </p>
          {failure && (
            <p className="error" role="alert">
              {failure}
            </p>
          )}
          <fieldset className="segmented visit-tabs">
            <legend className="visually-hidden">{copy.visits.tab}</legend>
            {(['targets', 'documents'] as const).map((choice) => (
              <label key={choice}>
                <input type="radio" name={tabsName} value={choice} checked={tab === choice} onChange={() => setTab(choice)} />
                {choice === 'targets' ? copy.visits.tabTargets : copy.visits.tabDocuments}
              </label>
            ))}
          </fieldset>
          {tab === 'targets' ? (
            <TargetsTab
              plan={plan}
              filters={filters}
              onFilters={setFilters}
              tierEntries={tierEntries}
              whole={whole}
              onTarget={writeTo}
              onNote={(key, label, note) => open({ kind: 'note', key, label, note })}
              onRemoveStored={(stored) =>
                open({ kind: 'removeStored', key: stored.key, label: stored.label, partOf: stored.kind === 'superseded' ? (stored.partOf ?? stored.label) : null })
              }
            />
          ) : (
            <DocumentsTab
              plan={plan}
              onSwitch={(key, write) => run(() => writeSeed(client, plan.id, key, write))}
              onRemove={(key) =>
                run(async () => {
                  const removed = plan.documents.find((seed) => seed.key === key);
                  await removeSeed(client, plan.id, key);
                  if (removed) announce(copy.said.removed(removed.header ?? removed.label));
                })
              }
            />
          )}
          {dialog?.kind === 'note' && (
            <NoteDialog
              title={copy.visits.noteTitle}
              fieldLabel={copy.visits.notePlaceholder}
              initial={dialog.note}
              onSave={(note) => writeTarget(client, plan.id, dialog.key, { note })}
              onClose={closeDialog}
            />
          )}
          {dialog?.kind === 'removeStored' && (
            <ConfirmDialog
              title={copy.visits.removeStoredTitle}
              message={removeStoredMessage(dialog.partOf)}
              confirm={copy.visits.removeStored}
              onConfirm={() => removeStoredTarget(client, plan.id, dialog.key)}
              onClose={() => {
                closeDialog();
                // Its name is the one it had as it was asked about: the plan is drawn without it by now.
                const { key, label } = dialog;
                const left = client.getQueryData(visitQuery(plan.id).queryKey)?.storedTargets ?? [];
                if (!left.some((target) => target.key === key)) announce(copy.said.removed(label));
              }}
            />
          )}
          {dialog?.kind === 'delete' && (
            <DeleteVisitDialog
              plan={plan}
              onClose={(deleted) => {
                // The screen goes with the plan: drawn again, it would ask for the plan the delete removed.
                if (deleted) void navigate({ to: '/visits' });
                else closeDialog();
              }}
            />
          )}
          {dialog?.kind === 'tiers' && <TiersDialog plan={plan} onClose={closeDialog} />}
          {dialog?.kind === 'packet' && <PacketSheet plan={plan} onClose={closeDialog} />}
          {dialog?.kind === 'topic' && (
            <TopicDialog
              question={dialog.question}
              current={dialog.current}
              onReplace={() => editVisit(client, plan.id, { inquiryText: dialog.question })}
              onClose={closeDialog}
            />
          )}
        </>
      )}
    </section>
  );
}

/** The way back to the list. Marked the current page only on its own path, which a plan's is below (PLAN's S36c). */
function BackToList() {
  return (
    <Link to="/visits" activeOptions={{ exact: true }}>
      {copy.visits.backToList}
    </Link>
  );
}

/** The name, edited as a draft: committed on Return or on leaving the field; an empty one puts the name back. */
function NameField({
  plan,
  onRename,
  onHeld,
}: {
  plan: VisitPlan;
  onRename: (name: string, version: number | undefined, refused: (error: unknown) => void) => Promise<void>;
  /** The field left with a name that isn't sent, since someone else may have typed it. */
  onHeld: () => void;
}) {
  const [draft, setDraft] = useState(plan.name);
  const [seed, setSeed] = useState(plan.name);
  // A name changed elsewhere (a rename's answer) takes the field, unless a draft is being typed over it.
  if (plan.name !== seed) {
    if (draft === seed) setDraft(plan.name);
    setSeed(plan.name);
  }
  // The version of the plan the name was read from, which a rename names (S38d): the plan's while the field shows its
  // name, kept while a draft is typed over it, so that a draft typed over another window's name is refused; then the
  // refusal's.
  const [read, refused] = useVersionRead(plan.version?.number, draft === plan.name);
  /** The name last sent, and the one refused or not sent, which stays in the field: the page left, it is not sent again. */
  const sent = useRef<string | null>(null);
  const kept = useRef<string | null>(null);
  const whose = useWhoseWords();
  function commit() {
    const trimmed = draft.trim();
    if (trimmed === '') {
      setDraft(plan.name);
    } else if (trimmed !== plan.name && whose.inDoubt()) {
      kept.current = draft;
      onHeld();
    } else if (trimmed !== plan.name) {
      sent.current = draft;
      kept.current = null;
      void onRename(draft, read, (error) => {
        kept.current = draft;
        refused(error);
      });
    }
  }
  useSentOnLeaving(
    () => {
      // Only what was typed: a name stored with a space at its end is no draft.
      if (draft !== plan.name && draft !== sent.current) commit();
    },
    () => kept.current === draft,
  );
  return (
    <form
      className="visit-name-field"
      onSubmit={(event) => {
        event.preventDefault();
        whose.claim();
        commit();
      }}
    >
      <input
        type="text"
        aria-label={copy.visits.nameA11y}
        placeholder={copy.visits.untitled}
        value={draft}
        onChange={(event) => {
          whose.claim();
          setDraft(event.target.value);
        }}
        onBlur={commit}
      />
    </form>
  );
}

/** About research targets: the claims' definitions, the never-summed rule, the corpus's sparsity and this server's. */
function AboutTargets({ id, plan }: { id: string; plan: VisitPlan }) {
  return (
    <section id={id} className="visit-info" aria-label={copy.visits.about}>
      <p>{copy.visits.infoBody}</p>
      <p className="meta">{copy.visits.infoSparsity}</p>
      {plan.sparsity && plan.sparsity.indexed > 0 && (
        <p className="meta">{copy.visits.measuredSparsity(plan.sparsity.withReferences, plan.sparsity.indexed)}</p>
      )}
    </section>
  );
}

function TargetsTab({
  plan,
  filters,
  onFilters,
  tierEntries,
  whole,
  onTarget,
  onNote,
  onRemoveStored,
}: {
  plan: VisitPlan;
  filters: TargetFilters;
  onFilters: (filters: TargetFilters) => void;
  tierEntries: (onTier: (tierId: string | null) => void) => MenuEntry[];
  whole: WholeLists;
  onTarget: (key: string, write: { tierId: string | null } | { included: boolean }, control: 'tier' | 'menu') => Promise<void>;
  onNote: (key: string, label: string, note: string) => void;
  onRemoveStored: (stored: VisitStoredTarget) => void;
}) {
  if (!plan.served) return <p className="note">{copy.visits.noIndex}</p>;
  if (plan.documents.length === 0) return <NoSeeds />;
  const sections = visibleSections(plan, filters);
  return <TargetsList plan={plan} filters={filters} onFilters={onFilters} sections={sections} tierEntries={tierEntries}
    whole={whole} onTarget={onTarget} onNote={onNote} onRemoveStored={onRemoveStored} />;
}

/** The Targets list over its sections: the summary and filters, the empty states, the sections and the stored targets. */
function TargetsList({
  plan,
  filters,
  onFilters,
  sections,
  tierEntries,
  whole,
  onTarget,
  onNote,
  onRemoveStored,
}: {
  plan: VisitPlan;
  filters: TargetFilters;
  onFilters: (filters: TargetFilters) => void;
  sections: VisitSection[];
  tierEntries: (onTier: (tierId: string | null) => void) => MenuEntry[];
  whole: WholeLists;
  onTarget: (key: string, write: { tierId: string | null } | { included: boolean }, control: 'tier' | 'menu') => Promise<void>;
  onNote: (key: string, label: string, note: string) => void;
  onRemoveStored: (stored: VisitStoredTarget) => void;
}) {
  const storedId = useId();
  const coverage = planCoverage(plan.indexedDocumentCount, plan.documentCount);
  useAnswerSaid(
    JSON.stringify(filters),
    hasActiveFilters(filters) ? copy.said.matches(sections.reduce((sum, section) => sum + section.targets.length, 0)) : '',
  );
  return (
    <>
      <div className="visit-summary">
        {plan.summary && <p className="meta">{plan.summary}</p>}
        {coverage !== null && <p className="count warning">{coverage}</p>}
        {plan.sections.length > 0 && <Filters plan={plan} filters={filters} onFilters={onFilters} />}
      </div>
      {plan.sections.length === 0 ? (
        <p className="note">{noTargetsExplanation(plan)}</p>
      ) : sections.length === 0 ? (
        <div className="visit-no-matches">
          <p className="note">{copy.visits.noMatches}</p>
          <button type="button" onClick={() => clearFilters(onFilters)}>
            {copy.visits.clearFilters}
          </button>
        </div>
      ) : (
        sections.map((section) => (
          <SectionBlock
            key={section.heading}
            section={section}
            plan={plan}
            tierEntries={tierEntries}
            whole={whole}
            onTarget={onTarget}
            onNote={onNote}
          />
        ))
      )}
      {sections.length > 0 && plan.storedTargets.length > 0 && (
        <section className="visit-section visit-stored" aria-labelledby={storedId}>
          <h2 id={storedId}>{copy.visits.storedHeader}</h2>
          <ul className="visit-targets">
            {plan.storedTargets.map((stored) => (
              <StoredRow
                key={stored.key}
                plan={plan}
                stored={stored}
                tierEntries={tierEntries((tierId) => void onTarget(stored.key, { tierId }, 'tier'))}
                onNote={() => onNote(stored.key, stored.label, stored.note ?? '')}
                onRemove={() => onRemoveStored(stored)}
              />
            ))}
          </ul>
        </section>
      )}
    </>
  );
}

/** A repository's section, or a group none serves: its heading, what the group says of its records, its verified links and its targets. */
function SectionBlock({
  section,
  plan,
  tierEntries,
  whole,
  onTarget,
  onNote,
}: {
  section: VisitSection;
  plan: VisitPlan;
  tierEntries: (onTier: (tierId: string | null) => void) => MenuEntry[];
  whole: WholeLists;
  onTarget: (key: string, write: { tierId: string | null } | { included: boolean }, control: 'tier' | 'menu') => Promise<void>;
  onNote: (key: string, label: string, note: string) => void;
}) {
  const headingId = useId();
  return (
    <section className="visit-section" aria-labelledby={headingId}>
      <h2 id={headingId}>{section.heading}</h2>
      {section.note && <p className="note">{section.note}</p>}
      {section.links.length > 0 && (
        <ul className="visit-links">
          {section.links.map((link) => (
            <li key={link.url}>
              <a href={link.url} target="_blank" rel="noreferrer">
                {link.label}
              </a>
            </li>
          ))}
        </ul>
      )}
      <ul className="visit-targets">
        {section.targets.map((target) => (
          <TargetRow
            key={target.key}
            plan={plan}
            target={target}
            tierEntries={tierEntries((tierId) => void onTarget(target.key, { tierId }, 'tier'))}
            whole={whole}
            onNote={() => onNote(target.key, target.label, target.note ?? '')}
            onIncluded={(included) => void onTarget(target.key, { included }, 'menu')}
          />
        ))}
      </ul>
    </section>
  );
}

function NoSeeds() {
  return (
    <div className="empty">
      <h2>{copy.visits.noSeedsTitle}</h2>
      <p>{copy.visits.noSeedsDetail}</p>
    </div>
  );
}

/** Every filter back to its first choice, and the focus to the first of them, since the button goes with what it clears. */
function clearFilters(onFilters: (filters: TargetFilters) => void) {
  onFilters(noFilters);
  handBack(() => document.querySelector<HTMLElement>('.visit-filters select'));
}

/** The four filters: repository, tier, where the target is named, and Included only. */
function Filters({ plan, filters, onFilters }: { plan: VisitPlan; filters: TargetFilters; onFilters: (filters: TargetFilters) => void }) {
  const tierValue = filters.tier.kind === 'tier' ? `tier:${filters.tier.id}` : filters.tier.kind;
  return (
    <fieldset className="visit-filters">
      <legend className="visually-hidden">{copy.visits.filters}</legend>
      <label>
        {copy.visits.repository}{' '}
        <select
          value={filters.repository ?? ''}
          onChange={(event) => onFilters({ ...filters, repository: event.target.value === '' ? null : event.target.value })}
        >
          <option value="">{copy.visits.all}</option>
          {plan.sections.map((section) => (
            <option key={section.heading} value={section.heading}>
              {section.heading}
            </option>
          ))}
        </select>
      </label>
      <label>
        {copy.visits.tier}{' '}
        <select
          value={tierValue}
          onChange={(event) => {
            const value = event.target.value;
            onFilters({
              ...filters,
              tier: value === 'all' || value === 'unprioritized' ? { kind: value } : { kind: 'tier', id: value.slice('tier:'.length) },
            });
          }}
        >
          <option value="all">{copy.visits.all}</option>
          {plan.tiers.map((tier) => (
            <option key={tier.id} value={`tier:${tier.id}`}>
              {tier.displayName}
            </option>
          ))}
          <option value="unprioritized">{copy.visits.unprioritized}</option>
        </select>
      </label>
      <label>
        {copy.visits.claim}{' '}
        <select value={filters.claim} onChange={(event) => onFilters({ ...filters, claim: event.target.value as ClaimFilter })}>
          <option value="all">{copy.visits.all}</option>
          <option value="drawnFrom">{copy.visits.drawnFrom}</option>
          <option value="pointedAt">{copy.visits.pointedAt}</option>
        </select>
      </label>
      <button type="button" className="toggle" aria-pressed={filters.includedOnly} onClick={() => onFilters({ ...filters, includedOnly: !filters.includedOnly })}>
        {copy.visits.includedOnly}
      </button>
      {hasActiveFilters(filters) && (
        <button type="button" onClick={() => clearFilters(onFilters)}>
          {copy.visits.clearFilters}
        </button>
      )}
    </fieldset>
  );
}

/** A citation's runs, its series' title in italics. */
function Citation({ text }: { text: string }) {
  return (
    <>
      {citationRuns(text).map((run, index) => (run.emphasis ? <em key={index}>{run.text}</em> : <span key={index}>{run.text}</span>))}
    </>
  );
}

/**
 * A line on a digitized or filmed copy, after the ⇄ the app marks it with for the eye, which a screen reader passes over
 * (`ArchiveVisitCopy.spoken`).
 */
function SubstituteLine({ line }: { line: string }) {
  return (
    <p className="meta small">
      <span aria-hidden="true">⇄ </span>
      {line}
    </p>
  );
}

/** A target's row (`targetRow`): its label, which opens its seedings, its tier's control and its menu, and its lines. */
function TargetRow({
  plan,
  target,
  tierEntries,
  whole,
  onNote,
  onIncluded,
}: {
  plan: VisitPlan;
  target: VisitTarget;
  tierEntries: MenuEntry[];
  whole: WholeLists;
  onNote: () => void;
  onIncluded: (included: boolean) => void;
}) {
  const [open, setOpen] = useState(false);
  const seedingsId = useId();
  const tier = tierName(plan, target.tierId);
  return (
    <li className={target.excluded ? 'visit-target excluded' : 'visit-target'} data-target={target.key}>
      <div className="visit-target-head">
        <button type="button" className="visit-target-label" aria-expanded={open} aria-controls={seedingsId} onClick={() => setOpen((shown) => !shown)}>
          {target.label}
        </button>
        <MenuButton
          label={tier ?? copy.visits.setTier}
          accessibleLabel={`${copy.visits.tierOf(target.label)}: ${tier ?? copy.visits.setTier}`}
          className="visit-tier-menu"
          entries={tierEntries}
        />
        <MenuButton
          label="⋯"
          accessibleLabel={copy.visits.targetMenu(target.label)}
          className="visit-target-menu"
          entries={[
            { kind: 'item', label: copy.visits.editNote, onSelect: onNote },
            {
              kind: 'item',
              label: target.excluded ? copy.visits.include : copy.visits.exclude,
              onSelect: () => onIncluded(target.excluded),
            },
          ]}
        />
      </div>
      {target.recordsLine && <p className="meta">{target.recordsLine}</p>}
      <p className="meta">{claimCountsLine(target)}</p>
      {target.substitute && <SubstituteLine line={copy.visits.substitute} />}
      {/* The packet's own English sentences, which quote NARA's words, as the app's row reads them. */}
      {target.accessLines.map((line) => (
        <p key={line} className="note warning small">
          {line}
        </p>
      ))}
      {target.lots.map((lot) => (
        <div key={lot.title} className="visit-lot">
          <p className="meta">
            <strong>{lot.title}</strong>
          </p>
          {lot.recordsLine && <p className="meta">{lot.recordsLine}</p>}
          {lot.accessLines.map((line) => (
            <p key={line} className="note warning small">
              {line}
            </p>
          ))}
        </div>
      ))}
      {target.note && (
        <p className="meta visit-note">
          <em>{target.note}</em>
        </p>
      )}
      {target.excluded && <p className="meta small">{copy.visits.excluded}</p>}
      <div id={seedingsId} hidden={!open} className="visit-seedings">
        {open && <Seedings planId={plan.id} target={target} whole={whole} />}
      </div>
    </li>
  );
}

/**
 * The expanded row (`seedingRows`): the seedings under their claims, verbatim, each list opening on the packet's first eight,
 * which the plan's answer carries, with a button that asks the server for every one.
 */
function Seedings({ planId, target, whole }: { planId: string; target: VisitTarget; whole: WholeLists }) {
  const client = useQueryClient();
  const documentList = useRef<HTMLUListElement>(null);
  const citationList = useRef<HTMLUListElement>(null);
  const [asking, setAsking] = useState(false);
  const [failure, setFailure] = useState<string | null>(null);
  const everyDocument = whole.has(seedingList('documents', target.key));
  const everyCitation = whole.has(seedingList('citations', target.key));
  // The two lists come in one answer, read again where the plan's documents have changed since; the first eight stand until
  // it comes.
  const lists = useQuery({ ...targetSeedingsQuery(planId, target.key), enabled: everyDocument || everyCitation });
  const documents = shownSeedings(target.drawnFrom, target.drawnFromCount, everyDocument ? lists.data?.drawnFrom : undefined);
  const citations = shownSeedings(target.pointedAt, target.pointedAtCount, everyCitation ? lists.data?.pointedAt : undefined);
  const said = failure ?? (lists.isError && !lists.data ? errorMessage(lists.error) : null);

  /** Lists every entry of a list from now on, the focus going to the first it had not shown, since the button goes. */
  async function showAll(kind: SeedingKind) {
    setFailure(null);
    setAsking(true);
    try {
      await client.fetchQuery(targetSeedingsQuery(planId, target.key));
      whole.add(seedingList(kind, target.key));
      const list = kind === 'documents' ? documentList : citationList;
      restoreFocus(() => list.current?.children[seedingRowLimit]?.querySelector('a'));
    } catch (error) {
      setFailure(errorMessage(error));
    } finally {
      setAsking(false);
    }
  }

  return (
    <>
      {target.drawnFromCount > 0 && (
        <>
          <h3>{copy.visits.drawnFromHeader(target.drawnFromCount)}</h3>
          <ul ref={documentList}>
            {documents.entries.map((document) => (
              <li key={`${document.volumeId}/${document.documentId}`}>
                <Link to="/doc/$volumeId/$documentId" params={{ volumeId: document.volumeId, documentId: document.documentId }}>
                  <Citation text={document.citation} />
                </Link>
                <p className="meta small">{copy.visits.quoted(document.sourceNote)}</p>
                {document.digitized && <SubstituteLine line={copy.visits.digitized} />}
              </li>
            ))}
          </ul>
          {documents.hasMore && (
            <HeldButton type="button" className="link-button small" off={asking} onClick={() => void showAll('documents')}>
              {copy.visits.showAllDocuments(target.drawnFromCount)}
            </HeldButton>
          )}
        </>
      )}
      {target.pointedAtCount > 0 && (
        <>
          <h3>{copy.visits.pointedAtHeader(target.footnoteCount)}</h3>
          <ul ref={citationList}>
            {citations.entries.map((seeding, index) => (
              <li key={index}>
                <Link
                  to="/doc/$volumeId/$documentId"
                  params={{ volumeId: seeding.volumeId, documentId: seeding.documentId }}
                  aria-label={citationText(seeding.line)}
                >
                  <Citation text={seeding.line} />
                </Link>
                <p className="meta small">{copy.visits.quoted(seeding.rawText)}</p>
                {seeding.inherited && <p className="meta small">{copy.visits.inherited}</p>}
              </li>
            ))}
          </ul>
          {citations.hasMore && (
            <HeldButton type="button" className="link-button small" off={asking} onClick={() => void showAll('citations')}>
              {copy.visits.showAllCitations(target.pointedAtCount)}
            </HeldButton>
          )}
        </>
      )}
      {said && (
        <p className="error" role="alert">
          {said}
        </p>
      )}
    </>
  );
}

/** A row under Stored targets: the stored key's label, its tier's control, its caption and note, and its menu. */
function StoredRow({
  plan,
  stored,
  tierEntries,
  onNote,
  onRemove,
}: {
  plan: VisitPlan;
  stored: VisitStoredTarget;
  tierEntries: MenuEntry[];
  onNote: () => void;
  onRemove: () => void;
}) {
  const tier = tierName(plan, stored.tierId);
  return (
    <li className="visit-target stored" data-target={stored.key}>
      <div className="visit-target-head">
        <span className="visit-target-label">{stored.label}</span>
        <MenuButton
          label={tier ?? copy.visits.setTier}
          accessibleLabel={`${copy.visits.tierOf(stored.label)}: ${tier ?? copy.visits.setTier}`}
          className="visit-tier-menu"
          entries={tierEntries}
        />
        <MenuButton
          label="⋯"
          accessibleLabel={copy.visits.targetMenu(stored.label)}
          className="visit-target-menu"
          entries={[
            { kind: 'item', label: copy.visits.editNote, onSelect: onNote },
            { kind: 'item', label: copy.visits.removeStored, destructive: true, onSelect: onRemove },
          ]}
        />
      </div>
      <p className="meta small">
        {stored.kind === 'orphan' ? copy.visits.orphanCaption : insideQuotes(copy.visits.supersededCaption(stored.partOf ?? stored.label))}
      </p>
      {stored.kind === 'superseded' && stored.excludedWhenOwn && <p className="meta small">{copy.visits.supersededExcluded}</p>}
      {stored.note && (
        <p className="meta visit-note">
          <em>{stored.note}</em>
        </p>
      )}
    </li>
  );
}

function DocumentsTab({
  plan,
  onSwitch,
  onRemove,
}: {
  plan: VisitPlan;
  onSwitch: (key: string, write: { includeSource: boolean } | { includeExternalRefs: boolean }) => Promise<void>;
  onRemove: (key: string) => Promise<void>;
}) {
  /** Removes a document, the focus going to the next one's Remove, else the one before's, else the tab, since its own goes. */
  async function remove(key: string, index: number) {
    await onRemove(key);
    restoreFocus(() => {
      const left = [...document.querySelectorAll<HTMLButtonElement>('.visit-documents button.remove')].filter((button) => button.dataset.seed !== key);
      return left[index] ?? left[index - 1] ?? document.querySelector<HTMLElement>('.visit-tabs input:checked');
    });
  }

  if (plan.documents.length === 0) return <NoSeeds />;
  return (
    <>
      <ul className="visit-documents" aria-label={copy.visits.tabDocuments}>
        {plan.documents.map((seed, index) => (
          <SeedRow key={seed.key} seed={seed} onSwitch={onSwitch} onRemove={() => void remove(seed.key, index)} />
        ))}
      </ul>
      <p className="note">{copy.visits.documentsFooter}</p>
      {plan.sparsity && plan.sparsity.indexed > 0 && (
        <p className="note">{copy.visits.measuredSparsity(plan.sparsity.withReferences, plan.sparsity.indexed)}</p>
      )}
    </>
  );
}

/** One half of a document's row (`half(_:isOn:)`): its switch, or the sentence that says there is nothing of it to switch on. */
function Half({ half, checked, onSwitch }: { half: SeedHalf; checked: boolean; onSwitch: (on: boolean) => void }) {
  if ('nothing' in half) return <p className="meta">{half.nothing}</p>;
  return (
    <label>
      <input type="checkbox" checked={checked} onChange={(event) => onSwitch(event.target.checked)} /> {half.offered}
    </label>
  );
}

/** A seed's row (`documentRow`): its head, or its number where there is none to read, its volume, its two halves, Open Document and Remove. */
function SeedRow({
  seed,
  onSwitch,
  onRemove,
}: {
  seed: VisitSeed;
  onSwitch: (key: string, write: { includeSource: boolean } | { includeExternalRefs: boolean }) => Promise<void>;
  onRemove: () => void;
}) {
  const title = seed.header ?? seed.label;
  // Its volume by its short form where there's no title to show, as while the server serves no index: "Document 10" alone
  // would name no document. The app's row shows the volume's title or nothing.
  const volume = seed.volumeTitle ?? seed.volumeId;
  const halves = seedHalves(seed);
  return (
    <li className="visit-document">
      <p className="visit-document-title">{title}</p>
      {volume && <p className="meta">{volume}</p>}
      {!seed.includeSource && !seed.includeExternalRefs && <p className="count warning">{copy.visits.nothing}</p>}
      {seed.indexed === false && <p className="meta">{copy.visits.notIndexed}</p>}
      <Half half={halves.source} checked={seed.includeSource} onSwitch={(on) => void onSwitch(seed.key, { includeSource: on })} />
      <Half half={halves.references} checked={seed.includeExternalRefs} onSwitch={(on) => void onSwitch(seed.key, { includeExternalRefs: on })} />
      <div className="visit-document-actions">
        {seed.volumeId && seed.documentId && (
          <Link to="/doc/$volumeId/$documentId" params={{ volumeId: seed.volumeId, documentId: seed.documentId }}>
            {copy.visits.open}
          </Link>
        )}
        <button
          type="button"
          className="remove"
          data-seed={seed.key}
          aria-label={copy.visits.removeSeed(volume ? `${title}, ${volume}` : title)}
          onClick={onRemove}
        >
          {copy.visits.remove}
        </button>
      </div>
    </li>
  );
}

/** Target Note: the note as typed, trimmed by the server's rule, an empty one clearing it. */
function NoteDialog({
  title,
  fieldLabel,
  initial,
  onSave,
  onClose,
}: {
  title: string;
  fieldLabel: string;
  initial: string;
  onSave: (note: string) => Promise<unknown>;
  onClose: () => void;
}) {
  const headingId = useId();
  const field = useRef<HTMLInputElement>(null);
  const [draft, setDraft] = useState(initial);
  const [failure, setFailure] = useState<string | null>(null);
  function close() {
    field.current?.closest('dialog')?.close();
  }
  async function save() {
    try {
      await onSave(draft);
      closeAtOnce(close);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal className="visit-note-dialog" labelledBy={headingId} initial={field} onCancel={close} onClose={onClose}>
      <form
        onSubmit={(event) => {
          event.preventDefault();
          void save();
        }}
      >
        <h2 id={headingId} tabIndex={-1}>
          {title}
        </h2>
        <label>
          {fieldLabel}{' '}
          <input ref={field} type="text" value={draft} onChange={(event) => setDraft(event.target.value)} />
        </label>
        {failure && (
          <p className="error" role="alert">
            {failure}
          </p>
        )}
        <div className="actions">
          <button type="button" onClick={close}>
            {copy.visits.cancel}
          </button>
          <button type="submit">{copy.visits.save}</button>
        </div>
      </form>
    </Modal>
  );
}

/** A question before a destructive write: its title, its message, Cancel first. */
function ConfirmDialog({
  title,
  message,
  confirm,
  onConfirm,
  onClose,
}: {
  title: string;
  message: ReactNode;
  confirm: string;
  onConfirm: () => Promise<unknown>;
  onClose: () => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const cancel = useRef<HTMLButtonElement>(null);
  const [failure, setFailure] = useState<string | null>(null);
  function close() {
    cancel.current?.closest('dialog')?.close();
  }
  async function act() {
    try {
      await onConfirm();
      closeAtOnce(close);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal className="confirm" role="alertdialog" labelledBy={headingId} describedBy={messageId} initial={cancel} onCancel={close} onClose={onClose}>
      <h2 id={headingId} tabIndex={-1}>
        {title}
      </h2>
      <div id={messageId}>{typeof message === 'string' ? <p>{message}</p> : message}</div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={cancel} type="button" onClick={close}>
          {copy.visits.cancel}
        </button>
        <button type="button" className="destructive" onClick={() => void act()}>
          {confirm}
        </button>
      </div>
    </Modal>
  );
}

/** Replace the inquiry topic?: each quoted text a paragraph of its own; Keep Current Topic is the cancel. */
function TopicDialog({
  question,
  current,
  onReplace,
  onClose,
}: {
  question: string;
  current: string;
  onReplace: () => Promise<unknown>;
  onClose: () => void;
}) {
  const headingId = useId();
  const messageId = useId();
  const keep = useRef<HTMLButtonElement>(null);
  const [failure, setFailure] = useState<string | null>(null);
  function close() {
    keep.current?.closest('dialog')?.close();
  }
  async function replace() {
    try {
      await onReplace();
      closeAtOnce(close);
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal className="confirm" role="alertdialog" labelledBy={headingId} describedBy={messageId} initial={keep} onCancel={close} onClose={onClose}>
      <h2 id={headingId} tabIndex={-1}>
        {copy.visits.topicTitle}
      </h2>
      <div id={messageId}>
        <p>{copy.visits.topicNow}</p>
        <p>{copy.visits.quoted(question)}</p>
        <p>{copy.visits.topicDrafts}</p>
        <p>{copy.visits.quoted(current)}</p>
        <p>{copy.visits.topicAsk}</p>
      </div>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={keep} type="button" onClick={close}>
          {copy.visits.topicKeep}
        </button>
        <button type="button" onClick={() => void replace()}>
          {copy.visits.topicReplace}
        </button>
      </div>
    </Modal>
  );
}

/** Priority Tiers (artboard 1c): each tier with its members, renamed, moved a step, or deleted after a question. */
function TiersDialog({ plan, onClose }: { plan: VisitPlan; onClose: () => void }) {
  const client = useQueryClient();
  const headingId = useId();
  const done = useRef<HTMLButtonElement>(null);
  const add = useRef<HTMLButtonElement>(null);
  const [renaming, setRenaming] = useState<VisitTier | null>(null);
  const [deleting, setDeleting] = useState<VisitTier | null>(null);
  const [failure, setFailure] = useState<string | null>(null);
  const list = useRef<HTMLOListElement>(null);
  /** The tier whose menu a write was chosen from, which a move takes elsewhere in the list, dropping the focus it held. */
  const moved = useRef<string | null>(null);
  // The plan as its last write left it, which the sheet shows.
  const { data } = useQuery({ ...visitQuery(plan.id), initialData: plan });
  const tiers = data.tiers;
  function close() {
    done.current?.closest('dialog')?.close();
  }
  /** The menu button of the tier `id`, wherever it now sits, if the plan still has it. */
  function tierMenu(id: string): HTMLElement | null {
    const row = [...(list.current?.querySelectorAll<HTMLElement>('li[data-tier]') ?? [])].find((item) => item.dataset.tier === id);
    return row?.querySelector<HTMLElement>('.menu-button > button') ?? null;
  }
  useEffect(() => {
    const id = moved.current;
    if (id === null) return;
    moved.current = null;
    if (focusIsLost()) tierMenu(id)?.focus();
  }, [tiers]);
  /** A tier one place up or down, and where it is now. */
  async function move(id: string, by: -1 | 1) {
    const order = (await moveTier(client, plan.id, id, by)).tiers;
    announce(copy.said.movedTo(order.findIndex((tier) => tier.id === id) + 1, order.length));
  }

  /** Back to the tier's menu once a dialog over the sheet closes, else to the tier after it, else to Add. */
  function backTo(id: string, index: number) {
    handBack(() => {
      const after = tiers.filter((tier) => tier.id !== id)[index] ?? tiers.filter((tier) => tier.id !== id)[index - 1];
      return tierMenu(id) ?? (after ? tierMenu(after.id) : null) ?? add.current;
    });
  }
  async function run(write: () => Promise<unknown>) {
    setFailure(null);
    try {
      await write();
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }
  return (
    <Modal className="visit-tiers" labelledBy={headingId} onCancel={close} onClose={onClose}>
      <h2 id={headingId} tabIndex={-1}>
        {copy.visits.tiersTitle}
      </h2>
      <ol ref={list} className="visit-tier-list">
        {tiers.map((tier, index) => (
          <li key={tier.id} data-tier={tier.id}>
            <span className="visit-tier-name">{tier.displayName}</span>
            <span className="meta">{copy.visits.members(tier.members)}</span>
            <MenuButton
              label="⋯"
              accessibleLabel={copy.visits.tierActions(tier.displayName)}
              entries={[
                { kind: 'item', label: copy.visits.rename, onSelect: () => setRenaming(tier) },
                {
                  kind: 'item',
                  label: copy.visits.moveUp,
                  disabled: index === 0,
                  onSelect: () => {
                    moved.current = tier.id;
                    void run(() => move(tier.id, -1));
                  },
                },
                {
                  kind: 'item',
                  label: copy.visits.moveDown,
                  disabled: index === tiers.length - 1,
                  onSelect: () => {
                    moved.current = tier.id;
                    void run(() => move(tier.id, 1));
                  },
                },
                { kind: 'separator' },
                { kind: 'item', label: copy.visits.delete, destructive: true, onSelect: () => setDeleting(tier) },
              ]}
            />
          </li>
        ))}
      </ol>
      <button
        ref={add}
        type="button"
        onClick={() =>
          void run(async () => {
            const added = (await addTier(client, plan.id)).tiers.find((tier) => !tiers.some((each) => each.id === tier.id));
            if (added) announce(copy.said.added(added.displayName));
          })
        }
      >
        {copy.visits.addTier}
      </button>
      <p className="note">{copy.visits.tiersFooter}</p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="actions">
        <button ref={done} type="button" onClick={close}>
          {copy.visits.done}
        </button>
      </div>
      {renaming && (
        <NoteDialog
          title={copy.visits.renameTier}
          fieldLabel={copy.visits.tierLabel}
          initial={renaming.label ?? ''}
          onSave={(label) => relabelTier(client, plan.id, renaming.id, label)}
          onClose={() => {
            const { id } = renaming;
            setRenaming(null);
            backTo(id, tiers.findIndex((tier) => tier.id === id));
          }}
        />
      )}
      {deleting && (
        <ConfirmDialog
          title={copy.visits.deleteTierTitle(deleting.displayName)}
          message={copy.visits.deleteTierMessage(deleting.members)}
          confirm={copy.visits.deleteTier}
          onConfirm={() => deleteTier(client, plan.id, deleting.id)}
          onClose={() => {
            const { id } = deleting;
            setDeleting(null);
            backTo(id, tiers.findIndex((tier) => tier.id === id));
          }}
        />
      )}
    </Modal>
  );
}

