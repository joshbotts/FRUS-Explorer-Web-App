// What a test asks of the shell's answers for the keyboard and a screen reader (PLAN's S36c).

/** Whether `button` is off as shell/HeldButton.tsx turns one off: read as unavailable, and still able to hold the focus. */
export function heldOff(button: HTMLElement): boolean {
  return button.getAttribute('aria-disabled') === 'true' && !button.hasAttribute('disabled');
}

/** What was last said without the focus moving (shell/announce.ts): an open dialog's words, else the shell's. */
export function said(): string {
  const dialog = [...document.querySelectorAll('dialog[open]')].at(-1);
  const region = dialog ? dialog.querySelector('.announcer') : [...document.querySelectorAll('.announcer')].find((each) => !each.closest('dialog'));
  return region?.textContent ?? '';
}

/** Everything said from now on, in its order, by whichever region says it: for what must not be said as for what must. */
export function hearing(): string[] {
  const heard: string[] = [];
  new MutationObserver((changes) => {
    for (const { target } of changes) {
      if (target instanceof Element && target.classList.contains('announcer') && target.textContent) heard.push(target.textContent);
    }
  }).observe(document.body, { childList: true, subtree: true });
  return heard;
}
