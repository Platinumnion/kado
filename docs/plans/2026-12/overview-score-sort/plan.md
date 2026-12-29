# Plan — Overview sorting

**Date:** 2026-12-29
**Research:** [research.md](./research.md)

1. Test the pure row ordering: descending displayed score, stable manual ties, zero/missing scores, unchanged cells, and a live popover's retained order after membership changes.
2. Sort the computed Overview rows only, feeding identical rows to both layers. Add a trailing toolbar menu with Manual order (default) and Highest score. Persist the choice locally. Hold only IDs, never SwiftData objects, during day editing.
3. Add EN/FR catalog entries, mark FR drafts for review, accessibility IDs and UI coverage for toggling, persistence, Today isolation and day-edit behavior. Reset the presentation preference only on a test's explicit reset launch.
4. Check diff, compilation/parse and tests available in the environment. Native iPhone/iPad visual, VoiceOver and Dynamic Type checks remain a gate before opening the PR.
