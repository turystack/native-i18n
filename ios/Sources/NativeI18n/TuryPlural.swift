import Foundation

/// A CLDR plural category: which form of a counted text a number takes in a language. English has `one` (1) and
/// `other`; Portuguese (Brazil) gives 0 and 1 to `one`; Russian has `one`, `few`, `many` and `other`.
public enum TuryPluralCategory: String, CaseIterable, Sendable {
    case zero, one, two, few, many, other

    /// The category `count` takes in `locale`'s language, by the system's CLDR rules: the package's
    /// `TuryPlural.xcstrings` names a category in each plural variation, and iOS picks the variation by the locale the
    /// format is filled in, so one table answers for every language (`pt-BR` 0 → `one`, `en` 0 → `other`,
    /// `ru` 22 → `few`).
    public static func of(_ count: Int, locale: Locale) -> TuryPluralCategory {
        let format = TuryMessages.bundle("en").localizedString(forKey: "category", value: nil, table: "TuryPlural")
        let text = String(format: format, locale: locale, count)
        return text.split(separator: " ").last.flatMap { TuryPluralCategory(rawValue: String($0)) } ?? .other
    }
}

/// A counted text: one format per plural category of its language, and the counts that read apart from their
/// category (`exact[0]`, ICU's `=0`, a String Catalog's `zero`). Each form is a format with the count as its one
/// argument (`First %1$lld rows`), or no argument at all (`First row`).
///
///     let rows = TuryPlural([.one: "First row", .other: "First %1$lld rows"], locale: Locale(identifier: "en"))
///     rows(1)   // "First row"
///     rows(5)   // "First 5 rows"
///
/// `TuryMessages` keeps react-i18n's counted labels as one (`labels.transfer.previewRowsForms`, read through
/// `labels.transfer.previewRows(_:)`); `TuryWords.text(_:count:)` reads the app's.
public struct TuryPlural: Equatable, Sendable {
    /// The format of each category the language has; `other` is the one every language has.
    public var forms: [TuryPluralCategory: String]
    /// The format of a count that reads apart from its category, by count.
    public var exact: [Int: String]
    /// The locale whose plural rules pick the category, and the count is written in.
    public var locale: Locale

    public init(_ forms: [TuryPluralCategory: String], exact: [Int: String] = [:], locale: Locale) {
        self.forms = forms
        self.exact = exact
        self.locale = locale
    }

    /// The format `count` takes: its exact form, else its category's, else `other`'s.
    public func form(for count: Int) -> String {
        if let form = exact[count] { return form }
        return forms[TuryPluralCategory.of(count, locale: locale)] ?? forms[.other] ?? ""
    }

    /// The text for `count`, its form filled with it.
    public func callAsFunction(_ count: Int) -> String {
        String(format: form(for: count), locale: locale, count)
    }

    /// An ICU plural message, as the web writes the app's words (use-intl): `{count, plural, =0 {No orders} one {#
    /// order} other {# orders}}`, with text around the block if it has any (`You have {count, plural, …}.`). `#` is
    /// the count; `=N` is an exact count; a quote (`'{'`, `''`) is ICU's. `nil` for anything else: no plural block,
    /// two of them, or another argument (`{name}`), which a counted lookup has no value for.
    public init?(icu message: String, locale: Locale) {
        guard let parsed = TuryICUPlural.parse(message, count: "%1$lld") else { return nil }
        var forms: [TuryPluralCategory: String] = [:]
        for (keyword, form) in parsed.keywords {
            guard let category = TuryPluralCategory(rawValue: keyword) else { return nil }
            forms[category] = form
        }
        guard forms[.other] != nil else { return nil }
        self.init(forms, exact: parsed.exact, locale: locale)
    }

    /// The forms of `key` in a bundle's compiled String Catalog (`Localizable.stringsdict`, the one plural variable a
    /// whole-string variation compiles to); `zero` is both the exact form of 0 and the CLDR `zero` category, as iOS
    /// reads it. The locale is the bundle's localization. A key the table does not have reads as the key itself,
    /// which the tests catch.
    init(_ key: String, in bundle: Bundle) {
        let localization = bundle.bundleURL.pathExtension == "lproj"
            ? bundle.bundleURL.deletingPathExtension().lastPathComponent
            : bundle.preferredLocalizations.first ?? "en"
        let locale = Locale(identifier: localization)
        guard let url = bundle.url(forResource: "Localizable", withExtension: "stringsdict"),
              let table = NSDictionary(contentsOf: url) as? [String: Any],
              let entry = table[key] as? [String: Any],
              let formatKey = entry["NSStringLocalizedFormatKey"] as? String,
              let plural = entry.lazy
                  .compactMap({ name, value in (value as? [String: Any]).map { (name: name, variable: $0) } })
                  .first(where: { $0.variable["NSStringFormatSpecTypeKey"] as? String == "NSStringPluralRuleType" })
        else {
            self.init([.other: key], locale: locale)
            return
        }
        var forms: [TuryPluralCategory: String] = [:]
        for category in TuryPluralCategory.allCases {
            if let form = plural.variable[category.rawValue] as? String {
                forms[category] = formatKey.replacingOccurrences(of: "%#@\(plural.name)@", with: form)
            }
        }
        self.init(forms, exact: forms[.zero].map { [0: $0] } ?? [:], locale: locale)
    }
}

