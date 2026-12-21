import SwiftUI
import WidgetKit

private let continueWatchingSuite = "group.com.nuvio.media"
private let continueWatchingKey = "onyx.continueWatching.widget"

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

struct ContinueWatchingWidgetView: View {
    var entry: ContinueWatchingEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let item = entry.items.first
        ZStack {
            Color.black
            if let item {
                VStack(alignment: .leading, spacing: 8) {
                    Text("CONTINUE WATCHING")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(Color(red: 229/255, green: 9/255, blue: 20/255))
                    Text(item.title)
                        .font(family == .systemSmall ? .headline : .title3.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    if !item.subtitle.isEmpty {
                        Text(item.subtitle)
                            .font(.caption)
                            .foregroundStyle(Color(red: 201/255, green: 201/255, blue: 207/255))
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    ProgressView(value: item.progress)
                        .tint(Color(red: 229/255, green: 9/255, blue: 20/255))
                }
                .padding(14)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Onyx")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                    Text("Nothing in progress")
                        .font(.caption)
                        .foregroundStyle(Color(red: 180/255, green: 180/255, blue: 187/255))
                    Spacer(minLength: 0)
                }
                .padding(14)
            }
        }
        .widgetURL(URL(string: item?.deepLink ?? "nuvio://continue"))
    }
}

struct ContinueWatchingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "OnyxContinueWatching", provider: ContinueWatchingProvider()) { entry in
            ContinueWatchingWidgetView(entry: entry)
                .background(Color.black)
        }
        .configurationDisplayName("Continue Watching")
        .description("Resume the last title you were watching in Onyx.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
