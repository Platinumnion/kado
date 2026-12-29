# Research — Emoji habit icons

[Issue #170](https://github.com/scastiel/kado/issues/170) asks for one emoji wherever a habit symbol is shown.

- New and edit sheets share `NewHabitFormModel`. A separate draft per option can preserve both choices until Save.
- SwiftData V2 through V5, the CloudKit-backed store, JSON, CSV and widget snapshots carry the same string. SF Symbol names and emoji are disjoint. A second column would require migration and introduce two sources of truth.
- Keep existing symbol names verbatim, including older names outside the picker. A client predating this change can store a synced emoji but may show a blank symbol until updated.
- Today, Overview, the day popover, archived rows and five widget paths render symbol names directly. Detail has a name-only heading. The inline and daily progress accessories show aggregate progress.
