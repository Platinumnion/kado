import SwiftUI
import WidgetKit

/// The small, read-only view of the entire day. Unlike the interactive
/// Today widget, tapping anywhere opens Today; there are no habit
/// buttons and no habit selection.
public struct CompactTodayProgressView: View {
    private let model: CompactTodayProgress

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.habitTheme) private var habitTheme
    @Environment(\.appAppearance) private var appAppearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    public init(entry: SnapshotEntry) {
        model = CompactTodayProgress(snapshot: entry.snapshot)
    }

    private var palette: WidgetPalette {
        WidgetPalette(renderingMode: renderingMode, theme: habitTheme, appearance: appAppearance)
    }

    public var body: some View {
        Group {
            if model.progress.total == 0 {
                VStack(spacing: 6) {
                    Image(systemName: "calendar")
                        .font(.title2)
                        .accessibilityHidden(true)
                    Text("No habits due today")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                }
                .foregroundStyle(palette.foreground)
                .widgetAccentable()
            } else if dynamicTypeSize.isAccessibilitySize {
                countOnly
            } else {
                ViewThatFits {
                    VStack(alignment: .leading, spacing: 5) {
                        header
                        iconGrid
                    }
                    // Measure the full content before choosing the
                    // grid. A compact device must not clip the final
                    // row or the overflow indicator.
                    .fixedSize(horizontal: true, vertical: true)
                    countOnly
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("Today")
                .font(.headline)
                .accessibilityHidden(true)
            Text("\(model.progress.completed) / \(model.progress.total) done")
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .accessibilityLabel(summary)
        }
        .foregroundStyle(palette.foreground)
        .widgetAccentable()
    }

    private var countOnly: some View {
        VStack(spacing: 6) {
            Text("Today")
                .font(.headline)
            Text("\(model.progress.completed) / \(model.progress.total) done")
                .font(.title2.monospacedDigit().weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(palette.foreground)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(summary)
    }

    private var summary: String {
        String(
            localized: "\(model.progress.completed) of \(model.progress.total) habits done today",
            comment: "VoiceOver summary of the compact Today widget. Arg 1 completed, arg 2 total."
        )
    }

    /// Four-column rows with intrinsic sizing (unlike a lazy grid)
    /// so ViewThatFits can measure their actual Dynamic Type size.
    private var iconGrid: some View {
        let slotCount = model.rows.count + (model.overflowCount > 0 ? 1 : 0)
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(Array(stride(from: 0, to: slotCount, by: CompactTodayProgress.columns)), id: \.self) { start in
                HStack(spacing: 4) {
                    ForEach(start..<min(start + CompactTodayProgress.columns, slotCount), id: \.self) { index in
                        if index < model.rows.count {
                            habitGlyph(model.rows[index])
                        } else {
                            overflowGlyph
                        }
                    }
                }
            }
        }
    }

    private func habitGlyph(_ row: WidgetTodayRow) -> some View {
        let status = CompactTodayProgress.Status(row: row)
        return VStack(spacing: 2) {
            HabitIconView(row.habit.icon)
                .font(.caption)
                .foregroundStyle(palette.glyphColor(row.habit.color, status: .none))
            Image(systemName: status.symbolName)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(palette.foreground)
        }
        .frame(minWidth: 24)
        .widgetAccentable()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(row.habit.name)
        .accessibilityValue(status.accessibilityValue)
    }

    private var overflowGlyph: some View {
        Text("+\(model.overflowCount)")
            .font(.caption.monospacedDigit().weight(.semibold))
            .foregroundStyle(palette.foreground)
            .frame(minWidth: 24)
            .widgetAccentable()
            .accessibilityLabel(
                String(localized: "\(model.overflowCount) more habits", comment: "Additional habits not shown on the compact Today widget.")
            )
    }
}

private extension CompactTodayProgress.Status {
    var symbolName: String {
        switch self {
        case .done: "checkmark.circle.fill"
        case .partial: "circle.lefthalf.filled"
        case .open: "circle"
        }
    }

    var accessibilityValue: String {
        switch self {
        case .done: String(localized: "done")
        case .partial: String(localized: "In progress")
        case .open: String(localized: "not done")
        }
    }
}
