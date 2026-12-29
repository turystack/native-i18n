package com.turystack.nativei18n

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Locale

/**
 * Counted text: react-i18n's counted labels from the `<plurals>` files, the app's ICU plural messages through
 * [TuryWords.text] with a count, and the same cases as the Swift `TuryPluralTests`. The categories are ICU4J's here
 * ([ResourceFiles]); android.icu's on a device.
 */
class TuryPluralTest {
    private val english = ResourceFiles.labels(Locale.ENGLISH, "values")
    private val portuguese = ResourceFiles.labels(Locale.forLanguageTag("pt-BR"), "values-pt")
    private val spanish = ResourceFiles.labels(Locale.forLanguageTag("es"), "values-es")

    @After
    fun forget() {
        TuryWords.unregisterAll()
    }

    @Test
    fun `a count's category follows the language's CLDR rules`() {
        val cases = listOf(
            Triple("en", 0, TuryPluralCategory.Other), Triple("en", 1, TuryPluralCategory.One), Triple("en", 2, TuryPluralCategory.Other),
            Triple("pt-BR", 0, TuryPluralCategory.One), Triple("pt-BR", 1, TuryPluralCategory.One), Triple("pt-BR", 1_000_000, TuryPluralCategory.Many),
            Triple("pt-PT", 0, TuryPluralCategory.Other), Triple("es", 1_000_000, TuryPluralCategory.Many),
            Triple("ru", 21, TuryPluralCategory.One), Triple("ru", 22, TuryPluralCategory.Few), Triple("ru", 25, TuryPluralCategory.Many),
            Triple("ar", 2, TuryPluralCategory.Two), Triple("ar", 11, TuryPluralCategory.Many),
        )
        for ((tag, count, expected) in cases) assertEquals("$tag $count", expected, TuryPluralCategory.of(count, Locale.forLanguageTag(tag)))
    }

    @Test
    fun `react-i18n's counted labels pick their form by the count's category, 0 by its own form where it has one`() {
        assertEquals(TuryMessages.English, english)
        assertEquals("First row", english.transfer.previewRows(1))
        assertEquals("No rows", english.transfer.previewRows(0))
        assertEquals("First 25 rows", english.transfer.previewRows(25))
        assertEquals("First 1,000,000 rows", english.transfer.previewRows(1_000_000))
        assertEquals("1 with a warning", english.transfer.previewWarnings(1))
        assertEquals("3 with warnings", english.transfer.previewWarnings(3))
        assertEquals("Notifications", english.notifications.trigger(0))
        assertEquals("Notifications, 1 unread", english.notifications.trigger(1))

        assertEquals("Nenhuma linha", portuguese.transfer.previewRows(0))
        assertEquals("Primeira linha", portuguese.transfer.previewRows(1))
        assertEquals("Primeiras 2 linhas", portuguese.transfer.previewRows(2))
        assertEquals("Primeiras 1.000.000 linhas", portuguese.transfer.previewRows(1_000_000))
        assertEquals("Notificações", portuguese.notifications.trigger(0))
        assertEquals("Notificações, 1 não lida", portuguese.notifications.trigger(1))
        assertEquals("Notificações, 4 não lidas", portuguese.notifications.trigger(4))

        assertEquals("Primera fila", spanish.transfer.previewRows(1))
        assertEquals("Primeras 1.000.000 filas", spanish.transfer.previewRows(1_000_000))
        assertEquals("Notificaciones, 1 no leída", spanish.notifications.trigger(1))
        assertEquals("Notificaciones, 2 no leídas", spanish.notifications.trigger(2))

        val french = ResourceFiles.labels(Locale.FRENCH, "values-fr")
        assertEquals("Aucune ligne", french.transfer.previewRows(0))
        assertEquals("Première ligne", french.transfer.previewRows(1))
        assertEquals("25 premières lignes", french.transfer.previewRows(25))
        // French gives 0 to `one`, and 1000000 to `many`, which reads as `other`.
        assertEquals("0 sélectionné", french.bulkActions.selected(0))
        assertTrue(french.bulkActions.selected(1_000_000).endsWith(" sélectionnés"))

        val german = ResourceFiles.labels(Locale.GERMAN, "values-de")
        assertEquals("Keine Zeilen", german.transfer.previewRows(0))
        assertEquals("Erste Zeile", german.transfer.previewRows(1))
        assertEquals("Erste 1.000.000 Zeilen", german.transfer.previewRows(1_000_000))
        assertEquals("Benachrichtigungen, 1 ungelesen", german.notifications.trigger(1))
    }

