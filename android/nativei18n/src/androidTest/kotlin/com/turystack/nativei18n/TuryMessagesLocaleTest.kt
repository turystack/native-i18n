package com.turystack.nativei18n

import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import org.junit.Assert.assertEquals
import org.junit.Test
import org.junit.runner.RunWith
import java.util.Locale

/** The labels follow the locale asked for, as Android picks the resource folder: only a device loads resources. */
@RunWith(AndroidJUnit4::class)
class TuryMessagesLocaleTest {
    private val context = InstrumentationRegistry.getInstrumentation().targetContext

    private fun labels(tag: String) = TuryMessages.fromResources(context, Locale.forLanguageTag(tag))

    @Test
    fun aLocaleReadsItsLanguage() {
        assertEquals("Voltar", labels("pt-BR").common.back)
        assertEquals("Voltar", labels("pt-PT").common.back)
        assertEquals("Atrás", labels("es-AR").common.back)
        assertEquals("Atrás", labels("es-ES").common.back)
        assertEquals("Retour", labels("fr-CA").common.back)
        assertEquals("Zurück", labels("de-AT").common.back)
        assertEquals("Back", labels("en-GB").common.back)
    }

    @Test
    fun aLanguageThePackageDoesNotHaveReadsEnglish() {
        // The counted texts keep the reader's locale (its rules, its digits), so the labels are not equal as a whole.
        for (tag in listOf("it-IT", "ja-JP")) {
            assertEquals(TuryMessages.English.common, labels(tag).common)
            assertEquals(TuryMessages.English.camera, labels(tag).camera)
            assertEquals("First 25 rows", labels(tag).transfer.previewRows(25))
        }
    }

    @Test
    fun errorWordsFollowTheLocaleToo() {
        val error = TuryApiError("access.forbidden", "Forbidden")
        assertEquals("Você não tem permissão para fazer isto.", TuryErrorText.fromResources(context, Locale.forLanguageTag("pt-PT"))(error))
        assertEquals("No tienes permiso para hacer esto.", TuryErrorText.fromResources(context, Locale.forLanguageTag("es-AR"))(error))
        assertEquals("Sie haben keine Berechtigung dafür.", TuryErrorText.fromResources(context, Locale.forLanguageTag("de-DE"))(error))
        assertEquals(TuryErrorText.English, TuryErrorText.fromResources(context, Locale.forLanguageTag("it-IT")))
    }
}
