package com.turystack.nativei18n

import android.content.Context
import java.util.Locale

/**
 * Words by key, for text no component owns: an enum value's label (`order.enums.OrderStatus.shipped`), a validation
 * message (`transfer.rowError.too_small`), the label of a value the build does not know (`molda.enums.unknown`). The
 * app registers its own words; a key it has none for reads the package's (every [TuryMessages] key,
 * `transfer.rowError.<code>` included, and every library error key), then nothing.
 *
 * A resource name cannot hold a dot, so the app's words come in by key, per language: from a JSON asset, a remote
 * catalogue or its own code. A later registration wins over an earlier one. Once, in `Application.onCreate`:
 *
 * ```kotlin
 * TuryWords.register("pt-BR", mapOf("order.enums.OrderStatus.shipped" to "Enviado"))
 * TuryWords.install(this, locale)   // the package's words in the locale's language; null: the context's
 * ```
 *
 * A counted text reads through [text] with a count, in the form the count takes in the locale's language: a registered
 * ICU plural message (the web's words, as they are), or the package's `<plurals>`:
 *
 * ```kotlin
 * TuryWords.register("en", mapOf("orders.count" to "{count, plural, =0 {No orders} one {# order} other {# orders}}"))
 * TuryWords.current.text("orders.count", count = orders.size)
 * ```
 *
 * Molda's generated `label` and `message` (`nativeI18n = true`) read [current].
 */
class TuryWords private constructor(
    /** The locale the words are for. */
    val locale: Locale,
    /** The package's words in [locale]'s language, by key. */
    private val library: Map<String, String>,
    /** The package's counted words in [locale]'s language (react-i18n's counted labels), by key. */
    private val libraryPlurals: Map<String, TuryPlural> = emptyMap(),
) {
    /**
     * The words of [key]: the app's in its best match for [locale] (pt-PT reads pt-BR when that is all the app has,
     * English when the app has neither), else the package's, else null. A key with a number keeps its format
     * (`carousel.slide` reads "Slide %1$d of %2$d"); fill it through [TuryMessages].
     */
    fun text(key: String): String? = Registry.text(key, locale) ?: library[key]

    /** [text], so the words pass where a `(String) -> String?` lookup is asked for. */
    operator fun invoke(key: String): String? = text(key)

    /**
     * The counted words of [key] for [count], in the form [count] takes in [locale]'s language (CLDR: `one` is 1 in
     * English, 0 and 1 in Brazilian Portuguese), the count written in: the app's, else the package's (react-i18n's
     * counted labels, `transfer.previewRows`), else null.
     *
     * A registered word is an ICU plural message (`{count, plural, one {# order} other {# orders}}`, `=0` for an exact
     * count) or a format with the count as its one argument (`%d orders`). Never `if (count == 1) … else …`: that knows
     * English's two forms only.
     */
    fun text(key: String, count: Int): String? =
        Registry.text(key, locale)?.let { counted(it, count, locale) } ?: libraryPlurals[key]?.invoke(count)

    /** [text] with a count. */
    operator fun invoke(key: String, count: Int): String? = text(key, count)

    companion object {
        /**
         * The words generated code reads. [install] sets them; until then they are the app's registered words in
         * English, without the package's.
         */
        @Volatile
        var current: TuryWords = TuryWords(Locale.ENGLISH, emptyMap())

        /** Reads the package's words for [locale] (null: the context's language) and makes them [current]. */
        fun install(context: Context, locale: Locale? = null): TuryWords = fromResources(context, locale).also { current = it }

        /**
         * The words for [locale], the package's read from its resources: `values-pt` for any Portuguese, `values-es`
         * for any Spanish, `values-fr` and `values-de` likewise, English otherwise (null: the context's own configuration).
         */
        fun fromResources(context: Context, locale: Locale? = null): TuryWords {
            val resources = context.turyResources(locale)
            val resolved = locale ?: resources.configuration.locales[0]
            return from(resolved, resources.turyQuantities(resolved)) { resources.getString(it) }
        }

        /**
         * The words for [locale], the package's read as [TuryMessages.from] reads them: a text through [text], one call
         * per string resource; a counted text's forms through [quantities], one call per plurals resource.
         */
        fun from(locale: Locale, quantities: (Int) -> Map<TuryPluralCategory, String>, text: (Int) -> String): TuryWords =
            TuryWords(
                locale,
                (TuryMessages.resources + TuryLibraryErrors.resources).mapValues { (_, resource) -> text(resource) },
                TuryMessages.plurals.mapValues { (_, resource) ->
                    val (forms, zero) = resource
                    TuryPlural(quantities(forms), zero?.let { mapOf(0 to text(it)) } ?: emptyMap(), locale)
                },
            )

        /** A registered word filled with [count]: an ICU plural message by the count's form, else a format. */
        internal fun counted(words: String, count: Int, locale: Locale): String =
            TuryPlural.parse(words, locale)?.invoke(count) ?: TuryPlural.fill(words, count, locale)

        /** Registers the app's words of one language (`pt-BR`, `pt`, `en`), by key. */
        fun register(localization: String, words: Map<String, String>) {
            Registry.add(localization, words)
        }

        /** Forgets every registration. */
        fun unregisterAll() {
            Registry.reset()
        }

        /**
         * The best of [localizations] for [locale]: the same language tag, else the first of the same language, else
         * English, else none.
         */
        internal fun localization(locale: Locale, localizations: Collection<String>): String? {
            val tags = localizations.map { it to Locale.forLanguageTag(it) }
            return tags.firstOrNull { (_, candidate) -> candidate.toLanguageTag().equals(locale.toLanguageTag(), ignoreCase = true) }?.first
                ?: tags.firstOrNull { (_, candidate) -> candidate.language == locale.language }?.first
                ?: tags.firstOrNull { (_, candidate) -> candidate.language == Locale.ENGLISH.language }?.first
        }
    }

    /** The app's registrations, in order. */
    private object Registry {
        private val lock = Any()
        private var registrations: List<Pair<String, Map<String, String>>> = emptyList()

        fun add(localization: String, words: Map<String, String>) {
            synchronized(lock) { registrations = registrations + (localization to words.toMap()) }
        }

        fun reset() {
            synchronized(lock) { registrations = emptyList() }
        }

        /** The app's words of [key] for [locale]: the latest registration of its best localization that has them. */
        fun text(key: String, locale: Locale): String? {
            val registrations = synchronized(lock) { registrations }
            val localization = localization(locale, registrations.map { it.first }.distinct()) ?: return null
            return registrations.lastOrNull { (registered, words) -> registered == localization && key in words }?.second?.get(key)
        }
    }
}
