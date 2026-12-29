import SwiftUI
import WidgetKit

public extension View {
    @ViewBuilder
    func personalTeamWidgetAvailability() -> some View {
        if BuildFlavor.current.includesPersonalWidgets && SharedStore.personalWidgetGroupID == nil {
            Text("Widget signing unavailable")
                .font(.caption2)
                .widgetAccentable()
        } else {
            self
        }
    }
}
