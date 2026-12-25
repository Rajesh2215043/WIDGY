package com.malickabdullah.tessera.engine

import org.json.JSONObject

enum class BgKind(val id: String) {
    SOLID("solid"),
    GRADIENT("gradient"),
    DOTS("dots"),
    GRAIN("grain"),
    TRANSPARENT("transparent"),
    PHOTO("photo"),
    ;

    companion object {
        fun of(id: String) = entries.first { it.id == id }
    }
}

data class Background(
    val kind: BgKind,
    val color: Int,
    val color2: Int,
    val angle: Float,
    /** Id of a photo surface imported by [com.malickabdullah.tessera.data.PhotoStore.importBackground]; required when [kind] is PHOTO. */
    val photo: String?,
)

/** Sparse per-element overrides on top of a [Style]; null inherits the widget value. */
data class ElementStyle(
    val font: String? = null,
    val weight: Int? = null,
    val scale: Float? = null,
    val tracking: Float? = null,
    val color: Int? = null,
    val opacity: Float? = null,
) {
    fun isEmpty(): Boolean =
        font == null && weight == null && scale == null && tracking == null && color == null && opacity == null

    fun toJson(): JSONObject = JSONObject().apply {
        font?.let { put("font", it) }
        weight?.let { put("weight", it) }
        scale?.let { put("scale", it.toDouble()) }
        tracking?.let { put("tracking", it.toDouble()) }
        color?.let { put("color", it.toLong() and 0xFFFFFFFFL) }
        opacity?.let { put("opacity", it.toDouble()) }
    }

    companion object {
        const val MIN_SCALE = 0.5f
        const val MAX_SCALE = 2f
        const val MIN_WEIGHT = 100
        const val MAX_WEIGHT = 900

        fun parse(json: JSONObject): ElementStyle = ElementStyle(
            font = if (json.has("font") && !json.isNull("font")) json.getString("font") else null,
            weight = if (json.has("weight")) json.getInt("weight").coerceIn(MIN_WEIGHT, MAX_WEIGHT) else null,
            scale = if (json.has("scale")) json.getDouble("scale").toFloat().coerceIn(MIN_SCALE, MAX_SCALE) else null,
            tracking = if (json.has("tracking")) {
                json.getDouble("tracking").toFloat().coerceIn(Style.MIN_TRACKING, Style.MAX_TRACKING)
            } else {
                null
            },
            color = if (json.has("color")) json.getLong("color").toInt() else null,
            opacity = if (json.has("opacity")) json.getDouble("opacity").toFloat().coerceIn(0f, 1f) else null,
        )
    }
}

/**
 * Mirror of the Dart `WidgetStyle` v3 JSON (lib/src/features/widgets/models/widget_style.dart).
 * Native placed bindings may still carry a v2 style, so [parse] accepts both v2 and v3
 * (v2 simply has no element overrides).
 */
data class Style(
    val font: String,
    val weight: Int,
    val scale: Float,
    /** Letter spacing in em, applied to bitmap text. */
    val tracking: Float,
    val text: Int,
    val accent: Int,
    val bg: Background,
    val opacity: Float,
    val radius: Float,
    val padding: Float,
    val toggles: JSONObject,
    val elements: Map<String, ElementStyle> = emptyMap(),
) {
    fun toJson(): JSONObject = JSONObject()
        .put("v", VERSION)
        .put("font", font)
        .put("weight", weight)
        .put("scale", scale.toDouble())
        .put("tracking", tracking.toDouble())
        .put("text", text.toLong() and 0xFFFFFFFFL)
        .put("accent", accent.toLong() and 0xFFFFFFFFL)
        .put(
            "bg",
            JSONObject()
                .put("kind", bg.kind.id)
                .put("color", bg.color.toLong() and 0xFFFFFFFFL)
                .put("color2", bg.color2.toLong() and 0xFFFFFFFFL)
                .put("angle", bg.angle.toDouble())
                .put("photo", bg.photo ?: JSONObject.NULL),
        )
        .put("opacity", opacity.toDouble())
        .put("radius", radius.toDouble())
        .put("padding", padding.toDouble())
        .put("toggles", JSONObject(toggles.toString()))
        .put(
            "elements",
            JSONObject().apply {
                elements.forEach { (key, el) -> if (!el.isEmpty()) put(key, el.toJson()) }
            },
        )

    companion object {
        const val VERSION = 3
        const val MIN_TRACKING = -0.05f
        const val MAX_TRACKING = 0.2f

        /** Corner radius of every rectangular design; dials, paper and tickets choose their own shape. */
        const val CORNER = 30f

        fun parse(json: JSONObject): Style {
            val version = json.getInt("v")
            require(version == 2 || version == VERSION) { "Style schema $version reached native code unmigrated" }
            val bg = json.getJSONObject("bg")
            val elements = json.optJSONObject("elements")?.let { obj ->
                buildMap {
                    obj.keys().forEach { key ->
                        val el = ElementStyle.parse(obj.getJSONObject(key))
                        if (!el.isEmpty()) put(key, el)
                    }
                }
            } ?: emptyMap()
            return Style(
                font = json.getString("font"),
                weight = json.getInt("weight"),
                scale = json.getDouble("scale").toFloat(),
                tracking = json.getDouble("tracking").toFloat(),
                text = json.getLong("text").toInt(),
                accent = json.getLong("accent").toInt(),
                bg = Background(
                    kind = BgKind.of(bg.getString("kind")),
                    color = bg.getLong("color").toInt(),
                    color2 = bg.getLong("color2").toInt(),
                    angle = bg.getDouble("angle").toFloat(),
                    photo = if (bg.isNull("photo")) null else bg.getString("photo"),
                ),
                opacity = json.getDouble("opacity").toFloat(),
                radius = json.getDouble("radius").toFloat(),
                padding = json.getDouble("padding").toFloat(),
                toggles = json.optJSONObject("toggles") ?: JSONObject(),
                elements = elements,
            )
        }

        /** Builder for a design's out-of-the-box look. */
        fun of(
            font: String,
            weight: Int,
            text: Long,
            accent: Long,
            background: Long,
            kind: BgKind = BgKind.SOLID,
            background2: Long = background,
            opacity: Float = 1f,
            radius: Float = CORNER,
            padding: Float = 16f,
            tracking: Float = 0f,
        ) = Style(
            font = font,
            weight = weight,
            scale = 1f,
            tracking = tracking,
            text = text.toInt(),
            accent = accent.toInt(),
            bg = Background(kind, background.toInt(), background2.toInt(), 135f, null),
            opacity = opacity,
            radius = radius,
            padding = padding,
            toggles = JSONObject(),
        )
    }
}
