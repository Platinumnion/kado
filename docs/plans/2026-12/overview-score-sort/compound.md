# Compound — Overview sorting (#150)

**Status:** source candidate; native verification pending.

## Implementation

- One menu on the Overview toolbar, hidden in the empty state. Default Manual order; Highest score first uses the displayed score with stable ties. The preference is local to this device (`@AppStorage`), not stored or synced as habit order. No schema, widget, backup, dependency, or Today changes.
- Both matrix layers receive the same sorted rows. During an open editor, keep the row ID order from opening while scores and cells update; release it on dismissal. If the selected habit disappears, explicitly clear its selection.
- Add separate regression coverage for sorted rows, ties, unseen scores, editor retention and membership changes. Native tests cover actual menu choice, restore/manual Today isolation, relaunch persistence and two counter increments while sorted.

## Local verification

- Swift 6.4.4 Debian 13 toolchain, official release archive verified with official Swift 6 signing fingerprint. Actual `OverviewMatrixTests.swift`, `TestCalendar.swift`, and production Foundation-domain sources compiled in a temporary Linux package. Only the unrelated Apple UI-dependent `HabitColor` enum and an empty app module were stubbed. All 23 tests passed (21 unchanged, 2 new); no claim about SwiftUI or SwiftData on Linux.
- Changed Swift sources parsed with `swiftc -frontend -parse`; `make deployment-check` retains iOS 18.0; `git diff --check` passes. The original `LocalizationCoverageTests.swift` also passed against both exact catalogs in the Linux harness: 24 tests across two suites.
- Three new French texts are drafts (`needs_review`) pending native-speaker review.

## Native verification to run before PR submission

- Use the existing signed simulator workflow, scheme `Kado`, iPhone and iPad, with `KadoTests/OverviewMatrixTests`, `KadoTests/LocalizationCoverageTests`, `KadoUITests/OverviewSortTests`, and `KadoUITests/OverviewDayEditTests` filters. Keep the existing timeout; isolate each new UI test if needed.
- Inspect real Overview screenshots in both orders, check empty state, Dark and XXXL, verify VoiceOver sort control selection and both matrix layers aligned. A screen recording or screenshot is not claimed before this is run.
- Discuss the descending-only, persisted preference and French copy with the maintainer; these are low-risk, reversible decisions, not predetermined product requirements.