/// ICU plural messages, read into forms. The same rules as the Kotlin `TuryIcuPlural`.
enum TuryICUPlural {
    struct Parsed: Equatable {
        var keywords: [String: String]
        var exact: [Int: String]
    }

    /// `message`'s one plural block as formats, `#` written as `count` and `%` as `%%`, the text around the block
    /// added to each; `nil` when the message is not one plural block with plain text around it.
    static func parse(_ message: String, count: String) -> Parsed? {
        let characters = Array(message)
        guard let open = nextBrace(characters, from: 0), characters[open] == "{",
              let close = matching(characters, open: open)
        else { return nil }
        guard let prefix = literal(characters[0 ..< open], count: nil),
              let suffix = literal(characters[(close + 1)...], count: nil)
        else { return nil }

        let inner = characters[(open + 1) ..< close]
        let parts = inner.split(separator: ",", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3,
              String(parts[0]).trimmingCharacters(in: .whitespaces).range(of: #"^[A-Za-z_][A-Za-z0-9_]*$"#, options: .regularExpression) != nil,
              String(parts[1]).trimmingCharacters(in: .whitespaces) == "plural"
        else { return nil }

        var result = Parsed(keywords: [:], exact: [:])
        let branches = Array(parts[2])
        var index = 0
        while index < branches.count {
            while index < branches.count, branches[index].isWhitespace { index += 1 }
            guard index < branches.count else { break }
            let start = index
            while index < branches.count, !branches[index].isWhitespace, branches[index] != "{" { index += 1 }
            let selector = String(branches[start ..< index])
            while index < branches.count, branches[index].isWhitespace { index += 1 }
            guard !selector.isEmpty, index < branches.count, branches[index] == "{",
                  let end = matching(branches, open: index),
                  let text = literal(branches[(index + 1) ..< end], count: count)
            else { return nil }
            let form = prefix + text + suffix
            if selector.hasPrefix("=") {
                guard let value = Int(selector.dropFirst()) else { return nil }
                result.exact[value] = form
            } else {
                guard selector.range(of: #"^[a-z]+$"#, options: .regularExpression) != nil else { return nil }
                result.keywords[selector] = form
            }
            index = end + 1
        }
        return result.keywords["other"] == nil ? nil : result
    }

    /// The first unquoted brace at or after `start`.
    private static func nextBrace(_ characters: [Character], from start: Int) -> Int? {
        var index = start
        var quoted = false
        while index < characters.count {
            let character = characters[index]
            if character == "'" {
                if index + 1 < characters.count, characters[index + 1] == "'" { index += 2; continue }
                if quoted { quoted = false } else if index + 1 < characters.count, "{}#".contains(characters[index + 1]) { quoted = true }
            } else if !quoted, character == "{" || character == "}" {
                return index
            }
            index += 1
        }
        return nil
    }

    /// The unquoted `}` that closes the `{` at `open`.
    private static func matching(_ characters: [Character], open: Int) -> Int? {
        var depth = 0
        var index = open
        while let brace = nextBrace(characters, from: index) {
            depth += characters[brace] == "{" ? 1 : -1
            if depth == 0 { return brace }
            index = brace + 1
        }
        return nil
    }

    /// Plain ICU text as a format: quotes resolved, `%` as `%%`, `#` as `count` (inside a branch); `nil` on an
    /// unquoted brace (another argument).
    private static func literal(_ characters: ArraySlice<Character>, count: String?) -> String? {
        let characters = Array(characters)
        var output = ""
        var index = 0
        var quoted = false
        while index < characters.count {
            let character = characters[index]
            if character == "'" {
                if index + 1 < characters.count, characters[index + 1] == "'" {
                    output.append("'")
                    index += 2
                    continue
                }
                if quoted {
                    quoted = false
                    index += 1
                    continue
                }
                if index + 1 < characters.count, "{}#".contains(characters[index + 1]) {
                    quoted = true
                    index += 1
                    continue
                }
                output.append("'")
            } else if character == "%" {
                output.append("%%")
            } else if !quoted, character == "{" || character == "}" {
                return nil
            } else if !quoted, character == "#", let count {
                output.append(count)
            } else {
                output.append(character)
            }
            index += 1
        }
        return output
    }
}
