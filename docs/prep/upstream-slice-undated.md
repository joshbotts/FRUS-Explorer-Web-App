# Upstream: a slice with no dated volume lays out rather than trapping (FRUS-Explorer#1986)

FRUS-Explorer#2030, merged as `5026ead5`. The scale's new property is `SemanticMapSlice.Scale.hasDatedYears`, with an `init` parameter that defaults to `true`, and `SemanticMapSlice.tickYears(for:)` gives a scale's ticks, none without a dated volume. `tickYears(min:max:)` keeps its contract. The span is taken from the dated volumes alone, so an undated slice lays every point in the gutter, ordered along the axis, with the scale (0, 0, n, `hasDatedYears: false`).

## The web's steps

1. **The pin move** past it carries the fix. `Package.swift` needs nothing for it.
2. **The map's tools (S28e):** until the pin carries the fix, the server must not lay out a slice when no volume on the map has a year from `SemanticMapVolumes.coverageYear(of:)`, since a trap ends the server: refuse it, or pass a year. After the pin move:
   - drop that guard;
   - keep a test that a catalogue with no coverage years lays out with every point in the gutter and no tick years (`SemanticMapSlice.tickYears(for:)` empty), as `SemanticMapHostTests.undatedSliceLaysOutInTheGutter` does here.
3. **Records:** the pin move's DEVLOG entry names it.
