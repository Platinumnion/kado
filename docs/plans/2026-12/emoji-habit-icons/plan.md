# Plan — Emoji habit icons

Status — done

- [x] Validate a single extended grapheme and its emoji sequence, including skin tones, keycaps, flags and ZWJ sequences.
- [x] Keep both form drafts and save only the active choice. Exercise switching, editing, cancellation and relaunch.
- [x] Share rendering across the app and widget extension. Keep pause indicators and symbol colours.
- [x] Exercise SwiftData migration and reload, backups, widget snapshots and rendering. Run the regular unit and UI suites.
- [x] Check the native keyboard on iPhone and iPad and review captures in dark mode at XXXL. Check English and French labels and selection states.

## Notes during build

- The Home Screen app icon, supporter features and backup formats stay unchanged.
- See [the implementation notes](compound.md) for the mixed-skin-tone case and the keyboard layout fix.
- Live iCloud mirroring requires devices signed into the same iCloud account. The local tests cover the schema and persisted values. The French copy is flagged for native review.
