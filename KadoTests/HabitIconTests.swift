import Testing
@testable import Kado
import KadoCore

@Suite("HabitIcon catalog")
struct HabitIconTests {
    @Test("Curated list has no duplicate symbol names")
    func noDuplicates() {
        #expect(Set(HabitIcon.curated).count == HabitIcon.curated.count)
    }

    @Test("Curated list has at least 20 entries")
    func minimumSize() {
        #expect(HabitIcon.curated.count >= 20)
    }

    @Test("The default, curated and other saved symbol names stay symbols")
    func symbolNames() {
        for name in HabitIcon.curated + [HabitIcon.default, "tortoise.fill"] {
            #expect(!HabitIcon.isEmoji(name))
            #expect(!HabitIcon.usesText(name))
        }
    }

    @Test("One emoji can span several scalars", arguments: [
        "🌱", "❤️", "☀️", "👍🏽", "☝🏿", "✌️🏽", "🇨🇦", "🇪🇺", "🇺🇳", "🇽🇰",
        "#️⃣", "1️⃣", "*\u{20E3}",
        "🇦🇨", "🇨🇶", "©️", "👨‍👩‍👧‍👦", "👩🏽‍💻", "🧑‍🦰", "🫱🏻‍🫲🏿", "👩🏽‍❤️‍💋‍👨🏻", "👨🏻‍🤝‍👨🏾",
        "🏳️‍🌈", "❤️‍🔥", "🏃‍♀️",
        "🏴\u{E0067}\u{E0062}\u{E0073}\u{E0063}\u{E0074}\u{E007F}" // Scotland
    ])
    func acceptsSingleEmoji(_ icon: String) {
        #expect(HabitIcon.isEmoji(icon))
        #expect(HabitIcon.usesText(icon))
    }

    @Test("Reject text, multiple graphemes and incomplete emoji sequences", arguments: [
        "", " ", "a", "e\u{301}", "漢", "a\u{FE0F}", "©", "❤\u{FE0E}",
        "1", "#", "*", "2\u{FE0F}", "🌱🌱", "😄!", " 🇨🇦", "😄\n",
        "🏽", "🦰", "\u{1F1E8}", "\u{FE0F}", "\u{200D}", "\u{20E3}",
        "🇦🇦", "🌱\u{200D}🌱", "©\u{200D}©", "🏴\u{E0061}\u{E0062}\u{E0063}\u{E007F}",
        "😄\u{301}", "🌱🏿", "👍🏽🏿", "😄\u{200D}", "🏴\u{E0067}\u{E0062}"
    ])
    func rejectsNonEmoji(_ value: String) {
        #expect(!HabitIcon.isEmoji(value))
    }
}
