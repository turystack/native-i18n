import Foundation

/// What the API answers a refusal with: a catalogue code (`access.forbidden`), its message and the
/// rest of the body. An app's own error type adopts it to be read by `TuryErrorText`.
public protocol TuryApiException: Error {
    var code: String { get }
    var message: String { get }
    /// The values the words may name (`{max}`), as text.
    var metadata: [String: String] { get }
}

extension TuryApiException {
    public var metadata: [String: String] { [:] }
}

/// The plain `TuryApiException`, for an app that decodes the body into it.
public struct TuryApiError: TuryApiException, Equatable, Sendable {
    public var code: String
    public var message: String
    public var metadata: [String: String]

    public init(code: String, message: String, metadata: [String: String] = [:]) {
        self.code = code
        self.message = message
        self.metadata = metadata
    }
}

/// The one place an error becomes words, as react-i18n's `useErrorText`.
///
/// An API exception reads the entry for its code: the prefix is the namespace
/// (`iam.not_found` → `iam.errors.not_found`), and a framework code with no prefix (`FORBIDDEN`)
/// is the app's (`app.errors.forbidden`). A code with no entry shows the API's own message, never
/// the key. What is not an exception at all (a network failure) has no code and reads `unexpected`.
///
/// `reasonOf` reads a verdict's code the same way, for a `disabledReason`; a code with no entry
/// reads `unprocessableEntity` (a business rule saying no), never `unexpected`: nothing failed.
///
/// The library codes (react-i18n's library-error-messages) ship in en, pt and es; an app adds its
/// own with `adding(_:)`:
///
///     let errorText = TuryErrorText.resolved(for: locale).adding([
///         "iam.errors.out_of_scope": String(localized: "Fora do seu escopo"),
///     ])
public struct TuryErrorText: Equatable, Sendable {
    /// The words of every known code, by dictionary key (`access.errors.forbidden`).
    public var messages: [String: String]
    /// For an error with no code: "Something went wrong. Try again."
    public var unexpected: String
    /// For a verdict whose code has no words: "This cannot be done right now."
    public var unprocessableEntity: String
    /// The codes that mean "you may not see this": a read refused with one is `denied`.
    public var denialCodes: Set<String>

    /// The codes of the turystack libraries that mean "you may not see this".
    public static let libraryDenialCodes: Set<String> = ["access.forbidden", "FORBIDDEN"]

    public init(
        messages: [String: String],
        unexpected: String,
        unprocessableEntity: String,
        denialCodes: Set<String> = TuryErrorText.libraryDenialCodes
    ) {
        self.messages = messages
        self.unexpected = unexpected
        self.unprocessableEntity = unprocessableEntity
        self.denialCodes = denialCodes
    }

    /// The library words in a locale's language, English when the package does not have it.
    public static func resolved(for locale: Locale) -> TuryErrorText {
        let localization = TuryMessages.localization(for: locale)
        return errorTextCache.value(localization) { resolved(in: TuryMessages.bundle(localization)) }
    }

    static func resolved(in bundle: Bundle) -> TuryErrorText {
        let labels = TuryMessages.resolved(in: bundle)
        var messages: [String: String] = [:]
        for key in TuryLibraryErrorKeys.all {
            messages[key] = bundle.localizedString(forKey: key, value: nil, table: nil)
        }
        return TuryErrorText(
            messages: messages,
            unexpected: labels.errorText.unexpected,
            unprocessableEntity: labels.errorText.unprocessableEntity
        )
    }

    /// The same words with the app's added (an app's entry wins over a library's).
    public func adding(_ messages: [String: String], denialCodes: Set<String> = []) -> TuryErrorText {
        var copy = self
        copy.messages.merge(messages) { _, app in app }
        copy.denialCodes.formUnion(denialCodes)
        return copy
    }

    /// The dictionary key of a code.
    public static func key(of code: String) -> String {
        guard let separator = code.firstIndex(of: ".") else {
            return "app.errors.\(code.lowercased())"
        }
        return "\(code[..<separator]).errors.\(code[code.index(after: separator)...])"
    }

    /// The words for an error: its code's entry with its metadata filled in, the API's message
    /// when the code has none, `unexpected` when it is not an API exception.
    public func callAsFunction(_ error: (any Error)?) -> String {
        guard let exception = error as? any TuryApiException else { return unexpected }
        guard let words = messages[Self.key(of: exception.code)] else { return exception.message }
        return Self.fill(words, exception.metadata)
    }

    /// A verdict as a `disabledReason`: `nil` while allowed; the words of its code; and
    /// `unprocessableEntity` for a code with no words, or none.
    public func reasonOf(allowed: Bool, reason: String?) -> String? {
        if allowed { return nil }
        guard let reason else { return unprocessableEntity }
        return messages[Self.key(of: reason)] ?? unprocessableEntity
    }

    /// The words of a refusal, when the error is one (a denial code); `nil` for anything else,
    /// which stays a failure. The rule of react-i18n's `useDataOutcomeConfig`.
    public func denied(_ error: (any Error)?) -> String? {
        guard let exception = error as? any TuryApiException, denialCodes.contains(exception.code) else {
            return nil
        }
        return self(exception)
    }

    /// `{name}` in the words, each replaced by its metadata value; the rest left as it is.
    static func fill(_ words: String, _ values: [String: String]) -> String {
        values.reduce(words) { text, entry in
            text.replacingOccurrences(of: "{\(entry.key)}", with: entry.value)
        }
    }
}
