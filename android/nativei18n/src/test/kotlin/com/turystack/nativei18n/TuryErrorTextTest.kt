package com.turystack.nativei18n

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test
import java.io.File

class TuryErrorTextTest {
    private class NetworkDown : Exception()

    private val english = TuryErrorText.English

    @Test
    fun `a code's prefix is its namespace, a code with none is the app's`() {
        assertEquals("access.errors.forbidden", TuryErrorText.keyOf("access.forbidden"))
        assertEquals("iam.errors.not_found", TuryErrorText.keyOf("iam.not_found"))
        assertEquals("rate_limit.errors.exceeded", TuryErrorText.keyOf("rate_limit.exceeded"))
        assertEquals("app.errors.forbidden", TuryErrorText.keyOf("FORBIDDEN"))
        assertEquals("database.errors.a.b", TuryErrorText.keyOf("database.a.b"))
    }

    @Test
    fun `English is the resource file`() {
        val file = Regex("""<string name="(tury_error_[a-z0-9_]+)"[^>]*>(.*?)</string>""")
            .findAll(File("src/main/res/values/tury_labels.xml").readText())
            .associate { it.groupValues[1] to it.groupValues[2].replace("\\'", "'") }
        val names: Map<Int, String> = R.string::class.java.fields.associate { it.getInt(null) to it.name }
        assertEquals(file.keys, TuryLibraryErrors.resources.values.map { names.getValue(it) }.toSet())
        for ((key, id) in TuryLibraryErrors.resources) {
            assertEquals(key, file.getValue(names.getValue(id)), TuryLibraryErrors.English.getValue(key))
        }
    }

    @Test
    fun `an API exception reads its code's words, a code with none its message, the rest unexpected`() {
        assertEquals("You do not have permission to do this.", english(TuryApiError("access.forbidden", "Forbidden resource")))
        assertEquals("Card declined", english(TuryApiError("billing.card_declined", "Card declined")))
        assertEquals("Something went wrong. Try again.", english(NetworkDown()))
        assertEquals("Something went wrong. Try again.", english(null))
    }

    @Test
    fun `an app adds its own codes, with their metadata filled in`() {
        val errorText = english.adding(mapOf("iam.errors.too_many" to "At most {max} members"))
        assertEquals("At most 5 members", errorText(TuryApiError("iam.too_many", "too many", mapOf("max" to "5"))))
    }

    @Test
    fun `a verdict is null while allowed, its code's words, unprocessable for none`() {
        assertNull(english.reasonOf(allowed = true, reason = "access.forbidden"))
        assertEquals("You do not have permission to do this.", english.reasonOf(allowed = false, reason = "access.forbidden"))
        assertEquals("This cannot be done right now.", english.reasonOf(allowed = false, reason = "billing.unknown"))
        assertEquals("This cannot be done right now.", english.reasonOf(allowed = false, reason = null))
    }

    @Test
    fun `a denial code is denied, anything else stays a failure`() {
        assertEquals("You do not have permission to do this.", english.denied(TuryApiError("access.forbidden", "")))
        assertEquals("Forbidden", english.denied(TuryApiError("FORBIDDEN", "Forbidden")))
        assertNull(english.denied(TuryApiError("database.duplicate_key", "")))
        assertNull(english.denied(NetworkDown()))
        val app = english.adding(emptyMap(), denialCodes = setOf("iam.out_of_scope"))
        assertEquals("Out of scope", app.denied(TuryApiError("iam.out_of_scope", "Out of scope")))
    }
}
