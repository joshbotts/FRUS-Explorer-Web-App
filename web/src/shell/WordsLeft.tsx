// What was typed in a field that saves itself (useSaver.ts), was refused, and has no field to say so any more (S39c's follow-up): the
// sheet it was in closed, its section folded, or its page left by a link. A line over the screen says which field it was and why, at
// whatever page the reader goes on to, until it is saved, or put back, in that field, or its reader lets go of it. The words can be
// copied there too, since the field may never come back, as that of a section someone else has deleted; but not where someone else may
// have typed them (whoseWords.ts).
import { useEffect, useRef, useState, useSyncExternalStore } from 'react';
import { copy } from '../copy';
import { announce } from './announce';
import { useKeptFocus } from './focus';
import { KeptText, LetThemGo } from './KeptText';
import { type Left, onWordsToTell, type UnsavedField, wordsToTell } from './unsaved';

const words = copy.wordsLeft;

const nameOf = ({ called }: Left): string => words.field(called.label, called.of);

export function WordsLeft() {
  const left = useSyncExternalStore(onWordsToTell, wordsToTell);
  // Each is said once, as it comes, since the reader may be anywhere on the page, or in another dialog.
  const said = useRef<readonly Left[]>([]);
  const section = useRef<HTMLElement>(null);
  useEffect(() => {
    const lines = left.filter((each) => !said.current.includes(each)).map((each) => `${nameOf(each)}: ${each.why}`);
    said.current = left;
    if (lines.length === 0) return;
    // It comes above the others, which their reader may have scrolled to.
    if (section.current) section.current.scrollTop = 0;
    announce(lines.join(' '));
  }, [left]);
  // The one its reader is asked about, for as long as there is anything to give up: it may be saved meanwhile.
  const [chosen, setChosen] = useState<UnsavedField | null>(null);
  const asked = left.find(({ field }) => field === chosen);
  if (chosen && !asked) setChosen(null);
  // A line may go by itself, its words saved or its field back, and goes once they are given up: the focus goes on to the next
  // line's button, or to the screen that is under them; and from the question back to its own line's.
  const area = useRef<HTMLDivElement>(null);
  const buttons = () => [...(area.current?.querySelectorAll<HTMLElement>('.words-left > div > button') ?? [])];
  useKeptFocus(
    area,
    (element) => {
      const line = element.closest('.words-left > div');
      return line ? [...line.parentElement!.children].indexOf(line) : left.findIndex(({ field }) => field === chosen);
    },
    (place) => buttons()[Math.max(0, Math.min(place, left.length - 1))] ?? document.querySelector<HTMLElement>('main h1'),
  );
  return (
    <div ref={area} className="words-left-area">
      {left.length > 0 && (
        <section ref={section} className="words-left" aria-label={words.region}>
          {left.map((each) => (
            <div key={each.called.key}>
              <p>
                <strong>{nameOf(each)}</strong>: {each.why}
              </p>
              {each.words !== null && each.words.trim() !== '' && (
                <details>
                  <summary>{words.typed}</summary>
                  <KeptText name={nameOf(each)} hideLabel text={each.words} />
                </details>
              )}
              <button type="button" aria-label={words.discardNamed(nameOf(each))} onClick={() => setChosen(each.field)}>
                {words.discard}
              </button>
            </div>
          ))}
        </section>
      )}
      {asked && (
        <LetThemGo
          title={words.discardTitle}
          body={words.discardBody(nameOf(asked))}
          goOn={words.discard}
          onAnswer={(discards) => {
            setChosen(null);
            if (discards) asked.field.forget();
          }}
        />
      )}
    </div>
  );
}
