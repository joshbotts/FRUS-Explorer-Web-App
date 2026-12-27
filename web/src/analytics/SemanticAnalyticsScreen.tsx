// Semantic Analytics (PLAN's S28b, S28c), at /analytics/semantic, which the Mac's Analytics menu lists after Archival
// Analytics: the bundled semantic map, its 314,616 documents each where the layout put it, drawn by the web's own WebGL2
// renderer on the app's dark ground, with pan and zoom by pointer and keyboard and a fit to the whole (SemanticMap.tsx);
// and beside it the map's regions in a table, largest first, with the summary the app's accessibility list opens with:
// under a scope, every region with a document in it, counted in it, as the app's list and its regions table are (its
// L126). A browser without WebGL2 has the table and a sentence, and fetches no points; one whose WebGL2 fails as the map
// is made has the table and a sentence of its own, the reason in the console.
//
// Since S28c the map is read as the app's is: coloured by a lens the picker names (Regions, Era, On This Server, the
// app's Downloaded, and Provenance), each point's slot the server's, with the lens's key and caption; scoped by the
// scope bar's choices and the administrations, as Archival Analytics scopes, the points outside the scope ghosted; its
// regions named over it; a region's card and a point's, the app's (SemanticMapCards.tsx). The address is the kit's
// `SemanticMapRequest`: the lens, the scope, and the document a link reveals, as the reader's rail's On the Map does,
// or the region it focuses, against the layout it was named in. Every point, slot, name and card is the server's.
//
// Since S28e, the map's tools: with Lasso on, a drag draws a lasso, whose card says what it caught and saves it as a
// working corpus; a region's card saves its region the same way; a point's card sets the axis's poles, its volume as the
// low end or the high, and the two lay the corpus out as a slice, each point by its projection and its own date (S42b),
// which the address carries, both poles or neither, as the request does, until Back to the map; a point's card lists its
// nearest in meaning; and Export writes the regions' CSV with the kit's method block, or draws the figure as PNG with
// the kit's caption band, as the analytics' are. On a slice, a pick, a lasso and a document shown find their points
// among the slice's, and the two volumes it runs between are named by their short citations.
//
// Since S34b the map is scoped to one of the reader's own sets too (L77): a tag, a collection, a working corpus or a
// saved search, which the scope menu lists under Your Research, as the app's menu beside Administration lists them, and
// the address carries as the set's record with the name it was chosen by. The line under the controls is the kit's for
// the set, and says so when its record has gone; a saved search's says it is running until it has. A set chosen is
// framed (L80): the kit's camera on the server, owed until the set's documents are on the layout drawn, and let go by
// any move of the reader's, a reveal, a region's focus, a slice or a scope of volumes. A small scope's documents are
// ringed (L81), on screen and in the figure, and a point's card opens its region in Browse (L79).
//
// Since S34d the page is Series Maps, as the app's window is since its L93 (FRUS-Explorer#2152): Show picks the map,
// Meaning, or in its place the series' Timeline (SeriesTimeline.tsx) from the bundled series maps, or the
// Cross-References; each under a header of its own (SeriesMapsHeader.tsx), with the scope and Color by serving the three,
// the Lasso Meaning's alone, and Export the shown map's, as the app's toolbar has them (L76). A president's term scopes
// the map and the Timeline to the documents the series' dates put in it (L97), on the server.
//
// Since S34e the Cross-References are drawn (SeriesGraph.tsx): the series' links under the layout's points, coloured by
// the map's lens and ghosted by its scope, the scope's most cited named by the kit's labels, a document's card under the
// graph, and the table of the most cited beside it; a set chosen is framed on the graph as on the map (L80), owed until
// the graph is shown with the set's documents, and Export writes the most cited as CSV or draws the graph's figure.
//
// Since S42b a reader's On the Map opens any of the three on its document, which stays on all three (the app's L147,
// FRUS-Explorer#2272): Meaning's point, the Timeline's day and the graph's card, whichever is shown first. The page keeps the
// Timeline's day and the graph's document while another map is shown, the reader's own too, as the app's window does.
import { useQuery, useQueryClient } from '@tanstack/react-query';
import { getRouteApi } from '@tanstack/react-router';
import { useEffect, useEffectEvent, useId, useMemo, useRef, useState } from 'react';
import type { AnalyticsContext } from '../api/analytics';
import { archivalContextQuery } from '../api/archivalAnalytics';
import { counted as waitedFor } from '../api/changes';
import { ApiError, errorMessage } from '../api/client';
import {
  bytesPerPoint,
  type LassoPath,
  type SemanticMapCameraAnswer,
  type SemanticMapFrame,
  type SemanticMapLassoCapture,
  type SemanticMapLens,
  type SemanticMapListedRegion,
  type SemanticMapPoint,
  type SemanticMapPoles,
  type SemanticMapReadingContext,
  type SemanticMapRegions,
  type SemanticMapScopeAsk,
  saveLassoCorpus,
  semanticMapCSV,
  semanticMapFigure,
  semanticMapFlagsQuery,
  semanticMapFrame,
  semanticMapLasso,
  semanticMapLensQuery,
  semanticMapPick,
  semanticMapPointsQuery,
  semanticMapReadingQuery,
  semanticMapRegionsQuery,
  type SemanticMapRequestAnswer,
  semanticMapRequestQuery,
  semanticMapReveal,
  semanticMapScopeQuery,
  semanticMapSetsQuery,
  semanticMapSlicePick,
  semanticMapSlicePointsQuery,
  semanticMapSliceQuery,
} from '../api/semanticMap';
import { volumeScopesQuery } from '../api/searchSets';
import {
  type SeriesGraphCard,
  seriesGraphCardQuery,
  seriesGraphCSV,
  seriesGraphFigure,
  seriesGraphFrame,
  seriesGraphLinksQuery,
  seriesGraphPointsQuery,
  seriesTimelineCSV,
  seriesTimelineFigure,
} from '../api/seriesMaps';
import { meQuery } from '../api/userData';
import { copy } from '../copy';
import { announce, useAnswerSaid } from '../shell/announce';
import { noteFocus } from '../shell/focus';
import { useHeadingReady } from '../shell/headingFocus';
import { MenuButton } from '../shell/MenuButton';
import { useNotePage } from '../shell/notePage';
import { useEditorClient } from '../shell/role';
import { saveFile } from '../shell/saveFile';
import { ScopePicker } from '../shell/ScopePicker';
import { whose } from '../shell/space';
import { useDocumentTitle } from '../shell/useDocumentTitle';
import { addressScope, type ScopeGroup, scopeFields, scopeGroups, scopeValue, shortListPlace } from './analyticsRules';
import { Empty } from './CorpusAnalyticsScreen';
import { DataTable } from './PersonAnalyticsScreen';
import { type DrawnView, type MapFocus, SemanticMap, type SliceScale } from './SemanticMap';
import { AxisCard, LassoCard, type MapNotice, NotOnMap, PointCard, RegionCard } from './SemanticMapCards';
import { supportsWebGL2 } from './semanticMapRenderer';
import { cameraFrom, lassoPointLimit, pointAt, type Rgba, type SemanticSearch, seriesMaps, swatchColour, thinnedLasso } from './semanticMapRules';
import { type MeasuredLines, SeriesCrossReferences, useGraph } from './SeriesGraph';
import { SeriesMapsHeader } from './SeriesMapsHeader';
import { SeriesTimeline, useTimeline } from './SeriesTimeline';
import { opaqueColours } from './seriesTimelineRules';

const route = getRouteApi('/analytics/semantic');
const words = copy.semanticAnalytics;
const corpus = copy.corpusAnalytics;
const series = copy.seriesMaps;

/** The regions the table lists and its opening line counts, with the documents they hold and those between regions. */
export interface CountedRegions {
  readonly regions: readonly Pick<SemanticMapListedRegion, 'id' | 'documentCount'>[];
  readonly inRegions: number;
  readonly betweenRegions: number;
}

/** The whole map's regions, as the map's own answer counts them. */
export function wholeMap(answer: SemanticMapRegions): CountedRegions {
  return {
    regions: answer.regions,
    inRegions: answer.documentCount - answer.unclusteredCount,
    betweenRegions: answer.unclusteredCount,
  };
}

