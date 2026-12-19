package com.nuvio.app.features.details

import androidx.compose.runtime.Composable

/** Opens the system AirPlay route picker on iOS; null on platforms without AirPlay. */
@Composable
internal expect fun rememberDetailAirPlayAction(): (() -> Unit)?
