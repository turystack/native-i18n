import Foundation

/// Words by key, for text no component owns: an enum value's label (`order.enums.OrderStatus.shipped`), a
/// validation message (`transfer.rowError.too_small`), the label of a value the build does not know
/// (`molda.enums.unknown`). The app registers its own words; a key it has none for reads the package's (every
/// `TuryMessages` key, `transfer.rowError.<code>` included, and every library error key), then nothing.
///
/// The app's String Catalog is the usual place for its words; a dictionary serves words from JSON or a remote
/// catalogue. A later registration wins over an earlier one:
///
///     TuryWords.register(bundle: .main)                                        // Localizable.xcstrings
///     TuryWords.register(["order.enums.OrderStatus.shipped": "Enviado"], localization: "pt-BR")
///     TuryWords.locale = locale                                                // as TuryFormat.locale; nil: the system's
///     Text(TuryWords.current("order.enums.OrderStatus.shipped") ?? "")
///
/// A counted text reads through `text(_:count:)`, in the form the count takes in the locale's language: the String
/// Catalog's plural variations, or a registered ICU plural message (the web's words, as they are):
///
///     TuryWords.register(["orders.count": "{count, plural, =0 {No orders} one {# order} other {# orders}}"], localization: "en")
///     Text(TuryWords.current("orders.count", count: orders.count) ?? "")
///
/// Molda's generated `label` and `message` (`nativeI18n: true`) read `TuryWords.current`.
public struct TuryWords: Equatable, Sendable {
    /// The locale the words are for.
    public let locale: Locale

    /// The words for `locale`: the app's in its best match for the locale (pt-PT reads pt-BR when that is all the
    /// app has, English when the app has neither), then the package's as `TuryMessages.resolved(for:)` reads them.
    public init(locale: Locale) {
        self.locale = locale
    }

    /// The words of `key`: the app's, else the package's, else `nil`. A key with a number keeps its format
    /// (`carousel.slide` reads "Slide %1$lld of %2$lld"); fill it through `TuryMessages`.
    public func text(_ key: String) -> String? {
        if let words = TuryWordsRegistry.shared.text(key, locale: locale) { return words }
        return Self.text(key, in: TuryMessages.bundle(for: locale))
    }

    /// `text(key)`, so the words pass where a `(String) -> String?` lookup is asked for.
    public func callAsFunction(_ key: String) -> String? {
        text(key)
    }

    /// The counted words of `key` for `count`, in the form `count` takes in the locale's language (CLDR: `one` is 1
    /// in English, 0 and 1 in Brazilian Portuguese), the count written in: the app's, else the package's (react-i18n's
    /// counted labels, `transfer.previewRows`), else `nil`.
    ///
    /// A String Catalog's key with plural variations picks its variation by `locale`; a registered word is an ICU
    /// plural message (`{count, plural, one {# order} other {# orders}}`, `=0` for an exact count) or a format with
    /// the count as its one argument (`%lld orders`). Never `count == 1 ? … : …`: that knows English's two forms only.
    public func text(_ key: String, count: Int) -> String? {
        if let words = TuryWordsRegistry.shared.text(key, count: count, locale: locale) { return words }
        return Self.text(key, count: count, in: TuryMessages.bundle(for: locale), locale: locale)
    }

    /// `text(key, count:)`.
    public func callAsFunction(_ key: String, count: Int) -> String? {
        text(key, count: count)
    }

    /// The locale `current` reads; `nil` (the default) is the system's, `Locale.current`. An app that sets
    /// `TuryFormat.locale` sets this one too.
    public static var locale: Locale? {
        get { TuryWordsRegistry.shared.locale }
        set { TuryWordsRegistry.shared.locale = newValue }
    }

    /// The words of `locale`, else the system's.
    public static var current: TuryWords {
        TuryWords(locale: locale ?? .current)
    }

    /// Registers the app's words of one localization (`pt-BR`, `pt`, `en`), by key.
    public static func register(_ words: [String: String], localization: String) {
        TuryWordsRegistry.shared.add(.words(words, localization: localization))
    }

    /// Registers a bundle's string table (the app's `Localizable.xcstrings` by default), read in the bundle's best
    /// localization for the locale.
    public static func register(bundle: Bundle, table: String? = nil) {
        TuryWordsRegistry.shared.add(.bundle(bundle, table: table))
    }

    /// Forgets every registration, and `locale`.
    public static func unregisterAll() {
        TuryWordsRegistry.shared.reset()
    }

