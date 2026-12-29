import Observation
import KadoCore

@MainActor
@Observable
final class PersonalTeamCloudStatus: CloudAccountStatusObserving {
    let status: CloudAccountStatus = .restricted
    let syncHealth: CloudSyncHealth = .unknown
    func refresh() async {}
}

@MainActor
@Observable
final class PersonalTeamSupporterStore: SupporterPackStoring {
    let isSupporter = false
    let offerState: SupporterOfferState = .failed
    func refreshEntitlement() async {}
    func loadOffer() async {}
    func purchase() async -> SupporterPurchaseOutcome { .failed }
    func restore() async -> SupporterRestoreOutcome { .failed }
}

@MainActor
@Observable
final class PersonalTeamTipJar: TipJarStoring {
    let state: TipJarState = .failed
    func load() async {}
    func purchase(_ tier: TipProduct) async -> TipPurchaseOutcome { .failed }
}
