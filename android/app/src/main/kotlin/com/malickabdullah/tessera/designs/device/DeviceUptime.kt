package com.malickabdullah.tessera.designs.device

import android.graphics.Paint
import android.graphics.RectF
import com.malickabdullah.tessera.engine.Category
import com.malickabdullah.tessera.engine.ElementSpec
import com.malickabdullah.tessera.engine.Scene
import com.malickabdullah.tessera.engine.SceneInputs
import com.malickabdullah.tessera.engine.SizeClass
import com.malickabdullah.tessera.engine.Style
import com.malickabdullah.tessera.engine.WidgetDesign
import java.time.format.DateTimeFormatter
import java.util.Locale

object DeviceUptime : WidgetDesign {
    override val id = "device.uptime"
    override val category = Category.DEVICE
    override val name = "Uptime"
    override val blurb = "How long since the phone last restarted, with the boot time and a 30-day strip."
    override val sizes = listOf(SizeClass.SMALL, SizeClass.WIDE)
    override val defaults = Style.of("condensed", 500, text = 0xFFF2F3F5, accent = 0xFF9BE15D, background = 0xFF161816)
    override val elements = listOf(
        ElementSpec("title", "Title"),
        ElementSpec("uptime", "Uptime"),
        ElementSpec("label", "Labels"),
        ElementSpec("bootDate", "Boot date"),
        ElementSpec("bootTime", "Boot time"),
        ElementSpec("hours", "Hours"),
        ElementSpec("days", "Days"),
    )

    // Built per use: the process outlives a system locale change.
    private val bootDay: DateTimeFormatter get() = DateTimeFormatter.ofPattern("EEE d MMM", Locale.getDefault())
    private val bootTime: DateTimeFormatter get() = DateTimeFormatter.ofPattern("HH:mm", Locale.getDefault())

    override fun liveKey(scene: SceneInputs) = DeviceKit.uptime(scene.data.uptimeMs)

    override fun draw(s: Scene) {
        val up = s.data.uptimeMs
        val b = s.box
        val boot = s.now.minusNanos(up * 1_000_000)
        s.canvas.drawText("UPTIME", b.left, b.top + 9f, DeviceKit.label(s, 9.5f, s.accent, element = "title"))
        val text = DeviceKit.uptime(up)
        val wide = s.w >= s.h * 1.4f
        val heroW = if (wide) b.width() * 0.55f else b.width()
        val size = s.fit(text, heroW, b.height() * 0.5f, element = "uptime") * s.hero
        val baseline = b.top + 20f + size * 0.8f
        s.canvas.drawText(text, b.left - 1f, baseline, s.paint(size, s.text, element = "uptime"))
        if (wide) {
            // Boot moment and running totals beside the hero, so the 4×2 has no empty middle.
            val x = b.left + b.width() * 0.62f
            val rows = listOf(
                Triple("BOOTED", boot.format(bootDay).uppercase(), "bootDate"),
                Triple("AT", boot.format(bootTime), "bootTime"),
                Triple("HOURS", "%,d".format(up / 3_600_000L), "hours"),
            )
            val rowH = (b.bottom - 30f - (b.top + 18f)) / rows.size
            rows.forEachIndexed { i, (label, v, id) ->
                val top = b.top + 18f + rowH * i
                s.canvas.drawText(label, x, top + 9f, DeviceKit.label(s, 8f, element = "label"))
                s.canvas.drawText(v, x, top + 9f + 17f * s.k, s.paint(15f * s.k, s.text, weight = 500, element = id))
            }
        } else {
            // Boot day and time as two labelled columns between the hero and the day strip.
            val top = baseline + (b.bottom - 14f - baseline) / 2f - 13f * s.k
            s.canvas.drawText("BOOTED", b.left, top + 8f, DeviceKit.label(s, 8f, element = "label"))
            s.canvas.drawText(
                boot.format(bootDay).uppercase(), b.left, top + 8f + 16f * s.k,
                s.paint(12.5f * s.k, s.text, weight = 500, element = "bootDate"),
            )
            val x = b.left + b.width() * 0.68f
            s.canvas.drawText("AT", x, top + 8f, DeviceKit.label(s, 8f, element = "label"))
            s.canvas.drawText(
                boot.format(bootTime), x, top + 8f + 16f * s.k,
                s.paint(12.5f * s.k, s.text, weight = 500, element = "bootTime"),
            )
        }
        // One cell per day for 30 days: days elapsed since boot lit, today's cell half-lit.
        val days = (up / 86_400_000L).toInt()
        val strip = RectF(b.left, b.bottom - 10f, b.right, b.bottom)
        val cells = if (wide) 30 else 15
        val gap = 2.5f
        val w = (strip.width() - gap * (cells - 1)) / cells
        for (i in 0 until cells) {
            val x = strip.left + i * (w + gap)
            val c = when {
                i < days -> s.accent
                i == days -> s.ink(0.45f, s.accent)
                else -> s.ink(0.1f)
            }
            s.canvas.drawRoundRect(RectF(x, strip.top, x + w, strip.bottom), 2f, 2f, s.fill(c))
        }
        if (days >= cells) {
            s.canvas.drawText("$days DAYS", b.right, strip.top - 6f, DeviceKit.label(s, 8.5f, s.ink(0.7f), Paint.Align.RIGHT, element = "days"))
        }
    }
}
