import UIKit
import SwiftUI
import KadoCore

/// App-only UIKit bridge; WidgetKit does not use navigation bars.
enum UIKitChromeAppearance {
    @MainActor
    static func apply(_ appearance: AppAppearance, updateMounted: Bool = true) {
        // Keep the system's default nav bar material and Kadō's existing
        // typography. Only the title colour tracks the chrome choice.
        let nav = UINavigationBarAppearance()
        nav.configureWithDefaultBackground()
        nav.titleTextAttributes = [
            .foregroundColor: UIColor(appearance.foreground),
            .font: UIFont(name: "Fraunces-Medium", size: 17)
                ?? UIFont.systemFont(ofSize: 17, weight: .semibold)
        ]
        nav.largeTitleTextAttributes = [
            .foregroundColor: UIColor(appearance.foreground),
            .font: UIFont(name: "Fraunces-Regular", size: 34)
                ?? UIFont.systemFont(ofSize: 34, weight: .semibold)
        ]
        let proxy = UINavigationBar.appearance()
        proxy.standardAppearance = nav
        proxy.scrollEdgeAppearance = nav
        proxy.compactAppearance = nav

        let tab = UITabBarAppearance()
        tab.configureWithDefaultBackground()
        UITabBar.appearance().standardAppearance = tab
        UITabBar.appearance().scrollEdgeAppearance = tab

        // UIAppearance only applies to new views. Update the existing
        // navigation bars too, without remounting tabs or losing a sheet,
        // navigation path, or in-progress habit edit on an appearance pick.
        guard updateMounted else { return }
        for scene in UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }) {
            for window in scene.windows where window.windowLevel == .normal {
                updateMountedNavigationBars(in: window, appearance: nav)
            }
        }
    }

    @MainActor
    private static func updateMountedNavigationBars(in view: UIView, appearance: UINavigationBarAppearance) {
        if let bar = view as? UINavigationBar {
            bar.standardAppearance = appearance
            bar.scrollEdgeAppearance = appearance
            bar.compactAppearance = appearance
        }
        for child in view.subviews {
            updateMountedNavigationBars(in: child, appearance: appearance)
        }
    }
}
