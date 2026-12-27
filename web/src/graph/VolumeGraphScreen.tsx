// A volume's graph (PLAN's S42d), at /graph/{volumeId}, which its page in Browse and the graph's own picker (GraphPicker.tsx)
// open: the app's `VolumeConnectionGraphView` as a page, and beside it, under the same address, the documents of the volume
// that have a graph of their own, as the app's window offers the two. The connections are the kit's, on the server; the
// canvas is laid out by the people's network's rules, as the app's two views share theirs (../analytics/SettledNetwork.tsx).
// Beside the canvas is the panel of the volume the pointer is on or the reader chose, with its references each way, and under
// it a table of every volume with both.
//
// The web's own: Back's trail is in the address, so a reload keeps it and Explore connections is a link; the canvas is one
// stop for the keyboard, whose arrow keys walk the volumes; and a volume this server hasn't indexed, or whose catalogue
// doesn't list it, is said to be so, with nothing beside it that the server would refuse to open.
import { useQuery } from '@tanstack/react-query';
import { getRouteApi, Link } from '@tanstack/react-router';
import { lazy, type ReactNode, Suspense, useRef, useState } from 'react';
import { Empty } from '../analytics/CorpusAnalyticsScreen';
import { NetworkList } from '../analytics/NetworkList';
import type { MoveView } from '../analytics/networkView';
import { DataTable } from '../analytics/PersonAnalyticsScreen';
import { errorMessage } from '../api/client';
import { VolumeRemoved, volumeRemoved } from '../browse/VolumeRemoved';
import { type ConnectedPartner, type ConnectedVolume, type VolumeConnections, volumeConnectionsQuery, volumeDocumentsQuery } from '../api/volumeConnections';
import { copy } from '../copy';
import { noIndexTitle } from '../noIndex';
import { announce } from '../shell/announce';
import { useHeadingReady } from '../shell/headingFocus';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { useMediaQuery, useReducedMotion } from '../shell/useMediaQuery';
import { ViewButtons } from '../shell/ViewButtons';
import { direction, referenceLines } from './volumeGraphRules';

const route = getRouteApi('/graph/$volumeId');
const words = copy.volumeGraph;

/** Cytoscape.js, loaded with the canvas rather than with the app. */
const VolumeCanvas = lazy(() => import('./VolumeCanvas').then((module) => ({ default: module.VolumeCanvas })));

export interface VolumeGraphSearch {
  /** The volume's documents in place of its connections. */
  show?: 'documents';
  /** The volumes explored on the way here, the last one last, which Back walks. */
  trail?: string[];
}

/** The most volumes Back can walk, so that an address stays one a browser and a server take. */
const longestTrail = 50;

export function VolumeGraphScreen() {
  const { volumeId } = route.useParams();
  const { show: asked, trail } = route.useSearch();
  const connections = useQuery(volumeConnectionsQuery(volumeId));
  const answer = connections.data;
  // The documents of a volume the index holds. An address that asks for another's shows its connections, which say so.
  const show = answer?.volume.indexed === false ? undefined : asked;
  const page = show === 'documents' ? words.documents : words.connections;
  const heading = answer ? words.titleOf(page, answer.volume.name) : page;
  useDocumentTitle(heading);
  useHeadingReady(!connections.isPending);
  return (
    <section className="analytics-page volume-graph">
      <p className="back">
        {/* Exact, since this page's address holds that one's. */}
        <Link to="/graph" activeOptions={{ exact: true }}>
          <span aria-hidden="true">← </span>
          {words.another}
        </Link>
      </p>
      <h1 tabIndex={-1} data-loading={connections.isPending ? 'true' : undefined}>
        {heading}
      </h1>
      {volumeRemoved(connections) ? (
        <VolumeRemoved />
      ) : answer ? (
        <>
          <p className="volume-graph-title">
            <Link to="/browse/$volumeId" params={{ volumeId }}>
              {answer.volume.title}
            </Link>
          </p>
          {answer.volume.indexed && <Pages volumeId={volumeId} trail={trail} current={show ?? 'connections'} />}
          {show === 'documents' ? <Documents volumeId={volumeId} /> : <Connections key={volumeId} answer={answer} trail={trail} />}
        </>
      ) : connections.error ? (
        <>
          <Back trail={trail} />
          <Empty failed title={noIndexTitle(connections.error, words.preparing) ?? copy.graph.error} detail={errorMessage(connections.error)} />
        </>
      ) : (
        <p className="analytics-loading" role="status">
          {words.loading}
        </p>
      )}
    </section>
  );
}

