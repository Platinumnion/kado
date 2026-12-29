import Foundation

/// App chrome only, independent of the habit colour theme and light/dark mode.
nonisolated public enum AppAppearance: String, CaseIterable, Sendable, Hashable {
    case kado
    case system
}

/// A free, per-device preference shared with the home widget extension.
/// No habit data, backup format, or CloudKit schema is affected.
nonisolated public enum AppAppearanceDefaults {
    public static let key = "kado.appAppearance"
    public static let defaultValue: AppAppearance = .kado
    nonisolated(unsafe) public static let sharedDefaults: UserDefaults = {
        UserDefaults(suiteName: SharedStore.appGroupID) ?? .standard
    }()

    public static func appearance(in defaults: UserDefaults = sharedDefaults) -> AppAppearance {
        defaults.string(forKey: key).flatMap(AppAppearance.init(rawValue:)) ?? defaultValue
    }

    public static func setAppearance(_ appearance: AppAppearance, in defaults: UserDefaults = sharedDefaults) {
        defaults.set(appearance.rawValue, forKey: key)
    }
}
