package com.turystack.nativei18n

import androidx.compose.runtime.Immutable
import java.text.NumberFormat
import java.util.Locale

/**
 * A CLDR plural category: which form of a counted text a number takes in a language. English has `one` (1) and
 * `other`; Portuguese (Brazil) gives 0 and 1 to `one`; Russian has `one`, `few`, `many` and `other`.
 */
enum class TuryPluralCategory(val keyword: String) {
    Zero("zero"),
    One("one"),
    Two("two"),
    Few("few"),
    Many("many"),
    Other("other"),
    ;

    companion object {
        /** The category of a CLDR keyword (`"few"`), or null. */
        fun fromKeyword(keyword: String): TuryPluralCategory? = entries.firstOrNull { it.keyword == keyword }

        /** The category [count] takes in [locale]'s language, by the platform's CLDR rules (`android.icu.text.PluralRules`). */
        fun of(count: Int, locale: Locale): TuryPluralCategory = fromKeyword(rules(locale, count)) ?: Other

        /**
         * The CLDR keyword of a count in a locale: android.icu's on a device. A JVM test has no android.icu (its
         * classes are stubs there) and sets ICU4J's, the same rules.
         */
        @Volatile
        internal var rules: (Locale, Int) -> String = { locale, count ->
            android.icu.text.PluralRules.forLocale(locale).select(count.toDouble())
        }
    }
}

/**
 * A counted text: one format per plural category of its language, and the counts that read apart from their
 * category ([exact] `0`, ICU's `=0`). Each form is a format with the count as its one argument (`First %1$d rows`), or
 * no argument at all (`First row`); the count is written for [locale] (`1.000.000` in pt-BR), as iOS writes it.
 *
 * ```kotlin
 * val rows = TuryPlural(mapOf(TuryPluralCategory.One to "First row", TuryPluralCategory.Other to "First %1\$d rows"), locale = Locale.ENGLISH)
 * rows(1)   // "First row"
 * rows(5)   // "First 5 rows"
 * ```
 *
 * [TuryMessages] keeps react-i18n's counted labels as one (`labels.transfer.previewRowsForms`, read through
 * `labels.transfer.previewRows(rows)`); [TuryWords.text] with a count reads the app's.
 */
@Immutable
data class TuryPlural(
    /** The format of each category the language has; `other` is the one every language has. */
    val forms: Map<TuryPluralCategory, String>,
    /** The format of a count that reads apart from its category, by count. */
    val exact: Map<Int, String> = emptyMap(),
    /** The locale whose plural rules pick the category, and the count is written in. */
    val locale: Locale,
) {
    /** The format [count] takes: its exact form, else its category's, else `other`'s. */
    fun form(count: Int): String =
        exact[count] ?: forms[TuryPluralCategory.of(count, locale)] ?: forms[TuryPluralCategory.Other] ?: ""

    /** The text for [count], its form filled with it. */
    operator fun invoke(count: Int): String = fill(form(count), count, locale)

    companion object {
        private val countArgument = Regex("""(?<!%)((?:%%)*)%(?:1\$)?d""")

        /** [format] with the count as its argument (`%1$d` or `%d`), the count written for [locale]. */
        internal fun fill(format: String, count: Int, locale: Locale): String =
            String.format(
                locale,
                format.replace(countArgument) { "${it.groupValues[1]}%1\$s" },
                NumberFormat.getIntegerInstance(locale).format(count.toLong()),
            )

        /**
         * An ICU plural message, as the web writes the app's words (use-intl): `{count, plural, =0 {No orders} one {#
         * order} other {# orders}}`, with text around the block if it has any (`You have {count, plural, …}.`). `#` is
         * the count; `=N` is an exact count; a quote (`'{'`, `''`) is ICU's. Null for anything else: no plural block,
         * two of them, or another argument (`{name}`), which a counted lookup has no value for.
         */
        fun parse(message: String, locale: Locale): TuryPlural? {
            val parsed = TuryIcuPlural.parse(message, count = "%1\$d") ?: return null
            val forms = parsed.keywords.mapKeys { (keyword, _) -> TuryPluralCategory.fromKeyword(keyword) ?: return null }
            if (TuryPluralCategory.Other !in forms) return null
            return TuryPlural(forms, parsed.exact, locale)
        }
    }
}

