# Elapsed reminders — test plan

1. Keep eligibility, notification content, stable identifier, trigger type,
   seven-calendar-day horizon and clearing unchanged.
2. Before adding a request, compare its actual wall-clock date derived from
   the same components and supplied calendar/time zone with the current
   clock. Exclude dates at or before now; preserve later same-day requests
   and subsequent eligible days. Don't fabricate a new catch-up delivery.
3. Regressions:
   - Initial late open with no completions: skip elapsed 9 AM today;
     keep six remaining daily requests in the seven-calendar-day horizon.
   - Before 9 AM, add today's request; simulate delivery by removing its
     pending ID; reconcile at 9 AM, noon and noon again; never add the
     elapsed ID a second time. A different 9 PM reminder still remains
     today and future dates remain.
   - Compare 08:59:59 versus 09:00 on Paris's spring transition date
     using that calendar and time zone; do not compare UTC hour numbers.
4. Actual Mac acceptance (not covered by the fake center):
   - Verify reported app variant (Apple silicon iPad app vs Catalyst vs
     native), macOS/app version, notifications enabled. Use separate
     disposable local habits and note IDs/timestamps; avoid CloudKit
     writes to real user data.
   - Baseline: set A never completed for T+2 min, B for T+5 min.
     Awake delivery: observe A once, dismiss or leave it in center;
     make app inactive/active, lock/unlock, sleep/wake, connect/disconnect
     display, and observe B. Record chronological banners, notification
     request identifiers when visible in debugger/log, pending versus
     delivered request sets, and whether A is added again.
   - Repeat with candidate; require no re-registration of A with a past
     trigger, and independent on-time delivery of B. Test both initial
     late launch and a first reminder due while the Mac sleeps. A delayed
     notification already in the OS is distinct from app re-registration;
     compare behavior before/after rather than assuming delivery policy.
   - Repeat across midnight and on iPhone/iPad; verify wall-clock time
     remains independent of custom logical day start. Test DST repeated
     and missing wall-clock hours natively because a fake calendar trigger
     cannot emulate the Apple notification daemon.
   - If OS produces duplicate delivered banners despite no repeated add,
     collect native logs and investigate platform delivery separately.
