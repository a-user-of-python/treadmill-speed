import ActivityKit
import Foundation

/// Starts/updates/ends the Live Activity so the current mph + song show
/// on the Lock Screen and in the Dynamic Island while running.
/// Local updates only (no push): the app updates it on every track or
/// speed change while it is running.
@MainActor
final class LiveActivityManager {
    static let shared = LiveActivityManager()
    private var activity: Activity<SpeedActivityAttributes>?
    private var lastState: SpeedActivityAttributes.ContentState?

    func update(speed: Double, title: String, artist: String, phase: String,
                nextTitle: String, nextSpeed: Double, isPlaying: Bool) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let state = SpeedActivityAttributes.ContentState(
            speed: speed, title: title, artist: artist, phase: phase,
            nextTitle: nextTitle, nextSpeed: nextSpeed, isPlaying: isPlaying)
        guard state != lastState else { return }
        lastState = state
        if let activity {
            Task { await activity.update(ActivityContent(state: state, staleDate: nil)) }
        } else if let existing = Activity<SpeedActivityAttributes>.activities.first {
            activity = existing
            Task { await existing.update(ActivityContent(state: state, staleDate: nil)) }
        } else {
            do {
                activity = try Activity.request(
                    attributes: SpeedActivityAttributes(playlistName: "Treadmill Run"),
                    content: ActivityContent(state: state, staleDate: nil))
            } catch {
                // Live Activities off / limit reached: app display still works.
                activity = nil
            }
        }
    }

    func end() {
        lastState = nil
        guard let activity else { return }
        self.activity = nil
        Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
}
