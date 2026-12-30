import ActivityKit
import Foundation

/// Shared between the app and the widget extension (compiled into both).
struct SpeedActivityAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var speed: Double        // mph to set on the treadmill
        var title: String
        var artist: String
        var phase: String        // Warmup / Build / Peak / Cooldown / Estimate
        var nextTitle: String    // "" when unknown
        var nextSpeed: Double    // 0 when unknown
        var isPlaying: Bool
    }
    var playlistName: String
}
