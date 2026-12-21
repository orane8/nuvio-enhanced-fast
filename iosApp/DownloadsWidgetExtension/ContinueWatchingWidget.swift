import SwiftUI
import UIKit
import WidgetKit

private let continueWatchingSuite = "group.com.nuvio.media"
private let continueWatchingKey = "onyx.continueWatching.widget"
private let netflixRed = Color(red: 229/255, green: 9/255, blue: 20/255)
private let obsidian = Color(red: 18/255, green: 18/255, blue: 18/255)
private let progressTrack = Color(red: 58/255, green: 58/255, blue: 60/255)

enum ContinueWatchingPosterCache {
    static var directory: URL? {
        FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: continueWatchingSuite)?
            .appendingPathComponent("ContinueWatchingPosters", isDirectory: true)
    }

    /// Stable file name derived from the poster URL (FNV-1a 64-bit).
    static func fileName(for poster: String) -> String {
        var hash: UInt64 = 0xcbf29ce484222325
        for byte in poster.utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100000001b3
        }
        return String(hash, radix: 16) + ".img"
    }

    static func image(for poster: String) -> UIImage? {
        guard !poster.isEmpty, let directory else { return nil }
        let url = directory.appendingPathComponent(fileName(for: poster))
        guard let data = try? Data(contentsOf: url) else { return nil }
        return UIImage(data: data)
    }
}

struct ContinueWatchingEntry: TimelineEntry {
    let date: Date
    let items: [ContinueWatchingItem]
}

struct ContinueWatchingItem: Codable, Hashable {
    let title: String
    let subtitle: String
    let progress: Double
    let poster: String
    let deepLink: String
}

struct ContinueWatchingProvider: TimelineProvider {
    func placeholder(in context: Context) -> ContinueWatchingEntry {
        ContinueWatchingEntry(date: Date(), items: [])
    }

    func getSnapshot(in context: Context, completion: @escaping (ContinueWatchingEntry) -> Void) {
        completion(ContinueWatchingEntry(date: Date(), items: loadItems()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ContinueWatchingEntry>) -> Void) {
        let entry = ContinueWatchingEntry(date: Date(), items: loadItems())
        completion(Timeline(entries: [entry], policy: .after(Date().addingTimeInterval(15 * 60))))
    }

    private func loadItems() -> [ContinueWatchingItem] {
        let defaults = UserDefaults(suiteName: continueWatchingSuite) ?? .standard
        guard let raw = defaults.string(forKey: continueWatchingKey),
              let data = raw.data(using: .utf8),
              let items = try? JSONDecoder().decode([ContinueWatchingItem].self, from: data) else {
            return []
        }
        return items
    }
}

/// Poster artwork with the centered translucent Play circle and a Netflix-red progress bar
/// flush along the bottom edge.
private struct NetflixPosterArt: View {
    let poster: String
    let progress: Double
    var playSize: CGFloat = 40

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                if let image = ContinueWatchingPosterCache.image(for: poster) {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: proxy.size.width, height: proxy.size.height)
                        .clipped()
                } else {
                    LinearGradient(
                        colors: [
                            Color(red: 42/255, green: 12/255, blue: 14/255),
                            Color(red: 20/255, green: 20/255, blue: 22/255),
                            Color.black
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                }

                ZStack {
                    Circle()
                        .fill(Color.black.opacity(0.42))
                    Circle()
                        .strokeBorder(Color.white.opacity(0.92), lineWidth: 2)
                    Image(systemName: "play.fill")
                        .font(.system(size: playSize * 0.42, weight: .bold))
                        .foregroundStyle(Color.white)
                        .offset(x: playSize * 0.03)
                }
                .frame(width: playSize, height: playSize)

                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    ZStack(alignment: .leading) {
                        Rectangle().fill(progressTrack)
                        Rectangle()
                            .fill(netflixRed)
                            .frame(width: proxy.size.width * CGFloat(min(max(progress, 0), 1)))
                    }
                    .frame(height: 3.5)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
    }
}

private struct OnyxMark: View {
    var body: some View {
        Text("O")
            .font(.system(size: 11, weight: .heavy))
            .foregroundStyle(netflixRed)
    }
}

struct ContinueWatchingWidgetView: View {
    var entry: ContinueWatchingEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let item = entry.items.first
        Group {
            if let item {
                if family == .systemMedium {
                    mediumLayout(item)
                } else {
                    smallLayout(item)
                }
            } else {
                emptyLayout
            }
        }
        .widgetURL(URL(string: item?.deepLink ?? "nuvio://continue"))
    }

    private func smallLayout(_ item: ContinueWatchingItem) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            NetflixPosterArt(poster: item.poster, progress: item.progress, playSize: 38)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            HStack(alignment: .bottom, spacing: 4) {
                VStack(alignment: .leading, spacing: 1) {
                    Text(item.title)
                        .font(.caption.weight(.bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(1)
                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.caption2)
                            .foregroundStyle(Color(red: 179/255, green: 179/255, blue: 179/255))
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                OnyxMark()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Color(red: 22/255, green: 22/255, blue: 24/255))
            .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        }
        .padding(8)
    }

    private func mediumLayout(_ item: ContinueWatchingItem) -> some View {
        HStack(alignment: .top, spacing: 14) {
            NetflixPosterArt(poster: item.poster, progress: item.progress, playSize: 44)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .top) {
                    Text("CONTINUE WATCHING")
                        .font(.caption2.weight(.bold))
                        .tracking(0.8)
                        .foregroundStyle(Color(red: 179/255, green: 179/255, blue: 179/255))
                    Spacer(minLength: 0)
                    OnyxMark()
                }
                Text(item.title)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                if !item.subtitle.isEmpty {
                    Text(item.subtitle)
                        .font(.caption)
                        .foregroundStyle(Color(red: 201/255, green: 201/255, blue: 207/255))
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    Image(systemName: "play.fill")
                        .font(.system(size: 12, weight: .bold))
                    Text("Resume")
                        .font(.subheadline.weight(.bold))
                }
                .foregroundStyle(Color.black)
                .padding(.horizontal, 16)
                .padding(.vertical, 7)
                .background(Capsule().fill(Color.white))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
    }

    private var emptyLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("CONTINUE WATCHING")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(netflixRed)
                Spacer(minLength: 0)
                OnyxMark()
            }
            Text("Onyx")
                .font(.headline.weight(.bold))
                .foregroundStyle(Color.white)
            Text("Nothing in progress")
                .font(.caption)
                .foregroundStyle(Color(red: 180/255, green: 180/255, blue: 187/255))
            Spacer(minLength: 0)
        }
        .padding(14)
    }
}

private struct WidgetBackground: ViewModifier {
    func body(content: Content) -> some View {
        let background = ZStack {
            obsidian
            RoundedRectangle(cornerRadius: 0)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        }
        if #available(iOSApplicationExtension 17.0, *) {
            content.containerBackground(for: .widget) { background }
        } else {
            content.background(background)
        }
    }
}

struct ContinueWatchingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OnyxContinueWatching", provider: ContinueWatchingProvider()) { entry in
            ContinueWatchingWidgetView(entry: entry)
                .modifier(WidgetBackground())
        }
        .configurationDisplayName("Continue Watching")
        .description("Resume the last title you were watching in Onyx.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
