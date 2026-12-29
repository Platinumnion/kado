# Elapsed reminder re-registration — #146

The macOS report describes multiple banners for one never-completed task,
sometimes around screen unlock, display changes, or other reminder times.
No reporter macOS version, build, notification IDs, timestamps, or
reproduction instructions beyond these observations are available.

In the iOS app, `KadoApp` reconciles on launch and active transitions.
`WidgetReloader` also triggers reconciliation when state changes.
`RemindersSync` dispatches detached tasks to the scheduler; there is no
macOS-specific display/unlock listener. The project targets iPhone/iPad and
has no separate Mac Catalyst or native macOS target configuration in the
checked project file. The reporter's actual Mac runtime (e.g. the iPad
app on Apple silicon) needs confirmation.

`DefaultNotificationScheduler.rescheduleAll` clears owned pending requests
and recreates the next seven calendar days of the outstanding habits.
Even though the requests have `repeats: false`, the scheduler adds today's
request again after its configured calendar date/time has already passed.
A daily habit with no completions is an exact deterministic case, and the
original tests anchor the clock at noon while expecting a 9 AM request.

The ID `kado.reminder.<habit UUID>.<yyyy-MM-dd>` is stable across
reconciliation. That prevents two simultaneous pending entries with the
same ID; it does not prevent subsequent delivery. Apple's
[`UNNotificationRequest` initializer documentation](https://developer.apple.com/documentation/usernotifications/unnotificationrequest/init(identifier:content:trigger:))
describes that a matching pending identifier replaces the pending request,
while reusing a matching delivered identifier can alert again. It does
not establish how the Mac notification daemon handles adding a calendar
trigger whose full date/time has elapsed. The source-level re-registration
is demonstrable; multiple delivered banners on macOS are not.

The original notification plan specifies the next seven due calendar days.
Neither plan nor README promises a catch-up banner after a reminder time
has passed. An initial app opening after today's reminder should register
the next eligible future occurrence; before the reminder it still registers
today. The existing clearing operation does not manage delivered
notifications. This candidate leaves it unchanged.

The old compound note recognizes that detached reconciliations can
interleave. That potential stale-snapshot race is separate; timing gating
does not claim to serialize writes or fix every potential duplication.
Issue #162 concerns suppressing due reminders based on completion, not
preventing elapsed date/time requests. Coordinate these overlapping changes
when integrating.
