// A network's view moved by its buttons (PLAN's S36c, shell/ViewButtons.tsx): a quarter of the canvas a step, and half as
// near again or as far about its middle, within the zoom the canvas allows, as a drag, a wheel or a pinch moves it.
import type { Core } from 'cytoscape';
import type { ViewMove } from '../shell/ViewButtons';

/** Moves the view of a network: where its canvas leaves it for the buttons, which the page draws. */
export type MoveView = (move: ViewMove) => void;

const stepFraction = 0.25;
const zoomFactor = 1.5;

export function moveView(cy: Core, move: ViewMove): void {
  const width = cy.width();
  const height = cy.height();
  if (move === 'in' || move === 'out') {
    const level = cy.zoom() * (move === 'in' ? zoomFactor : 1 / zoomFactor);
    cy.zoom({ level: Math.min(cy.maxZoom(), Math.max(cy.minZoom(), level)), renderedPosition: { x: width / 2, y: height / 2 } });
    return;
  }
  // The view goes to the left when what it shows goes to the right.
  const x = move === 'left' ? 1 : move === 'right' ? -1 : 0;
  const y = move === 'up' ? 1 : move === 'down' ? -1 : 0;
  cy.panBy({ x: x * stepFraction * width, y: y * stepFraction * height });
}
