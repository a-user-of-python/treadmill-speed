import ActivityKit
import SwiftUI
import WidgetKit

/// Lock Screen + Dynamic Island Live Activity, styled like Apple
/// Fitness / Now Playing: phase-coloured gradient, speed gauge ring,
/// SF Symbols, rounded type. High contrast for glancing while running.
struct SpeedLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SpeedActivityAttributes.self) { context in
            LockScreenView(state: context.state)
                .activityBackgroundTint(Color.black.opacity(0.85))
                .activitySystemActionForegroundColor(phaseColor(context.state.phase))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    SpeedRing(speed: context.state.speed,
                              color: phaseColor(context.state.phase), size: 64)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    PhasePill(phase: context.state.phase)
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    VStack(alignment: .leading, spacing: 3) {
                        HStack(spacing: 6) {
                            Image(systemName: context.state.isPlaying
                                  ? "music.note" : "pause.fill")
                                .foregroundStyle(phaseColor(context.state.phase))
                            Text("\(context.state.title) — \(context.state.artist)")
                                .font(.subheadline.bold()).foregroundStyle(.white)
                                .lineLimit(1)
                        }
                        if !context.state.nextTitle.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "forward.fill")
                                    .font(.caption).foregroundStyle(.gray)
                                Text(String(format: "Next: %@ — %.1f mph",
                                            context.state.nextTitle,
                                            context.state.nextSpeed))
                                    .font(.caption).foregroundStyle(.gray)
                                    .lineLimit(1)
                            }
                        }
                    }
                    .padding(.horizontal, 4)
                }
            } compactLeading: {
                Image(systemName: "figure.run")
                    .foregroundStyle(phaseColor(context.state.phase))
            } compactTrailing: {
                Text(String(format: "%.1f", context.state.speed))
                    .font(.headline.bold().monospacedDigit())
                    .foregroundStyle(phaseColor(context.state.phase))
            } minimal: {
                ZStack {
                    Circle()
                        .stroke(phaseColor(context.state.phase).opacity(0.3),
                                lineWidth: 3)
                    Circle()
                        .trim(from: 0, to: min(context.state.speed / 10.0, 1.0))
                        .stroke(phaseColor(context.state.phase),
                                style: StrokeStyle(lineWidth: 3, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    Image(systemName: "figure.run")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 24, height: 24)
            }
            .keylineTint(phaseColor(context.state.phase))
        }
    }
}

private func phaseColor(_ phase: String) -> Color {
    switch phase.lowercased() {
    case "warmup": return .teal
    case "build": return .green
    case "peak", "peak sprint": return .orange
    case "cooldown": return .blue
    default: return .purple   // Estimate
    }
}

private func phaseSymbol(_ phase: String) -> String {
    switch phase.lowercased() {
    case "warmup": return "figure.walk"
    case "build": return "figure.run"
    case "peak", "peak sprint": return "flame.fill"
    case "cooldown": return "figure.cooldown"
    default: return "gauge.with.dots.needle.50percent"
    }
}

/// Circular gauge ring: fill = speed / 10 mph, number in the middle.
private struct SpeedRing: View {
    let speed: Double
    let color: Color
    var size: CGFloat = 92

    var body: some View {
        ZStack {
            Circle()
                .stroke(color.opacity(0.22), lineWidth: size * 0.09)
            Circle()
                .trim(from: 0, to: min(speed / 10.0, 1.0))
                .stroke(
                    AngularGradient(colors: [color.opacity(0.6), color, .yellow],
                                    center: .center,
                                    startAngle: .degrees(-90),
                                    endAngle: .degrees(270)),
                    style: StrokeStyle(lineWidth: size * 0.09, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                Text(String(format: "%.1f", speed))
                    .font(.system(size: size * 0.34, weight: .heavy,
                                  design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                Text("MPH")
                    .font(.system(size: size * 0.13, weight: .bold,
                                  design: .rounded))
                    .foregroundStyle(color)
            }
        }
        .frame(width: size, height: size)
    }
}

private struct PhasePill: View {
    let phase: String
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: phaseSymbol(phase))
            Text(phase.uppercased())
        }
        .font(.caption.bold())
        .foregroundStyle(.black)
        .padding(.horizontal, 9).padding(.vertical, 4)
        .background(phaseColor(phase), in: Capsule())
    }
}

private struct LockScreenView: View {
    let state: SpeedActivityAttributes.ContentState

    var body: some View {
        ZStack {
            // Album-ish phase gradient wash over black.
            LinearGradient(
                colors: [phaseColor(state.phase).opacity(0.45),
                         .black.opacity(0.9),
                         phaseColor(state.phase).opacity(0.18)],
                startPoint: .topLeading, endPoint: .bottomTrailing)
            HStack(spacing: 16) {
                SpeedRing(speed: state.speed,
                          color: phaseColor(state.phase), size: 96)
                VStack(alignment: .leading, spacing: 5) {
                    PhasePill(phase: state.phase)
                    HStack(spacing: 6) {
                        Image(systemName: state.isPlaying
                              ? "music.note" : "pause.fill")
                            .foregroundStyle(phaseColor(state.phase))
                        Text(state.title)
                            .font(.headline.bold()).foregroundStyle(.white)
                            .lineLimit(2)
                    }
                    Text(state.artist)
                        .font(.subheadline).foregroundStyle(.gray).lineLimit(1)
                    if !state.nextTitle.isEmpty {
                        HStack(spacing: 5) {
                            Image(systemName: "forward.fill").font(.caption2)
                            Text(String(format: "Next: %@ — %.1f mph",
                                        state.nextTitle, state.nextSpeed))
                                .lineLimit(1)
                        }
                        .font(.caption).foregroundStyle(.white.opacity(0.75))
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .background(.white.opacity(0.12), in: Capsule())
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(16)
        }
    }
}
