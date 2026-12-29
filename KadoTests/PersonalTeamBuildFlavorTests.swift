import Foundation
import Testing
import KadoCore

@Suite("Personal Team QA isolation")
struct PersonalTeamBuildFlavorTests {
    @Test("The flavors distinguish normal builds, standalone QA and widget QA")
    func flavors() {
        #expect(!BuildFlavor.production.isPersonalTeam)
        #expect(BuildFlavor.personalLocal.isPersonalTeam)
        #expect(BuildFlavor.personalWidgets.includesPersonalWidgets)
        #expect(!BuildFlavor.personalLocal.includesPersonalWidgets)
    }

    @Test("Personal Team paths are isolated and never unlock purchases")
    func personalTeamStorageAndGates() {
        guard BuildFlavor.current.isPersonalTeam else { return }
        #expect(SharedStore.productionStoreURL()?.lastPathComponent == "KadoPersonalTeam.sqlite")
        #expect(SharedStore.devStoreURL().lastPathComponent == "KadoPersonalTeamDev.sqlite")
        #expect(SharedStore.productionStoreURL()?.deletingLastPathComponent() == URL.applicationSupportDirectory)
        #expect(!SupporterDefaults.isSupporter())
        if BuildFlavor.current == .personalLocal {
            #expect(SharedStore.personalWidgetGroupID == nil)
            #expect(SharedStore.appGroupContainerURL() == nil)
        }
    }

    @Test("Only the QA group's exact or scoped remapped identity is considered")
    func groupWhitelist() {
        let base = BuildFlavor.personalWidgetsGroupID
        let actual = base + ".ABCDE12345"
        let candidates = BuildFlavor.personalWidgetGroupCandidates(
            reported: ["group.dev.scastiel.kado", "group.other", actual, base + ".BAD", base + ".ABCDE12345.more"],
            bundleID: nil
        )
        #expect(candidates == [base, actual])
    }

    @Test("A documented team suffix is recognized on both parent and child app IDs")
    func groupSuffix() {
        let app = BuildFlavor.personalWidgetsBundleID
        let base = BuildFlavor.personalWidgetsGroupID
        let suffix = "ABCDE12345"
        for id in ["\(app).\(suffix)", "\(app).\(suffix).KadoWidgets", "\(app).KadoWidgets.\(suffix)"] {
            #expect(BuildFlavor.personalWidgetGroupCandidates(reported: [], bundleID: id) == [base, base + "." + suffix])
        }
        #expect(BuildFlavor.personalWidgetGroupCandidates(reported: [], bundleID: "dev.scastiel.kado.\(suffix)") == [base])
    }
}
