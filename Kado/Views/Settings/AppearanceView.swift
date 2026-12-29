import SwiftUI
import KadoCore

/// Settings → Appearance: how Kadō looks, as opposed to how it
/// behaves: the app chrome, habit colour theme, counter calendar, and Home Screen icon.
struct AppearanceView: View {
    @Environment(\.appAppearance) private var appAppearance
    @AppStorage(CounterCalendarDefaults.key)
    private var requiresCounterTarget = CounterCalendarDefaults.defaultValue

    /// Set by a tap on a locked habit theme or app icon. The destination is attached
    /// to the `Form` rather than inside the section, because a
    /// `navigationDestination` inside a lazy container like `Form` is
    /// ignored.
    @State private var showsSupporterPack = false
    @Environment(\.appearanceAnnouncement) private var appearanceAnnouncement

    var body: some View {
        Form {
            AppAppearanceSection()
            HabitThemeSection(showsSupporterPack: $showsSupporterPack)
            counterCalendarSection
            AppIconSection(showsSupporterPack: $showsSupporterPack)
        }
        .scrollContentBackground(.hidden)
        .background(appAppearance.background.ignoresSafeArea())
        .navigationTitle("Appearance")
        .navigationDestination(isPresented: $showsSupporterPack) {
            SupporterPackView()
        }
        // Whichever way the user got here — Today's card or Settings —
        // they have found the screen, so Today stops announcing it.
        .onAppear { appearanceAnnouncement.retire() }
    }

    private var counterCalendarSection: some View {
        Section {
            Toggle("Require counter target", isOn: $requiresCounterTarget)
                .accessibilityIdentifier(AccessibilityID.Settings.counterCalendarTargetToggle)
        } header: {
            Text("Counter calendar")
                .foregroundStyle(appAppearance.foregroundSecondary)
        } footer: {
            Text("Use the full habit colour only when the current daily counter target is reached. Earlier days use the current target too. Scores and streaks are unchanged.")
                .foregroundStyle(appAppearance.foregroundSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .listRowBackground(appAppearance.backgroundSecondary)
    }
}

#Preview("Locked") {
    NavigationStack {
        AppearanceView()
    }
}

#Preview("Supporter") {
    NavigationStack {
        AppearanceView()
    }
    .environment(\.supporterPack, MockSupporterPackStore(isSupporter: true))
}

#Preview("Dark") {
    NavigationStack {
        AppearanceView()
    }
    .environment(\.supporterPack, MockSupporterPackStore(isSupporter: true))
    .preferredColorScheme(.dark)
}
