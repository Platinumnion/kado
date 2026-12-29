import SwiftUI
import WidgetKit
import KadoCore

/// A separate system-small widget: all Today habits, no setup or
/// per-habit tappable controls. The original Today widgets keep their
/// configurations and kinds.
struct CompactTodayProgressWidget: Widget {
    let kind = "dev.scastiel.kado.widget.compactTodayProgress"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: SnapshotTimelineProvider()) { entry in
            CompactTodayProgressView(entry: entry)
                .environment(\.habitTheme, HabitThemeDefaults.renderedTheme())
                .environment(\.appAppearance, AppAppearanceDefaults.appearance())
                .containerBackground(for: .widget) { AppAppearanceDefaults.appearance().backgroundSecondary }
                .widgetURL(URL(string: "kado://today"))
        }
        .configurationDisplayName(Text("Today at a glance"))
        .description(Text("See progress and status icons for all of today's habits, without picking them."))
        .supportedFamilies([.systemSmall])
    }
}

#Preview("Five habits", as: .systemSmall) {
    CompactTodayProgressWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: PreviewSnapshots.populated)
}

#Preview("Overflow", as: .systemSmall) {
    CompactTodayProgressWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: PreviewSnapshots.compactOverflow)
}

#Preview("All done", as: .systemSmall) {
    CompactTodayProgressWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: PreviewSnapshots.allDone)
}

#Preview("Rest day", as: .systemSmall) {
    CompactTodayProgressWidget()
} timeline: {
    SnapshotEntry(date: .now, snapshot: .empty)
}
