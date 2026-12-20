// The scope picker (PLAN's S38f), which takes the place of the scope menus' <select> on seven screens: a button that names
// the scope chosen and opens a panel, a search field over the lists; the reader's own lists open and the long ones folded,
// drawing no rows until they are opened; a search that shows only what it finds, every word anywhere in a choice, whatever
// its case or accents, and a volume by its id too; the keyboard alone, with the focus where S36c's rules put it; an off
// choice read with its reason; a scope no list holds still named; and the reader's own lists coming in while it is open.
import { cleanup, render, screen, waitFor } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { afterEach, describe, expect, it, vi } from 'vitest';
import { said } from '../test/access';
import { choiceMatches, folded, type ScopeList, ScopePicker, searchWords, sectionsOf } from './ScopePicker';

afterEach(cleanup);

const lists: ScopeList[] = [
  { label: '', options: [{ value: 'whole', label: 'All indexed volumes' }] },
  {
    label: 'My Volume Scopes',
    options: [
      { value: 'none:A', label: 'Asia — none indexed yet', disabled: true },
      { value: 'volumes:frus1961-63v06', label: 'Berlin (1 of 2 indexed)' },
    ],
  },
  { label: 'Administration', options: [{ value: 'administration:kennedy', label: 'John F. Kennedy' }] },
  {
    label: 'By Subseries',
    fold: 'By Subseries',
    options: [
      { value: 'subseries:1894', label: '1894' },
      { value: 'subseries:1961-63', label: '1961-63' },
    ],
  },
  {
    label: 'Arms Control',
    fold: 'By Subject',
    foldNote: 'Subjects — experimental',
    options: [
      { value: 'topic:Arms Control\u001fNuclear Testing', label: 'Nuclear Testing (1 of 2 indexed)' },
      { value: 'none:Arms Control\u001fDisarmament', label: 'Disarmament — none indexed yet', disabled: true },
    ],
  },
  { label: '1894', fold: 'By Volume', options: [{ value: 'volume:frus1894Nicaragua', label: 'Affairs in Nicaragua', also: 'frus1894Nicaragua' }] },
  {
    label: '1961-63',
    fold: 'By Volume',
    options: [{ value: 'volume:frus1961-63v06', label: 'Kennedy–Khrushchev Exchanges', also: 'frus1961-63v06' }],
  },
];

function Page({
  value = 'whole',
  shown = lists,
  unlisted,
  onChoose = () => {},
}: {
  value?: string;
  shown?: ScopeList[];
  unlisted?: string;
  onChoose?: (value: string) => void;
}) {
  return (
    <>
      <main>
        <h1>Corpus Analytics</h1>
        <ScopePicker label="Analysis scope" lists={shown} value={value} unlisted={unlisted} hint="Restrict the analysis" onChoose={onChoose} />
        <button type="button">After</button>
      </main>
      <div className="announcer" aria-live="polite" />
    </>
  );
}

const picker = () => screen.getByRole('button', { name: /^Analysis scope / });
const field = () => screen.getByRole<HTMLInputElement>('searchbox', { name: 'Search scopes…' });
const choice = (name: string) => screen.getByRole('button', { name });
const fold = (name: string) => screen.getByRole('button', { name });
/** The rows the panel draws, a choice each. */
const rows = () => [...document.querySelectorAll('.scope-picker-panel li')].map((row) => row.textContent?.replace('✓', ''));

