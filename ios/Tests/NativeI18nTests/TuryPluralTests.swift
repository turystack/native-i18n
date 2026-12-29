import Foundation
@testable import NativeI18n
import Testing

/// Counted text: the category a count takes in each language (the system's CLDR rules, through the package's probe
/// table) and react-i18n's counted labels as plural variations. `TuryWords.text(_:count:)` reads the global
/// registrations, so its tests are in the TuryWords suite (below), which runs one test at a time.
@Suite("TuryPlural")
struct TuryPluralTests {
    private let english = Locale(identifier: "en")
    private let portuguese = Locale(identifier: "pt-BR")
    private let spanish = Locale(identifier: "es")

    @Test("a count's category follows the language's CLDR rules", arguments: [
        ("en", 0, TuryPluralCategory.other), ("en", 1, .one), ("en", 2, .other), ("en", 1_000_000, .other),
        ("pt-BR", 0, .one), ("pt-BR", 1, .one), ("pt-BR", 2, .other), ("pt-BR", 1_000_000, .many),
        ("pt-PT", 0, .other), ("pt-PT", 1, .one),
        ("es", 0, .other), ("es", 1, .one), ("es", 1_000_000, .many),
        ("ru", 1, .one), ("ru", 2, .few), ("ru", 5, .many), ("ru", 21, .one), ("ru", 22, .few), ("ru", 111, .many),
        ("pl", 22, .few), ("pl", 25, .many), ("ar", 2, .two), ("ar", 3, .few), ("ar", 11, .many), ("ar", 100, .other),
    ])
    func category(identifier: String, count: Int, expected: TuryPluralCategory) {
        #expect(TuryPluralCategory.of(count, locale: Locale(identifier: identifier)) == expected)
    }

    @Test("react-i18n's counted labels pick their form by the count's category, 0 by its own form where it has one")
    func labels() {
        let en = TuryMessages.resolved(for: english)
        let pt = TuryMessages.resolved(for: portuguese)
        let es = TuryMessages.resolved(for: spanish)

        #expect(en.transfer.previewRows(1) == "First row")
        #expect(en.transfer.previewRows(0) == "No rows")
        #expect(en.transfer.previewRows(25) == "First 25 rows")
        #expect(en.transfer.previewWarnings(1) == "1 with a warning")
        #expect(en.transfer.previewWarnings(3) == "3 with warnings")
        #expect(en.notifications.trigger(0) == "Notifications")
        #expect(en.notifications.trigger(1) == "Notifications, 1 unread")

        // pt-BR's `one` is 0 and 1; react-i18n reads 0 apart, so 0 has an exact form.
        #expect(pt.transfer.previewRows(0) == "Nenhuma linha")
        #expect(pt.transfer.previewRows(1) == "Primeira linha")
        #expect(pt.transfer.previewRows(2) == "Primeiras 2 linhas")
        #expect(pt.transfer.previewRows(1_000_000) == "Primeiras 1.000.000 linhas") // the count written for the locale
        #expect(pt.notifications.trigger(0) == "Notificações")
        #expect(pt.notifications.trigger(1) == "Notificações, 1 não lida")
        #expect(pt.notifications.trigger(4) == "Notificações, 4 não lidas")

        #expect(es.transfer.previewRows(1) == "Primera fila")
        #expect(es.transfer.previewRows(1_000_000) == "Primeras 1.000.000 filas")
        #expect(en.transfer.previewRows(1_000_000) == "First 1,000,000 rows")
        #expect(es.notifications.trigger(1) == "Notificaciones, 1 no leída")
        #expect(es.notifications.trigger(2) == "Notificaciones, 2 no leídas")
    }

    @Test("an app replaces a counted label's forms and keeps the rest")
    func overrideForms() {
        let base = TuryMessages.resolved(for: english)
        var labels = base
        labels.transfer.previewRowsForms = TuryPlural([.one: "Just one", .other: "%1$lld lines"], exact: [0: "Nothing"], locale: english)
        #expect(labels.transfer.previewRows(0) == "Nothing")
        #expect(labels.transfer.previewRows(1) == "Just one")
        #expect(labels.transfer.previewRows(7) == "7 lines")
        #expect(labels.transfer.previewWarnings(2) == base.transfer.previewWarnings(2))
        #expect(base.transfer.previewRows(1) == "First row")
    }

