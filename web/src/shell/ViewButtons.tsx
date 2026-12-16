// The buttons that move a figure's view (PLAN's S36c): a step each way, and nearer or further, for a pointer that cannot
// drag, and for a touch that cannot pinch (WCAG 2.2's 2.5.7 and 2.5.1); a key presses them too. The maps have zoom buttons
// of their own, from the app, beside which the four steps go; the three networks, whose views Cytoscape keeps, take all six.
import { copy } from '../copy';

const words = copy.figureView;

/** A step across a figure, named by where the view goes. */
export type ViewStep = 'left' | 'right' | 'up' | 'down';
export type ViewMove = ViewStep | 'in' | 'out';

const steps: readonly (readonly [ViewStep, string])[] = [
  ['left', '←'],
  ['right', '→'],
  ['up', '↑'],
  ['down', '↓'],
];

/** The four steps, each a button with an arrow. */
export function StepButtons({ onStep }: { onStep: (step: ViewStep) => void }) {
  return steps.map(([step, arrow]) => (
    <button key={step} type="button" className="view-step" aria-label={words[step]} title={words[step]} onClick={() => onStep(step)}>
      <span aria-hidden="true">{arrow}</span>
    </button>
  ));
}

/** Zoom In, Zoom Out and the four steps, for a network. */
export function ViewButtons({ onMove }: { onMove: (move: ViewMove) => void }) {
  return (
    <div className="view-buttons" role="group" aria-label={words.view}>
      <button type="button" onClick={() => onMove('in')}>
        {words.in}
      </button>
      <button type="button" onClick={() => onMove('out')}>
        {words.out}
      </button>
      <StepButtons onStep={onMove} />
    </div>
  );
}
