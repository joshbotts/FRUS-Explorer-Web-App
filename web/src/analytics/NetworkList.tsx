// A network's partners for the keyboard (PLAN's S24g): a list box over the canvas, one stop, whose arrow keys move from
// partner to partner in the page's order, and whose Enter or Space shows the one reached in the dock, as a click on its disc
// does. The co-mention network and a volume's connections (S42d) share it, as they share the canvas (SettledNetwork.tsx).
import { type KeyboardEvent, type RefObject, useId } from 'react';

export function NetworkList<Id extends string | number>({
  label,
  help,
  options,
  active,
  shown,
  listRef,
  onActive,
  onActivate,
  onClear,
}: {
  label: string;
  /** What the keys do. */
  help: string;
  /** Each partner, and what is said of it: its name and its numbers. */
  options: readonly { id: Id; text: string }[];
  active?: Id;
  shown?: Id;
  listRef?: RefObject<HTMLDivElement | null>;
  onActive: (id: Id) => void;
  onActivate: (id: Id) => void;
  onClear: () => void;
}) {
  const helpId = useId();
  const prefix = useId();
  const index = Math.max(
    0,
    options.findIndex((option) => option.id === active),
  );

  function onKeyDown(event: KeyboardEvent<HTMLDivElement>) {
    let next: number | undefined;
    switch (event.key) {
      case 'ArrowDown':
      case 'ArrowRight':
        next = Math.min(index + 1, options.length - 1);
        break;
      case 'ArrowUp':
      case 'ArrowLeft':
        next = Math.max(index - 1, 0);
        break;
      case 'Home':
        next = 0;
        break;
      case 'End':
        next = options.length - 1;
        break;
      case 'Enter':
      case ' ': {
        event.preventDefault();
        const option = options[index];
        if (option) {
          onActive(option.id);
          onActivate(option.id);
        }
        return;
      }
      case 'Escape':
        if (shown !== undefined) {
          event.preventDefault();
          onClear();
        }
        return;
      default:
        return;
    }
    event.preventDefault();
    const reached = options[next];
    if (reached) onActive(reached.id);
  }

  return (
    <>
      <div
        ref={listRef}
        role="listbox"
        tabIndex={0}
        className="graph-keys"
        aria-label={label}
        aria-describedby={helpId}
        aria-activedescendant={options.length > 0 ? `${prefix}-${index}` : undefined}
        onKeyDown={onKeyDown}
        onFocus={() => {
          if (active === undefined && options[0]) onActive(options[0].id);
        }}
      >
        {options.map((option, at) => (
          <div
            key={option.id}
            role="option"
            id={`${prefix}-${at}`}
            aria-selected={shown === option.id}
            className="graph-option"
            onClick={() => {
              onActive(option.id);
              onActivate(option.id);
            }}
          >
            {option.text}
          </div>
        ))}
      </div>
      <p id={helpId} className="visually-hidden">
        {help}
      </p>
    </>
  );
}
