// The changes a page has sent (PLAN's S39a): how many the server has still to answer, and how many it took and refused, which
// the way to another space waits for and reads (shell/leaving.ts), since that space is another page, and this one would take
// what it had not heard back with it; and whether this page is going, when what it sends has to outlive it.

let unanswered = 0;
const outcomes = { taken: 0, refused: 0 };
/** What waits for the last answer. */
let quiet: (() => void)[] = [];

/** Counts `change`, a change's request with what it asks first, until it is answered. */
export async function counted<T>(change: () => Promise<T>): Promise<T> {
  unanswered += 1;
  try {
    const answer = await change();
    outcomes.taken += 1;
    return answer;
  } catch (error) {
    outcomes.refused += 1;
    throw error;
  } finally {
    unanswered -= 1;
    if (unanswered === 0) {
      const told = quiet;
      quiet = [];
      for (const tell of told) tell();
    }
  }
}

/** How many changes the server has taken from this page, and how many it has refused or never had. */
export function changesSoFar(): Readonly<{ taken: number; refused: number }> {
  return { ...outcomes };
}

/** Resolves once every change is answered, one that waited its turn behind another among them, which is sent as that one is. */
export async function everyChangeAnswered(): Promise<void> {
  do {
    if (unanswered > 0) await new Promise<void>((done) => quiet.push(done));
    await new Promise((next) => setTimeout(next));
  } while (unanswered > 0);
}

let going = false;

/** Notes whether the page is going: the browser is leaving it, or has come back to it as it was. */
export function noteGoing(now: boolean): void {
  going = now;
}

/**
 * What a change's request says as the page goes, so that the browser sees it through without the page. A browser carries 64 KB
 * at most that way, which is as much as the server takes of one change (`UserDataServices.bodyLimit`).
 */
export function outliving(): { keepalive?: true } {
  return going ? { keepalive: true } : {};
}
