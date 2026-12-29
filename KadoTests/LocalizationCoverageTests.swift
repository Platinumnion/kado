import Foundation
import Testing

/// Guards against the "added an English key but forgot to translate it"
/// regression. Walks every shipped `Localizable.xcstrings` and
/// asserts every user-facing entry has a non-empty shipped
/// translation — accepting either a plain `stringUnit` or ICU
/// `variations.plural` wrapper. Orphan keys (empty string,
/// developer-only entries not user-facing) can be skipped by adding
/// them to `keysExempt`.
///
/// Each target with user-facing strings has its own catalog:
/// - Main app: `Kado/Resources/Localizable.xcstrings`
/// - Widget extension: `KadoWidgets/Resources/Localizable.xcstrings`
///
/// The widget catalog exists because Xcode's synchronized-folder
/// target membership is per-file; sharing a single catalog across
/// targets requires hand-editing project.pbxproj, which the
/// author opted against. Keep the two catalogs' overlapping keys
/// (widget kind names, lock-screen fallbacks, etc.) aligned when
/// one changes.
struct LocalizationCoverageTests {
    private static let keysExempt: Set<String> = [
        // Orphan key sometimes left behind by Xcode IDE extraction
        // passes. Re-inserted on each IDE open; harmless.
        "",
    ]

    private static let supportedLanguages: [String] = ["fr", "zh-Hans"]

    private static let catalogPaths: [String] = [
        "Kado/Resources/Localizable.xcstrings",
        "KadoWidgets/Resources/Localizable.xcstrings",
    ]

    @Test("Every EN catalog key has a non-empty translation in every shipped language")
    func translationCoverage() throws {
        for path in Self.catalogPaths {
            try verifyCoverage(catalogRelativePath: path)
        }
    }

    @Test("Simplified Chinese preserves argument types, positions and plural forms")
    func simplifiedChineseFormats() throws {
        var seen: [String: String] = [:]
        for path in Self.catalogPaths {
            let data = try loadCatalogData(relativePath: path)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
            let strings = try #require(json?["strings"] as? [String: [String: Any]])
            for (key, entry) in strings where !Self.keysExempt.contains(key) {
                let localizations = try #require(entry["localizations"] as? [String: [String: Any]])
                let zh = try #require(localizations["zh-Hans"])
                let expectsPlural = localizations.filter { $0.key != "zh-Hans" }.values.contains {
                    $0["variations"] != nil
                }
                let unit: [String: Any]
                if expectsPlural {
                    let variations = try #require(zh["variations"] as? [String: Any])
                    let plural = try #require(variations["plural"] as? [String: [String: Any]])
                    // Chinese has one CLDR cardinal plural category: other.
                    #expect(Set(plural.keys) == ["other"], "Unexpected plural forms for \(key)")
                    let other = try #require(plural["other"])
                    unit = try #require(other["stringUnit"] as? [String: Any])
                } else {
                    #expect(zh["variations"] == nil, "Unexpected plural shell for \(key)")
                    unit = try #require(zh["stringUnit"] as? [String: Any])
                }
                let value = try #require(unit["value"] as? String)
                #expect(try formatArguments(key) == formatArguments(value), "Format mismatch for \(key)")
                if let previous = seen[key] {
                    #expect(value == previous, "App/widget translation differs for \(key)")
                }
                seen[key] = value
            }
        }
    }

    /// The current catalogs use only %@ and %lld (optionally positional), plus
    /// %% for an escaped percent. Normalize implicit positions to explicit ones
    /// so a translation can change word order without changing argument types.
    private func formatArguments(_ string: String) throws -> [String] {
        let regex = try NSRegularExpression(pattern: #"%([1-9][0-9]*\$)?(lld|@|%)"#)
        let range = NSRange(string.startIndex..<string.endIndex, in: string)
        var next = 1
        return regex.matches(in: string, range: range).compactMap { match in
            guard let typeRange = Range(match.range(at: 2), in: string) else { return nil }
            let type = String(string[typeRange])
            if type == "%" { return "percent-escape" }
            let index: String
            if let indexRange = Range(match.range(at: 1), in: string) {
                index = String(string[indexRange].dropLast())
            } else {
                index = String(next)
                next += 1
            }
            return "\(index):\(type)"
        }.sorted()
    }

    // MARK: - Helpers

    private func verifyCoverage(catalogRelativePath path: String) throws {
        let data = try loadCatalogData(relativePath: path)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let strings = try #require(
            json?["strings"] as? [String: [String: Any]],
            "Could not parse strings dict from \(path)"
        )

        for (key, entry) in strings {
            guard !Self.keysExempt.contains(key) else { continue }

            for language in Self.supportedLanguages {
                #expect(
                    hasNonEmpty(entry: entry, language: language),
                    "Missing or empty \(language.uppercased()) localization for key \(key.debugDescription) in \(path)"
                )
            }
        }
    }

    private func loadCatalogData(relativePath: String) throws -> Data {
        // Prefer the test bundle (ships the compiled catalog as a
        // stringsdict-backed resource), fall back to reading the
        // source file from the repo when the test runs in an Xcode
        // context where the catalog isn't copied into the test target.
        // The fallback path assumes this test file lives under
        // `<repo>/KadoTests/`; break if the test file relocates.
        let basename = (relativePath as NSString).lastPathComponent
        let nameWithoutExtension = (basename as NSString).deletingPathExtension
        if let url = Bundle.main.url(
            forResource: nameWithoutExtension, withExtension: "xcstrings"
        ) {
            return try Data(contentsOf: url)
        }
        let repoCatalog = URL(fileURLWithPath: #file)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent(relativePath)
        return try Data(contentsOf: repoCatalog)
    }

    private func hasNonEmpty(entry: [String: Any], language: String) -> Bool {
        guard let localizations = entry["localizations"] as? [String: Any],
              let langEntry = localizations[language] as? [String: Any]
        else { return false }

        if let stringUnit = langEntry["stringUnit"] as? [String: Any],
           let value = stringUnit["value"] as? String,
           !value.isEmpty {
            return true
        }

        if let variations = langEntry["variations"] as? [String: Any],
           let plural = variations["plural"] as? [String: Any],
           !plural.isEmpty
        {
            // Every declared plural form must have a non-empty value.
            // Accepting any single form would let a language declare
            // `one` but forget `other` (or vice versa) and still pass,
            // leaving the missing form to fall back to the key at
            // runtime.
            for (_, form) in plural {
                guard let formDict = form as? [String: Any],
                      let stringUnit = formDict["stringUnit"] as? [String: Any],
                      let value = stringUnit["value"] as? String,
                      !value.isEmpty
                else { return false }
            }
            return true
        }

        return false
    }
}
