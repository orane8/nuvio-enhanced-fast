package com.nuvio.app.core.ui

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import platform.UIKit.UIAccessibilityIsReduceMotionEnabled

@Composable
internal actual fun rememberOnyxReduceMotion(): Boolean =
    remember { UIAccessibilityIsReduceMotionEnabled() }
