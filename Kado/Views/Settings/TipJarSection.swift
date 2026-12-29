import SwiftUI
import KadoCore

/// Settings' "Support Kadō" section: the Supporter pack row, then the
/// row that pushes ``TipJarView``. Kept apart from the Feedback section
/// so supporting Kadō carries its own visual weight.
struct TipJarSection: View {
    @Environment(\.appAppearance) private var appAppearance
    var body: some View {
        Section {
            SupporterPackRow()
            NavigationLink {
                TipJarView()
            } label: {
                Label("Leave a tip", systemImage: "heart")
                    // Match the accent tint the Link rows get; a plain
                    // NavigationLink label would render primary/black.
                    .foregroundStyle(appAppearance.accent)
            }
            .listRowBackground(appAppearance.backgroundSecondary)
        } header: {
            Text("Support Kadō")
                .foregroundStyle(appAppearance.foregroundSecondary)
        } footer: {
            Text("The Supporter pack is a one-time purchase for cosmetic extras. Tips unlock nothing. Everything else in Kadō stays free.")
                .foregroundStyle(appAppearance.foregroundSecondary)
        }
    }
}

#Preview {
    NavigationStack {
        Form {
            TipJarSection()
        }
        .environment(\.tipJarStore, MockTipJarStore())
    }
}

#Preview("Dark") {
    NavigationStack {
        Form {
            TipJarSection()
        }
        .environment(\.tipJarStore, MockTipJarStore())
    }
    .preferredColorScheme(.dark)
}
