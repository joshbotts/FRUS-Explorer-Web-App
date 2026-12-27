// A volume's connections (PLAN's S42d): the volumes it cites and those that cite it, with the references each way, by the
// kit's `CrossReferenceStore.volumeEgoGraph(forVolumeId:)` on the server; and every document of a volume, from which its
// page opens one's own graph.
import { queryOptions } from '@tanstack/react-query';
import { getJSON } from './client';
import { retryServerFaults } from './endpoints';
import { formEncode } from './form';
import type { DocumentEntry, DocumentList } from './types';

export interface ConnectedVolume {
  volumeId: string;
  /** As the reader names one, "FRUS, 1943, vol. I". */
  name: string;
  /** Its label on the canvas, on a line or two. */
  labelLines: string[];
  /** Its whole title, or none for a volume the server's catalogue doesn't list, which has no page here. */
  title?: string;
  indexed: boolean;
}

export interface ConnectedPartner {
  volume: ConnectedVolume;
  /** How many references it makes to the volume at the centre, and how many that volume makes to it. */
  referencesTo: number;
  referencesFrom: number;
}

export interface VolumeConnections {
  volume: ConnectedVolume;
  /** Most references first, then by id. */
  partners: ConnectedPartner[];
}

const volumePath = (volumeId: string) => `/api/v1/volumes/${encodeURIComponent(volumeId)}`;

export function volumeConnectionsQuery(volumeId: string) {
  return queryOptions({
    queryKey: ['volumeConnections', volumeId],
    queryFn: ({ signal }) => getJSON<VolumeConnections>(`${volumePath(volumeId)}/connections`, undefined, signal),
    staleTime: 5 * 60_000,
    retry: retryServerFaults,
  });
}

/** The most documents the server lists at once, which 55 of the series' volumes have more of. */
const page = 1000;

/** The volume's documents the index holds, in reading order, each of which has a graph. */
export function volumeDocumentsQuery(volumeId: string) {
  return queryOptions({
    queryKey: ['volumeDocuments', volumeId],
    queryFn: async ({ signal }) => {
      const documents: DocumentEntry[] = [];
      for (let offset = 0, total = 1; offset < total; offset += page) {
        const list = await getJSON<DocumentList>(`${volumePath(volumeId)}/documents`, formEncode({ limit: page, offset }), signal);
        documents.push(...list.items.filter((item) => item.inIndex));
        total = list.total;
      }
      return documents;
    },
    staleTime: 5 * 60_000,
    retry: retryServerFaults,
  });
}
