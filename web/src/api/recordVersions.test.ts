// The version a page's change names (S38d): the version the page read, carried past the page's own changes answered
// since, and never past another window's; and each record's changes sent in turn, so that one names what the one
// before it made; and a change's answer that stands on the page, whatever was asked for before it. The maps are the module's own,
// so each test takes records of its own.
import { QueryClient, QueryObserver } from '@tanstack/react-query';
import { describe, expect, it, vi } from 'vitest';
import { fromVersion, inTurnOf, noteNamed, noteOwnVersion, noteRecordAt, putAnswer, versionNamed, versionToSend } from './recordVersions';

describe('the version a change names', () => {
  it('is the one the page read, where the page has made no change of the record since', () => {
    expect(versionToSend('note', 'N1', 4)).toBe(4);
    expect(versionToSend('note', 'N1', undefined)).toBeUndefined();
  });

  it('is carried past the page’s own changes, one after another, whatever the id’s case', () => {
    noteOwnVersion('collection', 'C2', 1, 2);
    noteOwnVersion('collection', 'C2', 2, 3);
    expect(versionToSend('collection', 'c2', 1)).toBe(3);
    expect(versionToSend('collection', 'C2', 2)).toBe(3);
    // Another record, and another kind of record by the same id, are not carried.
    expect(versionToSend('collection', 'C3', 1)).toBe(1);
    expect(versionToSend('note', 'C2', 1)).toBe(1);
  });

  it('is never carried by a change that named none, or an answer that did not move the record on', () => {
    noteOwnVersion('tag', 'T4', undefined, 2);
    noteOwnVersion('tag', 'T4', 2, 2);
    noteOwnVersion('tag', 'T4', 3, undefined);
    expect(versionToSend('tag', 'T4', 2)).toBe(2);
    expect(versionToSend('tag', 'T4', 3)).toBe(3);
  });

  it('is never carried past a version another window made: the page’s change from before it is refused', () => {
    // The page moved the note from 1 to 2; another window moved it from 2 to 3; the page, showing 2, names 2, and
    // showing 3 names 3: nothing carries either on, so the change from 2 is refused.
    noteOwnVersion('note', 'N5', 1, 2);
    expect(versionToSend('note', 'N5', 1)).toBe(2);
    expect(versionToSend('note', 'N5', 2)).toBe(2);
    expect(versionToSend('note', 'N5', 3)).toBe(3);
  });

  it('forgets a move of its own past a refusal’s version, the record’s versions having begun again', () => {
    noteOwnVersion('note', 'N6', 1, 2);
    noteOwnVersion('note', 'N6', 2, 3);
    noteOwnVersion('note', 'N6', 5, 6);
    // Erased and imported again, the note is at 1, which a refusal names: the page sends 1 as it is.
    noteRecordAt('note', 'n6', 1);
    expect(versionToSend('note', 'N6', 1)).toBe(1);
    // A refusal at 6 keeps the moves to it, which are the page's own.
    noteOwnVersion('note', 'N7', 4, 5);
    noteOwnVersion('note', 'N7', 5, 6);
    noteRecordAt('note', 'N7', 6);
    expect(versionToSend('note', 'N7', 4)).toBe(6);
  });

  it('is known of a change that failed, by what it failed with', () => {
    const [failed, other] = [new TypeError('Failed to fetch'), new TypeError('Failed to fetch')];
    noteNamed(failed, 4);
    noteNamed(other, undefined);
    expect([versionNamed(failed), versionNamed(other), versionNamed('neither')]).toEqual([4, undefined, undefined]);
  });

  it('names the carried version as it is sent, and notes the answer’s', async () => {
    const named: (number | undefined)[] = [];
    const answer = await fromVersion(
      'savedSearch',
      'S6',
      1,
      async (version) => {
        named.push(version);
        return { version: { number: 2 } };
      },
      (made) => made.version.number,
    );
    expect(answer.version.number).toBe(2);
    await fromVersion(
      'savedSearch',
      'S6',
      1,
      async (version) => {
        named.push(version);
        return { version: { number: 3 } };
      },
      (made) => made.version.number,
    );
    expect(named).toEqual([1, 2]);
    expect(versionToSend('savedSearch', 'S6', 1)).toBe(3);
  });
});

describe('a record’s changes', () => {
  it('are sent in turn, each once the one before it is answered or refused', async () => {
    const order: string[] = [];
    let answerFirst: () => void = () => {};
    const first = inTurnOf('visitPlan', 'P7', () => {
      order.push('first sent');
      return new Promise<void>((resolve) => {
        answerFirst = () => {
          order.push('first answered');
          resolve();
        };
      });
    });
    const second = inTurnOf('visitPlan', 'p7', async () => {
      order.push('second sent');
    });
    // Another record's change goes at once.
    await inTurnOf('visitPlan', 'P8', async () => {
      order.push('other sent');
    });
    expect(order).toEqual(['first sent', 'other sent']);
    answerFirst();
    await Promise.all([first, second]);
    expect(order).toEqual(['first sent', 'other sent', 'first answered', 'second sent']);

    const refused = inTurnOf('visitPlan', 'P7', () => Promise.reject(new Error('refused')));
    const after = inTurnOf('visitPlan', 'P7', async () => 'sent after a refusal');
    await expect(refused).rejects.toThrow('refused');
    await expect(after).resolves.toBe('sent after a refusal');
  });
});

describe('a change’s answer', () => {
  it('stands where the page reads the record, over a reading begun before it, and until the next', async () => {
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    const queryKey = ['visit', 'P9'];
    client.setQueryData(queryKey, 'Berlin');
    let answer: (name: string) => void = () => {};
    const reading = client.fetchQuery({ queryKey, queryFn: () => new Promise<string>((done) => (answer = done)) });
    putAnswer(client, queryKey, 'Vienna');
    answer('Berlin');
    // Whoever waits for that reading is given what the page has.
    expect(await reading).toBe('Vienna');
    expect(client.getQueryData(queryKey)).toBe('Vienna');
    expect(client.getQueryState(queryKey)?.fetchStatus).toBe('idle');
    expect(await client.fetchQuery({ queryKey, queryFn: () => 'Laos' })).toBe('Laos');
  });

  it('has the record read again where it called a reading off, which may have been of a change made since', async () => {
    const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
    const queryKey = ['visit', 'P10'];
    client.setQueryData(queryKey, 'Berlin');
    const answers: ((name: string) => void)[] = [];
    const page = new QueryObserver(client, { queryKey, queryFn: () => new Promise<string>((done) => answers.push(done)), staleTime: Infinity });
    const leave = page.subscribe(() => {});
    // The change is made, someone else makes another, and the page reads that before it has the first one's answer.
    void client.invalidateQueries({ queryKey });
    expect(answers).toHaveLength(1);
    putAnswer(client, queryKey, 'Vienna');
    expect(client.getQueryData(queryKey)).toBe('Vienna');
    await vi.waitFor(() => expect(answers).toHaveLength(2));
    answers[1]!('Laos');
    await vi.waitFor(() => expect(client.getQueryData(queryKey)).toBe('Laos'));
    // With none under way, it asks for none.
    putAnswer(client, queryKey, 'Hanoi');
    await new Promise((done) => setTimeout(done, 20));
    expect([client.getQueryData(queryKey), answers.length]).toEqual(['Hanoi', 2]);
    leave();
  });
});
