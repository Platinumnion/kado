import SwiftUI

/// The host supplies the font and tint. Emoji keep their native colours
/// and scale to fit the same badge or widget space as a symbol.
public struct HabitIconView: View {
    private let icon: String

    public init(_ icon: String) {
        self.icon = icon
    }

    public var body: some View {
        if HabitIcon.usesText(icon) {
            Text(verbatim: icon)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        } else {
            Image(systemName: icon)
        }
    }
}

#Preview {
    HStack {
        HabitIconView("book.fill")
        HabitIconView("👩🏽‍💻")
        HabitIconView("🇫🇷")
    }
    .font(.title2)
}
