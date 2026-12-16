# A search field in the scope menus

The owner's wish of 16 December 2026, from phase 5's sign-off (S37b): the scope menus should let a reader type as well as scroll. They had asked first whether the subseries could be nested. S37b put the reader's own items first and the volumes last, which is as far as a browser's own menu goes: a `<select>` has one level of headings and no search field. The rest needs a control of the web's own, on seven screens. **The owner chose to have it after the release `1.1-1865.1`,** which came the same day. It is phase 6's row S38f (`PLAN.md`), and comes before S39a, which makes the same menus follow a team's space.

## What is there

Each menu is one `<select>`, with about 900 lines over the whole series: 107 subseries, 553 volumes under 107 headings, 93 subjects under 11, 32 presidencies, and the reader's own.

| Screen | Where its lists are made | Where it is drawn |
| --- | --- | --- |
| Corpus, Person and Cross-Reference Analytics | `scopeGroups` (`web/src/analytics/analyticsRules.ts`) | `ScopeOptions` (`CorpusAnalyticsScreen.tsx`) |
| Archival Analytics | `useArchivalScopes`, over `scopeGroups` | `ScopeOptions` |
| Series Maps | `useMapScopes`, over `scopeGroups` | `ScopeOptions` |
| Word Cloud | `ScopeBar` (`web/src/cloud/CloudScreen.tsx`) | there |
| About the Series | `ScopeBar` (`AboutSeriesScreen.tsx`) | there |

Each screen's handler reads the `value` of the choice made. Keep the values and the addresses as they are, and nothing past the menus changes.

## A shape that would do it

This is a recommendation. Nothing here is decided but the timing.
- **A button opens a panel.** The button shows the scope chosen. The panel has a search field and, under it, the lists.
- **With nothing typed,** the reader's own lists and the presidencies stand open. By Subseries, By Subject and By Volume are folded, each opening in place, and By Volume by subseries. That is the nesting the owner asked for first, and how the app's menus are.
- **With something typed,** each list shows only what matches, open, and a list with no match goes. Match every word typed anywhere in the name, whatever its case or accents, and a volume by its id too.
- **Use plain parts:** a search input, headings whose button folds the list, and a button or a radio button for each choice. Browsers and VoiceOver read those without help. A combobox with `aria-activedescendant` over 900 choices is read differently by each.
- **Make one component,** such as `web/src/shell/ScopePicker.tsx`, which takes `ScopeGroup[]`, the value and a handler. The Word Cloud and About the Series then make their lists as the others do.

## What has to hold

- **S36c's rules for the focus and for what is said** (SPEC, Accessibility and language). Opening gives the field the focus; choosing, Escape or closing gives it back to the button; a press elsewhere closes the panel. `useMatchesSaid` says how many match.
- **A choice that is off stays readable and says why,** as "none indexed yet" does now.
- **A scope no list holds is still named on the button:** a set whose record has gone, a document's cloud, or volumes an address names.
- **The reader's own lists come in a request of their own.** If they come while the panel is open, what is typed and the focus stay.
- **A folded list draws no rows,** so that the panel opens at once.
- **It fits** a window 320 pixels wide, text at 200% and forced colours, with no sideways scrolling. `MenuButton.tsx` shows how a menu is moved in from the window's edge.

## What changes with it

- **Browser tests that choose a scope:** `SemanticAnalytics.test.tsx`, `SeriesGraph.test.tsx`, `CloudScreen.test.tsx` and `ScopeMenus.test.tsx`; and in `web/e2e`, `semantic-map-sets`, `series-maps`, `corpus-derivation` and `word-cloud`, which use `selectOption`, and `semantic-map-reading`, which reads the menu's value. One helper in `web/e2e` could choose a scope, and read it, for all five.
- **Two lines the parity tests hold:** the Word Cloud's `<optgroup>` and `<option>` for working corpora (`WordCloudMirrorParityTests.swift`, about :351 and :355). So the Swift suite runs too.
- **The documents:** SPEC's bullets on the seven screens, and INSTALL's on Analytics.

## Done when

- All seven screens have the one control, and each one's tests choose a scope by typing, by opening a folded list, and by keyboard alone.
- `scripts/compose-smoke --e2e` passes, with axe at the panel closed, open and filtered, and the sweep's narrow window and large text with it open.
- It has been tried by hand in Firefox and WebKit (`FRUS_E2E_BROWSER`), and the row's log entry says what to listen for in it with VoiceOver, as Session 36c's does for the other screens.