    @Test("an ICU message: text around the block, quotes, exact counts; anything else is not a plural")
    func icu() throws {
        let around = try #require(TuryPlural(icu: "You have {n, plural, one {# new message} other {# new messages}}, 100% read.", locale: english))
        #expect(around(1) == "You have 1 new message, 100% read.")
        #expect(around(4) == "You have 4 new messages, 100% read.")

        let quoted = try #require(TuryPlural(icu: "{n, plural, =1 {Exactly '#'1} other {It''s # '{items}'}}", locale: english))
        #expect(quoted(1) == "Exactly #1")
        #expect(quoted(3) == "It's 3 {items}")

        #expect(TuryPlural(icu: "Hello", locale: english) == nil)
        #expect(TuryPlural(icu: "{n, plural, one {# item}}", locale: english) == nil)
        #expect(TuryPlural(icu: "{n, plural, one {# of {total}} other {# of {total}}}", locale: english) == nil)
        #expect(TuryPlural(icu: "{n, select, a {A} other {B}}", locale: english) == nil)
        #expect(TuryPlural(icu: "{n, plural, other {#}} and {m, plural, other {#}}", locale: english) == nil)
    }
}

/// `TuryWords.text(_:count:)`: in the TuryWords suite, which runs one test at a time and forgets the registrations.
extension TuryWordsTests {
    @Test("the package's counted words, by key, in the form the count takes in the locale")
    func packageWords() {
        #expect(TuryWords(locale: Locale(identifier: "en")).text("transfer.previewRows", count: 1) == "First row")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("transfer.previewRows", count: 0) == "No rows")
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("transfer.previewRows", count: 0) == "Nenhuma linha")
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("transfer.previewRows", count: 1) == "Primeira linha")
        #expect(TuryWords(locale: Locale(identifier: "pt-PT"))("transfer.previewRows", count: 3) == "Primeiras 3 linhas")
        #expect(TuryWords(locale: Locale(identifier: "es")).text("notifications.trigger", count: 0) == "Notificaciones")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("orders.count", count: 2) == nil)
    }

    @Test("the app's words: an ICU plural message, in its best localization, with the reader's rules")
    func appMessages() {
        defer { TuryWords.unregisterAll() }
        TuryWords.register(["orders.count": "{count, plural, =0 {No orders} one {# order} other {# orders}}"], localization: "en")
        TuryWords.register(["orders.count": "{count, plural, one {# pedido} other {# pedidos}}"], localization: "pt-BR")
        TuryWords.register(["orders.count": "{count, plural, one {# заказ} few {# заказа} many {# заказов} other {# заказа}}"], localization: "ru")

        #expect(TuryWords(locale: Locale(identifier: "en")).text("orders.count", count: 0) == "No orders")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("orders.count", count: 1) == "1 order")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("orders.count", count: 12) == "12 orders")
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("orders.count", count: 0) == "0 pedido")
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("orders.count", count: 2) == "2 pedidos")
        let russian = TuryWords(locale: Locale(identifier: "ru"))
        #expect(russian.text("orders.count", count: 21) == "21 заказ")
        #expect(russian.text("orders.count", count: 22) == "22 заказа")
        #expect(russian.text("orders.count", count: 25) == "25 заказов")
        // Italian: the app has none, so its English.
        #expect(TuryWords(locale: Locale(identifier: "it-IT")).text("orders.count", count: 1) == "1 order")

        // A format word, and the package's key under the app's own.
        TuryWords.register(["files.count": "%lld files", "transfer.previewRows": "{rows, plural, one {Row} other {# rows}}"], localization: "en")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("files.count", count: 3) == "3 files")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("transfer.previewRows", count: 1) == "Row")
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("transfer.previewRows", count: 1) == "Primeira linha")
    }

    @Test("the app's String Catalog: a key's plural variations, picked by the locale")
    func appCatalog() {
        defer { TuryWords.unregisterAll() }
        // The package's own bundle stands in for the app's compiled catalog.
        TuryWords.register(bundle: .module)
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("transfer.previewRows", count: 1) == "Primeira linha")
        #expect(TuryWords(locale: Locale(identifier: "pt-BR")).text("transfer.previewRows", count: 9) == "Primeiras 9 linhas")
        #expect(TuryWords(locale: Locale(identifier: "en")).text("transfer.previewWarnings", count: 1) == "1 with a warning")
    }
}
