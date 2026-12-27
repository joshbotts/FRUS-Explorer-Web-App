// The co-mention network's canvas (PLAN's S24g), as the app's `PersonCoMentionGraphView` draws its Canvas: the focus at the
// centre in the accent colour, its partners around it where the app's spring layout settles them (`networkLayout`,
// mirrored), each disc sized by its shared documents with the focus, the one shown larger and ringed, and each edge thicker
// and darker for more documents mentioning both, a spoke to the focus in the accent colour. The drawing, the pointer and the
// view are SettledNetwork.tsx's, which a volume's connections share.
import type { StylesheetJson } from 'cytoscape';
import { useMemo } from 'react';
import type { NetworkAnswer } from '../api/personAnalytics';
import { edgeStyle, networkLayout, nodeRadius } from './personReferenceRules';
import { type CanvasProps, type CanvasTheme, type DrawnNetwork, SettledNetwork } from './SettledNetwork';

function style(theme: CanvasTheme): StylesheetJson {
  return [
    { selector: 'node.partner', style: { 'background-color': theme.teal } },
    { selector: 'edge.spoke', style: { 'line-color': theme.accent } },
  ];
}

function peopleNetwork(answer: NetworkAnswer): DrawnNetwork<number> {
  return {
    nodes: answer.nodes.map((node) => ({ id: node.rollupId, label: node.label, classes: node.isFocus ? 'focus' : 'partner' })),
    edges: answer.edges.map((edge) => ({
      a: edge.a,
      b: edge.b,
      ...edgeStyle(answer, edge.sharedDocuments),
      classes: edge.isSpoke ? 'spoke' : '',
    })),
    places: (size, reducedMotion) => networkLayout(answer, size, reducedMotion),
    radius: (rollupId, shown) => nodeRadius(answer, rollupId, shown),
  };
}

export function NetworkCanvas({ answer, ...canvas }: CanvasProps<number> & { answer: NetworkAnswer }) {
  const network = useMemo(() => peopleNetwork(answer), [answer]);
  return <SettledNetwork network={network} style={style} {...canvas} />;
}
