import SwiftUI
import UIKit

public extension EnvironmentValues {
    /// Injected at the app's root and into the home widgets. All chrome
    /// readers are invalidated immediately when the preference changes.
    @Entry var appAppearance: AppAppearance = AppAppearanceDefaults.defaultValue
}

/// Semantic chrome tokens. The original paper / ink / sage palette is
/// intentionally untouched, including the habit colours derived from it.
/// System mode uses adaptive UIKit colours, so it follows the device's
/// light/dark and accessibility contrast settings without a separate toggle.
public extension AppAppearance {
    var background: Color { self == .system ? Color(uiColor: .systemBackground) : .kadoBackground }
    var backgroundSecondary: Color { self == .system ? Color(uiColor: .secondarySystemBackground) : .kadoBackgroundSecondary }
    var foreground: Color { self == .system ? Color(uiColor: .label) : .kadoForeground }
    var foregroundSecondary: Color { self == .system ? Color(uiColor: .secondaryLabel) : .kadoForegroundSecondary }
    var foregroundTertiary: Color { self == .system ? Color(uiColor: .secondaryLabel) : .kadoForegroundTertiary }
    var hairline: Color { self == .system ? Color(uiColor: .systemGray5) : .kadoHairline }
    var divider: Color { self == .system ? Color(uiColor: .systemGray4) : .kadoDivider }
    var accent: Color { self == .system ? Color(uiColor: .label) : .kadoAccent }
    /// Direct SwiftUI accentColor reads predate the root tint. Keep their
    /// original behavior under Kadō, and use the explicit neutral system ink otherwise.
    var controlAccent: Color { self == .system ? accent : .accentColor }
    var accentTint: Color { self == .system ? Color(uiColor: .tertiarySystemFill) : .kadoAccentTint }

    /// Selected pills that used white on sage in the original appearance.
    /// A white accent in System dark mode needs black text instead.
    var onSelectedAccent: Color { self == .system ? background : .white }
}
