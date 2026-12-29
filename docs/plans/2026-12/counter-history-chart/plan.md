# Plan — Counter history chart

1. Test daily raw-value aggregation, unordered and multiple records, month endpoints, future days and daylight-saving transitions.
2. Build the read-only monthly data projection, using the injected calendar and logical today. Ignore nonpositive/note-only and nonfinite values. No new store or query.
3. Put a chart after the existing detail calendar, for counters only, in the same selected month, using a distinct empty state, native value/date accessibility and the habit palette.
4. Add localized copy with draft French review status, realistic previews and focused UI checks for log refresh and month navigation.
5. Verify deployment, localization, diff and source; build/test on real iPhone and iPad simulators before requesting upstream review. Check light/dark, XXXL, VoiceOver individual bars, and long month titles on compact and split views.
