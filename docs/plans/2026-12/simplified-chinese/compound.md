# Simplified Chinese — candidate handoff

The isolated candidate adds a complete draft translation of both existing
String Catalogs. No runtime workflow, persistence, StoreKit logic, or existing
language strings are modified. A custom language selector is deliberately
omitted; the compiled language resources should expose iOS per-app selection.

Tests:
- `KadoTests/LocalizationCoverageTests`: catalog completeness and
  Simplified Chinese argument/variant/shared-key consistency.
- `KadoUITests/SimplifiedChineseTests/testMainScreensAndHabitFormUseSimplifiedChinese`:
  rendered Today, form, Overview and Settings smoke; requires iOS simulator.

Native Apple resource compilation, per-app Settings, extension language
propagation, accessibility and linguistic/visual quality remain unverified
on Linux. See the [plan](./plan.md). This is a draft branch for review, not
a shipped translation. Do not label it native-reviewed until that happens.
