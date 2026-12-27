// The canvas of a volume's connections (PLAN's S42d), as the app's `VolumeConnectionGraphView` draws its Canvas: the volume at
// the centre, and around it, where the people's network's rules settle them, those that cite it and those it cites, each
// joined to it by a line for each direction, thicker and darker for more references. The colours of the two directions are a
// document's graph's, blue for what cites the one at the centre and orange for what it cites, where the app's view has green
// for the second: they mean the same on both pages, and each kind of colour blindness tells them apart. In grey they are one,
// where the panel, the keyboard's list and the table say which is which. A volume linked both ways is half of each, where the
// app gives it an indigo close to its blue.
import type { NodeSingular, StylesheetJson } from 'cytoscape';
import { useMemo } from 'react';
import { type CanvasProps, type CanvasTheme, labelFont, SettledNetwork } from '../analytics/SettledNetwork';
import type { VolumeConnections } from '../api/volumeConnections';
import { spacing } from './labelPlacement';
import { type MeasureLabel, volumeNetwork } from './volumeGraphRules';

/** The labels' sizes, a partner's and the centre's, and a line's height to its size. */
const labelSize = 8;
const centralLabelSize = 9;
const lineHeight = 1.2;

function style({ blue, orange, text, bg }: CanvasTheme): StylesheetJson {
  return [
    {
      selector: 'node',
      style: { 'text-wrap': 'wrap', 'line-height': lineHeight, 'text-margin-y': spacing, 'text-margin-x': (node: NodeSingular) => Number(node.data('aside') ?? 0) },
    },
    { selector: 'node.above', style: { 'text-valign': 'top', 'text-margin-y': -spacing } },
    // In full colour, since a paler blue or orange reads as grey: the one shown is told by its size and its ring.
    { selector: 'node.partner', style: { 'background-opacity': 1 } },
    { selector: 'node.inbound', style: { 'background-color': blue } },
    { selector: 'node.outbound', style: { 'background-color': orange } },
    {
      selector: 'node.both',
      style: {
        'background-fill': 'linear-gradient',
        'background-gradient-direction': 'to-right',
        'background-gradient-stop-colors': `${blue} ${blue} ${orange} ${orange}`,
        'background-gradient-stop-positions': '0% 50% 50% 100%',
      },
    },
    { selector: 'node.shown', style: { 'border-width': 2.5, 'border-color': text } },
    // Neither direction's colour, and its label on a plate.
    { selector: 'node.focus', style: { 'background-color': text, 'border-color': bg, 'font-size': centralLabelSize, 'text-background-padding': '3px' } },
    // The two lines to a volume linked both ways bow apart, since one over the other reads as grey.
    { selector: 'edge', style: { 'curve-style': 'bezier', 'control-point-step-size': 18 } },
    { selector: 'edge.inbound', style: { 'line-color': blue } },
    { selector: 'edge.outbound', style: { 'line-color': orange } },
  ] as StylesheetJson;
}

/** Measures a label as the canvas sets it. */
function labelMeasure(): MeasureLabel {
  const context = document.createElement('canvas').getContext('2d');
  return (lines, central) => {
    const size = central ? centralLabelSize : labelSize;
    if (context) context.font = `${central ? 'bold' : 'normal'} ${size}px ${labelFont}`;
    return {
      width: Math.max(0, ...lines.map((line) => context?.measureText(line).width ?? 0)),
      height: size * (1 + (lines.length - 1) * lineHeight),
    };
  };
}

export function VolumeCanvas({ answer, ...canvas }: CanvasProps<string> & { answer: VolumeConnections }) {
  const network = useMemo(() => volumeNetwork(answer, labelMeasure()), [answer]);
  return <SettledNetwork network={network} style={style} {...canvas} />;
}
