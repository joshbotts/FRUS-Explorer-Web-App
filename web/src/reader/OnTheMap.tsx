// The Research rail's On the Map (PLAN's S28c), after Related as the app's: since S42b a menu of the series' three maps, as
// the app's tile is since its L147 (FRUS-Explorer#2272), Meaning, the Timeline and the Cross-References, each opened on this
// document. Each is a link, so that it opens in a tab of its own too.
import { useNavigate, useRouter } from '@tanstack/react-router';
import { seriesMaps } from '../analytics/semanticMapRules';
import { copy } from '../copy';
import { MenuButton } from '../shell/MenuButton';

export function OnTheMap({ volumeId, documentId }: { volumeId: string; documentId: string }) {
  const router = useRouter();
  const navigate = useNavigate();
  return (
    <MenuButton
      label={copy.semanticAnalytics.tile}
      hint={copy.semanticAnalytics.tileHelp}
      entries={seriesMaps.map((show) => {
        const place = { to: '/analytics/semantic', search: { document: `${volumeId}/${documentId}`, show } } as const;
        return { kind: 'item', label: copy.seriesMaps.kinds[show ?? 'map'], href: router.buildLocation(place).href, onSelect: () => void navigate(place) };
      })}
    />
  );
}
