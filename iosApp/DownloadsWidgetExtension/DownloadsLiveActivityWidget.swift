import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

struct DownloadsLiveActivityAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        let status: String
        let progressPercent: Int
        let transferredText: String
    }

    let downloadId: String
    let title: String
    let subtitle: String
    let poster: String
}

@available(iOSApplicationExtension 16.1, *)
struct DownloadsLiveActivityWidget: Widget {
    private let downloadsUrl = URL(string: "nuvio://downloads")
    private let netflixRed = Color(red: 229.0 / 255.0, green: 9.0 / 255.0, blue: 20.0 / 255.0)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: DownloadsLiveActivityAttributes.self) { context in
            DownloadActivityLockScreenView(context: context)
                .widgetURL(downloadsUrl)
        } dynamicIsland: { context in
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text(statusLabel(context.state.status))
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.88))
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(progressLabel(context.state.progressPercent))
                        .font(.headline.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(context.attributes.title)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        HStack(spacing: 6) {
                            Text(context.attributes.subtitle)
                                .lineLimit(1)
                                .truncationMode(.tail)
                            Spacer(minLength: 6)
                            Text(context.state.transferredText)
                                .monospacedDigit()
                                .lineLimit(1)
                                .layoutPriority(1)
                        }
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.82))
                        ProgressView(value: normalizedProgress(context.state.progressPercent))
                            .progressViewStyle(.linear)
                            .tint(netflixRed)
                    }
                    .padding(.horizontal, 8)
                }
            } compactLeading: {
                AccentGlyphView()
            } compactTrailing: {
                Text(progressLabel(context.state.progressPercent))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(netflixRed)
            } minimal: {
                AccentGlyphView()
            }
            .widgetURL(downloadsUrl)
            .keylineTint(netflixRed)
        }
    }

    private func progressLabel(_ progressPercent: Int) -> String {
        if progressPercent < 0 { return "--%" }
        return "\(max(0, min(100, progressPercent)))%"
    }

    private func normalizedProgress(_ progressPercent: Int) -> Double {
        guard progressPercent >= 0 else { return 0 }
        return min(max(Double(progressPercent) / 100.0, 0), 1)
    }

    private func statusLabel(_ status: String) -> String {
        switch status.lowercased() {
        case "downloading": return "Downloading"
        case "paused": return "Paused"
        case "failed": return "Failed"
        default: return "Active"
        }
    }

}

@available(iOSApplicationExtension 16.1, *)
private struct DownloadActivityLockScreenView: View {
    let context: ActivityViewContext<DownloadsLiveActivityAttributes>

    var body: some View {
        ZStack {
            LinearGradient(
                colors: backgroundGradientColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing,
            )

            HStack(alignment: .top, spacing: 12) {
                posterView
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(context.attributes.title)
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.white)
                                .lineLimit(2)
                            Text(metadataLine)
                                .font(.caption)
                                .foregroundStyle(Color(red: 201/255, green: 201/255, blue: 207/255))
                                .lineLimit(2)
                        }
                        Spacer(minLength: 8)
                        onyxMark
                    }
                    ProgressView(value: normalizedProgress(context.state.progressPercent))
                        .progressViewStyle(.linear)
                        .tint(Color(red: 229/255, green: 9/255, blue: 20/255))
                    Text(progressLabel(context.state.progressPercent))
                        .font(.caption.monospacedDigit().weight(.semibold))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, minHeight: 168, maxHeight: .infinity, alignment: .top)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.white.opacity(0.10), lineWidth: 1),
        )
        .activityBackgroundTint(.clear)
        .activitySystemActionForegroundColor(.white)
    }

    private func progressLabel(_ progressPercent: Int) -> String {
        if progressPercent < 0 { return "--%" }
        return "\(max(0, min(100, progressPercent)))%"
    }

    private func normalizedProgress(_ progressPercent: Int) -> Double {
        guard progressPercent >= 0 else { return 0 }
        return min(max(Double(progressPercent) / 100.0, 0), 1)
    }

    private func statusLabel(_ status: String) -> String {
        switch status.lowercased() {
        case "downloading": return "Downloading"
        case "paused": return "Paused"
        case "failed": return "Failed"
        default: return "Active"
        }
    }

    private var metadataLine: String {
        let status = statusLabel(context.state.status)
        let detail = context.attributes.subtitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let transfer = context.state.transferredText
        return [status, detail, transfer].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    @ViewBuilder
    private var posterView: some View {
        if let image = ContinueWatchingPosterCache.image(for: context.attributes.poster) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 52, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        } else {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(red: 18/255, green: 18/255, blue: 18/255))
                .frame(width: 52, height: 78)
                .overlay(
                    Image(systemName: "arrow.down")
                        .foregroundStyle(.white.opacity(0.8))
                )
        }
    }

    @ViewBuilder
    private var onyxMark: some View {
        if let url = Bundle.main.url(forResource: "OnyxDragon", withExtension: "png"),
           let image = UIImage(contentsOfFile: url.path) {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(width: 22, height: 22)
                .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
    }

    private var backgroundGradientColors: [Color] {
        [
            Color(red: 8/255, green: 8/255, blue: 10/255),
            Color.black,
        ]
    }
}

private struct AccentGlyphView: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Color(red: 229.0 / 255.0, green: 9.0 / 255.0, blue: 20.0 / 255.0).opacity(0.88))
            Image(systemName: "arrow.down")
                .font(.caption2.bold())
                .foregroundStyle(.white)
        }
        .frame(width: 22, height: 22)
    }
}
