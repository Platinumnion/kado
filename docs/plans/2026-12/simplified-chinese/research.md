# Simplified Chinese — research

Issue #164 asks for Simplified Chinese interface translation and the standard
iOS per-app language selection. It does not require Traditional Chinese or a
custom app language switch.

The app and widget use independent SwiftUI String Catalogs, compiled through
the synchronized Xcode target folders. The base has 340 nonempty app keys
plus 37 widget keys; 35 are shared. English and French remain unchanged,
including extraction flags, comments and plural variants. Simplified Chinese
uses the language tag `zh-Hans` (not a country-specific `zh-CN`).
Chinese cardinal plurals use the `other` form, preserving the existing plural
wrapper and numeric argument.

Draft terms for review: habit → 习惯; score → 评分; streak → 连续天数;
archive → 归档; note → 备注; widget → 小组件; Supporter pack → 支持者礼包.
Use a concise, friendly second person (你) where appropriate; retain Kadō,
iCloud, CSV/JSON and App Store branding. Do not translate user-entered habit
names or developer metadata.

The existing project permits translated strings to be drafted collaboratively,
but a native speaker is the final arbiter. These drafts are specifically
marked `needs_review`; no linguistic approval or native review is implied.
