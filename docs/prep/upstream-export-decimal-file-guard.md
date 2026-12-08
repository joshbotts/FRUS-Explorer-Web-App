# Upstream: the Source Explorer export refuses a decimal-era Numerical File case (FRUS-Explorer#1974)

FRUS-Explorer#2025, merged as `e3260a95`. Where the rule now lives: SourceNoteKit, `SourceNoteKit/NumericalFileCitation.swift` (`NumericalFileCitation.caseNumber(fromFileNumber:)` and `isDecimalFileForm(_:)`, public), the kit's rule moved unchanged (decision 176). FRUSCoreKit's `CentralFilesIndex.caseNumber(fromFileNumber:)` and `isDecimalFileForm(_:)`, and `CentralFilesIndexGeneratorCore`'s `NumericalFileIndex.caseNumber(fromFileNumber:)`, forward to it; FRUSCoreKit's `CentralFilesIndex.swift` imports SourceNoteKit behind `#if canImport(SourceNoteKit)`.

Measured on the regenerated export (a control of the unchanged generator at `bbe6686c`, then the branch, over the corpus at `216cdb764` with L26's bundled indexes): 335 records (the 334 decimal-form citations in the window at the control's years, and `frus1914` d602, which #1976's dateline-first year brought into it) lose a wrong case's rolls and read the coverage gap, as the app's views have since #722.

## The web's steps

1. **The pin move:** move to a `v2` commit at or past `e3260a95`. The golden files take the owner's choice of export.
2. **Check 8's third rule:** S25b's rule for a decimal-form citation in the 1906–1910 window lists each such record as a question for the app. Run `frus-parity check-source-explorer` over the full corpus again: that rule's count should be 0.
   - Keep the rule as a tripwire that fails if one comes back, or remove it.
   - Record the count either way.
3. **Records:** SPEC's check 8 paragraph says the generator now agrees. A DEVLOG follow-up entry goes above Session 25b's.

## Taken

By S32a's pin move, at index version 78 (the log's entry, Session 32a, which stands for any follow-up entry the steps name), steps 1 and 3, and step 2 but its run:
- Check 8's third rule is gone, with S25b's two year rules, and not kept as a tripwire: the check holds every record to the generator's, so a case the export's core read where the kit reads none would be a difference (SPEC, Check 8 through the API).
- `SourceExplorerNumericalFileTests` holds the route's answer for a 1906–1910 file number in the Decimal File's form (`723.2515/110`) to the generator's record: no rolls, and the Numerical File's coverage gap.
- The full corpus's run, which should find no such record, is still to come (COORDINATION §5, what S32a's move leaves).