    /// What a table says for `key`, or `nil` when it does not have it (a lookup hands a missing key back as the
    /// value it is given).
    static func text(_ key: String, in bundle: Bundle, table: String? = nil) -> String? {
        let missing = "\u{0}\(key)"
        let text = bundle.localizedString(forKey: key, value: missing, table: table)
        return text == missing ? nil : text
    }

    /// What a table says for `key` filled with `count` in `locale`: iOS picks a plural variation by the locale the
    /// format is filled in.
    static func text(_ key: String, count: Int, in bundle: Bundle, table: String? = nil, locale: Locale) -> String? {
        guard let format = text(key, in: bundle, table: table) else { return nil }
        return String(format: format, locale: locale, count)
    }

    /// A registered word filled with `count`: an ICU plural message by the count's form, else a format.
    static func counted(_ words: String, count: Int, locale: Locale) -> String {
        if let plural = TuryPlural(icu: words, locale: locale) { return plural(count) }
        return String(format: words, locale: locale, count)
    }

    /// The best of `localizations` for `locale`: its match when it speaks the locale's language, else `en`, else
    /// none.
    static func localization(for locale: Locale, among localizations: [String]) -> String? {
        let preferred = Bundle.preferredLocalizations(from: localizations, forPreferences: [locale.identifier(.bcp47)])
        let language = locale.language.languageCode?.identifier
        if let match = preferred.first, Locale(identifier: match).language.languageCode?.identifier == language {
            return match
        }
        return localizations.first { Locale(identifier: $0).language.languageCode?.identifier == "en" }
    }
}

/// The app's registrations and the locale `TuryWords.current` reads, behind one lock.
final class TuryWordsRegistry: @unchecked Sendable {
    static let shared = TuryWordsRegistry()

    enum Registration {
        case words([String: String], localization: String)
        case bundle(Bundle, table: String?)
    }

    private let lock = NSLock()
    private var registrations: [Registration] = []
    private var storedLocale: Locale?

    var locale: Locale? {
        get { lock.withLock { storedLocale } }
        set { lock.withLock { storedLocale = newValue } }
    }

    func add(_ registration: Registration) {
        lock.withLock { registrations.append(registration) }
    }

    func reset() {
        lock.withLock {
            registrations = []
            storedLocale = nil
        }
    }

    /// The app's words of `key` for `locale`: the latest registration that has them.
    func text(_ key: String, locale: Locale) -> String? {
        lookup(key, locale: locale,
               words: { $0 },
               bundle: { bundle, table in TuryWords.text(key, in: bundle, table: table) })
    }

    /// The app's counted words of `key` for `count` in `locale`: the latest registration that has them.
    func text(_ key: String, count: Int, locale: Locale) -> String? {
        lookup(key, locale: locale,
               words: { TuryWords.counted($0, count: count, locale: locale) },
               bundle: { bundle, table in TuryWords.text(key, count: count, in: bundle, table: table, locale: locale) })
    }

    /// The latest registration that has `key` for `locale`, read through `words` (a dictionary's) or `bundle`.
    private func lookup(
        _ key: String,
        locale: Locale,
        words read: (String) -> String,
        bundle readBundle: (Bundle, String?) -> String?
    ) -> String? {
        let registrations = lock.withLock { self.registrations }
        let dictionaries = registrations.compactMap { registration -> (words: [String: String], localization: String)? in
            guard case let .words(words, localization) = registration else { return nil }
            return (words, localization)
        }
        let localization = TuryWords.localization(for: locale, among: Array(Set(dictionaries.map(\.localization))).sorted())

        for registration in registrations.reversed() {
            switch registration {
            case let .words(words, registered):
                if registered == localization, let text = words[key] { return read(text) }
            case let .bundle(bundle, table):
                if let text = readBundle(Self.lproj(of: bundle, for: locale), table) { return text }
            }
        }
        return nil
    }

    /// The `.lproj` of `bundle` that best fits `locale`, else its development localization's, else the bundle.
    private static func lproj(of bundle: Bundle, for locale: Locale) -> Bundle {
        let localizations = bundle.localizations.filter { $0 != "Base" }
        let localization = TuryWords.localization(for: locale, among: localizations) ?? bundle.developmentLocalization
        guard let localization, let path = bundle.path(forResource: localization, ofType: "lproj"),
              let lproj = Bundle(path: path)
        else { return bundle }
        return lproj
    }
}
