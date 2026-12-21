import Foundation
import UIKit
import WidgetKit

/// Reloads the Continue Watching widget and caches poster artwork into the shared
/// App Group so the widget can show real cover art (widgets cannot rely on network loads).
enum ContinueWatchingWidgetReloader {
    private static let suite = "group.com.nuvio.media"
    private static let key = "onyx.continueWatching.widget"

    static func start() {
        NotificationCenter.default.addObserver(
            forName: Notification.Name("OnyxContinueWatchingDidChange"),
            object: nil,
            queue: .main
        ) { _ in
            cachePostersThenReload()
        }
        cachePostersThenReload()
    }

    private static func cachePostersThenReload() {
        let posters = currentPosterURLs()
        guard !posters.isEmpty,
              let directory = FileManager.default
                .containerURL(forSecurityApplicationGroupIdentifier: suite)?
                .appendingPathComponent("ContinueWatchingPosters", isDirectory: true) else {
            WidgetCenter.shared.reloadTimelines(ofKind: "OnyxContinueWatching")
            return
        }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let group = DispatchGroup()
        var downloadedAny = false
        let lock = NSLock()
        for poster in posters {
            guard let remote = URL(string: poster), remote.scheme?.hasPrefix("http") == true else { continue }
            let target = directory.appendingPathComponent(fileName(for: poster))
            if FileManager.default.fileExists(atPath: target.path) { continue }
            group.enter()
            var request = URLRequest(url: remote)
            request.timeoutInterval = 12
            URLSession.shared.dataTask(with: request) { data, response, _ in
                defer { group.leave() }
                guard let data,
                      let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let image = UIImage(data: data) else { return }
                // Downscale so the widget stays well under its memory budget.
                let scaled = downscale(image, maxDimension: 480)
                guard let jpeg = scaled.jpegData(compressionQuality: 0.86) else { return }
                if (try? jpeg.write(to: target, options: .atomic)) != nil {
                    lock.lock()
                    downloadedAny = true
                    lock.unlock()
                }
            }.resume()
        }
        group.notify(queue: .main) {
            _ = downloadedAny
            pruneCache(directory: directory, keeping: Set(posters.map { fileName(for: $0) }))
            WidgetCenter.shared.reloadTimelines(ofKind: "OnyxContinueWatching")
        }
    }

    private static func currentPosterURLs() -> [String] {
        let defaults = UserDefaults(suiteName: suite) ?? .standard
        guard let raw = defaults.string(forKey: key),
              let data = raw.data(using: .utf8),
              let array = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
            return []
        }
        return array.compactMap { ($0["poster"] as? String)?.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    private static func pruneCache(directory: URL, keeping: Set<String>) {
        guard let files = try? FileManager.default.contentsOfDirectory(atPath: directory.path) else { return }
        for file in files where !keeping.contains(file) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(file))
        }
    }

    private static func downscale(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let largest = max(image.size.width, image.size.height)
        guard largest > maxDimension, largest > 0 else { return image }
        let scale = maxDimension / largest
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: size, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }

    /// Must match ContinueWatchingPosterCache.fileName(for:) in the widget extension (FNV-1a 64-bit).
    static func fileName(for poster: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in poster.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16) + ".img"
    }
}
