// Settings ▸ Account (PLAN's S38b), the web's own pane: the name a person shows, at the top of each page and in the
// members of each team they're in. Behind a proxy it is their name on the server until they give one; with accounts, the
// one the admin gave. Save Name sends it, and what it did is said in a status line, a refusal in an alert, both always on
// the page; focus stays where the reader left it. With no sign-in there is one user, whose name no one else sees, and on
// a server that keeps no user data there is no name to keep.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { type FormEvent, useId, useState } from 'react';
import { errorMessage } from '../api/client';
import { meQuery, setDisplayName } from '../api/userData';
import { copy } from '../copy';
import { useHeadingReady } from '../shell/headingFocus';
import { HeldButton } from '../shell/HeldButton';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { SettingsPanes } from './SettingsPanes';

const words = copy.account;

type Feedback = { kind: 'done' | 'failed'; message: string } | null;

export function AccountSettingsScreen() {
  const me = useQuery(meQuery);
  useDocumentTitle(words.title);
  useHeadingReady(!me.isPending);

  let body;
  if (me.isError) {
    body = (
      <p className="error" role="alert">
        {errorMessage(me.error)}
      </p>
    );
  } else if (!me.data) {
    body = <p role="status">{copy.admin.loading}</p>;
  } else if (!me.data.userData) {
    body = <p>{words.userDataOff}</p>;
  } else if (me.data.auth === 'none') {
    body = <p>{words.none}</p>;
  } else {
    body = <NameForm userId={me.data.userId} displayName={me.data.displayName} />;
  }

  return (
    <div className="settings">
      <SettingsPanes />
      <section className="settings-pane">
        <h1 tabIndex={-1} data-loading={me.isPending ? 'true' : undefined}>
          {words.title}
        </h1>
        {body}
      </section>
    </div>
  );
}

function NameForm({ userId, displayName }: { userId: string; displayName: string }) {
  const client = useQueryClient();
  const [name, setName] = useState(displayName);
  // Whether it is one the reader has typed and has yet to save, for the page of a team they lose meanwhile (`shell/unsaved.ts`).
  const [typed, setTyped] = useState(false);
  const [busy, setBusy] = useState(false);
  const [feedback, setFeedback] = useState<Feedback>(null);
  const headingId = useId();
  const fieldId = useId();
  const noteId = useId();
  const unchanged = name.trim() === '' || name.trim() === displayName;

  async function save(event: FormEvent) {
    event.preventDefault();
    if (busy || unchanged) return;
    setBusy(true);
    setFeedback(null);
    try {
      const me = await setDisplayName(client, name.trim());
      setTyped(false);
      setFeedback({ kind: 'done', message: words.saved(me?.displayName ?? name.trim()) });
    } catch (error) {
      setFeedback({ kind: 'failed', message: errorMessage(error) });
    } finally {
      setBusy(false);
    }
  }

  return (
    <section aria-labelledby={headingId}>
      <h2 id={headingId}>{words.nameHeading}</h2>
      <p id={noteId} className="note">
        {words.signsInAs(userId)} {words.shown}
      </p>
      <form onSubmit={(event) => void save(event)}>
        <label htmlFor={fieldId}>{words.field}</label>{' '}
        <input
          id={fieldId}
          value={name}
          data-unsaved={typed && !unchanged}
          required
          autoComplete="name"
          aria-describedby={noteId}
          onChange={(event) => {
            setName(event.target.value);
            setTyped(true);
            setFeedback(null);
          }}
        />{' '}
        <HeldButton type="submit" off={busy || unchanged}>
          {words.save}
        </HeldButton>
      </form>
      {/* Always on the page, so that each new line is announced as it comes. */}
      <p role="status">{feedback?.kind === 'done' ? feedback.message : ''}</p>
      <p className="error" role="alert">
        {feedback?.kind === 'failed' ? feedback.message : ''}
      </p>
    </section>
  );
}
