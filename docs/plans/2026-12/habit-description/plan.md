# Plan: optional habit descriptions (#165)

1. Add tests for V5 → V6 migration and model defaults, preservation of
   IDs, existing completion notes and pauses, form create/edit/clear,
   JSON and CSV round trips, old input and explicit clears.
2. Add optional text to V6, move current aliases and all production/test
   current-schema references; add a value snapshot field.
3. Persist an independent description draft on Save; blank or
   whitespace-only text clears it. Cancellation leaves the record intact.
   A multiline field displays in the existing form; detail hides the
   description when absent and otherwise displays literal, wrapping text.
   No hard length limit or silent truncation.
4. Update English and provisional French catalog, accessibility IDs and
   preview examples; add focused UI tests for create/edit/cancel/clear.
5. Run checks available in the environment. Native iPhone/iPad migration,
   widget extension build, accessibility and two-device iCloud validation
   remain required before release. Maintainer deploys V6 to CloudKit
   Production before shipping. No issue comment or upstream PR opened.
