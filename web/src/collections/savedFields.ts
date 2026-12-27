// What a collection's fields that save themselves are known by while what is typed in them isn't saved (shell/unsaved.ts): the
// collection is the record whose version their saves name, an entry's as its own.
import type { CollectionDetail } from '../api/collections';
import { copy } from '../copy';
import { fieldKey, type FieldName, forgetFields } from '../shell/unsaved';

/** The collection's own field `field`, which the page calls `label`. */
export const collectionField = (detail: CollectionDetail, field: string, label: string): FieldName => ({
  key: fieldKey('collection', detail.id, field),
  label,
  of: detail.name || copy.collectionEditor.untitled,
});

const inEntry = (entryId: string, field = '') => `entry/${entryId}/${field}`;

/** The field `field` of its entry `entryId`. */
export const entryField = (detail: CollectionDetail, entryId: string, field: string, label: string): FieldName =>
  collectionField(detail, inEntry(entryId, field), label);

/** Gives up what was typed in the fields of these entries and isn't saved: the reader has deleted them. */
export function forgetEntries(detail: CollectionDetail, entryIds: readonly string[]): void {
  for (const id of entryIds) forgetFields(fieldKey('collection', detail.id, inEntry(id)));
}
