# Upstream: the reveal on a slice (FRUS-Explorer#2010)

FRUS-Explorer#2030, merged as `5026ead5`. The issue's first option: the kit's reveal takes the displayed positions.

What changed in the kit (`FRUSCoreKit/Semantic/SemanticMapReveal.swift`):
- `SemanticMapReveal.reveal(volumeID:documentID:index:map:clusters:positions:isReadable:)`. `positions` is the grid positions the host draws, one per row, as `SemanticMapPicking.hit(at:positions:camera:size:radius:scopeMask:)` takes them: a slice's `SemanticMapSlice.Layout.positions` while one is drawn, `nil` (the default) for the map's own plane. The selection's position and the camera's centre are `positions[row]`, and positions that hold no place for the row give `nil`. A row's region is still the artifact's, by row.

What changed in the app only, for the records:
- The model passes the positions it draws, on the plane as on a slice.
- The VoiceOver regions list's row on a slice opens the region's card, with no hit test, and the camera stays (`SemanticMapModel.selectRegionFromList(_:size:isReadable:)`), as the web's list box already does.
- By the owner's two answers (decisions 211 and 212 of the plan of record), a selected document's ring follows every re-layout, and a region focus that arrives on a slice returns the map to its plane first, then frames the region.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `5026ead5`.
2. **The server:** the request route (`SemanticMapReading.request`, `Sources/FRUSLightAPI/SemanticMapReading.swift`) can take a slice's `from` and `to` and reveal at the slice's place, passing the slice's positions to `SemanticMapReveal.reveal`. The browser's `placed()` (`web/src/analytics/SemanticAnalyticsScreen.tsx`) can then go. `SemanticMapToolsMirrorParityTests` pairs the app's behaviour, and its notes on the reveal change with it.
3. **The records:** COORDINATION §5, "What the map's rows leave upstream", can say the app and the web now reveal alike on a slice. The ring that follows a re-layout and the region focus that returns to the plane are app code, if the web mirrors either.
4. **Runs:** `scripts/swift test --filter SemanticMap` and the browser suite's `semantic-map-tools.spec.ts`.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1, 3 and 4. Step 2 is left as it was: the server's request route reveals at the map's plane, and the browser's `placed()` moves a revealed point to where the slice draws it, so the web shows the document at its place on the slice, as the app now does. COORDINATION §5's map paragraph says the app and the web now reveal alike on a slice, and that the app's regions list on a slice opens a region's card as the web's list box does. The ring that follows a re-layout and a region focus that returns to the plane first are the app's own, and the web mirrors neither.
