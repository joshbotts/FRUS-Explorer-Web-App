// The packet's sheet (PLAN's S30d), the app's `TripPacketSheet`, which the editor's Export packet opens over the plan:
// the inquiry's topic sentence, saved to the plan half a second after typing stops and at Done, with its caption, which
// says it was seeded from the project's research question only while the field still reads it; the Options, drawn in the
// sheet where the app's are a menu: the repositories the packet covers, whose slice it may be scoped to, each one's Copy
// inquiry draft, and What to Include, the four deliverables, saved to the plan; and the packet, the kit's exporter's text,
// always with its coverage report, rendered on the server. Save as Text and Save as PDF, the web's saves for the app's
// two shares, save the text the sheet shows, PDF while the server's PDF service answers. A viewer of a team (S39c) reads the
// topic, and the packet shows what it includes, with neither to change.
import { keepPreviousData, useQuery } from '@tanstack/react-query';
import { type Ref, useId, useImperativeHandle, useRef, useState } from 'react';
import { errorMessage, mayNoLonger } from '../api/client';
import { offersPdf, pdfServiceQuery } from '../api/pdf';
import type { EditorClient } from '../api/roles';
import { editVisit, packetFile, packetQuery, type VisitDeliverables, type VisitPacket, type VisitPlan } from '../api/visits';
import { copy } from '../copy';
import { HeldButton } from '../shell/HeldButton';
import { closeAtOnce, Modal } from '../shell/Modal';
import { NotSaved } from '../shell/NotSaved';
import { saveFile } from '../shell/saveFile';
import { whose } from '../shell/space';
import { fieldKey } from '../shell/unsaved';
import { useSavedText } from '../shell/useSaver';
import { showsSeededCaption, topicIsUncommitted } from './visitRules';

const words = copy.visits;

/** How long the topic waits after a key before it is saved and the packet rendered again: the app's debounce. */
export const topicPause = 500;

/** The four deliverables, in the order the app's What to Include lists them, each with its label. */
const deliverableToggles: { key: keyof VisitDeliverables; label: string }[] = [
  { key: 'includeLinks', label: words.packetLinks },
  { key: 'includeTargets', label: words.packetTargets },
  { key: 'includeInquiry', label: words.packetInquiry },
  { key: 'includeCitationCrib', label: words.packetCrib },
];