/**
 * The regions' table, as the app's regions table and its list are (`listedClusters`): the regions counted, the scope's
 * where one is on, by the terms the map names each by, largest first, ties by id.
 */
export function regionRows(answer: SemanticMapRegions, counted: CountedRegions): string[][] {
  const terms = new Map(answer.regions.map((region) => [region.id, region.terms.join(' ')]));
  return [...counted.regions]
    .sort((a, b) => b.documentCount - a.documentCount || a.id - b.id)
    .map((region) => [String(region.id), terms.get(region.id) ?? '', region.documentCount.toLocaleString('en-US')]);
}

/** The scope the address names: the scope menu's, a presidency's, or one of the reader's sets, by the name it was chosen by. */
function mapScope(search: SemanticSearch): SemanticMapScopeAsk {
  if (search.scopeRecord) return { kind: 'set', record: search.scopeRecord, label: search.scopeLabel };
  if (search.administration) return { kind: 'administration', id: search.administration };
  return addressScope({
    subseries: search.subseries, volume: search.volume, topic: search.topic, subtopic: search.subtopic,
    volumes: search.volumes, scopeLabel: search.scopeLabel,
  });
}

function scopeKey(scope: SemanticMapScopeAsk): string {
  if (scope?.kind === 'set') return `set:${scope.record}`;
  return scope?.kind === 'administration' ? `administration:${scope.id}` : scopeValue(scope);
}

/** The prefix of a set's value in the scope menu, before its record. */
const setValue = 'set:';

/**
 * The scope's choices over the series, as the app's map offers them (`scopeControls`): the analytics scope menu's, and
 * the administration menu's presidencies, one with no volume the map places disabled and saying so; and since S34b the
 * reader's own sets, Your Research's four lists in its order, each a group named by its kind, none when the reader has
 * none (`SemanticMapReaderSetsMenu`). The app gives each of these a menu of its own; here they are one, so the reader's
 * sets come first and the presidencies before the long lists, as `scopeGroups` orders its own (S37b).
 */
function useMapScopes(reading: SemanticMapReadingContext | undefined): ScopeGroup[] {
  const context = useQuery(archivalContextQuery);
  const me = useQuery(meQuery);
  const scopes = useQuery({ ...volumeScopesQuery, enabled: me.data?.userData === true });
  const sets = useQuery({ ...semanticMapSetsQuery, enabled: me.data?.userData === true });
  return useMemo(() => {
    // A reader's volume scope is resolved against the series, as the bar resolves it against its population.
    const series = new Set(context.data?.seriesVolumeIds ?? []);
    const resolved = scopes.data?.items.map((scope) => ({ ...scope, indexedVolumeIds: scope.volumeIds.filter((id) => series.has(id)) }));
    const asContext = { subseries: context.data?.subseries ?? [], topics: context.data?.topics ?? [] } as AnalyticsContext;
    // The map's scope with nothing narrowed is the series, "Whole corpus", as the app's bar names it here
    // (`wholeScope: .series`, FRUS-Explorer#2187).
    const groups = scopeGroups(asContext, resolved, 'series');
    const administrations = reading?.administrations ?? [];
    if (administrations.length > 0) {
      groups.splice(shortListPlace(groups), 0, {
        label: copy.archivalAnalytics.administration,
        options: administrations.map((profile) =>
          profile.mappedVolumes > 0
            ? { value: `administration:${profile.id}`, label: profile.president }
            : { value: `none:administration:${profile.id}`, label: words.administrationNone(profile.president), disabled: true },
        ),
      });
    }
    const research = sets.data;
    if (research) {
      const lists = [
        { kind: 'tag', items: research.tags, label: words.research.tag },
        { kind: 'collection', items: research.collections, label: words.research.collection },
        { kind: 'workingCorpus', items: research.workingCorpora, label: words.research.workingCorpus },
        { kind: 'savedSearch', items: research.savedSearches, label: words.research.savedSearch },
      ];
      const own = lists.filter((list) => list.items.length > 0).map((list) => ({
        label: whose(words.research.group(list.label), copy.spaces.teams.research(list.label)),
        options: list.items.map((item) => ({ value: `${setValue}${list.kind}:${item.id}`, label: item.name })),
      }));
      groups.splice(1, 0, ...own);
    }
    return groups;
  }, [context.data, scopes.data, sets.data, reading]);
}

/**
 * A value of the scope menu as the address's fields: each of them set or cleared. A set travels as its record, never as
 * its documents, with the name its item shows, as the app's request carries it.
 */
function scopeSearch(value: string, groups: ScopeGroup[]): Partial<SemanticSearch> | undefined {
  const cleared = {
    subseries: undefined, volume: undefined, topic: undefined, subtopic: undefined, volumes: undefined, scopeLabel: undefined,
    administration: undefined, scopeRecord: undefined,
  };
  if (value.startsWith('administration:')) return { ...cleared, administration: value.slice('administration:'.length) };
  const option = groups.flatMap((group) => group.options).find((each) => each.value === value);
  if (!option || option.disabled) return undefined;
  if (value.startsWith(setValue)) return { ...cleared, scopeRecord: value.slice(setValue.length), scopeLabel: option.label };
  return { ...cleared, ...scopeFields(option.scope) };
}

/** A frame owed to a set (L80): the scope it was chosen for, and the layout it is to be paid on. */
interface OwedFrame {
  scope: string;
  layout: string;
}

/** What the page shows beside the map: a region's card, a point's, and the notice for a page with no point, its sentences. */
interface Cards {
  region?: number;
  /** Which of the reader's openings its card is, each of which is said: none once the card is another scope's, or only stays. */
  opened?: number;
  point?: SemanticMapPoint;
  notOnMap?: string;
}

/**
 * What a link's address names, by its own fields: its answer, or why that could not be read; and whether the reader has
 * chosen a day on the Timeline, or a document on the graph, since they followed it.
 */
interface MapLink {
  key: string;
  answer?: SemanticMapRequestAnswer;
  failure?: string;
  dayChosen?: boolean;
  documentChosen?: boolean;
}

/** Why a link's document is not on a map: the page has no point on any, with what the server says has one; or the Timeline has no day for it. */
type Unshown = { why: 'noPoint'; detail: string } | { why: 'noDay' };

/** A lasso's capture, with the path, the scope and the slice it was drawn under, which its save draws again. */
interface Lassoed {
  serial: number;
  path: LassoPath;
  poles?: SemanticMapPoles;
  capture: SemanticMapLassoCapture;
}

/** One end of the axis: its volume, and the short citation its card names it by, which an address's comes without. */
interface Pole {
  volume: string;
  name?: string;
}

/** The axis's poles as the page holds them: the low end, the high end, either set alone while the reader chooses. */
interface Poles {
  negative?: Pole;
  positive?: Pole;
}

/** The poles an address's slice sets, both, or none. */
function polesNamed(named: SemanticMapPoles | undefined): Poles {
  return named ? { negative: { volume: named.from }, positive: { volume: named.to } } : {};
}

