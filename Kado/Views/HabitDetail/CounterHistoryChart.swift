import Charts
import SwiftUI
import KadoCore

/// Raw daily amounts for the month shown in the detail calendar.
/// Keeping the month shared avoids introducing a second navigation
/// control, and keeps past-day edits visible immediately.
struct CounterHistoryChart: View {
    let series: CounterHistorySeries
    let month: Date
    let habitColor: HabitColor

    @Environment(\.calendar) private var calendar
    @Environment(\.habitTheme) private var habitTheme
    @Environment(\.appAppearance) private var appAppearance
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .body) private var chartHeight: CGFloat = 170

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Daily amounts")
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier(AccessibilityID.HabitDetail.counterHistoryTitle)

            VStack(alignment: .leading, spacing: 12) {
                Text(monthTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(appAppearance.foregroundSecondary)

                if series.points.isEmpty {
                    Text("No recorded amounts this month.")
                        .font(.subheadline)
                        .foregroundStyle(appAppearance.foregroundSecondary)
                        .accessibilityIdentifier(AccessibilityID.HabitDetail.counterHistoryEmpty)
                } else {
                    chart
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text("Month total")
                        .font(.caption)
                        .foregroundStyle(appAppearance.foregroundSecondary)
                    Text(series.total, format: .number)
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .accessibilityIdentifier(AccessibilityID.HabitDetail.counterHistoryTotal)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(
                RoundedRectangle(cornerRadius: KadoRadius.card)
                    .fill(appAppearance.backgroundSecondary)
            )
        }
    }

    private var chart: some View {
        Chart(series.points) { point in
            // A band for every day (including unrecorded days) keeps
            // bar widths stable even when only one day has a record.
            // DST days occupy the same space. The full recorded date
            // is still exposed to VoiceOver.
            BarMark(
                x: .value(String(localized: "Day"), String(point.dayOfMonth)),
                y: .value(String(localized: "Value"), point.value),
                width: .ratio(0.65)
            )
            .foregroundStyle(habitColor.color(in: habitTheme))
            .accessibilityLabel(Text(point.date, style: .date))
            .accessibilityValue(Text(point.value, format: .number))
        }
        .chartXScale(domain: (1...series.dayCount).map { String($0) })
        .chartXAxis {
            AxisMarks(values: tickDays) {
                AxisTick()
                AxisValueLabel()
            }
        }
        .chartYAxis {
            AxisMarks(position: .leading, values: .automatic(desiredCount: 4))
        }
        .frame(height: chartHeight)
    }

    private var tickDays: [String] {
        let days = dynamicTypeSize.isAccessibilitySize ? [1, 15] : [1, 8, 15, 22, 29]
        return days.filter { $0 <= series.dayCount }.map { String($0) }
    }

    private var monthTitle: String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = calendar.locale ?? .current
        formatter.timeZone = calendar.timeZone
        formatter.setLocalizedDateFormatFromTemplate("MMMM yyyy")
        return formatter.string(from: month)
    }
}

private struct CounterHistoryChartPreview: View {
    let populated: Bool

    private let calendar = Calendar(identifier: .gregorian)
    private let habitID = UUID()

    var body: some View {
        let month = calendar.date(from: DateComponents(year: 2026, month: 12, day: 1))!
        let samples: [(Int, Double)] = [(1, 4), (3, 8), (4, 12), (9, 6), (17, 15), (24, 3), (30, 8)]
        let completions: [Completion] = populated ? samples.compactMap { day, value in
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: month) else { return nil }
            return Completion(habitID: habitID, date: date, value: value)
        } : []
        let series = CounterHistorySeries(
            habitID: habitID, completions: completions, month: month,
            today: calendar.date(byAdding: .day, value: 30, to: month)!, calendar: calendar
        )
        CounterHistoryChart(series: series, month: month, habitColor: .blue)
            .environment(\.calendar, calendar)
            .padding()
            .background(Color.kadoBackground)
    }
}

#Preview("Daily amounts") {
    CounterHistoryChartPreview(populated: true)
}

#Preview("Empty month") {
    CounterHistoryChartPreview(populated: false)
}

#Preview("Dark") {
    CounterHistoryChartPreview(populated: true)
        .preferredColorScheme(.dark)
}

#Preview("Accessibility") {
    ScrollView {
        CounterHistoryChartPreview(populated: true)
    }
    .environment(\.dynamicTypeSize, .accessibility5)
}