export function PacketSheet({ editor, plan, onClose }: { editor: EditorClient | null; plan: VisitPlan; onClose: () => void }) {
  const headingId = useId();
  const copyId = useId();
  const done = useRef<HTMLButtonElement>(null);
  const topicField = useRef<Topic>(null);
  const [repository, setRepository] = useState<string | null>(null);
  // The packet on show stays while another slice or a write's is asked for, so the controls keep their place and focus.
  const packet = useQuery({ ...packetQuery(plan.id, repository, null), placeholderData: keepPreviousData });
  const pdfService = useQuery(pdfServiceQuery);
  const data = packet.data;
  const [said, setSaid] = useState('');
  const [failure, setFailure] = useState<string | null>(null);
  const [saving, setSaving] = useState(false);

  // A re-derived plan can lose the scoped repository, which the server answers with the whole plan.
  if (data && !packet.isPlaceholderData && repository !== null && data.repository == null) setRepository(null);

  function close() {
    done.current?.closest('dialog')?.close();
  }

  async function run(write: () => Promise<unknown>) {
    setFailure(null);
    try {
      await write();
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  /**
   * Done: a topic the plan does not hold yet is saved first, so that closing never races what was just typed; one that
   * cannot be saved keeps the sheet open, saying why. But where it is the reader's role in the team, or that they are in it no
   * more, that keeps it from being saved, no press of Done would close the sheet: it closes, and the page then offers the words
   * to be copied, as it does any that lost their field so. Escape, which isn't `asked` for them, does the same, but for a topic that
   * someone else may have typed: the sheet says that it isn't saved, if it hasn't yet, and Escape then closes without. Until the
   * packet has come there is no topic on the sheet to be done with, and one typed before waits for its field.
   */
  async function finish(asked = false) {
    const topic = topicField.current;
    if (!topic?.unsaved) {
      close();
      return;
    }
    if (!asked && topic.inDoubt()) {
      // One refused since the plan had changed says so already, and goes on saying what it changed to.
      if (topic.failure === copy.whosePage.keptTyped || topic.failure?.endsWith(copy.recordChanged.keptTyped)) close();
      else topic.leave();
      return;
    }
    setFailure(null);
    const refusal = await topic.saved(true);
    if (refusal === null || mayNoLonger(refusal)) closeAtOnce(close);
  }

  async function copyDraft(chosen: string) {
    const text = data?.drafts.find((each) => each.repository === chosen)?.text;
    if (text === undefined) return;
    setFailure(null);
    try {
      await navigator.clipboard.writeText(text);
      setSaid(words.packetCopied(chosen));
    } catch (error) {
      setFailure(errorMessage(error));
    }
  }

  async function save(format: 'text' | 'pdf', shown: VisitPacket) {
    setFailure(null);
    setSaving(true);
    setSaid(words.packetSaving);
    try {
      const file = await packetFile(plan.id, format, shown);
      saveFile(file.blob, file.name);
      setSaid(words.packetSaved(file.name));
    } catch (error) {
      setSaid('');
      setFailure(errorMessage(error));
    } finally {
      setSaving(false);
    }
  }

  const ready = data && data.text != null;
  return (
    <Modal className="packet-sheet" labelledBy={headingId} onCancel={() => void finish()} onClose={onClose}>
      <h2 id={headingId} tabIndex={-1}>
        {words.packetTitle}
      </h2>
      {packet.isError && !data ? (
        <p className="error" role="alert">
          {errorMessage(packet.error)}
        </p>
      ) : !data ? (
        <p role="status">{whose(words.packetBuilding, copy.spaces.teams.packetBuilding)}</p>
      ) : !ready ? (
        <div className="empty">
          <h3>{data.unavailable === 'indexUnavailable' ? words.packetNoIndexTitle : words.packetEmptyTitle}</h3>
          <p>{data.unavailable === 'indexUnavailable' ? words.packetNoIndex : editor ? words.packetEmpty : copy.spaces.viewer.packetEmpty}</p>
        </div>
      ) : (
        <div className="packet-body" aria-busy={packet.isFetching}>
          {editor ? (
            <TopicField ref={topicField} editor={editor} plan={plan} data={data} />
          ) : (
            (plan.inquiryText ?? '').trim() !== '' && (
              <div className="packet-topic">
                <h3 className="packet-topic-header">{words.packetTopicHeader}</h3>
                <p className="packet-topic-text">{plan.inquiryText}</p>
              </div>
            )
          )}
          <fieldset className="packet-options">
            <legend>{words.packetOptions}</legend>
            <label>
              {words.packetScope}{' '}
              <select value={repository ?? ''} onChange={(event) => setRepository(event.target.value === '' ? null : event.target.value)}>
                <option value="">{words.packetScopeAll}</option>
                {data.repositories.map((each) => (
                  <option key={each} value={each}>
                    {each}
                  </option>
                ))}
              </select>
            </label>
            {data.repositories.length > 0 && (
              <div className="packet-copy" role="group" aria-labelledby={copyId}>
                <span id={copyId} className="packet-group-label">
                  {words.packetCopyDraft}
                </span>
                {data.repositories.map((each) => (
                  <button key={each} type="button" onClick={() => void copyDraft(each)}>
                    {each}
                  </button>
                ))}
              </div>
            )}
            {editor && (
              <fieldset className="packet-deliverables">
                <legend>{words.packetDeliverables}</legend>
                {deliverableToggles.map((toggle) => (
                  <label key={toggle.key}>
                    <input
                      type="checkbox"
                      checked={data.deliverables[toggle.key]}
                      onChange={(event) => void run(() => editVisit(editor, plan.id, { deliverables: { [toggle.key]: event.target.checked } }))}
                    />{' '}
                    {toggle.label}
                  </label>
                ))}
              </fieldset>
            )}
          </fieldset>
          {/* The exporter's text as it is, which the saves write: one composition, never a second. */}
          <pre className="packet-text" role="region" aria-label={words.packetText} tabIndex={0}>
            {data.text}
          </pre>
        </div>
      )}
      <p className="note packet-status" role="status">
        {said}
      </p>
      {failure && (
        <p className="error" role="alert">
          {failure}
        </p>
      )}
      <div className="dialog-actions">
        {ready && (
          <HeldButton type="button" off={saving} onClick={() => void save('text', data)}>
            {words.packetSaveText}
          </HeldButton>
        )}
        {ready && offersPdf(pdfService.data) && (
          <HeldButton type="button" off={saving} onClick={() => void save('pdf', data)}>
            {words.packetSavePDF}
          </HeldButton>
        )}
        <button ref={done} type="button" onClick={() => void finish(true)}>
          {words.done}
        </button>
      </div>
    </Modal>
  );
}

/** The topic as its field has it, for the sheet's Done. */
type Topic = ReturnType<typeof useSavedText>;

/**
 * The topic as typed, saved half a second after the typing stops (`scheduleTopicRender()`), a blank one as none, and the packet then
 * rendered again. It opens on the plan's as the editor holds it (`openPlanDraft`), which each write sets at once, and never on a
 * packet's answer, which may be older; a live draft is never replaced by one. A sheet that goes within the pause, as the editor's
 * page is left, saves it all the same, as the app's task applies it. It is a part of its own since it is there once the packet is:
 * what someone else has written in it is in view from then (`readingTime`).
 */
function TopicField({ ref, editor, plan, data }: { ref: Ref<Topic>; editor: EditorClient; plan: VisitPlan; data: VisitPacket }) {
  const topicId = useId();
  const captionId = useId();
  const nowReadsId = useId();
  const topic = useSavedText({
    called: { key: fieldKey('visitPlan', plan.id, 'inquiryText'), label: words.packetTopicHeader, of: plan.name || copy.visits.untitled },
    held: plan.inquiryText ?? '',
    version: plan.version?.number,
    save: (text, version) => editVisit(editor, plan.id, { inquiryText: text }, version),
    same: (one, other) => !topicIsUncommitted(one, other),
    pause: topicPause,
  });
  useImperativeHandle(ref, () => topic);
  return (
    <div className="packet-topic">
      <label htmlFor={topicId} className="packet-topic-header">
        {words.packetTopicHeader}
      </label>
      <textarea
        id={topicId}
        rows={3}
        aria-describedby={topic.nowReads === null ? captionId : `${captionId} ${nowReadsId}`}
        placeholder={data.topicPlaceholder}
        value={topic.text}
        data-unsaved={topic.unsaved}
        onChange={(event) => topic.type(event.target.value)}
      />
      <p id={captionId} className="note">
        {showsSeededCaption(topic.text, data.researchQuestion)
          ? whose(words.packetTopicSeeded, copy.spaces.teams.packetTopicSeeded)
          : words.packetTopicUnseeded}
      </p>
      <NotSaved id={nowReadsId} failure={topic.failure} nowReads={topic.nowReads} />
    </div>
  );
}
