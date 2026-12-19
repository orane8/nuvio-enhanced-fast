package com.nuvio.app.features.details

import java.awt.Toolkit
import java.awt.datatransfer.StringSelection

internal actual fun shareTitleText(text: String) {
    runCatching {
        Toolkit.getDefaultToolkit().systemClipboard.setContents(StringSelection(text), null)
    }
}
