# Research: optional habit descriptions (#165)

Issue #165 requests short free-form context/instructions for a habit,
visible on its detail screen and editable in the habit form; this is
not the existing completion-level note.

- The form already holds drafts and inserts/updates `HabitRecord`.
  Detail uses a `Habit` snapshot, resolved by UUID.
- Per-habit data needs to travel with the habit in local storage,
  opt-in CloudKit sync and both lossless backup formats. Settings or
  completion notes are unsuitable substitutes.
- V5 is the latest shipped persistence schema. A V6 optional String
  and lightweight migration preserve historical V1–V5 models and
  existing records/relationships. No CloudKit deployment is made here.
- JSON's optional key and CSV's optional trailing column permit older
  backups to be imported; the new exporter represents no description
  as an explicitly empty field, so merge restores a cleared description
  without an older backup erasing one it never knew about.
- Scope is intentionally limited to the form/detail. No changes to
  scoring, reminders, widgets, existing daily notes or paywalls.
