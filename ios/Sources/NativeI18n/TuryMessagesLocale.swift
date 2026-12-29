import Foundation

extension TuryMessages {
    /// The languages the package ships: react-i18n's en, pt-br and es, and pt for every other
    /// Portuguese, so pt-PT does not fall back to English.
    public static let localizations = ["en", "pt-BR", "pt", "es", "fr", "de"]

    /// The labels in the language the system picks for the package.
    public static var defaults: TuryMessages {
        resolved(in: .module)
    }

    /// The labels for a locale: its language when the package has it (pt-PT reads pt, es-AR reads
    /// es), English otherwise. `TuryProvider` calls it with `TuryFormat.locale`; each language is
    /// read from the bundle once.
    public static func resolved(for locale: Locale) -> TuryMessages {
        let localization = localization(for: locale)
        return labelsCache.value(localization) { resolved(in: bundle(localization)) }
    }

    /// The localization a locale reads: the package's best match for it, English when none is.
    public static func localization(for locale: Locale) -> String {
        let available = Bundle.module.localizations.filter { localizations.contains($0) }
        let preferred = Bundle.preferredLocalizations(from: available, forPreferences: [locale.identifier(.bcp47)])
        guard let match = preferred.first, matches(match, locale) else { return "en" }
        return match
    }

    /// The package's `.lproj` for a locale.
    static func bundle(for locale: Locale) -> Bundle {
        bundle(localization(for: locale))
    }

    /// The package's `.lproj` of a localization.
    static func bundle(_ localization: String) -> Bundle {
        guard let path = Bundle.module.path(forResource: localization, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else { return .module }
        return bundle
    }

    /// Whether a localization the system offered is the locale's language: with no match it hands
    /// back the first one it has, which is not an answer.
    private static func matches(_ localization: String, _ locale: Locale) -> Bool {
        let language = Locale(identifier: localization).language.languageCode?.identifier
        return language == locale.language.languageCode?.identifier
    }

    /// One argument of a format: a count or a text.
    enum Argument {
        case int(Int)
        case text(String)

        var value: CVarArg {
            switch self {
            case let .int(value): value
            case let .text(value): value as NSString
            }
        }
    }

    /// Fills a positional format (`%1$lld`, `%1$@`).
    static func format(_ format: String, _ arguments: Argument...) -> String {
        String(format: format, locale: .current, arguments: arguments.map(\.value))
    }
}

/// What a language resolves to, read once: the provider asks on every render.
final class LocalizationCache<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String: Value] = [:]

    func value(_ localization: String, make: () -> Value) -> Value {
        lock.lock()
        defer { lock.unlock() }
        if let value = values[localization] { return value }
        let value = make()
        values[localization] = value
        return value
    }
}

let labelsCache = LocalizationCache<TuryMessages>()
let errorTextCache = LocalizationCache<TuryErrorText>()