/** ICU plural messages, read into forms. The same rules as the Swift `TuryICUPlural`. */
internal object TuryIcuPlural {
    data class Parsed(val keywords: Map<String, String>, val exact: Map<Int, String>)

    private val argumentName = Regex("^[A-Za-z_][A-Za-z0-9_]*$")
    private val keyword = Regex("^[a-z]+$")

    /**
     * [message]'s one plural block as formats, `#` written as [count] and `%` as `%%`, the text around the block added
     * to each; null when the message is not one plural block with plain text around it.
     */
    fun parse(message: String, count: String): Parsed? {
        val open = nextBrace(message, 0) ?: return null
        if (message[open] != '{') return null
        val close = matching(message, open) ?: return null
        val prefix = literal(message.substring(0, open), null) ?: return null
        val suffix = literal(message.substring(close + 1), null) ?: return null

        val parts = message.substring(open + 1, close).split(",", limit = 3)
        if (parts.size != 3 || !argumentName.matches(parts[0].trim()) || parts[1].trim() != "plural") return null

        val keywords = mutableMapOf<String, String>()
        val exact = mutableMapOf<Int, String>()
        val branches = parts[2]
        var index = 0
        while (index < branches.length) {
            while (index < branches.length && branches[index].isWhitespace()) index++
            if (index >= branches.length) break
            val start = index
            while (index < branches.length && !branches[index].isWhitespace() && branches[index] != '{') index++
            val selector = branches.substring(start, index)
            while (index < branches.length && branches[index].isWhitespace()) index++
            if (selector.isEmpty() || index >= branches.length || branches[index] != '{') return null
            val end = matching(branches, index) ?: return null
            val text = literal(branches.substring(index + 1, end), count) ?: return null
            val form = prefix + text + suffix
            if (selector.startsWith("=")) {
                exact[selector.drop(1).toIntOrNull() ?: return null] = form
            } else {
                if (!keyword.matches(selector)) return null
                keywords[selector] = form
            }
            index = end + 1
        }
        return if ("other" in keywords) Parsed(keywords, exact) else null
    }

    /** The first unquoted brace at or after [start]. */
    private fun nextBrace(text: String, start: Int): Int? {
        var index = start
        var quoted = false
        while (index < text.length) {
            val character = text[index]
            if (character == '\'') {
                if (index + 1 < text.length && text[index + 1] == '\'') {
                    index += 2
                    continue
                }
                if (quoted) {
                    quoted = false
                } else if (index + 1 < text.length && text[index + 1] in "{}#") {
                    quoted = true
                }
            } else if (!quoted && (character == '{' || character == '}')) {
                return index
            }
            index++
        }
        return null
    }

    /** The unquoted `}` that closes the `{` at [open]. */
    private fun matching(text: String, open: Int): Int? {
        var depth = 0
        var index = open
        while (true) {
            val brace = nextBrace(text, index) ?: return null
            depth += if (text[brace] == '{') 1 else -1
            if (depth == 0) return brace
            index = brace + 1
        }
    }

    /** Plain ICU text as a format: quotes resolved, `%` as `%%`, `#` as [count] (inside a branch); null on an unquoted brace. */
    private fun literal(text: String, count: String?): String? {
        val output = StringBuilder()
        var index = 0
        var quoted = false
        while (index < text.length) {
            val character = text[index]
            when {
                character == '\'' -> {
                    if (index + 1 < text.length && text[index + 1] == '\'') {
                        output.append('\'')
                        index += 2
                        continue
                    }
                    if (quoted) {
                        quoted = false
                    } else if (index + 1 < text.length && text[index + 1] in "{}#") {
                        quoted = true
                    } else {
                        output.append('\'')
                    }
                }
                character == '%' -> output.append("%%")
                !quoted && (character == '{' || character == '}') -> return null
                !quoted && character == '#' && count != null -> output.append(count)
                else -> output.append(character)
            }
            index++
        }
        return output.toString()
    }
}