export function SemanticAnalyticsScreen() {
  useDocumentTitle(words.title);
  const search = route.useSearch();
  const navigate = route.useNavigate();
  const notePage = useNotePage();
  // The map shown (L76, L93): Meaning, the semantic map, or in its place the Timeline or the Cross-References, whose
  // answers are read while it is shown and the map's while it is.
  const shownKind = search.show;
  const mapShown = shownKind === undefined;
  const graphShown = shownKind === 'crossReferences';
  const regions = useQuery(semanticMapRegionsQuery);
  const reading = useQuery(semanticMapReadingQuery);
  useHeadingReady(!regions.isPending);
  const [webGL2] = useState(supportsWebGL2);
  const [failure, setFailure] = useState<string | undefined>(undefined);
  const drawable = webGL2 && failure === undefined;
  function unavailable(reason: string) {
    console.warn(`Semantic map: ${reason}`);
    setFailure(reason);
  }
  const points = useQuery({ ...semanticMapPointsQuery, enabled: drawable && regions.isSuccess && mapShown });
  const answer = regions.data;
  const whole = answer !== undefined && points.data !== undefined && points.data.byteLength === answer.documentCount * bytesPerPoint;
  const client = useQueryClient();
  const permitted = useEditorClient();
  const me = useQuery(meQuery);
  // Who saves what a card holds as a working corpus: anyone where the server keeps user data, but a viewer of a team (S39c).
  const editor = me.data?.userData === true ? permitted : null;

  // The slice the address names, both poles or neither: its answer, and its points once it is laid out.
  const named: SemanticMapPoles | undefined = search.from !== undefined && search.to !== undefined ? { from: search.from, to: search.to } : undefined;
  const sliceAnswer = useQuery({ ...semanticMapSliceQuery(named ?? { from: '', to: '' }), enabled: named !== undefined && drawable && mapShown });
  const sliceFor = named && sliceAnswer.data?.from === named.from && sliceAnswer.data.to === named.to ? sliceAnswer.data : undefined;
  const addressRefusal = sliceFor?.refusal;
  const laid = sliceFor && !sliceFor.refusal ? sliceFor : undefined;
  const slicePoints = useQuery({ ...semanticMapSlicePointsQuery(named ?? { from: '', to: '' }), enabled: laid !== undefined && whole });
  const sliceData = slicePoints.data;
  // The named slice, once its answer and its points have come.
  const ready =
    named && laid && sliceData && sliceData.poles.from === named.from && sliceData.poles.to === named.to && answer &&
    sliceData.points.byteLength === answer.documentCount * bytesPerPoint
      ? { poles: named, answer: laid, points: sliceData.points }
      : undefined;
  // A slice the address names that could not be laid out or read, which the axis's card says.
  const sliceFailure = named && !addressRefusal ? (sliceAnswer.error ?? slicePoints.error ?? undefined) : undefined;
  // The slice the address names is still being laid out, or its points are on their way.
  const laying = named !== undefined && !addressRefusal && !sliceFailure && !ready;
  // The last slice drawn stays while the next one comes, as the app's re-layout never shows the plane between two slices;
  // it goes with the address's slice, and is never drawn again once the map has been.
  const [kept, setKept] = useState<typeof ready>(undefined);
  if (ready && (ready.points !== kept?.points || ready.answer !== kept?.answer)) setKept(ready);
  if (!named && kept) setKept(undefined);
  const sliced = ready ?? (laying ? kept : undefined);
  // What is drawn: the slice's points and grid, or the map's.
  const drawnPoints = sliced?.points ?? points.data;
  const layoutKey = sliced ? `slice:${sliced.poles.from}|${sliced.poles.to}` : 'map';
  const sliceEnds = sliced && { from: sliced.answer.fromName, to: sliced.answer.toName };
  const sliceScale: SliceScale | undefined = sliced && sliceEnds
    ? {
        ...sliceEnds,
        ticks: sliced.answer.ticks ?? [],
        gutterY: sliced.answer.gutterY,
        strip: sliced.answer.strip?.label,
        undatedCount: sliced.answer.scale?.undatedCount ?? 0,
      }
    : undefined;
  // A link's request waits for the slice it names, which re-lays every point before a document is shown on it.
  const requestReady = whole && mapShown && (named === undefined || !laying);

  // The lens: the address's, where this server draws it, or Regions, as the app falls back.
  const lenses = reading.data?.lenses ?? [];
  const lens = lenses.find((each) => each.id === search.lens) ?? lenses.find((each) => each.id === 'cluster');
  // The Cross-References' points are coloured by the same lens (`applyToGraph`).
  const slots = useQuery({ ...semanticMapLensQuery(lens?.id ?? 'cluster'), enabled: drawable && lens !== undefined && (mapShown || graphShown) });
  // What is drawn: a lens's slots with its own palette and key, the last lens's until the next lens's slots have come.
  const drawnLens = lenses.find((each) => each.id === slots.data?.lens);
  const drawn = drawnLens && slots.data && answer && slots.data.slots.length === answer.documentCount
    ? { id: drawnLens.id, slots: slots.data.slots, palette: drawnLens.palette as readonly Rgba[] }
    : undefined;

  // The scope: its facts and the regions the keyboard lists, and, under one, the mask that ghosts the rest.
  const scope = mapScope(search);
  const chosen = scopeKey(scope);
  const groups = useMapScopes(reading.data);
  const facts = useQuery(semanticMapScopeQuery(scope));
  const flags = useQuery({ ...semanticMapFlagsQuery(scope, chosen), enabled: drawable && scope !== undefined && mapShown });
  // The ghost drawn: none for the whole series at once, and under a scope its mask, the last one's until its own has come.
  const ghost = scope === undefined ? { key: 'whole' } : flags.data ? { key: flags.data.key, flags: flags.data.flags } : { key: 'whole' };
  // The Timeline, under the map's lens and scope (L76), coloured as its answer's lens colours the bars (`opaqueColours`).
  const timeline = useTimeline(scope, lens?.id ?? 'cluster', shownKind === 'chronology' && lens !== undefined);
  const timelineLens = lenses.find((each) => each.id === timeline.answer?.lens);
  const timelineColours = useMemo(() => (timelineLens ? opaqueColours(timelineLens.palette) : undefined), [timelineLens]);
  // The Cross-References, under the map's scope (L76): their answer, and where the browser draws them their points and
  // links, read once, and the scope's ghost.
  const graph = useGraph(scope, graphShown, drawable);
  const graphPoints = useQuery({ ...seriesGraphPointsQuery, enabled: drawable && graphShown });
  const graphLinks = useQuery({ ...seriesGraphLinksQuery, enabled: drawable && graphShown });

  const [cards, setCards] = useState<Cards>({});
  /** Why the last point asked of the map, by a press or from a card, could not be shown: until the next, or another scope. */
  const [showFailure, setShowFailure] = useState<string | undefined>(undefined);
  const [lasso, setLasso] = useState<Lassoed | undefined>(undefined);
  const [lassoing, setLassoing] = useState(false);
  // A lasso's answer on its way, or why it did not come.
  const [gathering, setGathering] = useState<{ serial: number; failure?: string } | undefined>(undefined);
  // A scope drops the point's card and the notice, which may name a document it ghosts, as the app's `setScope` drops its
  // selection, and the lasso's capture, whose count a redraw under the scope would no longer give; the region's card
  // stays, its counts the scope's. The cards adjusted as the page draws, not after.
  const [cardsScope, setCardsScope] = useState(chosen);
  // The frame a set is owed, from its choice, or from the address that names it, on the layout the address names, until
  // its documents are on that layout (`owesScopeFrame`).
  const [owed, setOwed] = useState<OwedFrame | undefined>(() =>
    search.scopeRecord
      ? { scope: chosen, layout: search.from !== undefined && search.to !== undefined ? `slice:${search.from}|${search.to}` : 'map' }
      : undefined,
  );
  // The camera the map was last brought to, a set's frame paid, a reveal's or a region's, which a map drawn anew opens on:
  // kept, as the graph's is below, until the reader moves the map or leaves the scope.
  const [focus, setFocus] = useState<MapFocus | undefined>(undefined);
  const focusSerial = useRef(0);
  // The frame a set is owed on the graph (L80), from its choice or the address that names it, until the graph is shown
  // with the set's documents, and let go by any move of the graph's or another scope, as the app's graph owes its own
  // (`SeriesViewsModel.requestScopeFrame`). Paid, it is kept as the graph's focus until the same, so that the graph drawn
  // again, after another map was shown, opens on it only while the reader has not moved it or left the set.
  const [graphOwed, setGraphOwed] = useState<string | undefined>(() => (search.scopeRecord ? chosen : undefined));
  const [graphFocus, setGraphFocus] = useState<MapFocus | undefined>(undefined);
  const graphFocusSerial = useRef(0);
  // The Timeline's day and the graph's document, kept while another map is shown (`SeriesViewsModel`): a link's, or the
  // reader's own; and the link's document on its way to the graph, with how close the camera is brought to it, and why its
  // card could not be read, if it couldn't.
  const [day, setDay] = useState<string | undefined>(undefined);
  const [graphCard, setGraphCard] = useState<SeriesGraphCard | undefined>(undefined);
  const [graphHeld, setGraphHeld] = useState<{ row: number; halfExtent: number; failure?: string } | undefined>(undefined);
  // Said on each map it is true of, until the reader chooses on one of them, takes another scope, or dismisses it on any.
  const [unshown, setUnshown] = useState<Unshown | undefined>(undefined);
  if (cardsScope !== chosen) {
    setCardsScope(chosen);
    setCards((current) => ({ region: current.region }));
    setShowFailure(undefined);
    setLasso(undefined);
    setGathering(undefined);
    setUnshown(undefined);
    // A frame owed to the scope left goes with it, and a set reached by the address alone, by Back or Forward, is owed
    // its own, as one chosen from the menu is.
    if (owed?.scope === cardsScope) setOwed(undefined);
    if (chosen.startsWith(setValue) && owed?.scope !== chosen) setOwed({ scope: chosen, layout: layoutKey });
    setFocus(undefined);
    setGraphOwed(chosen.startsWith(setValue) ? chosen : undefined);
    setGraphFocus(undefined);
  }
  // Another map shown in this one's place, or this one again, with the region's card the reader left open; and why a point
  // could not be shown answers a press made before.
  const [shownSeen, setShownSeen] = useState(shownKind);
  if (shownSeen !== shownKind) {
    setShownSeen(shownKind);
    setShowFailure(undefined);
    setCards((current) => ({ ...current, opened: undefined }));
  }
  const point = cards.point;

  // The axis's poles. The address's slice sets both; a refusal of them lets the high end go and says why, as the app's
  // second `setPole` would.
  const [poles, setPoles] = useState<Poles>(() => polesNamed(named));
  const [notice, setNotice] = useState<string | undefined>(undefined);
  const namedKey = named ? `${named.from}|${named.to}` : '';
  const [namedSeen, setNamedSeen] = useState(namedKey);
  if (namedKey !== namedSeen) {
    setNamedSeen(namedKey);
    setPoles(polesNamed(named));
    setNotice(undefined);
  }
  const [refusalSeen, setRefusalSeen] = useState<string | undefined>(undefined);
  if (named && addressRefusal && refusalSeen !== namedKey) {
    setRefusalSeen(namedKey);
    setPoles({ negative: { volume: named.from, name: sliceFor?.fromName } });
    setNotice(addressRefusal.notice);
  }
  const poleSerial = useRef(0);
  // The view on screen, as the map last drew it, which the figure is drawn through; and the graph's, with the lines its
  // labels were measured in.
  const viewRef = useRef<DrawnView | null>(null);
  const graphViewRef = useRef<DrawnView | null>(null);
  const graphMeasuredRef = useRef<MeasuredLines | null>(null);
  const [exportFailure, setExportFailure] = useState<string | undefined>(undefined);
  const lassoSerial = useRef(0);
  const openings = useRef(0);
  const pointHeading = useRef<HTMLHeadingElement>(null);
  const keysRef = useRef<HTMLDivElement>(null);
  const cardsRef = useRef<HTMLDivElement>(null);
  const wantsPointFocus = useRef<(() => boolean) | null>(null);
  // The document whose button in a region's card showed the point, where the keyboard goes back to when its card closes.
  const returnTo = useRef<string | undefined>(undefined);
  // Only the latest pick or show lands, and only under the scope it was asked in: a late answer is let go.
  const askSerial = useRef(0);
  const latestScope = useRef(chosen);
  useEffect(() => {
    latestScope.current = chosen;
  }, [chosen]);
  const lensId = useId();
  const layout = answer?.layoutIdentity ?? reading.data?.layoutIdentity ?? '';
  const gridExtent = sliced?.answer.gridExtent ?? answer?.gridExtent ?? 30_000;
  // The layout a pick, a lasso or a document shown was asked on: a late answer for another is let go.
  const latestLayout = useRef(layoutKey);
  useEffect(() => {
    latestLayout.current = layoutKey;
  }, [layoutKey]);
  // A slice laid out, or the map's plane drawn again, takes the place of a frame owed on another layout.
  const [owedLayoutSeen, setOwedLayoutSeen] = useState(layoutKey);
  if (owedLayoutSeen !== layoutKey) {
    setOwedLayoutSeen(layoutKey);
    if (owed && owed.layout !== layoutKey) setOwed(undefined);
  }
  // A frame owed on the address's slice, which the server refused or could not lay out, is paid on the map's plane,
  // which is drawn instead, as the app's continuation frames the plane once its pole is refused.
  if (owed && owed.layout !== 'map' && layoutKey === 'map' && (addressRefusal || sliceFailure)) setOwed({ scope: owed.scope, layout: 'map' });

  /** A reveal or a region's focus: the camera brought to it, which takes the place of a frame a set was owed. */
  function bring(camera: { x: number; y: number; halfExtent: number } | undefined) {
    if (!camera) return;
    setOwed(undefined);
    focusSerial.current += 1;
    setFocus({ camera: cameraFrom(camera, gridExtent), serial: focusSerial.current });
  }

  // The frame owed to the set chosen, asked for once the map is drawn whole on the layout it is owed on, and paid unless
  // something has taken its place since; a set none of whose documents has a place there leaves the camera where it is,
  // and the frame owed (`payOwedScopeFrame`).
  const owedKey = owed && owed.scope === chosen && owed.layout === layoutKey && whole && drawable && mapShown ? `${owed.scope}|${owed.layout}` : undefined;
  const payFrame = useEffectEvent((key: string, answer: SemanticMapFrame) => {
    if (!owed || `${owed.scope}|${owed.layout}` !== key || !answer.camera) return;
    setOwed(undefined);
    focusSerial.current += 1;
    setFocus({ camera: cameraFrom(answer.camera, gridExtent), serial: focusSerial.current });
  });
  useEffect(() => {
    if (!owedKey) return;
    const controller = new AbortController();
    void semanticMapFrame(scope, sliced?.poles, controller.signal)
      .then((answer) => payFrame(owedKey, answer))
      .catch((error: unknown) => {
        if (!controller.signal.aborted) console.warn(`Semantic map: ${errorMessage(error)}`);
      });
    return () => controller.abort();
  }, [owedKey]); // eslint-disable-line react-hooks/exhaustive-deps

  // A move of the map lets the set's frame go, owed or paid (`cancelCameraMove`), as the graph's does below.
  function dropMapFrame() {
    setOwed(undefined);
    setFocus(undefined);
  }

  // The graph's frame owed to the set chosen, asked for once the graph is shown and drawn under the set's own answer,
  // and paid unless a move of the graph has taken its place since; a set none of whose documents the graph places leaves
  // the camera where it is, and the frame owed (`payOwedScopeFrame`).
  const graphExtent = graph.answer?.gridExtent ?? 30_000;
  const graphOwedKey =
    graphOwed !== undefined && graphOwed === chosen && graphShown && drawable && graph.settled && graphPoints.data && graphLinks.data ? graphOwed : undefined;
  const payGraphFrame = useEffectEvent((key: string, answer: SemanticMapFrame) => {
    if (graphOwed !== key || !answer.camera) return;
    setGraphOwed(undefined);
    graphFocusSerial.current += 1;
    setGraphFocus({ camera: cameraFrom(answer.camera, graphExtent), serial: graphFocusSerial.current });
  });
  // A move of the graph lets the set's frame go, owed or paid (`cancelCameraMove`).
  function dropGraphFrame() {
    setGraphOwed(undefined);
    setGraphFocus(undefined);
  }
  useEffect(() => {
    if (!graphOwedKey) return;
    const controller = new AbortController();
    void seriesGraphFrame(scope, controller.signal)
      .then((answer) => payGraphFrame(graphOwedKey, answer))
      .catch((error: unknown) => {
        if (!controller.signal.aborted) console.warn(`Series maps: ${errorMessage(error)}`);
      });
    return () => controller.abort();
  }, [graphOwedKey]); // eslint-disable-line react-hooks/exhaustive-deps

  /**
   * A point the server placed on the map, at its place in what is drawn: on a slice, where the slice puts its row, the
   * camera brought there at the reveal's extent.
   */
  function placed(found: SemanticMapPoint, camera?: SemanticMapCameraAnswer): { point: SemanticMapPoint; camera?: SemanticMapCameraAnswer } {
    if (!sliced) return { point: found, camera };
    const at = pointAt(sliced.points, found.row);
    if (!at) return { point: found, camera };
    return { point: { ...found, x: at[0], y: at[1] }, camera: camera ? { x: at[0], y: at[1], halfExtent: camera.halfExtent } : undefined };
  }

  // The document a link names, or the region. Its answer, which no scope changes, is read once, for the page's three maps;
  // where it can't be read, it is asked for again as another of them is shown. An address that names neither, as the
  // header's does, leaves the last link's as it was, for the way Back to it.
  const asked = search.document !== undefined || search.region !== undefined;
  const requestKey = `${search.document ?? ''}|${search.region ?? ''}|${search.layout ?? ''}`;
  const request = semanticMapRequestQuery({ scope, document: search.document, region: search.region, layout: search.layout });
  const [link, setLink] = useState<MapLink>({ key: requestKey });
  if (asked && link.key !== requestKey) {
    setLink({ key: requestKey });
    setUnshown(undefined);
    setGraphHeld(undefined);
  }
  // A link's document is held on the Timeline and the graph, whichever map is shown (`SeriesViewsModel.hold(documentKey:of:)`):
  // its day, where the series dates it to one, and none left there otherwise; and its row on the graph. What the reader has
  // chosen on either since they followed the link stands.
  const hold = useEffectEvent((data: SemanticMapRequestAnswer) => {
    setLink({ ...link, answer: data, failure: undefined });
    const reveal = data.reveal;
    if (!reveal) return;
    if (!reveal.point || !reveal.camera) {
      setUnshown({ why: 'noPoint', detail: reveal.detail ?? '' });
      return;
    }
    if (!link.dayChosen) {
      setDay(reveal.day);
      setUnshown(reveal.day === undefined ? { why: 'noDay' } : undefined);
    }
    if (!link.documentChosen) setGraphHeld({ row: reveal.point.row, halfExtent: reveal.camera.halfExtent });
  });
  const unread = asked && link.answer === undefined;
  useEffect(() => {
    if (!unread) return;
    let live = true;
    void client
      .fetchQuery(request)
      .then((data) => {
        if (live) hold(data);
      })
      .catch((error: unknown) => {
        if (live) setLink((current) => ({ ...current, failure: errorMessage(error) }));
      });
    return () => {
      live = false;
    };
  }, [unread, requestKey, shownKind]); // eslint-disable-line react-hooks/exhaustive-deps

  // On Meaning it is applied once the map has loaded, the document revealed or the region focused, as the app applies a
  // continuation (`applyContinuedRequestIfNeeded`); and once, though a slice laid out later makes the page ready again. A
  // request the reader then moves away from is not applied again until the address names another.
  const appliedRequest = useRef<string | undefined>(undefined);
  const applyRequest = useEffectEvent((data: SemanticMapRequestAnswer) => {
    appliedRequest.current = requestKey;
    // A link's request goes before a pick still on its way.
    askSerial.current += 1;
    returnTo.current = undefined;
    if (data.reveal?.revealed && data.reveal.point) {
      const shown = placed(data.reveal.point, data.reveal.camera);
      setCards({ point: shown.point });
      bring(shown.camera);
      announce(copy.said.cardOpen(shown.point.headline));
    } else if (data.focus?.focused) {
      openings.current += 1;
      setCards({ region: data.focus.region, opened: openings.current });
      bring(data.focus.camera);
    } else if (data.reveal) {
      // The page has no point, which is said where no point's card is: the last one's goes, and a region's stays, as the app's.
      setCards((current) => ({ region: current.region }));
    }
  });
  const linked = asked && requestReady ? link.answer : undefined;
  useEffect(() => {
    if (linked && appliedRequest.current !== requestKey) applyRequest(linked);
  }, [linked, requestKey]);

  // The document held on the graph, once the graph is shown and its answer has come: its card, and the camera brought to
  // it in place of a frame a set was owed (`applyHeldDocument`).
  const heldRow = graphShown && graph.answer ? graphHeld?.row : undefined;
  const landOnGraph = useEffectEvent((card: SeriesGraphCard) => {
    if (!graphHeld) return;
    setGraphHeld(undefined);
    setGraphCard(card);
    setGraphOwed(undefined);
    graphFocusSerial.current += 1;
    setGraphFocus({ camera: cameraFrom({ x: card.x, y: card.y, halfExtent: graphHeld.halfExtent }, graphExtent), serial: graphFocusSerial.current });
    announce(copy.said.cardOpen(card.headline));
  });
  useEffect(() => {
    if (heldRow === undefined) return;
    let live = true;
    void client
      .fetchQuery(seriesGraphCardQuery(heldRow))
      .then((card) => {
        if (live) landOnGraph(card);
      })
      .catch((error: unknown) => {
        if (live) setGraphHeld((current) => current && { ...current, failure: errorMessage(error) });
      });
    return () => {
      live = false;
    };
  }, [client, heldRow]);

  /** A day the reader chooses on the Timeline, or none: theirs goes before a link's still on its way. */
  function chooseDay(iso: string | undefined) {
    setLink((current) => ({ ...current, failure: undefined, dayChosen: true }));
    setUnshown(undefined);
    setDay(iso);
  }

  /** A document the reader chooses on the graph, or none, as a day. */
  function chooseGraphDocument(card: SeriesGraphCard | undefined) {
    setLink((current) => ({ ...current, failure: undefined, documentChosen: true }));
    setUnshown(undefined);
    setGraphHeld(undefined);
    setGraphCard(card);
  }

  /**
   * What the reader chooses on Meaning, or the notice closed there: a link that could not be read, or whose page has no
   * point, is said on none of the maps after it. That a document has no day is the Timeline's own to say.
   */
  function goOnFromLink() {
    setLink((current) => ({ ...current, failure: undefined }));
    setUnshown((current) => (current?.why === 'noPoint' ? undefined : current));
  }

  // A point shown from a region's card takes the focus, so that the keyboard is on its card, or is said to a reader who has
  // gone on while it was looked up.
  useEffect(() => {
    const unmoved = wantsPointFocus.current;
    wantsPointFocus.current = null;
    if (!point || !unmoved) return;
    if (unmoved()) pointHeading.current?.focus();
    else announce(copy.said.cardOpen(point.headline));
  }, [point]);

  function change(fields: Partial<SemanticSearch>) {
    void navigate({ search: (previous) => ({ ...previous, ...fields }) });
  }

  async function pick(grid: [number, number], tolerance: number) {
    const serial = ++askSerial.current;
    setShowFailure(undefined);
    const asked = chosen;
    const askedLayout = layoutKey;
    try {
      // On a slice, among the slice's points, as the app's hit test scans the positions on screen.
      const found = sliced
        ? await semanticMapSlicePick(grid[0], grid[1], tolerance, scope, sliced.poles)
        : await semanticMapPick(grid[0], grid[1], tolerance, scope);
      if (serial !== askSerial.current || asked !== latestScope.current || askedLayout !== latestLayout.current) return;
      returnTo.current = undefined;
      // A point's card stands beside a region's, as the app's tap leaves its region's card (`select(at:)`); a pick that
      // finds nothing clears the point's card, as a tap on empty map does, and leaves a region's.
      setCards((current) => (found ? { region: current.region, point: found } : { region: current.region }));
      goOnFromLink();
    } catch (error) {
      if (serial !== askSerial.current || asked !== latestScope.current || askedLayout !== latestLayout.current) return;
      setShowFailure(errorMessage(error));
    }
  }

  async function show(key: string) {
    const serial = ++askSerial.current;
    setShowFailure(undefined);
    const asked = chosen;
    const askedLayout = layoutKey;
    const unmoved = noteFocus();
    try {
      const shown = await semanticMapReveal(key, scope);
      if (serial !== askSerial.current || asked !== latestScope.current || askedLayout !== latestLayout.current) return;
      const reveal = shown.reveal;
      goOnFromLink();
      if (reveal?.revealed && reveal.point) {
        const at = placed(reveal.point, reveal.camera);
        returnTo.current = key;
        wantsPointFocus.current = unmoved;
        setCards((current) => ({ region: current.region, point: at.point }));
        bring(at.camera);
      } else if (reveal) {
        setCards((current) => ({ region: current.region, notOnMap: reveal.detail ?? '' }));
      }
    } catch (error) {
      if (serial !== askSerial.current || asked !== latestScope.current || askedLayout !== latestLayout.current) return;
      setShowFailure(errorMessage(error));
    }
  }

  /**
   * Makes a document's volume one end of the axis (`setPole`): the low end, or the high one. With both set the server
   * lays the slice out, or refuses the pair in the app's words, which lets the end just set go, so that the reader's
   * earlier choice stands; a slice laid out goes in the address, unless the reader has gone to another page meanwhile.
   */
  async function setPole(pole: Pole, positive: boolean) {
    const onPage = notePage();
    const next: Poles = positive ? { ...poles, positive: pole } : { ...poles, negative: pole };
    const serial = ++poleSerial.current;
    setNotice(undefined);
    setPoles(next);
    if (next.negative === undefined || next.positive === undefined) return;
    const ends: SemanticMapPoles = { from: next.negative.volume, to: next.positive.volume };
    try {
      const answer = await client.fetchQuery(semanticMapSliceQuery(ends));
      if (serial !== poleSerial.current || !onPage()) return;
      if (answer.refusal) {
        setPoles(positive ? { negative: { volume: ends.from, name: answer.fromName } } : { positive: { volume: ends.to, name: answer.toName } });
        setNotice(answer.refusal.notice);
        return;
      }
      change(ends);
    } catch (error) {
      if (serial === poleSerial.current) setNotice(errorMessage(error));
    }
  }

  /** Back to the map (`clearSlice`): the poles cleared, the map's own plane drawn again, and the keyboard on the map. */
  function clearSlice() {
    poleSerial.current += 1;
    setPoles({});
    setNotice(undefined);
    if (named) change({ from: undefined, to: undefined });
    keysRef.current?.focus();
  }

  /** What a lasso drawn on the grid encloses, among the points drawn, under the scope: its card, or none. */
  async function lassoed(drawnPath: [number, number][]) {
    const serial = ++lassoSerial.current;
    const asked = chosen;
    const askedLayout = layoutKey;
    const askedPoles = sliced?.poles;
    // A stroke longer than the server takes is thinned evenly to its length, which keeps its shape.
    const path = thinnedLasso(drawnPath, lassoPointLimit);
    setGathering({ serial });
    try {
      const found = await semanticMapLasso(path, scope, askedPoles);
      if (serial !== lassoSerial.current) return;
      // Under another scope or on another layout by now, it is gathered for nothing, and no longer said to be.
      setGathering(undefined);
      if (asked !== latestScope.current || askedLayout !== latestLayout.current) return;
      setLasso(found.capture ? { serial, path, poles: askedPoles, capture: found.capture } : undefined);
    } catch (error) {
      if (serial !== lassoSerial.current) return;
      const wanted = asked === latestScope.current && askedLayout === latestLayout.current;
      setGathering(wanted ? { serial, failure: errorMessage(error) } : undefined);
    }
  }

  async function exportCSV() {
    setExportFailure(undefined);
    try {
      // The shown map's (L76): the Timeline's table under the lens it is drawn in, the graph's most cited, or the regions'.
      const file = shownKind === 'chronology'
        ? await seriesTimelineCSV(scope, timeline.answer?.lens ?? 'cluster')
        : graphShown
          ? await seriesGraphCSV(graph.answer ? graph.scope : scope, drawn?.id ?? 'cluster')
          : await semanticMapCSV(scope, drawn?.id ?? 'cluster');
      saveFile(file.blob, file.name);
    } catch (error) {
      setExportFailure(errorMessage(error));
    }
  }

  /** The Timeline's figure (`exportChronologyFigure`): its rows drawn again at the plate's width under the kit's band. */
  async function exportTimelineFigure() {
    setExportFailure(undefined);
    const { answer: drawnTimeline, days } = timeline;
    if (!drawnTimeline || !days || !timelineColours) return;
    try {
      const [{ renderTimelineFigure }, figure] = await waitedFor(() => Promise.all([
        import('./seriesTimelineFigure'),
        seriesTimelineFigure(scope, drawnTimeline.lens),
      ]));
      const blob = await waitedFor(() => renderTimelineFigure(drawnTimeline, days, timelineColours, figure));
      saveFile(blob, `${figure.plate.fileName}.png`);
    } catch (error) {
      setExportFailure(error instanceof ApiError ? errorMessage(error) : words.export.renderError);
    }
  }

  /** The figure of the view on screen, its points drawn again at the plate's size under the kit's caption band. */
  async function exportFigure() {
    setExportFailure(undefined);
    const view = viewRef.current;
    if (!view || !drawnPoints || !drawn) return;
    const camera = view.camera;
    try {
      const [{ renderMapFigure }, figure] = await waitedFor(() => Promise.all([
        import('./semanticMapFigure'),
        semanticMapFigure(scope, drawn.id, { x: camera.centre[0], y: camera.centre[1], halfExtent: camera.halfExtent }, sliced?.poles),
      ]));
      const blob = await waitedFor(() => renderMapFigure({
        points: drawnPoints, slots: drawn.slots, palette: drawn.palette, flags: ghost.flags, markers, camera,
        screenPixelHeight: view.pixelHeight, screenCssHeight: view.cssHeight, figure,
      }));
      saveFile(blob, `${figure.plate.fileName}.png`);
    } catch (error) {
      setExportFailure(error instanceof ApiError ? errorMessage(error) : words.export.renderError);
    }
  }

  /**
   * The graph's figure (`exportGraphFigure`): the graph drawn again through the camera on screen at the plate's size, its
   * labels laid out for the plate from the lines measured on screen, and the key, under the kit's caption band.
   */
  async function exportGraphFigure() {
    setExportFailure(undefined);
    const view = graphViewRef.current;
    const measured = graphMeasuredRef.current;
    const shown = graph.answer;
    if (!view || !measured || !shown || !graphPoints.data || !graphLinks.data || !drawn) return;
    const camera = view.camera;
    try {
      const [{ renderGraphFigure }, figure] = await waitedFor(() => Promise.all([
        import('./seriesGraphFigure'),
        seriesGraphFigure(
          graph.scope, drawn.id,
          { x: camera.centre[0], y: camera.centre[1], halfExtent: camera.halfExtent, height: view.cssHeight }, measured,
        ),
      ]));
      const blob = await waitedFor(() => renderGraphFigure({
        points: graphPoints.data, links: graphLinks.data, footnoteCount: shown.footnoteCount, slots: drawn.slots,
        palette: drawn.palette, ghost: graph.ghost, markers: shown.markers, camera, screenPixelHeight: view.pixelHeight,
        screenCssHeight: view.cssHeight, figure, named: shown.mostCited,
      }));
      saveFile(blob, `${figure.plate.fileName}.png`);
    } catch (error) {
      setExportFailure(error instanceof ApiError ? errorMessage(error) : words.export.renderError);
    }
  }

  /** The keyboard's way back when a card closes: the document that showed the point, or the map's list box. */
  function returnFocus(toDocument: boolean) {
    const key = toDocument ? returnTo.current : undefined;
    returnTo.current = undefined;
    const button = key ? [...(cardsRef.current?.querySelectorAll<HTMLButtonElement>('button[data-key]') ?? [])].find((each) => each.dataset.key === key) : undefined;
    (button ?? keysRef.current)?.focus();
  }

  function dismissPoint() {
    returnFocus(true);
    setCards((current) => ({ region: current.region }));
  }

  function dismissRegion() {
    returnFocus(false);
    setCards((current) => ({ point: current.point, notOnMap: current.notOnMap }));
  }

  function dismissNotice() {
    returnFocus(false);
    setCards((current) => ({ region: current.region, point: current.point }));
    goOnFromLink();
  }

  // Escape in the map's list box closes the point's card or the notice, then the region's; the focus stays in the list.
  function escape(): boolean {
    if (point || notOnMap !== undefined) {
      returnTo.current = undefined;
      setCards((current) => ({ region: current.region }));
      goOnFromLink();
      return true;
    }
    if (cards.region !== undefined) {
      setCards({});
      return true;
    }
    return false;
  }

  const centres = useMemo(
    () => new Map((answer?.regions ?? []).map((region) => [region.id, [region.centreX, region.centreY] as const])),
    [answer],
  );
  const listed = facts.data?.regions ?? [];
  // What the table counts: the scope's regions, the last scope's until its own have come, as the list box's; and the
  // whole map's, which its own answer counts too, while they come or where they can't. A scope's that hasn't come yet,
  // with none before it, is no table.
  const counted = facts.data ?? (answer && scope === undefined ? wholeMap(answer) : undefined);
  // A set's answer on its way: the last scope's line is not said over it, and a saved search's says it is running
  // (`readerSetCaption`), as the app's does while a search reads the set.
  const settingUp = scope?.kind === 'set' && (facts.isPending || facts.isPlaceholderData);
  const searching = settingUp && scope.record.startsWith('savedSearch:');
  // The scope chosen has its own answers, its facts and its ghost, neither the last scope's nor on their way. Until then
  // no rings are drawn, so that one scope's rings never sit on another's ghost, and no figure is made of the map.
  const scopeAnswered = !facts.isPending && !facts.isPlaceholderData && !flags.isPlaceholderData && !flags.isLoading;
  // The whole series has no line of its own.
  useAnswerSaid(chosen, settingUp || facts.isPlaceholderData || !facts.data ? undefined : (facts.data.summary ?? ''));
  // A small scope's markers, the answer's for the scope chosen.
  const markers = scopeAnswered ? facts.data?.markers : undefined;
  const marker = point && drawnPoints ? (pointAt(drawnPoints, point.row) ?? [point.x, point.y]) : undefined;
  const axisShown = named !== undefined || poles.negative !== undefined || notice !== undefined;
  // The one pole set, until there is a slice: what the second costs is said as it is set, and what a lasso caught as it comes,
  // each once, and not as the reader comes back to its card from another map.
  const pole = sliced || laying || (named && !addressRefusal) ? undefined : (poles.negative ?? poles.positive);
  useAnswerSaid(pole?.volume ?? '', mapShown ? (pole ? words.axis.needsSecondPole : '') : undefined);
  const caught = lasso && (lasso.capture.total === 0 ? words.lasso.emptyInScope : copy.said.cardOpen(words.lasso.documents(lasso.capture.total)));
  useAnswerSaid(String(lasso?.serial ?? ''), mapShown ? (caught ?? '') : undefined);
  // What the axis's card says while a slice is drawn, laid out or refused.
  const axisNotice = notice ?? (sliceFailure ? errorMessage(sliceFailure) : undefined);
  // That a page has no point: the link's, or one asked for from a region's card. A point shown takes its place, as the app's
  // selection does.
  const notOnMap = drawable && whole && !point ? (cards.notOnMap ?? (unshown?.why === 'noPoint' ? unshown.detail : undefined)) : undefined;
  // The notice on the Timeline or the graph, once it is drawn.
  const seriesDrawn = shownKind === 'chronology' ? timeline.answer !== undefined : graphShown && graph.answer !== undefined;
  const seriesNotice: MapNotice | undefined = !seriesDrawn
    ? undefined
    : unshown?.why === 'noPoint'
      ? { title: words.notOnMap.title, detail: unshown.detail }
      : unshown?.why === 'noDay' && !graphShown
        ? series.timeline.noDay
        : undefined;
  // Why the link could not be read, on each of the maps; or, on the graph, why its document's card could not.
  const linkFailure = (asked ? link.failure : undefined) ?? (graphShown ? graphHeld?.failure : undefined);

  return (
    <div className="analytics-page semantic-analytics">
      <h1 tabIndex={-1} data-loading={regions.isPending ? 'true' : undefined}>
        {words.title}
      </h1>
      {regions.error ? (
        <Empty failed title={words.unavailableTitle} detail={errorMessage(regions.error)} />
      ) : !answer ? (
        <p className="analytics-loading" role="status">
          {words.loading}
        </p>
      ) : (
        <>
          {/* The map shown, as the app's toolbar picks it (`seriesViewPicker`). */}
          <fieldset className="segmented series-maps-show">
            <legend>{series.show}</legend>
            {seriesMaps.map((kind) => (
              <label key={kind ?? 'map'}>
                <input type="radio" name="series-maps-show" value={kind ?? 'map'} checked={shownKind === kind} onChange={() => change({ show: kind })} />
                {series.kinds[kind ?? 'map']}
              </label>
            ))}
          </fieldset>
          <SeriesMapsHeader kind={shownKind} />
          <div className="analytics-filters">
            <ScopePicker
              label={corpus.scope}
              lists={groups}
              value={chosen}
              // A scope the menu does not list, as a set whose record has gone: by its name, as the bar reads it.
              unlisted={(facts.isPlaceholderData ? undefined : facts.data?.label) ?? (scope?.kind === 'set' ? scope.label : undefined) ?? ''}
              onChoose={(value) => {
                const fields = scopeSearch(value, groups);
                if (!fields) return;
                // A set chosen is owed its frame; a scope of volumes, or a presidency's, never moves the camera.
                setOwed(value.startsWith(setValue) ? { scope: value, layout: layoutKey } : undefined);
                change(fields);
              }}
            />
            {lenses.length > 0 && (
              <div className="analytics-field">
                <label htmlFor={lensId}>{words.colorBy}</label>
                <select id={lensId} value={lens?.id ?? 'cluster'} onChange={(event) => change({ lens: event.target.value === 'cluster' ? undefined : event.target.value })}>
                  {lenses.map((each) => (
                    <option key={each.id} value={each.id}>
                      {each.name}
                    </option>
                  ))}
                </select>
              </div>
            )}
            {(mapShown ? drawable : shownKind === 'chronology' || graphShown) && (
              <div className="analytics-field semantic-map-tools">
                {/* The lasso captures from the map alone, so it is Meaning's alone (L93). */}
                {mapShown && (
                  <button type="button" aria-pressed={lassoing} title={words.lasso.help}
                          onClick={() => {
                            // Off or on, the last lasso goes, and an answer still on its way with it, as the app's toggle
                            // clears its lasso at once.
                            lassoSerial.current += 1;
                            setLassoing((on) => !on);
                            setLasso(undefined);
                            setGathering(undefined);
                          }}>
                    {words.lasso.toggle}
                  </button>
                )}
                <MenuButton
                  label={words.export.label}
                  accessibleLabel={words.export.accessibleLabel}
                  entries={
                    mapShown
                      ? [
                          { kind: 'item', label: words.export.csv, onSelect: () => void exportCSV(), disabled: !answer },
                          { kind: 'item', label: words.export.png, onSelect: () => void exportFigure(), disabled: !whole || !drawn || !scopeAnswered },
                        ]
                      : graphShown
                        ? [
                            { kind: 'item', label: words.export.csv, onSelect: () => void exportCSV(), disabled: !graph.answer },
                            {
                              kind: 'item',
                              label: words.export.png,
                              onSelect: () => void exportGraphFigure(),
                              disabled: !drawable || !graph.settled || !graphPoints.data || !graphLinks.data || !drawn,
                            },
                          ]
                        : [
                            { kind: 'item', label: words.export.csv, onSelect: () => void exportCSV(), disabled: !timeline.answer },
                            { kind: 'item', label: words.export.png, onSelect: () => void exportTimelineFigure(), disabled: !timeline.settled || !timelineColours },
                          ]
                  }
                />
              </div>
            )}
          </div>
          {exportFailure && (
            <div className="analytics-alert" role="alert">
              <strong>{words.export.failed}</strong> {exportFailure}
            </div>
          )}
          {/* Said while a lasso's answer comes, or a saved search runs, or as the Timeline or the graph is shown without a link's
              document, in a region there before it; a failure is an alert. */}
          <p className="visually-hidden" role="status">
            {gathering && !gathering.failure ? words.lasso.gathering : searching ? words.research.searching : (seriesNotice?.title ?? '')}
          </p>
          {gathering?.failure && (
            <div className="analytics-alert" role="alert">
              <strong>{words.lasso.failed}</strong> {gathering.failure}
            </div>
          )}
          {searching ? (
            <p className="semantic-scope-summary">{words.research.searching}</p>
          ) : (
            !settingUp &&
            facts.data?.summary && (
              <p className={facts.data.documentCount === 0 ? 'semantic-scope-summary is-empty' : 'semantic-scope-summary'}>{facts.data.summary}</p>
            )
          )}
          {(facts.error || (mapShown && showFailure !== undefined) || linkFailure !== undefined) && (
            <div className="analytics-alert" role="alert">
              {facts.error ? errorMessage(facts.error) : ((mapShown ? showFailure : undefined) ?? linkFailure)}
            </div>
          )}
          {shownKind === 'chronology' ? (
            // The Timeline is coloured by the map's lens, which the map's reading names: without it, why.
            reading.error ? (
              <Empty failed title={series.unavailable} detail={errorMessage(reading.error)} />
            ) : (
              <>
                <SeriesTimeline scope={scope} timeline={timeline} colours={timelineColours} selected={day} onSelect={chooseDay}
                                notice={seriesNotice} onDismissNotice={() => setUnshown(undefined)} />
                {timelineLens && <LensKey lens={timelineLens} />}
              </>
            )
          ) : graphShown ? (
            // The graph's points are coloured by the map's lens, which the map's reading names: without it, why.
            reading.error || slots.error ? (
              <Empty failed title={series.unavailable} detail={errorMessage(reading.error ?? slots.error)} />
            ) : (
              <SeriesCrossReferences
                graph={graph}
                points={graphPoints}
                links={graphLinks}
                lens={drawn}
                drawable={drawable}
                webGL2={webGL2}
                scopeKey={scopeKey(graph.scope)}
                card={graphCard}
                onCard={chooseGraphDocument}
                notice={seriesNotice}
                onDismissNotice={() => setUnshown(undefined)}
                focus={graphFocus}
                onMove={dropGraphFrame}
                onUnavailable={unavailable}
                viewRef={graphViewRef}
                measuredRef={graphMeasuredRef}
              >
                {drawnLens && <LensKey lens={drawnLens} />}
              </SeriesCrossReferences>
            )
          ) : (
            <div className="semantic-layout">
              <div className="semantic-map-column">
                {!drawable ? (
                  <p className="semantic-map-unavailable" role="alert">
                    {webGL2 ? words.failed : words.noWebGL2}
                  </p>
                ) : points.error || slots.error || reading.error ? (
                  <Empty failed title={words.unavailableTitle} detail={errorMessage(points.error ?? slots.error ?? reading.error)} />
                ) : !drawnPoints || !drawn || !drawnLens ? (
                  <p className="analytics-loading" role="status">
                    {words.loading}
                  </p>
                ) : !whole ? (
                  <Empty failed title={words.unavailableTitle} detail={words.unreadable} />
                ) : (
                  <SemanticMap
                    points={drawnPoints}
                    gridExtent={gridExtent}
                    layoutKey={layoutKey}
                    names={!sliced}
                    slice={sliceScale}
                    lassoing={lassoing}
                    onLasso={(path) => void lassoed(path)}
                    viewRef={viewRef}
                    lens={drawn.id}
                    slots={drawn.slots}
                    palette={drawn.palette}
                    flags={ghost.flags}
                    scope={scope}
                    scopeKey={ghost.key}
                    regions={listed}
                    centres={centres}
                    selectedRegion={cards.region}
                    marker={marker}
                    focus={focus}
                    markers={markers}
                    onMove={dropMapFrame}
                    onRegion={(id) => {
                      returnTo.current = undefined;
                      openings.current += 1;
                      setCards({ region: id, opened: openings.current });
                      goOnFromLink();
                    }}
                    keysRef={keysRef}
                    onPick={(grid, tolerance) => void pick(grid, tolerance)}
                    onEscape={escape}
                    onUnavailable={unavailable}
                  />
                )}
                {/* Said when it appears, in a region of its own that is there before it. */}
                <p className="visually-hidden" role="status">
                  {notOnMap !== undefined ? words.notOnMap.title : ''}
                </p>
                {drawable && whole && (
                  <div className="semantic-cards" ref={cardsRef}>
                    {axisShown && (
                      <AxisCard
                        slice={sliceEnds}
                        scale={sliced?.answer.scale}
                        pole={pole && (pole.name ?? pole.volume)}
                        notice={axisNotice}
                        laying={laying}
                        onClear={clearSlice}
                      />
                    )}
                    {lasso && (
                      <LassoCard
                        key={lasso.serial}
                        capture={lasso.capture}
                        onSave={editor ? () => saveLassoCorpus(editor, lasso.path, scope, lasso.poles) : undefined}
                        onDismiss={() => {
                          setLasso(undefined);
                          keysRef.current?.focus();
                        }}
                      />
                    )}
                    {notOnMap !== undefined && <NotOnMap detail={notOnMap} onDismiss={dismissNotice} />}
                    {point && (
                      <PointCard
                        point={point}
                        layout={layout}
                        headingRef={pointHeading}
                        onDismiss={dismissPoint}
                        poles={{
                          sliced: sliced !== undefined,
                          canSetTo: poles.negative !== undefined,
                          onFrom: () => void setPole({ volume: point.volumeId, name: point.volumeName }, false),
                          onTo: () => void setPole({ volume: point.volumeId, name: point.volumeName }, true),
                        }}
                        onShow={(key) => void show(key)}
                        lens={lensLine(drawnLens, drawn?.slots[point.row])}
                      />
                    )}
                    {cards.region !== undefined && (
                      <RegionCard
                        key={`${cards.region}|${chosen}`}
                        region={cards.region}
                        opened={cards.opened}
                        layout={layout}
                        scope={scope}
                        scoped={scope !== undefined}
                        editor={editor}
                        onDismiss={dismissRegion}
                        onShow={(key) => void show(key)}
                      />
                    )}
                  </div>
                )}
                {drawnLens && <LensKey lens={drawnLens} namesRegions={!sliced} />}
                <p className="semantic-map-caveat">{sliced?.answer.caveat ?? words.caveat}</p>
              </div>
              {counted && (
                <div className="semantic-regions">
                  {/* The app's list says its three sentences to a screen reader alone. The third is what the caveat under the
                      map says on screen, so a reader who sees both is not told twice. */}
                  <p className="semantic-regions-summary">
                    {words.summary(counted.regions.length, counted.inRegions, counted.betweenRegions)}
                    <span className="visually-hidden"> {sliced?.answer.position ?? words.caveat}</span>
                  </p>
                  <DataTable
                    table={{
                      title: words.table,
                      columns: [words.columns.region, words.columns.terms, words.columns.documents],
                      rows: regionRows(answer, counted),
                    }}
                  />
                </div>
              )}
            </div>
          )}
        </>
      )}
    </div>
  );
}

