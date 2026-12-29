import Foundation
@testable import NativeI18n
import Testing

/// The registrations are global: the suite runs its tests one at a time and forgets them after each.
@Suite("TuryWords", .serialized)
struct TuryWordsTests {
    private let portuguese = Locale(identifier: "pt-BR")
    private let english = Locale(identifier: "en")
    private let spanish = Locale(identifier: "es-AR")

    init() {
        TuryWords.unregisterAll()
    }

    @Test("the package's words, by key, in the locale's language")
    func libraryWords() {
        #expect(TuryWords(locale: english).text("transfer.rowError.too_small") == "Too short or too small")
        #expect(TuryWords(locale: portuguese).text("transfer.rowError.too_small") == "Curto ou pequeno demais")
        #expect(TuryWords(locale: spanish).text("transfer.rowError.invalid_email") != nil)
        #expect(TuryWords(locale: english).text("molda.enums.unknown") == "Other")
        #expect(TuryWords(locale: portuguese).text("molda.enums.unknown") == "Outro")
        #expect(TuryWords(locale: spanish).text("molda.enums.unknown") == "Otro")
        #expect(TuryWords(locale: Locale(identifier: "pt-PT")).text("common.cancel") == "Cancelar")
        #expect(TuryWords(locale: english).text("access.errors.forbidden") == "You do not have permission to do this.")
        #expect(TuryWords(locale: Locale(identifier: "it-IT")).text("molda.enums.unknown") == "Other")
        #expect(TuryWords(locale: english).text("order.enums.OrderStatus.shipped") == nil)
    }

    @Test("the app's words win, by its best localization, and fall back to the package's, then to nothing")
    func appWords() {
        TuryWords.register(["order.enums.OrderStatus.shipped": "Shipped", "molda.enums.unknown": "Something else"], localization: "en")
        TuryWords.register(["order.enums.OrderStatus.shipped": "Enviado"], localization: "pt-BR")

        let portugueseWords = TuryWords(locale: portuguese)
        #expect(portugueseWords("order.enums.OrderStatus.shipped") == "Enviado")
        #expect(portugueseWords("molda.enums.unknown") == "Outro")
        #expect(TuryWords(locale: Locale(identifier: "pt-PT")).text("order.enums.OrderStatus.shipped") == "Enviado")
        #expect(TuryWords(locale: english).text("molda.enums.unknown") == "Something else")
        // Spanish: the app has none, so its English; the package has Spanish.
        #expect(TuryWords(locale: spanish).text("order.enums.OrderStatus.shipped") == "Shipped")
        #expect(TuryWords(locale: spanish).text("transfer.rowError.too_small") == TuryMessages.resolved(for: spanish).transfer.rowError("too_small"))
        #expect(TuryWords(locale: portuguese).text("order.enums.OrderStatus.placed") == nil)

        TuryWords.register(["order.enums.OrderStatus.shipped": "Despachado"], localization: "pt-BR")
        #expect(TuryWords(locale: portuguese).text("order.enums.OrderStatus.shipped") == "Despachado")
        TuryWords.unregisterAll()
    }

    /// An app bundle with its own string table, `AppWords.strings` in en and pt-BR, written for the test.
    private func appBundle() throws -> Bundle {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("TuryWordsTests-\(UUID().uuidString).bundle")
        let tables = [
            "en": #""order.enums.OrderStatus.shipped" = "Shipped"; "app.only.english" = "Only in English";"#,
            "pt-BR": #""order.enums.OrderStatus.shipped" = "Enviado"; "transfer.rowError.too_small" = "Curto demais (do app)";"#,
        ]
        for (localization, table) in tables {
            let folder = root.appendingPathComponent("\(localization).lproj")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            try table.write(to: folder.appendingPathComponent("AppWords.strings"), atomically: true, encoding: .utf8)
        }
        return try #require(Bundle(url: root))
    }

    @Test("a bundle's string table, read in its best localization")
    func bundleWords() throws {
        TuryWords.register(bundle: try appBundle(), table: "AppWords")

        #expect(TuryWords(locale: portuguese).text("order.enums.OrderStatus.shipped") == "Enviado")
        #expect(TuryWords(locale: portuguese).text("transfer.rowError.too_small") == "Curto demais (do app)")
        #expect(TuryWords(locale: english).text("order.enums.OrderStatus.shipped") == "Shipped")
        #expect(TuryWords(locale: english).text("app.only.english") == "Only in English")
        #expect(TuryWords(locale: english).text("transfer.rowError.too_small") == "Too short or too small")
        #expect(TuryWords(locale: spanish).text("order.enums.OrderStatus.shipped") == "Shipped")
        TuryWords.unregisterAll()
    }

    @Test("current reads the locale it is given, else the system's")
    func current() {
        TuryWords.locale = portuguese
        #expect(TuryWords.current.locale == portuguese)
        #expect(TuryWords.current.text("molda.enums.unknown") == "Outro")
        TuryWords.locale = english
        #expect(TuryWords.current.text("molda.enums.unknown") == "Other")
        TuryWords.unregisterAll()
        #expect(TuryWords.locale == nil)
        #expect(TuryWords.current.locale == .current)
    }

    @Test("transfer.rowError reads a code's own words, and the format for any other")
    func rowError() {
        let labels = TuryMessages.resolved(for: portuguese)
        #expect(labels.transfer.rowError("too_small") == "Curto ou pequeno demais")
        #expect(labels.transfer.rowError("invalid_datetime") == "Data e hora inválidas")
        #expect(labels.transfer.rowError("booking_code_taken") == "Não foi possível processar (booking_code_taken)")
        #expect(TuryMessages.resolved(for: english).transfer.rowError("invalid") == "Not valid")
        #expect(labels.molda.enums.unknown == "Outro")
    }
}
