package com.turystack.nativei18n

import android.content.Context
import androidx.compose.runtime.Immutable
import java.util.Locale

/**
 * What the API answers a refusal with: a catalogue [code] (`access.forbidden`), its [message] and the values its
 * words may name. An app's own error type implements it to be read by [TuryErrorText].
 */
interface TuryApiException {
    val code: String
    val message: String
    val metadata: Map<String, String> get() = emptyMap()
}

/** The plain [TuryApiException], for an app that decodes the body into it. */
class TuryApiError(
    override val code: String,
    override val message: String,
    override val metadata: Map<String, String> = emptyMap(),
) : Exception(message), TuryApiException {
    override fun equals(other: Any?): Boolean =
        other is TuryApiError && other.code == code && other.message == message && other.metadata == metadata

    override fun hashCode(): Int = (code.hashCode() * 31 + message.hashCode()) * 31 + metadata.hashCode()

    override fun toString(): String = "TuryApiError(code=$code, message=$message, metadata=$metadata)"
}

/**
 * The one place an error becomes words, as react-i18n's `useErrorText`.
 *
 * An API exception reads the entry for its code: the prefix is the namespace (`iam.not_found` →
 * `iam.errors.not_found`), and a framework code with no prefix (`FORBIDDEN`) is the app's (`app.errors.forbidden`). A
 * code with no entry shows the API's own message, never the key. What is not an exception at all (a network failure)
 * has no code and reads [unexpected].
 *
 * [reasonOf] reads a verdict's code the same way, for a `disabledReason`; a code with no entry reads
 * [unprocessableEntity] (a business rule saying no), never [unexpected]: nothing failed.
 *
 * The library codes (react-i18n's library-error-messages) ship in en, pt and es; an app adds its own with [adding]:
 * `TuryErrorText.fromResources(context).adding(mapOf("iam.errors.out_of_scope" to getString(R.string.out_of_scope)))`.
 */
@Immutable
data class TuryErrorText(
    /** The words of every known code, by dictionary key (`access.errors.forbidden`). */
    val messages: Map<String, String>,
    /** For an error with no code: "Something went wrong. Try again." */
    val unexpected: String,
    /** For a verdict whose code has no words: "This cannot be done right now." */
    val unprocessableEntity: String,
    /** The codes that mean "you may not see this": a read refused with one is denied. */
    val denialCodes: Set<String> = LibraryDenialCodes,
) {
    /** The same words with the app's added (an app's entry wins over a library's). */
    fun adding(messages: Map<String, String>, denialCodes: Set<String> = emptySet()): TuryErrorText =
        copy(messages = this.messages + messages, denialCodes = this.denialCodes + denialCodes)

    /**
     * The words for an error: its code's entry with its metadata filled in, the API's message when the code has
     * none, [unexpected] when it is not an API exception.
     */
    operator fun invoke(error: Any?): String {
        val exception = error as? TuryApiException ?: return unexpected
        val words = messages[keyOf(exception.code)] ?: return exception.message
        return fill(words, exception.metadata)
    }

    /** A verdict as a `disabledReason`: null while allowed; the words of its code; [unprocessableEntity] otherwise. */
    fun reasonOf(allowed: Boolean, reason: String?): String? {
        if (allowed) return null
        if (reason == null) return unprocessableEntity
        return messages[keyOf(reason)] ?: unprocessableEntity
    }

    /**
     * The words of a refusal, when the error is one (a denial code); null for anything else, which stays a failure.
     * The rule of react-i18n's `useDataOutcomeConfig`.
     */
    fun denied(error: Any?): String? {
        val exception = error as? TuryApiException ?: return null
        return if (exception.code in denialCodes) invoke(exception) else null
    }

    companion object {
        /** The codes of the turystack libraries that mean "you may not see this". */
        val LibraryDenialCodes: Set<String> = setOf("access.forbidden", "FORBIDDEN")

        /** The dictionary key of a code. */
        fun keyOf(code: String): String {
            val separator = code.indexOf('.')
            if (separator == -1) return "app.errors.${code.lowercase(Locale.ROOT)}"
            return "${code.substring(0, separator)}.errors.${code.substring(separator + 1)}"
        }

        /** `{name}` in the words, each replaced by its metadata value; the rest left as it is. */
        internal fun fill(words: String, values: Map<String, String>): String =
            values.entries.fold(words) { text, (name, value) -> text.replace("{$name}", value) }

        /** English, for a screen outside any provider; a unit test holds it equal to the resources. */
        val English: TuryErrorText =
            TuryErrorText(
                messages = TuryLibraryErrors.English,
                unexpected = TuryMessages.English.errorText.unexpected,
                unprocessableEntity = TuryMessages.English.errorText.unprocessableEntity,
            )

        /** The library words in [locale]'s language (null: the context's), English when the package does not have it. */
        fun fromResources(context: Context, locale: Locale? = null): TuryErrorText {
            val resources = context.turyResources(locale)
            return TuryErrorText(
                messages = TuryLibraryErrors.resources.mapValues { (_, id) -> resources.getString(id) },
                unexpected = resources.getString(R.string.tury_label_error_text_unexpected),
                unprocessableEntity = resources.getString(R.string.tury_label_error_text_unprocessable_entity),
            )
        }
    }
}