/**
 * What a point's colour says under the lens, in the key's words: not the regions', which the card names, nor whether this
 * server has the volume, which the card's way to the document says.
 */
function lensLine(lens: SemanticMapLens | undefined, slot: number | undefined): string | undefined {
  if (!lens?.namesEveryColour || lens.id === 'availability' || slot === undefined) return undefined;
  const value = lens.legend[slot];
  return value && words.point.lens(lens.name, value);
}

/**
 * What the colours mean (`legend`), the three maps' together under the controls: the lens's key, every colour named or,
 * for the regions, which cycle through the palette, the first entry alone, and its caption, which sends a reader to the
 * regions' names only where they are drawn, on the map and not on a slice or another map (`caption(namesRegions:)`).
 */
function LensKey({ lens, namesRegions = false }: { lens: SemanticMapLens; namesRegions?: boolean }) {
  const entries = lens.namesEveryColour ? lens.legend : lens.legend.slice(0, 1);
  const caption = namesRegions ? lens.caption : lens.captionWithoutNames;
  return (
    <div className="semantic-map-legend">
      {entries.map((entry, slot) => (
        <span key={entry} className="semantic-map-key">
          <span className="semantic-map-swatch" aria-hidden="true">
            <span style={{ background: swatchColour(lens.palette, slot) }} />
          </span>
          {entry}
        </span>
      ))}
      {caption && <p className="semantic-map-caption">{caption}</p>}
    </div>
  );
}
