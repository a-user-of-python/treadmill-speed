import ActivityKit
import SwiftUI
import WidgetKit

/// Lock Screen + Dynamic Island Live Activity: big mph, current song,
/// next song preview. High contrast (black/yellow/white) for glancing
/// while running.
struct SpeedLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SpeedActivityAttributes.self) { context in
            // Lock Screen / banner
            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(String(format: "%.1f", context.state.speed))
                        .font(.system(size: 56, weight: .heavy, design: .rounded))
                        .foregroundStyle(.yellow)
                    Text("MPH").font(.headline.bold()).foregroundStyle(.white)
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(context.state.title)
                        .font(.headline.bold()).foregroundStyle(.white).lineLimit(2)
                    Text(context.state.artist)
                        .font(.subheadline).foregroundStyle(.gray).lineLimit(1)
                    Text(context.state.phase.uppercased())
                        .font(.caption.bold()).foregroundStyle(.cyan)
                    if !context.state.nextTitle.isEmpty {
                        Text(String(format: "Next: %@ — %.1f mph",
                                    context.state.nextTitle, context.state.nextSpeed))
                            .font(.caption).foregroundStyle(.gray).lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(.yellow)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    VStack(alignment: .leading) {
                        Text(String(format: "%.1f", context.state.speed))
                            .font(.system(size: 40, weight: .heavy, design: .rounded))
                            .foregroundStyle(.yellow)
                        Text("MPH").font(.caption.bold()).foregroundStyle(.white)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.phase.uppercased())
                        .font(.caption.bold()).foregroundStyle(.cyan)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(context.state.title) — \(context.state.artist)")
                            .font(.subheadline.bold()).foregroundStyle(.white).lineLimit(1)
                        if !context.state.nextTitle.isEmpty {
                            Text(String(format: "Next: %@ — %.1f mph",
                                        context.state.nextTitle, context.state.nextSpeed))
                                .font(.caption).foregroundStyle(.gray).lineLimit(1)
                        }
                    }
                }
            } compactLeading: {
                Text(String(format: "%.1f", context.state.speed))
                    .font(.headline.bold()).foregroundStyle(.yellow)
            } compactTrailing: {
                Text("mph").font(.caption.bold()).foregroundStyle(.white)
            } minimal: {
                Text(String(format: "%.1f", context.state.speed))
                    .font(.caption.bold()).foregroundStyle(.yellow)
            }
            .keylineTint(.yellow)
        }
    }
}
