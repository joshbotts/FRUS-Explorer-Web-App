// A clock of the test's own, for what a page does a moment later: a second on it passes at once, and what comes by it comes in the same
// order however busy the machine is (S39a's follow-up). What the browser's tabs tell each other is told by a stand-in, since the
// browser's own way takes a time that no test's clock tells.
import { act } from '@testing-library/react';
import { vi } from 'vitest';

/** The browser's `BroadcastChannel`, as far as the app uses it, which tells the others at once. */
export class Channel {
  static open = new Set<Channel>();
  onmessage: ((event: { data: unknown }) => void) | null = null;
  constructor(readonly name: string) {
    Channel.open.add(this);
  }
  postMessage(data: unknown) {
    for (const each of [...Channel.open]) if (each !== this && each.name === this.name) queueMicrotask(() => Channel.open.has(each) && each.onmessage?.({ data }));
  }
  close() {
    Channel.open.delete(this);
  }
}

const theirs = { BroadcastChannel: globalThis.BroadcastChannel, jest: undefined };

/** Has the page go by a clock that nothing moves on but `passes`, and Testing Library's `waitFor` and `find…`, until `theirClock`. */
export function ownClock(): void {
  vi.useFakeTimers({ toFake: ['setTimeout', 'clearTimeout', 'setInterval', 'clearInterval', 'requestAnimationFrame', 'cancelAnimationFrame', 'Date'] });
  // Testing Library looks for such a clock by this name.
  Object.assign(globalThis, { BroadcastChannel: Channel, jest: { advanceTimersByTime: (time: number) => vi.advanceTimersByTime(time) } });
}

export function theirClock(): void {
  Object.assign(globalThis, theirs);
  vi.useRealTimers();
}

/** Lets `time` pass on it, in milliseconds. */
export const passes = (time: number) => act(() => vi.advanceTimersByTimeAsync(time).then(() => {}));