describe('a search over the scopes', () => {
  it('finds every word typed somewhere in a choice, whatever its case, accents, dashes or order, and a volume by its id', () => {
    const find = (label: string, typed: string, also?: string) => choiceMatches({ value: 'x', label, also }, searchWords(typed));
    expect(find('Kennedy–Khrushchev Exchanges', 'KHRUSHCHEV kennedy')).toBe(true);
    expect(find('Kennedy–Khrushchev Exchanges', 'kennedy-khrushchev')).toBe(true);
    expect(find('Política Exterior', 'politica')).toBe(true);
    expect(find('Arms Control', 'arms nixon')).toBe(false);
    expect(find('Kennedy–Khrushchev Exchanges', 'frus1961-63V06', 'frus1961-63v06')).toBe(true);
    expect(folded('Ngô Đình Diệm’s')).toBe("ngo dinh diem's");
    expect(searchWords('  ')).toEqual([]);
  });

  it('lays a folded list’s run of lists out as one, each part keyed by its name and not its place', () => {
    const sections = sectionsOf(lists);
    expect(sections.map((section) => section.key)).toEqual([
      'list\u001fwhole',
      'list\u001fMy Volume Scopes',
      'list\u001fAdministration',
      'fold\u001fBy Subseries',
      'fold\u001fBy Subject',
      'fold\u001fBy Volume',
    ]);
    const volumes = sections[5];
    expect(volumes?.kind === 'fold' && volumes.lists.map((list) => list.label)).toEqual(['1894', '1961-63']);
    expect(sectionsOf(lists.slice(2)).map((section) => section.key)).toEqual(sections.slice(2).map((section) => section.key));
  });
});

