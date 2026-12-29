package com.turystack.nativei18n

import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertSame
import org.junit.Test
import java.util.Locale

/**
 * The words by key against the resource files themselves, as [TuryMessagesTest] reads them: a JVM test cannot load
 * resources, so [TuryWords.from] reads the XML the build packs.
 */
class TuryWordsTest {
    private fun words(locale: Locale, folder: String): TuryWords = ResourceFiles.words(locale, folder)

    private val english = words(Locale.ENGLISH, "values")
    private val portuguese = words(Locale.forLanguageTag("pt-BR"), "values-pt")
    private val spanish = words(Locale.forLanguageTag("es-AR"), "values-es")

    @After
    fun forget() {
        TuryWords.unregisterAll()
    }

    @Test
    fun `the package's words, by key, in the locale's language`() {
        assertEquals("Too short or too small", english.text("transfer.rowError.too_small"))
        assertEquals("Curto ou pequeno demais", portuguese.text("transfer.rowError.too_small"))
        assertEquals("Other", english.text("molda.enums.unknown"))
        assertEquals("Outro", portuguese.text("molda.enums.unknown"))
        assertEquals("Otro", spanish.text("molda.enums.unknown"))
        assertEquals("Cancelar", portuguese.text("common.cancel"))
        assertEquals("You do not have permission to do this.", english.text("access.errors.forbidden"))
        assertNull(english.text("order.enums.OrderStatus.shipped"))
    }

    @Test
    fun `the app's words win, by its best localization, and fall back to the package's, then to nothing`() {
        TuryWords.register("en", mapOf("order.enums.OrderStatus.shipped" to "Shipped", "molda.enums.unknown" to "Something else"))
        TuryWords.register("pt-BR", mapOf("order.enums.OrderStatus.shipped" to "Enviado"))

        assertEquals("Enviado", portuguese("order.enums.OrderStatus.shipped"))
        assertEquals("Outro", portuguese("molda.enums.unknown"))
        assertEquals("Enviado", words(Locale.forLanguageTag("pt-PT"), "values-pt").text("order.enums.OrderStatus.shipped"))
        assertEquals("Something else", english.text("molda.enums.unknown"))
        // Spanish: the app has none, so its English; the package has Spanish.
        assertEquals("Shipped", spanish.text("order.enums.OrderStatus.shipped"))
        assertEquals(TuryMessages.English.transfer.rowError("too_small"), english.text("transfer.rowError.too_small"))
        assertNull(portuguese.text("order.enums.OrderStatus.placed"))

        TuryWords.register("pt-BR", mapOf("order.enums.OrderStatus.shipped" to "Despachado"))
        assertEquals("Despachado", portuguese.text("order.enums.OrderStatus.shipped"))
        TuryWords.unregisterAll()
        assertNull(portuguese.text("order.enums.OrderStatus.shipped"))
    }

    @Test
    fun `current is what generated code reads, and has only the app's words until installed`() {
        TuryWords.register("en", mapOf("order.enums.OrderStatus.shipped" to "Shipped"))
        val before = TuryWords.current
        assertEquals("Shipped", before.text("order.enums.OrderStatus.shipped"))
        assertNull(before.text("molda.enums.unknown"))

        TuryWords.current = portuguese
        assertSame(portuguese, TuryWords.current)
        assertEquals("Outro", TuryWords.current.text("molda.enums.unknown"))
        TuryWords.current = before
    }

    @Test
    fun `transfer rowError reads a code's own words, and the format for any other`() {
        val labels = ResourceFiles.labels(Locale.forLanguageTag("pt-BR"), "values-pt")
        assertEquals("Curto ou pequeno demais", labels.transfer.rowError("too_small"))
        assertEquals("Data e hora inválidas", labels.transfer.rowError("invalid_datetime"))
        assertEquals("Não foi possível processar (booking_code_taken)", labels.transfer.rowError("booking_code_taken"))
        assertEquals("Not valid", TuryMessages.English.transfer.rowError("invalid"))
        assertEquals("Outro", labels.molda.enums.unknown)
    }

    @Test
    fun `a locale picks the same tag, then the same language, then English`() {
        val registered = listOf("en", "pt-BR", "es")
        assertEquals("pt-BR", TuryWords.localization(Locale.forLanguageTag("pt-BR"), registered))
        assertEquals("pt-BR", TuryWords.localization(Locale.forLanguageTag("pt-PT"), registered))
        assertEquals("es", TuryWords.localization(Locale.forLanguageTag("es-AR"), registered))
        assertEquals("en", TuryWords.localization(Locale.GERMANY, registered))
        assertNull(TuryWords.localization(Locale.GERMANY, listOf("pt")))
    }
}
