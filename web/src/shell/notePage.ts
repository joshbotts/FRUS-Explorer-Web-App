// Whether the reader is still on the page that asked for something, once its answer comes (PLAN's S36c). An answer that opens
// a page, or that changes the address, is let go where they have gone to another meanwhile: it would take them from what
// they are reading.
import { useRouter } from '@tanstack/react-router';

/**
 * Gives what notes the page as a request is sent, and says, once it is answered, whether the reader is still on it. It goes
 * by the address, which changes as a link is pressed, since the screen left stays until the next one has loaded.
 */
export function useNotePage(): () => () => boolean {
  const { history } = useRouter();
  return () => {
    const { pathname } = history.location;
    return () => history.location.pathname === pathname;
  };
}
