package com.turystack.nativei18n

import java.io.File
import java.util.Locale

/**
 * The package's resource files as a JVM test reads them: it cannot load resources, so it reads the XML the build packs.
 * The plural categories come from ICU4J, the CLDR rules android.icu carries on a device.
 */
internal object ResourceFiles {
    init {
        TuryPluralCategory.rules = { locale, count -> com.ibm.icu.text.PluralRules.forLocale(locale).select(count.toDouble()) }
    }

    private fun unescape(text: String) = text.replace("\\'", "'").replace("\\\"", "\"").replace("&amp;", "&")

    /** Each `<string>` of a folder (`values-pt`), by resource name. */
    fun strings(folder: String): Map<String, String> =
        Regex("""<string name="([^"]+)"[^>]*>(.*?)</string>""")
            .findAll(File("src/main/res/$folder/tury_labels.xml").readText())
            .associate { it.groupValues[1] to unescape(it.groupValues[2]) }

    /** Each `<plurals>` of a folder, by resource name: its items by category. */
    fun plurals(folder: String): Map<String, Map<TuryPluralCategory, String>> =
        Regex("""<plurals name="([^"]+)">(.*?)</plurals>""", RegexOption.DOT_MATCHES_ALL)
            .findAll(File("src/main/res/$folder/tury_labels.xml").readText())
            .associate { plural ->
                plural.groupValues[1] to Regex("""<item quantity="([a-z]+)">(.*?)</item>""").findAll(plural.groupValues[2])
                    .associate { TuryPluralCategory.fromKeyword(it.groupValues[1])!! to unescape(it.groupValues[2]) }
            }

    /** The resource name of each string id. */
    val stringNames: Map<Int, String> = R.string::class.java.fields.associate { it.getInt(null) to it.name }

    /** The resource name of each plurals id. */
    val pluralNames: Map<Int, String> = R.plurals::class.java.fields.associate { it.getInt(null) to it.name }

    /** What `TuryMessages.from` and `TuryWords.from` read for a folder: its plurals' forms and its strings. */
    fun quantities(folder: String): (Int) -> Map<TuryPluralCategory, String> {
        val file = plurals(folder)
        return { id -> file.getValue(pluralNames.getValue(id)) }
    }

    fun text(folder: String): (Int) -> String {
        val file = strings(folder)
        return { id -> file.getValue(stringNames.getValue(id)) }
    }

    fun labels(locale: Locale, folder: String): TuryMessages = TuryMessages.from(locale, quantities(folder), text(folder))

    fun words(locale: Locale, folder: String): TuryWords = TuryWords.from(locale, quantities(folder), text(folder))
}
