import CoreText
import Foundation

/// A habit's existing icon string stores either an SF Symbol name or one emoji.
public enum HabitIcon {
    /// Fallback symbol for habits that haven't picked an icon (e.g. V1
    /// habits migrated to V2 without user interaction).
    public static let `default`: String = "circle"

    /// SF Symbol names are ASCII. Keep rendering a synced emoji as text even
    /// on a system whose Unicode data or fonts predate that particular glyph.
    public static func usesText(_ icon: String) -> Bool {
        icon.utf8.contains { $0 >= 0x80 }
    }

    /// Check one extended grapheme cluster, then its emoji sequence syntax
    /// (Unicode TR51). The system supplies the emoji properties so new
    /// emoji don't require a bundled list or a change to stored icons.
    public static func isEmoji(_ value: String) -> Bool {
        let scalars = value.unicodeScalars
        guard let first = scalars.first, first.properties.isEmoji, value.count == 1 else {
            return false
        }

        // Digits, # and * have the Emoji property only as keycap bases.
        if first.isASCII {
            let suffix = scalars.dropFirst()
            return suffix.elementsEqual(["\u{20E3}"])
                || suffix.elementsEqual(["\u{FE0F}", "\u{20E3}"])
        }

        let regionalIndicators: ClosedRange<UInt32> = 0x1F1E6...0x1F1FF
        if regionalIndicators.contains(first.value) {
            guard scalars.count == 2, scalars.allSatisfy({ regionalIndicators.contains($0.value) }) else {
                return false
            }
            let letters = scalars.map { UInt8($0.value - regionalIndicators.lowerBound) + UInt8(ascii: "A") }
            let code = String(decoding: letters, as: UTF8.self)
            // Emoji also cover a few exceptional CLDR codes outside ISO 3166-1.
            return ["AC", "CP", "CQ", "DG", "EA", "EU", "IC", "TA", "UN", "XK"].contains(code)
                || Locale.Region.isoRegions.contains(Locale.Region(code))
        }

        // The three subdivision flags in Unicode's emoji-sequences.txt.
        if first == "🏴", scalars.last == "\u{E007F}" {
            let tags = scalars.dropFirst().dropLast()
            guard tags.count == 5, tags.allSatisfy({ (0xE0061...0xE007A).contains($0.value) }) else {
                return false
            }
            let code = String(decoding: tags.map { UInt8($0.value - 0xE0000) }, as: UTF8.self)
            return ["gbeng", "gbsct", "gbwls"].contains(code)
        }

        // Keep empty parts to reject dangling or repeated zero-width joiners.
        let parts = scalars.split(separator: "\u{200D}", omittingEmptySubsequences: false)
        let valid = parts.allSatisfy { part in
            guard let base = part.first, base.properties.isEmoji,
                  !base.properties.isEmojiModifier else { return false }
            // Hair components are only meaningful inside a joined emoji.
            if parts.count == 1, (0x1F9B0...0x1F9B3).contains(base.value) { return false }

            var suffix = part.dropFirst()
            let emojiStyle = suffix.first == "\u{FE0F}"
            if emojiStyle { suffix = suffix.dropFirst() }
            guard let modifier = suffix.first else {
                return emojiStyle || base.properties.isEmojiPresentation || parts.count > 1
            }
            return suffix.count == 1 && base.properties.isEmojiModifierBase && modifier.properties.isEmojiModifier
        }
        guard valid, parts.count > 1 else { return valid }
        // An arbitrary ZWJ sequence can be one Character but draw as
        // several pictures. Count advances instead of glyphs. Core Text
        // layers zero-advance glyphs for different skin tones (🫱🏻‍🫲🏿).
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: value))
        guard let runs = CTLineGetGlyphRuns(line) as? [CTRun] else { return false }
        var advances = 0
        for run in runs {
            var sizes = Array(repeating: CGSize.zero, count: CTRunGetGlyphCount(run))
            CTRunGetAdvances(run, CFRange(location: 0, length: 0), &sizes)
            advances += sizes.count { $0.width > 0 }
        }
        return advances == 1
    }

    public static let curated: [String] = [
        // Movement
        "figure.walk",
        "figure.run",
        "dumbbell.fill",
        "figure.yoga",
        "bicycle",
        "figure.pool.swim",

        // Mind + body
        "figure.mind.and.body",
        "leaf.fill",
        "moon.stars.fill",
        "bed.double.fill",

        // Nutrition + hydration
        "drop.fill",
        "cup.and.saucer.fill",
        "fork.knife",
        "carrot.fill",

        // Learning + creative
        "book.fill",
        "pencil",
        "music.note",
        "paintbrush.fill",
        "camera.fill",

        // Health + wellbeing
        "heart.fill",
        "pills.fill",

        // Daily rhythms
        "sun.max.fill",
        "flame.fill",
        "sparkles",
        "star.fill",
        "checkmark.circle.fill",
        "target",

        // Work + home
        "laptopcomputer",
        "phone.fill",
        "house.fill",
    ]
}
