import SwiftUI
import ComposeApp
import AppIntents

@main
struct iOSApp: App {
    @UIApplicationDelegateAdaptor(OrientationLockAppDelegate.self) private var appDelegate

    init() {
        ContinueWatchingWidgetReloader.start()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    AppUrlBridgeKt.handleAppUrl(url: url.absoluteString)
                }
        }
    }
}


/// Opens Onyx without exposing individual watch history in the system shortcut catalog.
struct OpenOnyxIntent: AppIntent {
    static var title: LocalizedStringResource = "Open Onyx"
    static var description = IntentDescription("Open your Onyx home and Continue Watching.")
    static var openAppWhenRun: Bool = true

    @MainActor
    func perform() async throws -> some IntentResult {
        AppUrlBridgeKt.handleAppUrl(url: "nuvio://continue")
        return .result()
    }
}

struct OnyxAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: OpenOnyxIntent(),
            phrases: ["Open \(.applicationName)", "Watch in \(.applicationName)"],
            shortTitle: "Open Onyx",
            systemImageName: "play.rectangle"
        )
    }
}
