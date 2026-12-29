import Foundation
@testable import NativeI18n
import Testing

@Suite("TuryMessages")
struct TuryMessagesTests {
    private func lproj(_ localization: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: localization, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test("every key has words in every localization the package ships")
    func everyKeyInEveryLanguage() throws {
        for localization in TuryMessages.localizations {
            let bundle = try lproj(localization)
            for key in TuryMessages.keys + TuryLibraryErrorKeys.all {
                let text = bundle.localizedString(forKey: key, value: nil, table: nil)
                #expect(text != key, "\(key) missing in \(localization)")
                #expect(!text.isEmpty, "\(key) empty in \(localization)")
            }
        }
    }

    @Test("a format has the same placeholders in every language (positional, so a translation may reorder them)", arguments: TuryMessages.keys)
    func placeholders(key: String) throws {
        let found = try TuryMessages.localizations.map { localization in
            try lproj(localization).localizedString(forKey: key, value: nil, table: nil)
                .matches(of: /%\d\$(?:lld|@)/).map { String($0.output) }.sorted()
        }
        #expect(Set(found.map { $0.joined(separator: ",") }).count == 1, "\(key): \(found)")
    }

    @Test("a locale reads its language, and English when the package does not have it", arguments: [
        ("pt-BR", "pt-BR"), ("pt-PT", "pt"), ("pt-AO", "pt"), ("es-AR", "es"), ("es-ES", "es"),
        ("en-GB", "en"), ("en-US", "en"), ("de-DE", "de"), ("de-AT", "de"), ("fr-CA", "fr"), ("it-IT", "en"), ("ja-JP", "en"),
    ])
    func localizationOfLocale(identifier: String, expected: String) {
        #expect(TuryMessages.localization(for: Locale(identifier: identifier)) == expected)
    }

    @Test("resolved(for:) gives the words of the locale's language")
    func resolvedForLocale() {
        #expect(TuryMessages.resolved(for: Locale(identifier: "pt-PT")).common.cancel == "Cancelar")
        #expect(TuryMessages.resolved(for: Locale(identifier: "pt-BR")).common.back == "Voltar")
        #expect(TuryMessages.resolved(for: Locale(identifier: "es-AR")).common.cancel == "Cancelar")
        #expect(TuryMessages.resolved(for: Locale(identifier: "es-AR")).common.back == "Atrás")
        #expect(TuryMessages.resolved(for: Locale(identifier: "de-DE")).common.back == "Zurück")
        #expect(TuryMessages.resolved(for: Locale(identifier: "fr-FR")).common.back == "Retour")
        #expect(TuryMessages.resolved(for: Locale(identifier: "it-IT")).protected.denied == "You do not have permission to do this")
    }

    @Test("a function label fills its format in each language")
    func functions() {
        let english = TuryMessages.resolved(for: Locale(identifier: "en"))
        let portuguese = TuryMessages.resolved(for: Locale(identifier: "pt-BR"))
        let spanish = TuryMessages.resolved(for: Locale(identifier: "es"))
        #expect(english.carousel.slide(index: 2, total: 5) == "Slide 2 of 5")
        #expect(portuguese.carousel.slide(index: 2, total: 5) == "Slide 2 de 5")
        #expect(english.stepper.step(index: 1, total: 3) == "Step 1 of 3")
        #expect(portuguese.stepper.step(index: 1, total: 3) == "Etapa 1 de 3")
        #expect(english.tag.remove("Pending") == "Remove Pending")
        #expect(english.dateRangeInput.range(from: "1 May", to: "9 May") == "1 May to 9 May")
        #expect(spanish.rating.value(value: "3", max: 5) == "3 de 5 estrellas")
        #expect(english.passwordInput.rules.minLength(8) == "At least 8 characters")
        #expect(english.actionImpact.remainder(3) == "+3 more")
    }

    @Test("an app changes one label and keeps the rest")
    func partialOverride() {
        let base = TuryMessages.resolved(for: Locale(identifier: "pt-BR"))
        var labels = base
        labels.common.cancel = "Fechar"
        labels.carousel.slideFormat = "%1$lld/%2$lld"
        #expect(labels.common.cancel == "Fechar")
        #expect(labels.common.back == base.common.back)
        #expect(labels.carousel.slide(index: 1, total: 4) == "1/4")
        #expect(labels.loader == base.loader)
    }

    @Test("one reference wide, copied on write: a change never reaches another copy")
    func copyOnWrite() {
        // A view holds `@Environment(\.turyMessages)` inline; 3.6 KB of strings per component overflowed an
        // iPhone's main-thread stack in a Debug page (2026-11-23).
        #expect(MemoryLayout<TuryMessages>.size == MemoryLayout<AnyObject>.size)
        let base = TuryMessages.resolved(for: Locale(identifier: "pt-BR"))
        var changed = base
        #expect(changed == base)
        changed.common.cancel = "Fechar"
        #expect(base.common.cancel == "Cancelar")
        #expect(changed.common.cancel == "Fechar")
        #expect(changed != base)
        changed.common.cancel = base.common.cancel
        #expect(changed == base)
        #expect(TuryMessages.resolved(for: Locale(identifier: "pt-BR")).common.cancel == "Cancelar")
    }
}
