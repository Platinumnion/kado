# Elapsed reminders — candidate handoff

The change is an app-source guard against re-registering an already elapsed
occurrence. It is not a claim that the reported macOS notifications were
reproduced or that an OS daemon defect has been resolved. Rebuilding the
pending set and reminder-completion policy remain separate concerns; #162
touches the same source and tests and should be merged deliberately.

Targeted tests:
- `KadoTests/DefaultNotificationSchedulerTests`
- `KadoTests/LogicalDaySurfacesTests/remindersIgnoreTheDayBoundary`
- `KadoTests/LogicalDaySurfacesTests/remindersKeepTheirHour`

See [research](./research.md) and [plan](./plan.md). Native Mac sleep/wake,
unlock, display-change and system delivery acceptance remain outstanding.

## Portable result (29 Dec 2026)

Swift 6.4.4/Linux harness executed the actual scheduler and domain sources
with a minimal UserNotifications type shim and the repository's fake
center (no simulation of Apple OS delivery). Original scheduler: 16/19
passed, all three new tests failed with 13 expectations; one elapsed
request was added four times across the initial and three reconciliations.
Patched scheduler: 19/19 passed. The added tests assert actual calendar
components, identifier submissions and future-only pending counts.
Swift compiler parse, deployment-check and diff-check passed.
