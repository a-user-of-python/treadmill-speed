import Foundation
import MediaPlayer
import AVFoundation
import Combine

/// Reads what the system Music app is playing.
///
/// How it works (no microphone, no audio listening):
/// `MPMusicPlayerController.systemMusicPlayer` is iOS's handle on the
/// Music app's player. Its `nowPlayingItem` gives title/artist/BPM of the
/// current library song, and it posts a notification on every track change.
/// It only sees Apple Music / library playback in the Music app — iOS does
/// not let any app read another app's (e.g. Spotify's) now-playing info.
/// `MPNowPlayingInfoCenter` is the opposite direction: an app publishing
/// its OWN playback to the lock screen. It cannot read other apps.
@MainActor
final class NowPlayingMonitor: ObservableObject {
    @Published var title: String = ""
    @Published var artist: String = ""
    @Published var bpm: Int = 0
    @Published var isPlaying: Bool = false
    @Published var position: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var authorized: Bool = false
    @Published var authDenied: Bool = false
    @Published var demoIndex: Int? = nil   // preview mode when nothing plays

    private let player = MPMusicPlayerController.systemMusicPlayer
    private var timer: Timer?
    private let synth = AVSpeechSynthesizer()
    private var lastSpokenKey = ""

    var hasSong: Bool { demoIndex != nil || !title.isEmpty }

    var displayTitle: String {
        if let i = demoIndex { return Tracklist.tracks[i].title }
        return title
    }
    var displayArtist: String {
        if let i = demoIndex { return Tracklist.tracks[i].artist }
        return artist
    }
    var matched: Track? {
        if let i = demoIndex { return Tracklist.tracks[i] }
        return Tracklist.match(title: title, artist: artist)
    }
    var baseSpeed: Double {
        if let m = matched { return m.speed }
        return Tracklist.estimateSpeed(bpm: bpm)
    }
    var isEstimate: Bool { matched == nil && hasSong }

    func start() {
        let status = MPMediaLibrary.authorizationStatus()
        if status == .authorized {
            authorized = true
            beginObserving()
        } else if status == .notDetermined {
            MPMediaLibrary.requestAuthorization { [weak self] s in
                Task { @MainActor in
                    guard let self else { return }
                    self.authorized = (s == .authorized)
                    self.authDenied = (s != .authorized)
                    if self.authorized { self.beginObserving() }
                }
            }
        } else {
            authDenied = true
        }
    }

    private func beginObserving() {
        player.beginGeneratingPlaybackNotifications()
        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(refresh),
                       name: .MPMusicPlayerControllerNowPlayingItemDidChange, object: player)
        nc.addObserver(self, selector: #selector(refresh),
                       name: .MPMusicPlayerControllerPlaybackStateDidChange, object: player)
        // Poll too: position moves without notifications, and a missed
        // notification should never leave a stale speed on screen.
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refresh() }
        }
        refresh()
    }

    @objc func refresh() {
        guard demoIndex == nil else { return }
        let item = player.nowPlayingItem
        title = item?.title ?? ""
        artist = item?.artist ?? ""
        bpm = item?.value(forProperty: MPMediaItemPropertyBeatsPerMinute) as? Int ?? 0
        duration = item?.playbackDuration ?? 0
        position = player.currentPlaybackTime
        isPlaying = player.playbackState == .playing
    }

    func cycleDemo() {
        if let i = demoIndex {
            demoIndex = (i + 1) % Tracklist.tracks.count
        } else {
            demoIndex = 0
        }
        lastSpokenKey = ""
    }

    func exitDemo() {
        demoIndex = nil
        lastSpokenKey = ""
        refresh()
    }

    /// Optional voice callout on track change ("Set treadmill to 6.5").
    func speakIfChanged(speed: Double, enabled: Bool) {
        guard enabled, hasSong else { return }
        let key = displayTitle + "|" + displayArtist
        guard key != lastSpokenKey else { return }
        lastSpokenKey = key
        let text = String(format: "Set treadmill to %.1f miles per hour", speed)
        let utterance = AVSpeechUtterance(string: text)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        synth.speak(utterance)
    }
}
