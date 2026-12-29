import Foundation
@testable import NativeI18n
import Testing

@Suite("TuryErrorText")
struct TuryErrorTextTests {
    private struct NetworkDown: Error {}

    private let english = TuryErrorText.resolved(for: Locale(identifier: "en"))
    private let portuguese = TuryErrorText.resolved(for: Locale(identifier: "pt-BR"))

    @Test("a code's prefix is its namespace; a code with none is the app's", arguments: [
        ("access.forbidden", "access.errors.forbidden"),
        ("iam.not_found", "iam.errors.not_found"),
        ("rate_limit.exceeded", "rate_limit.errors.exceeded"),
        ("FORBIDDEN", "app.errors.forbidden"),
        ("database.a.b", "database.errors.a.b"),
    ])
    func keyOfCode(code: String, key: String) {
        #expect(TuryErrorText.key(of: code) == key)
    }

    @Test("an API exception reads its code's words, in the locale's language")
    func libraryCode() {
        let error = TuryApiError(code: "access.forbidden", message: "Forbidden resource")
        #expect(english(error) == "You do not have permission to do this.")
        #expect(portuguese(error) == "Você não tem permissão para fazer isto.")
        #expect(TuryErrorText.resolved(for: Locale(identifier: "es-AR"))(error) == "No tienes permiso para hacer esto.")
    }

    @Test("a code with no words shows the API's message, never the key")
    func unknownCode() {
        let error = TuryApiError(code: "billing.card_declined", message: "Card declined")
        #expect(english(error) == "Card declined")
    }

    @Test("what is not an API exception reads unexpected")
    func notAnException() {
        #expect(english(NetworkDown()) == "Something went wrong. Try again.")
        #expect(english(nil) == "Something went wrong. Try again.")
        #expect(portuguese(NetworkDown()) == "Algo deu errado. Tente novamente.")
    }

    @Test("an app adds its own codes, with their metadata filled in")
    func appCodes() {
        let errorText = english.adding(["iam.errors.too_many": "At most {max} members"])
        let error = TuryApiError(code: "iam.too_many", message: "too many", metadata: ["max": "5"])
        #expect(errorText(error) == "At most 5 members")
        #expect(errorText(TuryApiError(code: "access.forbidden", message: "")) == "You do not have permission to do this.")
    }

    @Test("a verdict: nil while allowed, its code's words, unprocessable for none")
    func reasonOf() {
        #expect(english.reasonOf(allowed: true, reason: "access.forbidden") == nil)
        #expect(english.reasonOf(allowed: false, reason: "access.forbidden") == "You do not have permission to do this.")
        #expect(english.reasonOf(allowed: false, reason: "billing.unknown") == "This cannot be done right now.")
        #expect(english.reasonOf(allowed: false, reason: nil) == "This cannot be done right now.")
    }

    @Test("a denial code is denied, with its words; anything else stays a failure")
    func denied() {
        #expect(english.denied(TuryApiError(code: "access.forbidden", message: "")) == "You do not have permission to do this.")
        #expect(english.denied(TuryApiError(code: "FORBIDDEN", message: "Forbidden")) == "Forbidden")
        #expect(english.denied(TuryApiError(code: "database.duplicate_key", message: "")) == nil)
        #expect(english.denied(NetworkDown()) == nil)
        let app = english.adding([:], denialCodes: ["iam.out_of_scope"])
        #expect(app.denied(TuryApiError(code: "iam.out_of_scope", message: "Out of scope")) == "Out of scope")
    }
}
