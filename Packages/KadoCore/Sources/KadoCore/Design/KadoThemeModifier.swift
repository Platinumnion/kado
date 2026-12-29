import SwiftUI

/// Root-level theme wiring. Apply the selected chrome tint and background,
/// and hide SwiftUI's scroll background so forms inherit the same surface.
public struct KadoThemeModifier: ViewModifier {
    @Environment(\.appAppearance) private var appearance

    public init() {}

    public func body(content: Content) -> some View {
        content
            .tint(appearance.accent)
            .background(appearance.background.ignoresSafeArea())
            .scrollContentBackground(.hidden)
    }
}

public extension View {
    /// Apply Kadō's theme at the root of the app — typically on
    /// `ContentView`'s body.
    func kadoTheme() -> some View { modifier(KadoThemeModifier()) }
}
