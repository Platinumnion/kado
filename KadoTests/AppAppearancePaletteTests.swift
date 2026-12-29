import SwiftUI
import Testing
import UIKit
import WidgetKit
import KadoCore

struct AppAppearancePaletteTests {
    init() { ResolvedColor.warmUp() }

    @Test("Kadō chrome retains precisely the legacy palette")
    func originalTokens() {
        let original = AppAppearance.kado
        #expect(original.background == .kadoBackground)
        #expect(original.backgroundSecondary == .kadoBackgroundSecondary)
        #expect(original.foreground == .kadoForeground)
        #expect(original.foregroundSecondary == .kadoForegroundSecondary)
        #expect(original.foregroundTertiary == .kadoForegroundTertiary)
        #expect(original.accent == .kadoAccent)
        #expect(original.accentTint == .kadoAccentTint)
        #expect(original.hairline == .kadoHairline)
        #expect(original.divider == .kadoDivider)
    }

    @Test("System chrome uses white or black page, and the opposite selected glyph", arguments: [UIUserInterfaceStyle.light, .dark])
    func neutralPage(style: UIUserInterfaceStyle) {
        let appearance = AppAppearance.system
        let page = channels(appearance.background, style)
        let foreground = channels(appearance.foreground, style)
        #expect(page == (style == .light ? [255, 255, 255, 255] : [0, 0, 0, 255]))
        #expect(foreground == (style == .light ? [0, 0, 0, 255] : [255, 255, 255, 255]))
        #expect(channels(appearance.accent, style) == foreground)
        #expect(channels(appearance.onSelectedAccent, style) == page)
    }

    @Test("Home widget rendering mode only changes full-colour chrome", arguments: HabitTheme.allCases)
    func widgetModes(theme: HabitTheme) {
        for mode in [WidgetRenderingMode.fullColor, .accented, .vibrant] {
            let original = WidgetPalette(renderingMode: mode, theme: theme)
            let system = WidgetPalette(renderingMode: mode, theme: theme, appearance: .system)
            for style in [UIUserInterfaceStyle.light, .dark] {
                if mode == .fullColor {
                    #expect(channels(system.foreground, style) == channels(AppAppearance.system.foreground, style))
                    #expect(channels(system.restingFill, style) == channels(AppAppearance.system.hairline, style))
                } else {
                    #expect(channels(original.foreground, style) == channels(system.foreground, style))
                    #expect(channels(original.foregroundSecondary, style) == channels(system.foregroundSecondary, style))
                    #expect(channels(original.restingFill, style) == channels(system.restingFill, style))
                    #expect(channels(original.notDueFill, style) == channels(system.notDueFill, style))
                    #expect(channels(original.notDueRing, style) == channels(system.notDueRing, style))
                }
                for color in HabitColor.allCases {
                    for status in [WidgetStatus.complete, .partial] {
                        #expect(channels(original.habitFill(color, status: status, progress: 0.5), style) == channels(system.habitFill(color, status: status, progress: 0.5), style))
                        #expect(channels(original.glyphColor(color, status: status), style) == channels(system.glyphColor(color, status: status), style))
                    }
                    #expect(channels(original.matrixTint(color, amount: 0.6), style) == channels(system.matrixTint(color, amount: 0.6), style))
                }
            }
        }
    }

    private func channels(_ color: Color, _ style: UIUserInterfaceStyle) -> [Int] {
        let resolved = ResolvedColor.resolved(color, style)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        resolved.getRed(&r, green: &g, blue: &b, alpha: &a)
        return [r, g, b, a].map { Int(($0 * 255).rounded()) }
    }
}