/** What the app's window offers of a volume once it is picked: its connections, or its documents. */
function Pages({ volumeId, trail, current }: { volumeId: string; trail?: string[]; current: 'connections' | 'documents' }) {
  const pages = [
    { page: 'connections', show: undefined, label: words.connections },
    { page: 'documents', show: 'documents', label: words.documents },
  ] as const;
  return (
    <nav className="browse-axes" aria-label={words.pages}>
      <ul>
        {pages.map(({ page, show, label }) => (
          <li key={page}>
            {/* Exact, since the documents' address holds the connections'. */}
            <Link
              to="/graph/$volumeId"
              params={{ volumeId }}
              search={{ show, trail }}
              state={{ opensAnew: true }}
              activeOptions={{ exact: true }}
              aria-current={page === current ? 'page' : undefined}
            >
              {label}
            </Link>
          </li>
        ))}
      </ul>
    </nav>
  );
}

/** The way back to the volume whose graph this one was explored from (`goBack`), where there was one, with the tools beside it. */
function Back({ trail, children }: { trail?: string[]; children?: ReactNode }) {
  const previous = trail?.at(-1);
  if (previous === undefined && !children) return null;
  return (
    <div className="person-network-tools">
      {previous !== undefined && (
        <Link className="button" to="/graph/$volumeId" params={{ volumeId: previous }} search={{ trail: trail && trail.length > 1 ? trail.slice(0, -1) : undefined }} title={words.backHelp}>
          {words.back}
        </Link>
      )}
      {children}
    </div>
  );
}

/** The volume's connections: the canvas with its keyboard's list, the panel, the legend and the table. */
function Connections({ answer, trail }: { answer: VolumeConnections; trail?: string[] }) {
  const { volume, partners } = answer;
  const [chosen, setChosen] = useState<string | undefined>(undefined);
  // The volume the pointer is on, which the panel shows over the chosen one. As the pointer leaves its disc the chosen one
  // comes back, as in the app, so that no disc on the way to the panel takes its place there. Where none is chosen the last
  // one stays until the pointer leaves the canvas and the panel, so that it can be followed there, which the app's can't.
  const [hovered, setHovered] = useState<string | undefined>(undefined);
  const [active, setActive] = useState<string | undefined>(undefined);
  const [resetToken, setResetToken] = useState(0);
  const view = useRef<MoveView | null>(null);
  const dock = useRef<HTMLDivElement>(null);
  const reducedMotion = useReducedMotion();
  const hovers = useMediaQuery('(hover: hover)');
  const partnerOf = (id: string | undefined) => partners.find((partner) => partner.volume.volumeId === id);
  const shown = partnerOf(hovered ?? chosen);
  const hover = (id: string | undefined) => {
    // While the keyboard is in the panel the pointer leaves it be, so that no link changes or goes from under the focus.
    if (!dock.current?.contains(document.activeElement)) setHovered((last) => id ?? (chosen === undefined ? last : undefined));
  };
  /** Chooses a volume or none, and says so, since the panel, which changes with the pointer too, isn't read by itself. */
  const choose = (id: string | undefined) => {
    setHovered(undefined);
    setChosen(id);
    const partner = partnerOf(id);
    if (id !== chosen) announce(partner ? spoken(partner, volume.name) : words.panelEmpty);
  };
  /** A click or Enter on a volume shows it, or hides it when it is the one chosen, at once (`toggleSelection`). */
  const toggle = (id: string) => choose(id === chosen ? undefined : id);
  /** Escape, or a click where no volume is, closes the panel (`clearSelection`). */
  const clear = () => choose(undefined);
  if (partners.length === 0) {
    return (
      <>
        <Back trail={trail} />
        <Empty title={words.empty} detail={volume.indexed ? words.emptyDetail : words.emptyNotIndexed} />
      </>
    );
  }
  return (
    <>
      <p className="note">{volume.indexed ? words.connectionsDetail : words.notIndexed}</p>
      <Back trail={trail}>
        <ViewButtons onMove={(move) => view.current?.(move)} />
        <button type="button" onClick={() => setResetToken((token) => token + 1)}>
          {words.resetView}
        </button>
      </Back>
      <div className="analytics-pane" onPointerLeave={() => setHovered(undefined)}>
        <div className="person-network-frame">
          <Suspense fallback={<div className="network-cy" aria-hidden="true" />}>
            <VolumeCanvas
              answer={answer}
              shown={shown?.volume.volumeId}
              active={active}
              resetToken={resetToken}
              viewRef={view}
              reducedMotion={reducedMotion}
              onPartner={toggle}
              onHover={hovers ? hover : undefined}
              onEmpty={hovers ? clear : undefined}
            />
          </Suspense>
          <NetworkList
            label={words.canvas(volume.name)}
            help={words.canvasHelp}
            options={partners.map((partner) => ({
              id: partner.volume.volumeId,
              text: [partner.volume.name, ...referenceLines(partner, words.thisVolume)].join(', '),
            }))}
            active={active}
            shown={chosen}
            onActive={setActive}
            onActivate={toggle}
            onClear={clear}
          />
        </div>
        {/* A volume pointed at is chosen as the focus comes to its links, and stays though the pointer goes. */}
        <div className="person-dock" ref={dock} onFocus={() => hovered !== undefined && choose(hovered)}>
          {shown ? (
            <Panel partner={shown} centre={volume} trail={trail} />
          ) : (
            <p className="analytics-caption">{words.panelEmpty}</p>
          )}
        </div>
      </div>
      <Legend partners={partners} />
      <ConnectionsTable answer={answer} />
    </>
  );
}

