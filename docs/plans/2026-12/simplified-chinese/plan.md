# Simplified Chinese — plan

- [x] Draft every nonempty app and widget catalog key as `zh-Hans`.
- [x] Preserve source/French metadata and align overlapping translations.
- [x] Register French and Simplified Chinese in Xcode known regions; rely on
  the catalog-generated localization resources and the native iOS per-app
  preference, with no custom settings state.
- [x] Extend catalog regression checks for completeness, plural category,
  positional printf arguments, and agreement between app and widget.
- [x] Prepare rendered-language UI smoke test through the existing
  `-AppleLanguages` override.
- [ ] Native build and run (supported iPhone/iPad sizes). Inspect both
  `Kado.app/zh-Hans.lproj` and the widget extension’s
  `zh-Hans.lproj`, including `Localizable.stringsdict` for plurals.
- [ ] With an English system language and Chinese added to preferred
  languages, install the app and select Simplified Chinese in the OS app
  language settings. Relaunch and verify the preference persists and
  English/French remain selectable.
- [ ] Review Today, Overview, habit detail/calendar, new/edit forms,
  notifications, settings, paywall, restore/import dialogs and all home/lock
  widgets on phone/tablet, including Dynamic Type, VoiceOver and numbers
  0/1/2/large. Check AppIntent titles/dialogs in Shortcuts. Siri phrase
  localization/training is a separate native check; this change adds no
  new phrases nor Store metadata.
- [ ] Native Simplified Chinese reviewer revises/approves drafts, then
  marks them translated. Do not claim release readiness before review.
