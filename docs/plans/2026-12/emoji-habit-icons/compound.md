# Compound — Emoji habit icons

## Decisions

- Keep the existing `icon` string. The form has independent drafts for the symbol and the emoji. Only the active choice is saved, so cancelling an edit cannot mutate the record.
- On reopening an emoji habit, switching to Symbols requires a deliberate pick. The fallback `circle` isn't in the curated grid, so saving it silently would replace the user's emoji with an invisible selection.
- Separate validating new input from displaying stored data. SF Symbol names are ASCII. An older OS can still preserve a newer emoji while editing an unrelated field, even when its font can't draw that sequence.
- Render through `HabitIconView` in the app and widget views. Each surface keeps its own sizing, foreground style and pause behaviour.

## Surprises

- A single Swift `Character` may include an arbitrary chain of emoji joined with ZWJ. Check sequence structure, then ask Core Text whether a joined sequence draws as one picture.
- A mixed-skin-tone handshake uses two layered glyphs on iOS 26.5. Only one advances the pen. Counting glyphs rejected 396 valid sequences in a check against [Unicode 17](https://www.unicode.org/Public/17.0.0/emoji/emoji-test.txt) on macOS 26. Checking advances accepted all 3,944 fully qualified entries, including 1,614 joined sequences.
- On an iPhone 16 the emoji keyboard covered an error below the input. Putting the message beside the field keeps it visible. VoiceOver also receives an announcement when the error appears.

## For the next person

- No SwiftData, CloudKit, backup or widget snapshot schema changed. The migration test opens a V4 store, updates one icon in V5, then checks the other symbol and completion history after reopening.
- A pre-feature app version may display a blank image for a synced emoji because it treats every icon as an SF Symbol. Test cross-version display separately from data preservation.
- Use the actual emoji keyboard as well as paste. The keyboard height differs, and a pasted sequence can include several modifiers. Test both a regional flag and a joined flag.
- Compare two rendered icons in the same widget view. An accessibility label alone can't catch a blank image in a combined accessibility element.
