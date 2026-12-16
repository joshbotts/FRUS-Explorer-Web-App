// A screen that fails as it is drawn (PLAN's S36c): the shell stays, with its ways on, and in the screen's place stand a
// heading, which takes the focus, and what to do.
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { createMemoryHistory, createRootRoute, createRoute, createRouter, Outlet, RouterProvider } from '@tanstack/react-router';
import { act, cleanup, render, screen, waitFor } from '@testing-library/react';
import { afterEach, expect, it, vi } from 'vitest';
import { copy } from '../copy';
import { router as app } from '../router';
import { said } from '../test/access';
import { requestHeadingFocus } from './headingFocus';
import { ScreenFailed } from './ScreenFailed';

afterEach(() => {
  cleanup();
  vi.restoreAllMocks();
});

it('says that the page could not be shown, under a heading that takes the focus, with a way on', async () => {
  // React and the router report the failure, as they should.
  vi.spyOn(console, 'error').mockImplementation(() => {});
  vi.spyOn(console, 'warn').mockImplementation(() => {});
  const root = createRootRoute({
    component: () => (
      <>
        <header>The shell</header>
        <main>
          <Outlet />
        </main>
        <div className="announcer" aria-live="polite" />
      </>
    ),
  });
  const broken = createRoute({
    getParentRoute: () => root,
    path: '/',
    component: () => {
      throw new Error('a screen’s own');
    },
  });
  const browse = createRoute({ getParentRoute: () => root, path: '/browse', component: () => null });
  const router = createRouter({
    routeTree: root.addChildren([broken, browse]),
    history: createMemoryHistory({ initialEntries: ['/'] }),
    defaultErrorComponent: ScreenFailed,
  });
  render(
    <QueryClientProvider client={new QueryClient()}>
      <RouterProvider router={router} />
    </QueryClientProvider>,
  );
  const heading = await screen.findByRole('heading', { level: 1, name: copy.screenFailed.title });
  await waitFor(() => expect(document.activeElement).toBe(heading));
  // The shell asks for the new screen's heading too, which is read for the focus it has, and not said as well.
  act(() => requestHeadingFocus());
  await new Promise((resolve) => setTimeout(resolve, 100));
  expect(document.activeElement).toBe(heading);
  expect(said()).toBe('');
  expect(screen.getByRole('alert').textContent).toBe(copy.screenFailed.body);
  expect(screen.getByRole('link', { name: copy.notFound.toBrowse }).getAttribute('href')).toBe('/browse');
  expect(screen.getByText('The shell')).toBeTruthy();
  expect(screen.queryByText(/a screen’s own/)).toBeNull();
});

it('is what the app’s router shows', () => {
  expect(app.options.defaultErrorComponent).toBe(ScreenFailed);
});
