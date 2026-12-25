package com.malickabdullah.tessera

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import androidx.test.core.app.ApplicationProvider
import com.malickabdullah.tessera.engine.ElementStyle
import com.malickabdullah.tessera.engine.Registry
import com.malickabdullah.tessera.engine.Scene
import com.malickabdullah.tessera.engine.SceneInputs
import com.malickabdullah.tessera.visual.DataState
import com.malickabdullah.tessera.visual.Fixed
import com.malickabdullah.tessera.visual.FixedData
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import java.nio.file.Files

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [35], qualifiers = "w411dp-h914dp-420dpi")
class ElementCoverageTest {
    private val context: Context = ApplicationProvider.getApplicationContext()

    @Test
    fun everyDesignDeclaresUsableElements() {
        for (design in Registry.designs) {
            assertTrue("${design.id} declares no elements", design.elements.isNotEmpty())
            for (element in design.elements) {
                assertTrue("${design.id} has a blank element id", element.id.isNotBlank())
                assertTrue("${design.id}.${element.id} has a blank label", element.label.isNotBlank())
            }
        }
    }

    @Test
    fun everyDesignRendersWithEveryElementOverridden() {
        val photoDir = Files.createTempDirectory("tessera-elements").toFile()
        try {
            val data = FixedData(context, DataState.FULL, photoDir)
            for (design in Registry.designs) {
                val style = design.defaults.copy(
                    elements = design.elements.associate {
                        it.id to ElementStyle(
                            font = "mono",
                            weight = 700,
                            scale = 1.3f,
                            tracking = 0.05f,
                            color = 0xFFD4FF3A.toInt(),
                            opacity = 0.8f,
                        )
                    },
                )
                for (size in design.sizes) {
                    val scene = Scene(
                        SceneInputs(context, design, style, data, Fixed.now),
                        Canvas(Bitmap.createBitmap(16, 16, Bitmap.Config.ARGB_8888)),
                        size.widthDp.toFloat(), size.heightDp.toFloat(), 1f, Long.MAX_VALUE,
                    )
                    design.draw(scene)
                }
            }
        } finally {
            photoDir.deleteRecursively()
        }
    }
}
