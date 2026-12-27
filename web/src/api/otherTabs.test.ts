// What a page tells the browser's other tabs of who is signed in (S39a's follow-up): each of them hears it, and the page that tells
// it doesn't, for as long as it listens, but not while the browser keeps it whole.
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { hearTheTabs, tellTheTabs } from './otherTabs';

const heard = () => new Promise((done) => setTimeout(done, 50));
let other: BroadcastChannel;
let toOther: unknown[];
beforeEach(() => {
  toOther = [];
  other = new BroadcastChannel('frus.reader');
  other.onmessage = ({ data }: MessageEvent) => toOther.push(data);
});
afterEach(() => {
  other.close();
  vi.unstubAllGlobals();
});

describe('what the browser’s tabs tell each other', () => {
  it('is who has signed in, or that no one is any more, to each page but the one that says so', async () => {
    const told = vi.fn();
    const stop = hearTheTabs(told);
    tellTheTabs('eli');
    tellTheTabs(null);
    other.postMessage('vida');
    other.postMessage(null);
    await heard();
    expect(toOther).toEqual(['eli', null]);
    expect(told.mock.calls).toEqual([['vida'], [null]]);
    stop();
    other.postMessage('eli');
    // One that listens no more, as when it goes with a sign-out on its way, tells them all the same, and listens no more for that.
    const closed = vi.spyOn(BroadcastChannel.prototype, 'close');
    tellTheTabs(null);
    expect(closed).toHaveBeenCalledTimes(1);
    closed.mockRestore();
    await heard();
    expect(told).toHaveBeenCalledTimes(2);
    expect(toOther.slice(2)).toEqual([null]);
  });

  it('isn’t heard by a page the browser keeps whole for Back and Forward, which nothing listening keeps it from doing, until it is back', async () => {
    const told = vi.fn();
    const stop = hearTheTabs(told);
    const closed = vi.spyOn(BroadcastChannel.prototype, 'close');
    window.dispatchEvent(new Event('pagehide'));
    expect(closed).toHaveBeenCalledTimes(1);
    other.postMessage('vida');
    await heard();
    expect(told).not.toHaveBeenCalled();
    window.dispatchEvent(new Event('pageshow'));
    other.postMessage('eli');
    await heard();
    expect(told.mock.calls).toEqual([['eli']]);
    stop();
    window.dispatchEvent(new Event('pageshow'));
    other.postMessage('vida');
    await heard();
    expect(told).toHaveBeenCalledTimes(1);
    closed.mockRestore();
  });

  it('is nothing in a browser whose tabs can’t', () => {
    vi.stubGlobal('BroadcastChannel', undefined);
    const stop = hearTheTabs(vi.fn());
    expect(() => tellTheTabs('eli')).not.toThrow();
    stop();
  });
});
