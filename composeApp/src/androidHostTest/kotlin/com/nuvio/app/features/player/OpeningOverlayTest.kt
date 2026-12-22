package com.nuvio.app.features.player

import android.app.Application
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.size
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.test.assertIsDisplayed
import androidx.compose.ui.test.junit4.createComposeRule
import androidx.compose.ui.test.onNodeWithContentDescription
import androidx.compose.ui.test.onNodeWithTag
import androidx.compose.ui.test.onNodeWithText
import androidx.compose.ui.test.performClick
import androidx.compose.ui.unit.dp
import com.nuvio.app.core.ui.NuvioTheme
import org.junit.Rule
import org.junit.runner.RunWith
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config
import kotlin.test.Test
import kotlin.test.assertTrue

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34], application = Application::class, qualifiers = "w640dp-h360dp-land")
class OpeningOverlayTest {
    @get:Rule
    val compose = createComposeRule()

    @Test
    fun startupSurfaceKeepsTheCloseActionAndHidesStatusText() {
        var closed = false
        compose.setContent {
            NuvioTheme {
                Box(Modifier.size(640.dp, 360.dp)) {
                    OpeningOverlay(
                        artwork = "https://example.com/backdrop.jpg",
                        logo = null,
                        title = "Example movie",
                        onBack = { closed = true },
                        horizontalSafePadding = 0.dp,
                        message = "Starting stream…",
                        modifier = Modifier.testTag("opening-overlay"),
                    )
                }
            }
        }
        compose.onNodeWithTag("opening-overlay").assertIsDisplayed()
        compose.onNodeWithText("Example movie").assertDoesNotExist()
        compose.onNodeWithText("Starting stream…").assertDoesNotExist()
        compose.onNodeWithContentDescription("Close player").performClick()
        compose.runOnIdle { assertTrue(closed) }
    }
}
