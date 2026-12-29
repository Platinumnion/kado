import SwiftUI
import KadoCore

/// Grid of curated SF Symbols. The selected icon renders on a fill in
/// the habit's hue, its glyph in the page colour; others sit in a
/// neutral fill with the glyph in the hue's ink — the base itself is
/// under 3:1 on the hairline for half the palette.
struct HabitIconPicker: View {
    @Environment(\.appAppearance) private var appAppearance
    @Environment(\.habitTheme) private var habitTheme
    @Binding var selection: String
    var tint: HabitColor

    private let columns = Array(
        repeating: GridItem(.flexible(minimum: 36), spacing: 10),
        count: 5
    )

    var body: some View {
        LazyVGrid(columns: columns, spacing: 10) {
            ForEach(HabitIcon.curated, id: \.self) { icon in
                Button {
                    selection = icon
                } label: {
                    cell(for: icon)
                }
                .buttonStyle(.plain)
                // Let VoiceOver use the symbol's localized description.
                .accessibilityIdentifier(AccessibilityID.NewHabit.symbol(icon))
                .accessibilityAddTraits(selection == icon ? [.isSelected] : [])
            }
        }
    }

    private func cell(for icon: String) -> some View {
        Image(systemName: icon)
            .font(.title3)
            .minimumScaleFactor(0.6)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 44)
            .foregroundStyle(selection == icon ? tint.onFill(in: habitTheme) : tint.onTint(in: habitTheme))
            .background {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(selection == icon ? tint.color(in: habitTheme) : appAppearance.hairline)
            }
    }
}

#Preview("Picker") {
    @Previewable @State var icon: String = "book.fill"
    return Form {
        Section("Icon") {
            HabitIconPicker(selection: $icon, tint: .mint)
        }
    }
}

#Preview("Dark") {
    @Previewable @State var icon: String = "book.fill"
    return Form {
        Section("Icon") {
            HabitIconPicker(selection: $icon, tint: .yellow)
        }
    }
    .preferredColorScheme(.dark)
}
