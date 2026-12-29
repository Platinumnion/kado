# Candidate verification

- Base: upstream main `d2f728a2a182d5f6a506c67aa8957e6ec3922da2`.
- Changes are display-only: existing widget kind, intent/entity identifiers, optional uncapped habit picker, matrix, day-boundary provider, timeline cadence, JSON snapshot, data model, deployment target and grid styling unchanged. The new flag is propagated per day by the existing timeline provider; the weekly family's provider ignores it.
- Swift 6.4.4 Linux frontend parsed all changed Swift files. A separate local SwiftPM harness compiled the exact `WidgetHabitSelection`, `WidgetSnapshot`, `SelectedSnapshotEntry` and `DayProgress` source. Minimal stand-ins supplied only `TimelineEntry` and the existing raw-value `HabitColor` enum. Executed the 25 `WidgetHabitSelectionTests` cases, including all six new test cases: 25 passed. The three assertions against the actual AppIntent were omitted from the Linux-only harness, not from the committed tests.
- Both xcstrings parse, with unique keys and nonempty French entries; new or altered French copy marked `needs_review`. `make deployment-check` passes; `git diff --check` passes.
- **Not verified:** iOS compile/link, generated AppIntents manifest, existing placed-widget configuration migration, actual WidgetKit config controls, real Home Screen render/reload, signing, iOS 18/27 behavior or accessibility/appearance. New previews and SpringBoard test are present but unrun. A clean native run must precede submission. No Revyl minutes used in this preparation.

For the next native batch, target scheme `Kado`:
- `KadoTests/WidgetHabitSelectionTests`
- `KadoTests/WidgetIntentManifestTests`
- `KadoTests/LocalizationCoverageTests`
- `KadoTests/WidgetTimelinePlanTests` and the existing widget snapshot builder tests.
- After build-for-testing, re-sign as documented if necessary, then run `KadoUITests/HomeScreenWidgetTests/testMediumWidgetOutstandingOnlyHonorsPick` serially (separate from app UI suite, as with `make widgets-e2e`). Run the existing small/medium/large pick tests and the device checks in the plan against the exact final commit.

French copy and the product choice of filter vs a larger widget await upstream review. The branch does not propose a new large widget or solve unrelated clipping.
