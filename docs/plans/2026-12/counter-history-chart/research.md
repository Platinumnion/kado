# Research — Counter history chart

**Date**: 2026-12-29
**Status**: candidate
**Related**: [#166](https://github.com/scastiel/kado/issues/166), [Product vision](../../../PRODUCT.md), [Roadmap](../../../ROADMAP.md)

The detail calendar shows completion state, not the recorded numerical trend. The history list has individual values but no at-a-glance view. The request asks for counter habits; whether to chart individual daily values or a running total is open.

The detail already reads value snapshots from the single `HabitDetailLoader` query, a shape that avoids the value-only refresh regression (#80/#124). `DailyValue` sums positive records on the same calendar day before normalizing against a target. Use that same sum without target normalization, so over-target values remain visible.

A daily bar chart for the month already selected in the calendar is the smallest useful candidate: it supports previous history with no new navigation UI, keeps missing days unplotted instead of inventing a measured zero, and shows actual recorded counts. The monthly total is descriptive, not a goal, streak or cumulative series. Swift Charts is native and has a VoiceOver chart representation. There is no data-model, widget, dependency, scoring or target-evaluation change.

Alternative: cumulative line plus daily bars, or a separately selectable date range. Both add complexity before evidence that users need it. Keep those as product decisions for review, along with whether to support timers too.