    @Test
    fun `an app replaces a counted label's forms and keeps the rest`() {
        val forms = TuryPlural(
            mapOf(TuryPluralCategory.One to "Just one", TuryPluralCategory.Other to "%1\$d lines"),
            mapOf(0 to "Nothing"),
            Locale.ENGLISH,
        )
        val labels = english.copy(transfer = english.transfer.copy(previewRowsForms = forms))
        assertEquals("Nothing", labels.transfer.previewRows(0))
        assertEquals("Just one", labels.transfer.previewRows(1))
        assertEquals("7 lines", labels.transfer.previewRows(7))
        assertEquals(english.transfer.previewWarnings(2), labels.transfer.previewWarnings(2))
        assertEquals("First row", english.transfer.previewRows(1))
    }

    @Test
    fun `the package's counted words, by key, in the form the count takes in the locale`() {
        val en = ResourceFiles.words(Locale.ENGLISH, "values")
        val pt = ResourceFiles.words(Locale.forLanguageTag("pt-BR"), "values-pt")
        assertEquals("First row", en.text("transfer.previewRows", 1))
        assertEquals("No rows", en.text("transfer.previewRows", 0))
        assertEquals("Nenhuma linha", pt.text("transfer.previewRows", 0))
        assertEquals("Primeira linha", pt("transfer.previewRows", 1))
        assertEquals("Notificaciones", ResourceFiles.words(Locale.forLanguageTag("es"), "values-es").text("notifications.trigger", 0))
        assertNull(en.text("orders.count", 2))
    }

    @Test
    fun `the app's words - an ICU plural message, in its best localization, with the reader's rules`() {
        TuryWords.register("en", mapOf("orders.count" to "{count, plural, =0 {No orders} one {# order} other {# orders}}"))
        TuryWords.register("pt-BR", mapOf("orders.count" to "{count, plural, one {# pedido} other {# pedidos}}"))
        TuryWords.register("ru", mapOf("orders.count" to "{count, plural, one {# заказ} few {# заказа} many {# заказов} other {# заказа}}"))
        val en = ResourceFiles.words(Locale.ENGLISH, "values")
        val pt = ResourceFiles.words(Locale.forLanguageTag("pt-BR"), "values-pt")
        val ru = ResourceFiles.words(Locale.forLanguageTag("ru"), "values")

        assertEquals("No orders", en.text("orders.count", 0))
        assertEquals("1 order", en.text("orders.count", 1))
        assertEquals("12 orders", en.text("orders.count", 12))
        assertEquals("0 pedido", pt.text("orders.count", 0))
        assertEquals("2 pedidos", pt.text("orders.count", 2))
        assertEquals("21 заказ", ru.text("orders.count", 21))
        assertEquals("22 заказа", ru.text("orders.count", 22))
        assertEquals("25 заказов", ru.text("orders.count", 25))
        // German: the app has none, so its English.
        assertEquals("1 order", ResourceFiles.words(Locale.GERMANY, "values").text("orders.count", 1))

        TuryWords.register("en", mapOf("files.count" to "%d files", "transfer.previewRows" to "{rows, plural, one {Row} other {# rows}}"))
        assertEquals("3 files", en.text("files.count", 3))
        assertEquals("Row", en.text("transfer.previewRows", 1))
        assertEquals("Primeira linha", pt.text("transfer.previewRows", 1))
    }

    @Test
    fun `an ICU message - text around the block, quotes, exact counts, and anything else is not a plural`() {
        val around = TuryPlural.parse("You have {n, plural, one {# new message} other {# new messages}}, 100% read.", Locale.ENGLISH)!!
        assertEquals("You have 1 new message, 100% read.", around(1))
        assertEquals("You have 4 new messages, 100% read.", around(4))

        val quoted = TuryPlural.parse("{n, plural, =1 {Exactly '#'1} other {It''s # '{items}'}}", Locale.ENGLISH)!!
        assertEquals("Exactly #1", quoted(1))
        assertEquals("It's 3 {items}", quoted(3))

        assertNull(TuryPlural.parse("Hello", Locale.ENGLISH))
        assertNull(TuryPlural.parse("{n, plural, one {# item}}", Locale.ENGLISH))
        assertNull(TuryPlural.parse("{n, plural, one {# of {total}} other {# of {total}}}", Locale.ENGLISH))
        assertNull(TuryPlural.parse("{n, select, a {A} other {B}}", Locale.ENGLISH))
        assertNull(TuryPlural.parse("{n, plural, other {#}} and {m, plural, other {#}}", Locale.ENGLISH))
    }
}
