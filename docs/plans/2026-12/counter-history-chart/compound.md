# Verification — Counter history chart

Candidate for issue #166; not submitted upstream. A single monthly view follows the calendar and uses raw daily bars. It distinguishes missing observations from zero, retains values above the target, and keeps the existing chart-independent scoring rules unchanged.

## Checks completed on Linux
- Parsed all six changed Swift files with tree-sitter Swift and Swift 6.4.4's frontend; no parser errors. This is syntax validation, not an Xcode typecheck.
- Built and ran the unmodified new Foundation series and completion model, the five original `CounterHistorySeriesTests`, and the repository's `TestCalendar` in an isolated Linux SwiftPM harness. All five tests passed, including raw sums, date/empty bounds, midnight DST and edit/deletion. No production code was stubbed in that harness.
- Parsed the string catalog, checked the three new French keys are nonempty and marked `needs_review` for a native speaker.
- `make deployment-check`: all targets remain on iOS 18.0.
- `git diff --check`.

## Still to verify before upstream review
- Build Kado with iOS SDK; run `KadoTests/CounterHistorySeriesTests` and `KadoUITests/CounterHistoryChartTests` on both iPhone and iPad. The five data tests have passed in the isolated Linux harness; the iOS app and the two UI tests have not been built or executed. The cloud has Swift 6.4.4 for Linux but no Xcode or iOS SDK; no simulator or Revyl time used.
- In the actual app, inspect month with sparse and dense bars, current month with a new log, past month, and no data; test edit/delete via existing calendar/history and relaunch. Check light/dark, XXXL/AX5 and VoiceOver labels/values with the actual renderer. Confirm the new chart remains absent for non-counter habits and archived charts are read-only.
- Verify native French strings, and discuss daily bars vs. optional cumulative line/longer date ranges with the maintainer. The existing time-zone persistence limitation (#174) is independent; the chart deliberately uses the same logical day as the current detail calendar.
