# Upstream: the series export's caveat takes a locale (FRUS-Explorer#1973)

FRUS-Explorer#2028, merged as `24616a57`. `SeriesAnalyticsExport.provenance` takes `locale: Locale = .autoupdatingCurrent` last, after `extra:`, and joins the hidden categories with `.list(type: .and).locale(locale)`. The default is the locale the join used before, so the app's caveat is unchanged.

## The web's steps

1. **The pin move:** to a `v2` commit at or past `24616a57`, by COORDINATION §5's checklist. The golden files' source digest covers `FRUSCoreKit/` and `FRUSExplorer/`, so the move stales them; which export remakes them is the owner's choice, as at every pin move.
2. **The call:** `provenanceStatement(figureTitle:axisLabel:yearRange:)` in `Sources/FRUSLightAPI/AboutSeries.swift` (about :811) passes `locale: SearchItem.locale`, the US English the server writes in, so three or more hidden categories are joined with the serial comma on Linux too.
3. **Tests:** `ArchivalAndSeriesParityTests`' Archival Sourcing cases (about :879) hide one category or none, which no locale changes. A case with three hidden categories, its kit call passing `SearchItem.locale`, holds the caveat's serial comma.
4. **Records:** SPEC's About the Series (`docs/SPEC.md`, about :525) drops its sentence on the caveat's list. A DEVLOG follow-up entry goes above Session 24h's.
