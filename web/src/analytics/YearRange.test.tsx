// The years an analytics page is read over (PLAN's S36c): a year typed outside the series is set to the nearest it holds as
// the field is left, and said to be, since that happens behind a reader who has gone on.
import { cleanup, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { useState } from 'react';
import { afterEach, describe, expect, it } from 'vitest';
import type { AnalyticsContext } from '../api/analytics';
import { hearing } from '../test/access';
import { YearRange } from './CorpusAnalyticsScreen';

afterEach(cleanup);

const context = { floorYear: 1861, corpusMaxYear: 1992, earliestYear: 1776 } as AnalyticsContext;

function Years() {
  const [[start, end], setYears] = useState([1861, 1992]);
  return (
    <>
      <YearRange start={start!} end={end!} context={context} disabled={false} isCustom={false} onChange={(from, to) => setYears([from, to])} />
      <div className="announcer" />
    </>
  );
}

describe('the years of a page', () => {
  it('says which are kept where one typed is outside the series, and nothing where it isn’t', async () => {
    const heard = hearing();
    render(<Years />);
    const from = screen.getByRole('spinbutton', { name: 'Start year' });
    const to = screen.getByRole('spinbutton', { name: 'End year' });
    await userEvent.clear(from);
    await userEvent.type(from, '1900');
    await userEvent.tab();
    expect(document.activeElement).toBe(to);
    await userEvent.clear(to);
    await userEvent.type(to, '2010{Enter}');
    await waitFor(() => expect(heard).toEqual(['The years are set to 1900 and 1992.']));
    expect((to as HTMLInputElement).value).toBe('1992');
    await userEvent.clear(from);
    await userEvent.type(from, '1492');
    await userEvent.tab();
    await waitFor(() => expect(heard).toEqual(['The years are set to 1900 and 1992.', 'The years are set to 1776 and 1992.']));
  });
});
