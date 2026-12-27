// The header of the map Series Maps shows (PLAN's S34d), the app's `SeriesMapsHeader` (L93): its title and the line
// saying what it is drawn from, and on Meaning alone the model's warning, which collapses to a line of its own that
// brings the rest back. A header a map, since one header said of all three what was true of one. The Timeline's and the
// Cross-References' lines are the kit's, and say what each draws without counting it, which the line under each does;
// Meaning's words are the app's. Whether Meaning's shows whole is remembered in this browser under the app's own key,
// shown at first.
import { useQuery } from '@tanstack/react-query';
import { useEffect, useId, useRef, useState } from 'react';
import { seriesMapsLinesQuery } from '../api/seriesMaps';
import { copy } from '../copy';
import { useEditorClient } from '../shell/role';
import { store, stored } from './analyticsRules';
import type { SeriesMapKind } from './semanticMapRules';

const words = copy.seriesMaps;

/** Where the browser remembers whether Meaning's header shows whole: the app's `@AppStorage` key. */
export const showsAboutKey = 'semanticAnalytics.showsAbout';

/** The header of `kind`, the map shown: Meaning with none. */
export function SeriesMapsHeader({ kind }: { kind: SeriesMapKind | undefined }) {
  const lines = useQuery({ ...seriesMapsLinesQuery, enabled: kind !== undefined });
  const editor = useEditorClient();
  const [showsAbout, setShowsAbout] = useState(() => stored(showsAboutKey) !== 'false');
  const heading = useId();
  // The control a reader's choice hands the focus to: the line that brings the header back, or the button that hides
  // it, since the one they pressed goes.
  const handOff = useRef(false);
  const restoreRef = useRef<HTMLButtonElement>(null);
  const dismissRef = useRef<HTMLButtonElement>(null);
  useEffect(() => {
    if (!handOff.current) return;
    handOff.current = false;
    (showsAbout ? dismissRef : restoreRef).current?.focus();
  }, [showsAbout]);

  function choose(shows: boolean) {
    handOff.current = true;
    setShowsAbout(shows);
    store(showsAboutKey, String(shows));
  }

  if (kind === undefined) {
    if (!showsAbout) {
      // Named by the words it shows, so that a voice that says them presses it (WCAG's 2.5.3); the app's spoken label
      // describes it.
      return (
        <button ref={restoreRef} type="button" className="series-maps-header series-maps-collapsed" title={words.header.language.restore}
                onClick={() => choose(true)}>
          <span aria-hidden="true">⚠︎</span> {words.header.language.collapsed}
        </button>
      );
    }
    return (
      <section className="series-maps-header" aria-labelledby={heading}>
        <div className="series-maps-header-title">
          <h2 id={heading}>{words.header.language.title}</h2>
          <button ref={dismissRef} type="button" className="semantic-card-dismiss" aria-label={words.header.language.dismiss}
                  onClick={() => choose(false)}>
            ×
          </button>
        </div>
        <p>{editor ? words.header.language.source : copy.spaces.viewer.languageSource}</p>
        <p className="series-maps-experimental">
          <span aria-hidden="true">⚠︎</span> {words.header.language.experimental}
        </p>
      </section>
    );
  }
  const source = lines.data ? (kind === 'chronology' ? lines.data.chronologySource : lines.data.graphSource) : undefined;
  return (
    <section className="series-maps-header" aria-labelledby={heading}>
      <div className="series-maps-header-title">
        <h2 id={heading}>{kind === 'chronology' ? words.header.chronology : words.header.graph}</h2>
      </div>
      {source && <p>{source}</p>}
    </section>
  );
}
