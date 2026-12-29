package com.turystack.nativei18n

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.util.Locale

/**
 * The labels against the resource files themselves: a JVM test cannot load resources, so it reads the XML, which is
 * what the build packs.
 */
class TuryMessagesTest {
    private val english = ResourceFiles.strings("values")
    private val portuguese = ResourceFiles.strings("values-pt")
    private val spanish = ResourceFiles.strings("values-es")
    private val french = ResourceFiles.strings("values-fr")
    private val german = ResourceFiles.strings("values-de")

    /** The resource name of each id `TuryMessages.from` asks for. */
    private val names: Map<Int, String> = ResourceFiles.stringNames

    @Test
    fun `English is the default resource file, field for field`() {
        val asked = mutableSetOf<String>()
        val fromFile =
            TuryMessages.from(Locale.ENGLISH, ResourceFiles.quantities("values")) { id ->
                names.getValue(id).also { asked += it }.let { english.getValue(it) }
            }

        assertEquals(TuryMessages.English, fromFile)
        assertEquals(
            "every label resource is read by TuryMessages",
            english.keys.filter { it.startsWith("tury_label_") }.toSet(),
            asked,
        )
        assertEquals((TuryMessages.resources.values + TuryMessages.plurals.values.mapNotNull { it.second }).map { names.getValue(it) }.toSet(), asked)
    }

    @Test
    fun `every language has every key and the same placeholders`() {
        val placeholder = Regex("%\\d\\\$[ds]")
        for (other in listOf(portuguese, spanish, french, german)) {
            assertEquals(english.keys, other.keys)
            for ((key, text) in english) {
                assertEquals(key, placeholder.findAll(text).map { it.value }.toList(), placeholder.findAll(other.getValue(key)).map { it.value }.toList())
                assertTrue(key, other.getValue(key).isNotBlank())
            }
        }
    }

    @Test
    fun `texts with a number fill it in, in each language`() {
        val en = TuryMessages.English
        assertEquals("3 selected", en.bulkActions.selected(3))
        assertEquals("Slide 2 of 4", en.carousel.slide(index = 2, total = 4))
        assertEquals("Step 1 of 3", en.stepper.step(index = 1, total = 3))
        assertEquals("At least 8 characters", en.passwordInput.rules.minLength(8))
        assertEquals("99+", en.indicator.overflow(99))
        assertEquals("Type DELETE to confirm", en.confirm.typedLabel("DELETE"))
        assertEquals("Remove Pending", en.tag.remove("Pending"))
        assertEquals("1 May to 9 May", en.dateRangeInput.range(from = "1 May", to = "9 May"))
        assertEquals("Copy Email", en.common.copyValue("Email"))

        val pt = ResourceFiles.labels(Locale.forLanguageTag("pt-BR"), "values-pt")
        assertEquals("Slide 2 de 4", pt.carousel.slide(index = 2, total = 4))
        assertEquals("Etapa 1 de 3", pt.stepper.step(index = 1, total = 3))
        assertEquals("Voltar", pt.common.back)
        assertEquals("Você não tem permissão para fazer isso", pt.protected.denied)

        val es = ResourceFiles.labels(Locale.forLanguageTag("es"), "values-es")
        assertEquals("3 de 5 estrellas", es.rating.value(value = "3", max = 5))
        assertEquals("Atrás", es.common.back)

        val fr = ResourceFiles.labels(Locale.FRENCH, "values-fr")
        assertEquals("Retour", fr.common.back)
        assertEquals("2 sur 5 photos", fr.cameraCapture.count(2, 5))
        val de = ResourceFiles.labels(Locale.GERMAN, "values-de")
        assertEquals("Zurück", de.common.back)
        assertEquals("2 von 5 Fotos", de.cameraCapture.count(2, 5))
    }

    @Test
    fun `an app changes one label and keeps the rest`() {
        val base = ResourceFiles.labels(Locale.forLanguageTag("pt-BR"), "values-pt")
        val changed = base.copy(common = base.common.copy(cancel = "Fechar"))
        assertEquals("Fechar", changed.common.cancel)
        assertEquals(base.common.back, changed.common.back)
        assertEquals(base.loader, changed.loader)
    }

    @Test
    fun `every language has every counted key, with the categories of its language`() {
        val english = ResourceFiles.plurals("values")
        for ((folder, locale) in listOf("values" to "en", "values-pt" to "pt-BR", "values-es" to "es", "values-fr" to "fr", "values-de" to "de")) {
            val plurals = ResourceFiles.plurals(folder)
            assertEquals(english.keys, plurals.keys)
            val categories = com.ibm.icu.text.PluralRules.forLocale(Locale.forLanguageTag(locale)).keywords.map { TuryPluralCategory.fromKeyword(it) }.toSet()
            for ((name, forms) in plurals) assertEquals("$name ($folder)", categories, forms.keys)
        }
        assertEquals(TuryMessages.plurals.values.map { ResourceFiles.pluralNames.getValue(it.first) }.toSet(), english.keys)
    }
}
