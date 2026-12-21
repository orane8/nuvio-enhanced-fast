import Foundation
import WidgetKit

enum ContinueWatchingWidgetReloader {
    static func start() {
        NotificationCenter.default.addObserver(
            forName: Notification.Name("OnyxContinueWatchingDidChange"),
            object: nil,
            queue: .main
        ) { _ in
            WidgetCenter.shared.reloadTimelines(ofKind: "OnyxContinueWatching")
        }
    }
}
