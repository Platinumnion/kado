import SwiftData
import SwiftUI
import KadoCore

struct PersonalTeamSettingsSection: View {
    var body: some View {
        Section {
            Text("Personal Team QA")
                .font(.headline)
            if BuildFlavor.current.includesPersonalWidgets {
                if SharedStore.personalWidgetGroupID == nil {
                    Text("Widget signing unavailable. Only the in-app previews work.")
                } else {
                    Text("QA App Group is accessible to this app. Verify that placed widgets update after signing.")
                }
            } else {
                Text("Live widgets are not included in this standalone build.")
            }
            Text("iCloud sync and purchases are disabled. Keep test data separate and export it before changing the signing account.")
                .font(.footnote)
                .foregroundStyle(Color.kadoForegroundSecondary)
            NavigationLink("Widget previews (not live)") {
                PersonalTeamWidgetGallery()
            }
        }
    }
}

private struct PersonalTeamWidgetGallery: View {
    @Environment(\.modelContext) private var modelContext
    @State private var snapshot = WidgetSnapshot.empty

    var body: some View {
        let entry = SelectedSnapshotEntry(date: .now, snapshot: snapshot, habitIDs: [])
        ScrollView([.vertical, .horizontal]) {
            VStack(spacing: 16) {
                tile(width: 170, height: 170) { TodayGridSmallView(entry: entry) }
                tile(width: 340, height: 170) { TodayProgressMediumView(entry: entry) }
                tile(width: 340, height: 340) { WeeklyGridLargeView(entry: entry) }
                tile(width: 100, height: 100) {
                    LockDayProgressView(entry: SnapshotEntry(date: .now, snapshot: snapshot))
                }
            }
            .padding()
        }
        .navigationTitle("Widget previews (not live)")
        .task {
            snapshot = WidgetSnapshotBuilder.build(
                from: modelContext, asOf: DayStartDefaults.boundary().startOfDay(for: .now),
                calendar: WeekStartDefaults.calendar()
            )
        }
    }

    private func tile<Content: View>(
        width: CGFloat, height: CGFloat, @ViewBuilder content: () -> Content
    ) -> some View {
        content()
            .padding(12)
            .frame(width: width, height: height)
            .background(Color.kadoBackgroundSecondary)
            .clipShape(RoundedRectangle(cornerRadius: 22))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
