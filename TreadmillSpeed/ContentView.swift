import SwiftUI
import UIKit

struct ContentView: View {
    @StateObject private var monitor = NowPlayingMonitor()
    @AppStorage("voiceCallouts") private var voiceCallouts = false
    @State private var offsets: [String: Double] = [:]   // per-song manual adjust

    private var songKey: String {
        Tracklist.normalize(monitor.displayTitle) + "|" + Tracklist.normalize(monitor.displayArtist)
    }
    private var offset: Double { offsets[songKey] ?? 0 }
    private var speed: Double { max(0.5, min(12.0, monitor.baseSpeed + offset)) }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            VStack(spacing: 14) {
                header
                if monitor.hasSong {
                    speedBlock
                    adjustRow
                    nextBlock
                } else {
                    emptyBlock
                }
                Spacer(minLength: 0)
                footer
            }
            .padding(.horizontal, 20)
            .padding(.top, 10)
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true  // screen stays on while running
            loadOffsets()
            monitor.start()
        }
        .onChange(of: monitor.displayTitle) { _, _ in
            monitor.speakIfChanged(speed: speed, enabled: voiceCallouts)
            updateLiveActivity()
        }
        .onChange(of: speed) { _, _ in updateLiveActivity() }
        .onChange(of: monitor.isPlaying) { _, _ in updateLiveActivity() }
    }

    private var header: some View {
        HStack {
            Text("TREADMILL SPEED")
                .font(.headline).foregroundStyle(.white)
            Spacer()
            if monitor.demoIndex != nil {
                Text("PREVIEW").font(.headline).foregroundStyle(.yellow)
            } else if monitor.hasSong {
                Text(monitor.isPlaying ? "PLAYING" : "PAUSED")
                    .font(.headline).foregroundStyle(monitor.isPlaying ? .green : .orange)
            }
        }
    }

    private var speedBlock: some View {
        VStack(spacing: 4) {
            Text(monitor.displayTitle)
                .font(.title2.bold()).foregroundStyle(.white)
                .multilineTextAlignment(.center).lineLimit(2)
            Text(monitor.displayArtist)
                .font(.title3).foregroundStyle(.gray)
            Text(String(format: "%.1f", speed))
                .font(.system(size: 150, weight: .heavy, design: .rounded))
                .foregroundStyle(.yellow)
                .minimumScaleFactor(0.5).lineLimit(1)
            Text("MPH").font(.title.bold()).foregroundStyle(.white)
            if let m = monitor.matched {
                Text(m.phase.uppercased())
                    .font(.headline).foregroundStyle(.cyan)
            } else if monitor.isEstimate {
                Text(monitor.bpm > 0 ? "ESTIMATE FROM \(monitor.bpm) BPM" : "ESTIMATE — ADJUST WITH + / −")
                    .font(.headline).foregroundStyle(.orange)
            }
            if offset != 0 {
                Text(String(format: "adjusted %+.1f from %.1f", offset, monitor.baseSpeed))
                    .font(.subheadline).foregroundStyle(.gray)
            }
            if monitor.demoIndex == nil && monitor.duration > 0 {
                ProgressView(value: min(monitor.position, monitor.duration),
                             total: monitor.duration)
                    .tint(.yellow)
                Text(timeLeft).font(.subheadline).foregroundStyle(.gray)
            }
        }
    }

    private var timeLeft: String {
        let left = max(0, monitor.duration - monitor.position)
        return String(format: "%d:%02d left in song", Int(left) / 60, Int(left) % 60)
    }

    private var adjustRow: some View {
        HStack(spacing: 16) {
            adjustButton("−0.5") { setOffset(offset - 0.5) }
            adjustButton("RESET") { setOffset(0) }
            adjustButton("+0.5") { setOffset(offset + 0.5) }
        }
    }

    private func adjustButton(_ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.title2.bold()).foregroundStyle(.black)
                .frame(maxWidth: .infinity).frame(height: 60)
                .background(Color.white).clipShape(RoundedRectangle(cornerRadius: 14))
        }
    }

    private var nextBlock: some View {
        Group {
            if let m = monitor.matched, let n = Tracklist.next(after: m) {
                VStack(spacing: 2) {
                    Text("NEXT: \(n.title) — \(n.artist)")
                        .font(.headline).foregroundStyle(.white)
                        .multilineTextAlignment(.center)
                    Text(String(format: "then %.1f MPH", n.speed + (offsets[Tracklist.normalize(n.title) + "|" + Tracklist.normalize(n.artist)] ?? 0)))
                        .font(.title3.bold()).foregroundStyle(.cyan)
                }
            }
        }
    }

    private var emptyBlock: some View {
        VStack(spacing: 16) {
            Text("No song playing")
                .font(.largeTitle.bold()).foregroundStyle(.white)
            Text("Play your Treadmill Run playlist in the Music app, then come back here. The speed for each song shows automatically — no microphone, the app just reads what the Music app is playing.")
                .font(.body).foregroundStyle(.gray)
                .multilineTextAlignment(.center)
            if monitor.authDenied {
                Text("Music access is off. Turn it on in Settings → Privacy & Security → Media & Apple Music → Treadmill Speed.")
                    .font(.body.bold()).foregroundStyle(.orange)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(.top, 40)
    }

    private var footer: some View {
        VStack(spacing: 10) {
            Toggle("Voice callout on song change", isOn: $voiceCallouts)
                .font(.body).foregroundStyle(.white).tint(.yellow)
            Button(monitor.demoIndex == nil ? "Preview playlist speeds" : "Next preview song") {
                monitor.cycleDemo()
                monitor.speakIfChanged(speed: speed, enabled: voiceCallouts)
            }
            .font(.headline).foregroundStyle(.yellow)
            if monitor.demoIndex != nil {
                Button("Back to live playback") { monitor.exitDemo() }
                    .font(.headline).foregroundStyle(.white)
            }
        }
        .padding(.bottom, 8)
    }

    private func updateLiveActivity() {
        guard monitor.hasSong else {
            LiveActivityManager.shared.end()
            return
        }
        var nextTitle = ""
        var nextSpeed = 0.0
        if let m = monitor.matched, let n = Tracklist.next(after: m) {
            nextTitle = n.title
            nextSpeed = n.speed + (offsets[Tracklist.normalize(n.title) + "|" + Tracklist.normalize(n.artist)] ?? 0)
        }
        LiveActivityManager.shared.update(
            speed: speed,
            title: monitor.displayTitle,
            artist: monitor.displayArtist,
            phase: monitor.matched?.phase ?? "Estimate",
            nextTitle: nextTitle,
            nextSpeed: nextSpeed,
            isPlaying: monitor.isPlaying || monitor.demoIndex != nil)
    }

    // MARK: per-song offsets, persisted
    private func setOffset(_ v: Double) {
        offsets[songKey] = v == 0 ? nil : v
        UserDefaults.standard.set(offsets, forKey: "speedOffsets")
    }
    private func loadOffsets() {
        if let saved = UserDefaults.standard.dictionary(forKey: "speedOffsets") as? [String: Double] {
            offsets = saved
        }
    }
}
