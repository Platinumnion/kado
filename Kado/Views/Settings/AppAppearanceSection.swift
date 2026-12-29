import SwiftUI
import KadoCore

/// A free chrome preference; does not recolour habits or unlock paid themes.
struct AppAppearanceSection: View {
    @AppStorage(AppAppearanceDefaults.key, store: AppAppearanceDefaults.sharedDefaults)
    private var selection: AppAppearance = AppAppearanceDefaults.defaultValue
    @Environment(\.appAppearance) private var appearance

    var body: some View {
        Section {
            ForEach(AppAppearance.allCases, id: \.self) { option in
                Button {
                    selection = option
                } label: {
                    HStack {
                        Text(option.title)
                            .foregroundStyle(appearance.foreground)
                        Spacer()
                        if option == selection {
                            Image(systemName: "checkmark")
                                .fontWeight(.semibold)
                                .foregroundStyle(appearance.accent)
                                .accessibilityHidden(true)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .accessibilityAddTraits(option == selection ? .isSelected : [])
                .accessibilityIdentifier(AccessibilityID.Settings.appAppearanceRow(option.rawValue))
            }
        } header: {
            Text("App appearance")
                .foregroundStyle(appearance.foregroundSecondary)
        } footer: {
            Text("System uses neutral backgrounds and text, following your device’s light or dark mode. Habit colours stay the same.")
                .foregroundStyle(appearance.foregroundSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .listRowBackground(appearance.backgroundSecondary)
    }
}

private extension AppAppearance {
    var title: LocalizedStringKey {
        switch self {
        case .kado: "Kadō"
        case .system: "System"
        }
    }
}
