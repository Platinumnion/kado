import Foundation

/// Production is the default in the repository. The Personal Team
/// staging script changes this one constant in a disposable build copy,
/// never at runtime and never by checking a bundle ID a signer can rewrite.
nonisolated public enum BuildFlavor: Equatable, Sendable {
    case production
    case personalLocal
    case personalWidgets

    public static let current: BuildFlavor = .production

    public var isPersonalTeam: Bool { self != .production }
    public var includesPersonalWidgets: Bool { self == .personalWidgets }

    public static let personalLocalBundleID = "io.github.platinumnion.kado.personalteam"
    public static let personalWidgetsBundleID = "io.github.platinumnion.kado.personalwidgets"
    public static let personalWidgetsGroupID = "group.io.github.platinumnion.kado.personalwidgets"

    /// Restrict any remapping metadata to this QA group's namespace.
    /// AltStore writes the provisioned group array to ALTAppGroups;
    /// SideStore normally suffixes the original group with its team ID.
    /// The caller still verifies actual container access; a guessed or
    /// reported identifier never grants privileges by itself.
    public static func personalWidgetGroupCandidates(
        reported: [String], bundleID: String?
    ) -> Set<String> {
        let base = personalWidgetsGroupID
        func validTeam(_ value: String) -> Bool {
            value.utf8.count == 10 && value.utf8.allSatisfy {
                (65...90).contains($0) || (48...57).contains($0)
            }
        }
        let allowed = reported.filter {
            $0 == base || ($0.hasPrefix(base + ".") && validTeam(String($0.dropFirst(base.count + 1))))
        }
        var result = Set(allowed)
        result.insert(base)
        // The signed extension may insert the team suffix either before
        // or after its own name depending on installer remapping.
        if let bundleID, bundleID.hasPrefix(personalWidgetsBundleID + ".") {
            let tail = bundleID.dropFirst(personalWidgetsBundleID.count + 1)
            let parts = tail.split(separator: ".").map(String.init)
            if let team = parts.first(where: validTeam) {
                result.insert(base + "." + team)
            }
        }
        return result
    }
}
