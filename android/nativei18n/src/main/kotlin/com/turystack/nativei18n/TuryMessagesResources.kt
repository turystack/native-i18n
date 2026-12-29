package com.turystack.nativei18n

import android.content.Context
import android.content.res.Configuration
import android.content.res.Resources
import android.icu.text.PluralRules
import java.util.Locale

/**
 * The package's resources in a [locale]'s language: `values-pt` for any Portuguese (pt-PT too), `values-es` for any
 * Spanish (es-AR too), `values-fr` and `values-de` likewise, English (`values`) for a language the package does not have. Null keeps the context's own
 * configuration: the device language, or the app's per-app language.
 */
fun Context.turyResources(locale: Locale?): Resources {
    if (locale == null) return resources
    val configuration = Configuration(resources.configuration)
    configuration.setLocale(locale)
    return createConfigurationContext(configuration).resources
}

/**
 * The labels in [locale]'s language (null: the context's), English for a language the package does not have.
 * `TuryProvider` calls it with `TuryFormat.locale`.
 */
fun TuryMessages.Companion.fromResources(context: Context, locale: Locale? = null): TuryMessages {
    val resources = context.turyResources(locale)
    val resolved = locale ?: resources.configuration.locales[0]
    return from(resolved, resources.turyQuantities(resolved)) { resources.getString(it) }
}

/**
 * Each form of a plurals resource, by the CLDR categories of [locale]'s language: the resource read, unformatted, at
 * one whole sample count of each category (android.icu's samples: 1 for `one` in English, 1000000 for `many` in
 * Portuguese). A category with no whole sample reads `other`.
 */
fun Resources.turyQuantities(locale: Locale): (Int) -> Map<TuryPluralCategory, String> {
    val rules = PluralRules.forLocale(locale)
    val samples = rules.keywords.mapNotNull { keyword ->
        val category = TuryPluralCategory.fromKeyword(keyword) ?: return@mapNotNull null
        val sample = rules.getSamples(keyword).firstOrNull { it >= 0 && it % 1.0 == 0.0 && it <= Int.MAX_VALUE } ?: return@mapNotNull null
        category to sample.toInt()
    }
    return { resource -> samples.associate { (category, sample) -> category to getQuantityString(resource, sample) } }
}