/** What can't be counted or opened of a volume. */
const partnerNote = ({ title, indexed }: ConnectedVolume) => (!title ? words.partnerNotListed : indexed ? undefined : words.partnerNotIndexed);

/** The panel's words of a volume, as a screen reader is told them. */
function spoken(partner: ConnectedPartner, centre: string): string {
  const { volume } = partner;
  return [volume.name, volume.title, ...referenceLines(partner, centre), partnerNote(volume)].filter(Boolean).join('. ');
}

/** The volume shown (`VolumePartnerPanel`): its name and title, its references each way, and the ways to open it. */
function Panel({ partner, centre, trail = [] }: { partner: ConnectedPartner; centre: ConnectedVolume; trail?: string[] }) {
  const { volumeId, name, title } = partner.volume;
  const note = partnerNote(partner.volume);
  return (
    <>
      <h2>{name}</h2>
      {title && <p>{title}</p>}
      {referenceLines(partner, centre.name).map((line) => (
        <p key={line} className="analytics-caption">
          {line}
        </p>
      ))}
      {note && <p className="note">{note}</p>}
      {title && (
        <>
          <Link className="button" to="/graph/$volumeId" params={{ volumeId }} search={{ trail: [...trail, centre.volumeId].slice(-longestTrail) }} title={words.exploreHelp}>
            {words.explore}
          </Link>
          <Link className="button" to="/browse/$volumeId" params={{ volumeId }} title={copy.lookup.viewVolumeHelp}>
            {copy.lookup.viewVolume}
          </Link>
        </>
      )}
    </>
  );
}

/** What the colours and the lines say, of the colours drawn. */
function Legend({ partners }: { partners: ConnectedPartner[] }) {
  const drawn = new Set(partners.map(direction));
  const items = [
    ...(drawn.has('inbound') ? [{ swatch: 'inbound', label: words.legendInbound }] : []),
    ...(drawn.has('outbound') ? [{ swatch: 'outbound', label: words.legendOutbound }] : []),
    ...(drawn.has('both') ? [{ swatch: 'both', label: words.legendBoth }] : []),
  ];
  return (
    <ul className="graph-legend" aria-label={copy.graph.legend}>
      {items.map(({ swatch, label }) => (
        <li key={swatch}>
          <span className={`swatch ${swatch}`} aria-hidden="true" /> {label}
        </li>
      ))}
      <li>{words.legendWidth}</li>
    </ul>
  );
}

/**
 * Every volume with its references each way. A volume this server hasn't indexed has references it can't count: the table
 * says so of a partner, and has no column of those of the volume at the centre.
 */
function ConnectionsTable({ answer: { volume, partners } }: { answer: VolumeConnections }) {
  return (
    <div className="volume-graph-table">
      <DataTable
        table={{
          title: words.table(partners.length),
          columns: words.columns.slice(0, volume.indexed ? 3 : 2),
          rows: partners.map((partner) => {
            const to = partner.referencesTo > 0 || partner.volume.indexed ? partner.referencesTo.toLocaleString('en-US') : words.rowNotIndexed;
            return [partner.volume.name, to, ...(volume.indexed ? [partner.referencesFrom.toLocaleString('en-US')] : [])];
          }),
        }}
        cell={(row, column, text) =>
          column === 0 ? (
            <>
              {text}
              <span className="caption">{partners[row]?.volume.title ?? words.rowNotListed}</span>
            </>
          ) : (
            text
          )
        }
      />
    </div>
  );
}

/** The volume's documents the index holds, each of which opens its own graph (`documentPickerList`), in reading order. */
function Documents({ volumeId }: { volumeId: string }) {
  const documents = useQuery(volumeDocumentsQuery(volumeId));
  if (documents.error && !documents.data) return <Empty failed title={words.documentsError} detail={errorMessage(documents.error)} />;
  if (!documents.data) {
    return (
      <p className="analytics-loading" role="status">
        {copy.browse.loading}
      </p>
    );
  }
  if (documents.data.length === 0) return <Empty title={words.noDocuments} detail={words.noDocumentsDetail} />;
  return (
    <>
      <p className="note">{words.documentsDetail}</p>
      <ol className="document-list">
        {documents.data.map((document) => (
          <li key={document.documentId}>
            <Link to="/graph/$volumeId/$documentId" params={{ volumeId, documentId: document.documentId }}>
              {document.displayTitle}
            </Link>
            {document.dateline && <p className="meta">{document.dateline}</p>}
          </li>
        ))}
      </ol>
    </>
  );
}
