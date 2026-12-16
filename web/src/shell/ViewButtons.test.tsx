// The buttons that move a figure's view (PLAN's S36c): each named, each a press in place of a drag or a pinch, and what
// each does to a network's view, within the zoom its canvas allows.
import { cleanup, fireEvent, render, screen } from '@testing-library/react';
import cytoscape from 'cytoscape';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { moveView } from '../analytics/networkView';
import { ViewButtons } from './ViewButtons';

afterEach(cleanup);

describe('the view’s buttons', () => {
  it('are a group named View, each saying which way the view goes', () => {
    const onMove = vi.fn();
    render(<ViewButtons onMove={onMove} />);
    const group = screen.getByRole('group', { name: 'View' });
    expect([...group.querySelectorAll('button')].map((button) => button.getAttribute('aria-label') ?? button.textContent)).toEqual([
      'Zoom In',
      'Zoom Out',
      'Move Left',
      'Move Right',
      'Move Up',
      'Move Down',
    ]);
    for (const name of ['Zoom In', 'Zoom Out', 'Move Left', 'Move Right', 'Move Up', 'Move Down']) fireEvent.click(screen.getByRole('button', { name }));
    expect(onMove.mock.calls.map(([move]) => move as string)).toEqual(['in', 'out', 'left', 'right', 'up', 'down']);
  });

  it('move a network’s view a quarter of its canvas, and zoom about its middle within the canvas’s bounds', () => {
    const cy = cytoscape({ headless: true, styleEnabled: true, minZoom: 0.5, maxZoom: 2, zoom: 1, pan: { x: 0, y: 0 } });
    vi.spyOn(cy, 'width').mockReturnValue(400);
    vi.spyOn(cy, 'height').mockReturnValue(200);
    // The view goes to the right as what it shows goes to the left.
    moveView(cy, 'right');
    expect(cy.pan()).toEqual({ x: -100, y: 0 });
    moveView(cy, 'left');
    moveView(cy, 'down');
    expect(cy.pan()).toEqual({ x: 0, y: -50 });
    moveView(cy, 'up');
    expect(cy.pan()).toEqual({ x: 0, y: 0 });
    // The middle stays where it is.
    moveView(cy, 'in');
    expect(cy.zoom()).toBe(1.5);
    expect(cy.pan()).toEqual({ x: -100, y: -50 });
    moveView(cy, 'in');
    expect(cy.zoom()).toBe(2);
    for (let press = 0; press < 6; press++) moveView(cy, 'out');
    expect(cy.zoom()).toBe(0.5);
    cy.destroy();
  });
});
