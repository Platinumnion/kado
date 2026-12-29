import Foundation
import Testing
import KadoCore

struct AppAppearanceDefaultsTests {
    @Test("Chrome defaults to Kadō, including unknown future values")
    func fallback() {
        withDefaults { defaults in
            #expect(AppAppearanceDefaults.appearance(in: defaults) == .kado)
            defaults.set("future-appearance", forKey: AppAppearanceDefaults.key)
            #expect(AppAppearanceDefaults.appearance(in: defaults) == .kado)
        }
    }

    @Test("Chrome persists independently of the habit colour theme")
    func roundTrip() {
        withDefaults { defaults in
            let themeKey = "kado.habitTheme"
            defaults.set("classic", forKey: themeKey)
            AppAppearanceDefaults.setAppearance(.system, in: defaults)
            #expect(AppAppearanceDefaults.appearance(in: defaults) == .system)
            #expect(defaults.string(forKey: AppAppearanceDefaults.key) == "system")
            #expect(defaults.string(forKey: themeKey) == "classic")
            AppAppearanceDefaults.setAppearance(.kado, in: defaults)
            #expect(AppAppearanceDefaults.appearance(in: defaults) == .kado)
            #expect(defaults.string(forKey: themeKey) == "classic")
        }
    }

    private func withDefaults(_ test: (UserDefaults) -> Void) {
        let name = "AppAppearanceTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: name)!
        defer { defaults.removePersistentDomain(forName: name) }
        test(defaults)
    }
}
