# Upstream: Chronology's magnifier names its months in a locale (FRUS-Explorer#1971)

FRUS-Explorer#2028, merged as `24616a57`. The magnifier's month label read a Gregorian calendar that holds the root locale, so it named the months "M01" to "M12" in every locale; it now gives the calendar a locale. The calls that gained `locale:`, each `locale: Locale = .autoupdatingCurrent`, the reader's own:
- `ChronologyGrouping.magnifierBreakdown(for:locale:)`;
- `ChronologyGrouping.magnifierBarsByBucket(counts:parentPrefix:volumeBreakdown:locale:)`.

Only a year's bars, by month, take words from the locale: a month's bars by day and a day's by volume are the same in every locale.

## The web's steps

1. **The pin move:** to a `v2` commit at or past `24616a57`, by COORDINATION §5's checklist. The golden files' source digest covers `FRUSCoreKit/` and `FRUSExplorer/`, so the move stales them; which export remakes them is the owner's choice, as at every pin move.
2. **Nothing else:** the web draws no magnifier (`Sources/FRUSLightAPI/Chronology.swift`, about :16: "The hover magnifier is the Mac's alone"), and no web code calls either function.
3. **Records:** a line in the pin move's DEVLOG entry.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 3: nothing else, as step 2 found.
