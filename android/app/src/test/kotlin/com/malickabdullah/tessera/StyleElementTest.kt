package com.malickabdullah.tessera

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import androidx.test.core.app.ApplicationProvider
import com.malickabdullah.tessera.data.Data
import com.malickabdullah.tessera.engine.ElementStyle
import com.malickabdullah.tessera.engine.Fonts
import com.malickabdullah.tessera.engine.Registry
import com.malickabdullah.tessera.engine.Scene
import com.malickabdullah.tessera.engine.SceneInputs
import com.malickabdullah.tessera.engine.Style
import com.malickabdullah.tessera.engine.withAlpha
import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.time.ZonedDateTime

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], qualifiers = "w411dp-h914dp-420dpi")
class StyleElementTest {
    private val context: Context = ApplicationProvider.getApplicationContext()
    private val design = Registry.design("clock.minimal")

    private fun v3(elements: JSONObject = JSONObject()) =
        design.defaults.toJson().put("v", 3).put("elements", elements)

    @Test
    fun parsesV2StylesWithoutElements() {
        val v2 = design.defaults.toJson().put("v", 2).apply { remove("elements") }
        val style = Style.parse(v2)
        assertEquals(design.defaults.font, style.font)
        assertTrue(style.elements.isEmpty())
    }

    @Test
    fun parsesAndWritesSparseElementOverrides() {
        val style = Style.parse(
            v3(
                JSONObject()
                    .put("year", JSONObject().put("scale", 1.4).put("weight", 700))
                    .put("weekday", JSONObject().put("font", "mono").put("color", 0xFFD4FF3AL).put("opacity", 0.5)),
            ),
        )
        assertEquals(1.4f, style.elements["year"]!!.scale)
        assertEquals(700, style.elements["year"]!!.weight)
        assertEquals("mono", style.elements["weekday"]!!.font)
        assertFalse(style.elements["weekday"]!!.toJson().has("weight"))
        val out = style.toJson()
        assertEquals(3, out.getInt("v"))
        assertEquals(1.4, out.getJSONObject("elements").getJSONObject("year").getDouble("scale"), 0.0001)
    }

    @Test
    fun clampsElementOverrides() {
        val style = Style.parse(
            v3(
                JSONObject().put(
                    "year",
                    JSONObject().put("scale", 99).put("tracking", -9).put("weight", 950).put("opacity", -1),
                ),
            ),
        )
        val e = style.elements["year"]!!
        assertEquals(ElementStyle.MAX_SCALE, e.scale)
        assertEquals(Style.MIN_TRACKING, e.tracking)
        assertEquals(ElementStyle.MAX_WEIGHT, e.weight)
        assertEquals(0f, e.opacity)
    }

    @Test
    fun isolatedStyleParseRejectsUnknownVersion() {
        var threw = false
        try {
            Style.parse(v3().put("v", 9))
        } catch (_: IllegalArgumentException) {
            threw = true
        }
        assertTrue(threw)
    }

    private fun scene(style: Style, w: Float = 350f, h: Float = 170f) = Scene(
        SceneInputs(context, design, style, Data(context), ZonedDateTime.parse("2026-09-30T09:41:00+02:00")),
        Canvas(Bitmap.createBitmap(16, 16, Bitmap.Config.ARGB_8888)),
        w, h, 1f, Long.MAX_VALUE,
    )

    @Test
    fun paintInheritsWidgetValuesAndAppliesElementOverrides() {
        val base = design.defaults.copy(
            font = "grotesk",
            weight = 600,
            scale = 1f,
            tracking = 0.02f,
            text = Color.WHITE,
        )
        val style = base.copy(
            elements = mapOf(
                "time" to ElementStyle(font = "mono", weight = 700, scale = 1.5f, color = Color.RED, opacity = 0.5f),
            ),
        )
        val s = scene(style)
        val inherited = s.paint(20f, element = "date")
        assertEquals(Fonts.typeface(context, "grotesk", 600), inherited.typeface)
        assertEquals(20f, inherited.textSize)
        assertEquals(Color.WHITE, inherited.color)

        val time = s.paint(20f, element = "time")
        assertEquals(Fonts.typeface(context, "mono", 700), time.typeface)
        assertEquals(30f, time.textSize)
        assertEquals(withAlpha(Color.RED, 0.5f), time.color)
    }

    @Test
    fun paintPreservesDesignHierarchyAroundTheWidgetWeight() {
        // A design asking for a weight 200 heavier than its default stays 200 heavier than the widget weight.
        val style = design.defaults.copy(weight = 600)
        val s = scene(style)
        val requested = design.defaults.weight + 200
        val p = s.paint(20f, weight = requested)
        assertEquals(Fonts.typeface(context, design.defaults.font, 800), p.typeface)
    }

    @Test
    fun boxResizeScalesTextWithTheAvailableSpace() {
        val style = design.defaults.copy(scale = 1f)
        assertEquals(1f, scene(style, 350f, 170f).k, 0.001f)
        assertEquals(2f, scene(style, 700f, 340f).k, 0.001f)
        assertEquals(0.857f, scene(style, 300f, 150f).k, 0.01f)
        // A small box never collapses text to unreadable sizes.
        assertTrue(scene(style, 100f, 50f).k >= 0.65f)
    }
}
