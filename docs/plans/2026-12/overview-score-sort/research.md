# Research — Overview sorting (#150)

**Date:** 2026-12-29

- Overview already computes the current score for each active habit from its value snapshots and rounds it for the metrics chip. `OverviewMatrix.compute` returns rows in manual `sortOrder` and feeds both the labels and cells layers.
- Reusing that score avoids a second EMA pass and prevents discrepancies with the visible number. Stable ties preserve the manual order, avoiding gratuitous reshuffles when two scores display the same percentage.
- Do not persist a changed order on `HabitRecord`; Today, sync, widgets and backups should retain manual order. Persist only the local presentation preference.
- Score high-to-low follows the original request for success ranking. An ascending mode is left to product review, rather than adding another option now. No supporter gate is proposed.
- An automatic reorder while a day-edit popover is attached to a cell could move its anchor while values are entered. Retain the current row IDs for the open editor and refresh the ordering when it closes; scores and cells themselves stay live. Rows arriving via sync can still appear after the retained rows, and removed rows are never retained.
- Product decisions are a proposed private candidate until maintainer review. No upstream PR has been opened.