describe('the scope picker', () => {
  it('names the scope chosen beside its label, and opens on the field with the reader’s lists open and the long ones folded', async () => {
    const user = userEvent.setup();
    render(<Page />);
    expect(picker().getAttribute('aria-expanded')).toBe('false');
    expect(picker().getAttribute('title')).toBe('Restrict the analysis');
    expect(screen.getByRole('button', { name: 'Analysis scope All indexed volumes' })).toBe(picker());
    expect(screen.queryByRole('searchbox')).toBeNull();

    await user.click(picker());
    expect(picker().getAttribute('aria-expanded')).toBe('true');
    expect(picker().getAttribute('aria-controls')).toBe(screen.getByRole('group', { name: 'Analysis scope' }).id);
    expect(document.activeElement).toBe(field());
    // The reader's own lists and the presidencies stand open, each list named by its heading; the scope chosen is marked.
    expect(screen.getByRole('list', { name: 'My Volume Scopes' }).textContent).toContain('Berlin (1 of 2 indexed)');
    expect(screen.getByRole('list', { name: 'Administration' }).textContent).toContain('John F. Kennedy');
    expect(choice('All indexed volumes').getAttribute('aria-current')).toBe('true');
    expect(choice('John F. Kennedy').getAttribute('aria-current')).toBeNull();
    // The long lists are folded, and a folded list draws no rows.
    for (const name of ['By Subseries', 'By Subject', 'By Volume']) {
      expect(fold(name).getAttribute('aria-expanded')).toBe('false');
      expect(fold(name).getAttribute('aria-controls')).toBeNull();
    }
    expect(rows()).toEqual(['All indexed volumes', 'Asia — none indexed yet', 'Berlin (1 of 2 indexed)', 'John F. Kennedy']);
  });

  it('opens a folded list in place, its own lists folded in it, and chooses from it, the keyboard back on the button', async () => {
    const user = userEvent.setup();
    const onChoose = vi.fn();
    render(<Page onChoose={onChoose} />);
    await user.click(picker());
    await user.click(fold('By Subject'));
    expect(fold('By Subject').getAttribute('aria-expanded')).toBe('true');
    expect(document.getElementById(fold('By Subject').getAttribute('aria-controls') ?? '')?.textContent).toContain('Subjects — experimental');
    expect(fold('Arms Control').getAttribute('aria-expanded')).toBe('false');
    expect(screen.queryByRole('button', { name: 'Nuclear Testing (1 of 2 indexed)' })).toBeNull();
    await user.click(fold('Arms Control'));
    expect(screen.getByRole('list', { name: 'Arms Control' }).textContent).toContain('Nuclear Testing (1 of 2 indexed)');

    await user.click(fold('By Volume'));
    await user.click(fold('1894'));
    await user.click(choice('Affairs in Nicaragua'));
    expect(onChoose).toHaveBeenCalledWith('volume:frus1894Nicaragua');
    expect(screen.queryByRole('searchbox')).toBeNull();
    expect(picker().getAttribute('aria-expanded')).toBe('false');
    expect(document.activeElement).toBe(picker());
    // It opens again with nothing typed and every list folded.
    await user.click(picker());
    expect(fold('By Volume').getAttribute('aria-expanded')).toBe('false');
    expect(field().value).toBe('');
  });

  it('shows only what a search finds, each list open, and says how many, or that none is', async () => {
    const user = userEvent.setup();
    render(<Page />);
    await user.click(picker());
    await user.type(field(), 'KHRUSHCHEV kennedy');
    expect(rows()).toEqual(['Kennedy–Khrushchev Exchanges']);
    // Under its lists' headings, which fold nothing while a search is typed.
    expect(screen.getByRole('heading', { name: 'By Volume' }).querySelector('button')).toBeNull();
    expect(screen.getByRole('list', { name: '1961-63' }).textContent).toContain('Kennedy–Khrushchev Exchanges');
    expect(screen.queryByRole('heading', { name: 'My Volume Scopes' })).toBeNull();
    expect(document.activeElement).toBe(field());

    await user.clear(field());
    await user.type(field(), 'kennedy');
    expect(rows()).toEqual(['John F. Kennedy', 'Kennedy–Khrushchev Exchanges']);
    await waitFor(() => expect(said()).toBe('2 matches found.'), { timeout: 2_000 });
    // A volume by its id, which its title does not show.
    await user.clear(field());
    await user.type(field(), 'v06');
    expect(rows()).toEqual(['Kennedy–Khrushchev Exchanges']);

    await user.type(field(), 'zzz');
    expect(rows()).toEqual([]);
    expect(document.querySelector('.scope-picker-panel')?.textContent).toContain('No scopes match “v06zzz”.');
    await waitFor(() => expect(said()).toBe('No matches found.'), { timeout: 2_000 });
  });

  it('goes by the keyboard alone: Down opens it on the field, the arrows go through it, Enter chooses, Escape closes', async () => {
    const user = userEvent.setup();
    const onChoose = vi.fn();
    render(<Page onChoose={onChoose} />);
    picker().focus();
    await user.keyboard('{ArrowDown}');
    expect(document.activeElement).toBe(field());
    await user.keyboard('{ArrowDown}');
    expect(document.activeElement).toBe(choice('All indexed volumes'));
    await user.keyboard('{ArrowDown}{ArrowDown}');
    expect(document.activeElement).toBe(choice('Berlin (1 of 2 indexed)'));
    await user.keyboard('{End}');
    expect(document.activeElement).toBe(fold('By Volume'));
    await user.keyboard('{Enter}');
    expect(fold('By Volume').getAttribute('aria-expanded')).toBe('true');
    expect(document.activeElement).toBe(fold('By Volume'));
    await user.keyboard('{ArrowDown}{Enter}{ArrowDown}');
    expect(document.activeElement).toBe(choice('Affairs in Nicaragua'));
    await user.keyboard('{Enter}');
    expect(onChoose).toHaveBeenCalledWith('volume:frus1894Nicaragua');
    expect(document.activeElement).toBe(picker());

    // Escape closes it, choosing nothing, the keyboard back on the button.
    await user.keyboard('{ArrowDown}');
    await user.type(field(), 'kennedy');
    await user.keyboard('{Escape}');
    expect(screen.queryByRole('searchbox')).toBeNull();
    expect(document.activeElement).toBe(picker());
    expect(onChoose).toHaveBeenCalledTimes(1);
    // Home, from a choice, goes back to the first.
    await user.keyboard('{ArrowDown}{ArrowDown}{ArrowDown}{Home}');
    expect(document.activeElement).toBe(choice('All indexed volumes'));
  });

  it('closes at a press elsewhere, or when Tab leaves it, the focus going where it went', async () => {
    const user = userEvent.setup();
    render(<Page />);
    await user.click(picker());
    await user.click(screen.getByRole('button', { name: 'After' }));
    expect(screen.queryByRole('searchbox')).toBeNull();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'After' }));

    await user.click(picker());
    // Shift+Tab from the field goes back to the button, which leaves it open.
    await user.tab({ shift: true });
    expect(document.activeElement).toBe(picker());
    expect(picker().getAttribute('aria-expanded')).toBe('true');
    await user.keyboard('{ArrowDown}');
    fold('By Volume').focus();
    await user.tab();
    expect(document.activeElement).toBe(screen.getByRole('button', { name: 'After' }));
    expect(screen.queryByRole('searchbox')).toBeNull();
  });

  it('gives the button the keyboard at a press on its label, closing it if it is open, and closes at a press beside the two', async () => {
    const user = userEvent.setup();
    render(<Page />);
    const caption = screen.getByText('Analysis scope', { selector: '.scope-picker-label' });
    await user.click(caption);
    expect(document.activeElement).toBe(picker());
    expect(picker().getAttribute('aria-expanded')).toBe('false');
    // Open, the label closes it with the keyboard back on the button, where a press on what takes no focus would leave it
    // on nothing, the panel open.
    await user.click(picker());
    await user.click(caption);
    expect(screen.queryByRole('searchbox')).toBeNull();
    expect(document.activeElement).toBe(picker());
    await user.click(picker());
    await user.click(caption.parentElement!);
    expect(screen.queryByRole('searchbox')).toBeNull();
  });

  it('lists two of the reader’s scopes of one value apart, the first of them the scope chosen', async () => {
    const user = userEvent.setup();
    const errors = vi.spyOn(console, 'error');
    const twice: ScopeList[] = [
      lists[0]!,
      {
        label: 'My Volume Scopes',
        options: [
          { value: 'volumes:frus1961-63v06', label: 'Berlin' },
          { value: 'volumes:frus1961-63v06', label: 'Berlin again' },
        ],
      },
    ];
    render(<Page shown={twice} value="volumes:frus1961-63v06" />);
    expect(screen.getByRole('button', { name: 'Analysis scope Berlin' })).toBe(picker());
    await user.click(picker());
    expect(rows()).toEqual(['All indexed volumes', 'Berlin', 'Berlin again']);
    expect(choice('Berlin').getAttribute('aria-current')).toBe('true');
    expect(choice('Berlin again').getAttribute('aria-current')).toBeNull();
    await user.type(field(), 'berlin');
    expect(rows()).toEqual(['Berlin', 'Berlin again']);
    expect(errors).not.toHaveBeenCalled();
    errors.mockRestore();
  });

  it('reads an off choice as off, with the words that say why, and chooses nothing by it', async () => {
    const user = userEvent.setup();
    const onChoose = vi.fn();
    render(<Page onChoose={onChoose} />);
    await user.click(picker());
    const off = choice('Asia — none indexed yet');
    expect(off.getAttribute('aria-disabled')).toBe('true');
    await user.click(off);
    expect(onChoose).not.toHaveBeenCalled();
    expect(screen.getByRole('searchbox')).toBeTruthy();
  });

  it('names a scope no list holds, and closes without a change on the scope chosen', async () => {
    const user = userEvent.setup();
    const onChoose = vi.fn();
    const { rerender } = render(<Page value="set:tag:gone" unlisted="Cuba" onChoose={onChoose} />);
    expect(screen.getByRole('button', { name: 'Analysis scope Cuba' })).toBe(picker());
    rerender(<Page value="volumes:frus1961-63v06" onChoose={onChoose} />);
    expect(screen.getByRole('button', { name: 'Analysis scope Berlin (1 of 2 indexed)' })).toBe(picker());
    await user.click(picker());
    await user.click(choice('Berlin (1 of 2 indexed)'));
    expect(onChoose).not.toHaveBeenCalled();
    expect(screen.queryByRole('searchbox')).toBeNull();
    expect(document.activeElement).toBe(picker());
  });

  it('keeps what is typed, the lists opened and the focus as the reader’s own lists come in while it is open', async () => {
    const user = userEvent.setup();
    const without = lists.filter((list) => list.label !== 'My Volume Scopes');
    const { rerender } = render(<Page shown={without} />);
    await user.click(picker());
    await user.type(field(), 'berlin');
    expect(rows()).toEqual([]);
    rerender(<Page shown={lists} />);
    expect(field().value).toBe('berlin');
    expect(document.activeElement).toBe(field());
    expect(rows()).toEqual(['Berlin (1 of 2 indexed)']);

    await user.clear(field());
    rerender(<Page shown={without} />);
    await user.click(fold('By Volume'));
    rerender(<Page shown={lists} />);
    expect(document.activeElement).toBe(fold('By Volume'));
    expect(fold('By Volume').getAttribute('aria-expanded')).toBe('true');
    expect(screen.getByRole('list', { name: 'My Volume Scopes' })).toBeTruthy();
  });
});
