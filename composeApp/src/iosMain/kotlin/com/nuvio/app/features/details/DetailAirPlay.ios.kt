package com.nuvio.app.features.details

import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import kotlinx.cinterop.ExperimentalForeignApi
import platform.AVKit.AVRoutePickerView
import platform.UIKit.UIApplication
import platform.UIKit.UIButton
import platform.UIKit.UIControlEventTouchUpInside
import platform.UIKit.UIView
import platform.UIKit.UIViewController

@OptIn(ExperimentalForeignApi::class)
@Composable
internal actual fun rememberDetailAirPlayAction(): (() -> Unit)? = remember {
    {
        var controller: UIViewController? = UIApplication.sharedApplication.keyWindow?.rootViewController
        while (controller?.presentedViewController != null) {
            controller = controller.presentedViewController
        }
        val host = controller?.view
        if (host != null) {
            val picker = AVRoutePickerView()
            picker.hidden = true
            host.addSubview(picker)
            val button = findButton(picker)
            button?.sendActionsForControlEvents(UIControlEventTouchUpInside)
            picker.removeFromSuperview()
        }
    }
}

private fun findButton(view: UIView): UIButton? {
    if (view is UIButton) return view
    for (sub in view.subviews) {
        val found = findButton(sub as UIView)
        if (found != null) return found
    }
    return null
}
