// A button its own press can turn off: for a while, as Save while it saves, or until something changes, as Next on the last
// page (PLAN's S36c). Disabled, it would drop the keyboard's focus to the page, where a screen reader loses its place. It
// keeps the focus instead, is read as unavailable and drawn so, and takes no press, its form's Return among them.
import type { ComponentProps } from 'react';

export function HeldButton({ off, onClick, ...rest }: Omit<ComponentProps<'button'>, 'disabled' | 'aria-disabled'> & { off: boolean }) {
  return (
    <button
      {...rest}
      aria-disabled={off || undefined}
      onClick={(event) => {
        // A form's own button, which Return in one of its fields presses too, would send the form.
        if (off) event.preventDefault();
        else onClick?.(event);
      }}
    />
  );
}
