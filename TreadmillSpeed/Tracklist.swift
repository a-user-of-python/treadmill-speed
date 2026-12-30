import Foundation

struct Track: Equatable {
    let title: String
    let artist: String
    let speed: Double      // treadmill mph
    let phase: String
}

enum Tracklist {
    static let tracks: [Track] = [
        Track(title: "Chasing Cars", artist: "Snow Patrol", speed: 3.5, phase: "Warmup"),
        Track(title: "Stick Season", artist: "Noah Kahan", speed: 4.5, phase: "Warmup"),
        Track(title: "Still Breathing", artist: "Green Day", speed: 4.0, phase: "Warmup"),
        Track(title: "Minority", artist: "Green Day", speed: 5.5, phase: "Build"),
        Track(title: "Dial Drunk", artist: "Noah Kahan", speed: 5.0, phase: "Build"),
        Track(title: "You're All I Have", artist: "Snow Patrol", speed: 5.5, phase: "Build"),
        Track(title: "Dilemma", artist: "Green Day", speed: 6.0, phase: "Build"),
        Track(title: "Bang Bang", artist: "Green Day", speed: 6.5, phase: "Build"),
        Track(title: "The Pretender", artist: "Foo Fighters", speed: 7.0, phase: "Peak"),
        Track(title: "Look Ma, No Brains!", artist: "Green Day", speed: 7.5, phase: "Peak"),
        Track(title: "Geek Stink Breath", artist: "Green Day", speed: 7.5, phase: "Peak"),
        Track(title: "Jaded", artist: "Green Day", speed: 8.0, phase: "Peak sprint"),
        Track(title: "Let Yourself Go", artist: "Green Day", speed: 7.0, phase: "Peak"),
        Track(title: "The American Dream Is Killing Me", artist: "Green Day", speed: 6.5, phase: "Peak"),
        Track(title: "Ordinary World", artist: "Green Day", speed: 4.0, phase: "Cooldown"),
        Track(title: "Everywhere, Everything", artist: "Noah Kahan", speed: 3.5, phase: "Cooldown"),
        Track(title: "Everlong (Acoustic)", artist: "Foo Fighters", speed: 3.0, phase: "Cooldown"),
    ]

    /// Lowercase, drop punctuation, collapse spaces. "Look Ma, No Brains!" -> "look ma no brains"
    static func normalize(_ s: String) -> String {
        let lowered = s.lowercased()
            .replacingOccurrences(of: "\u{2019}", with: "'")
            .replacingOccurrences(of: "&", with: " and ")
        let kept = lowered.unicodeScalars.map { sc -> Character in
            CharacterSet.alphanumerics.contains(sc) ? Character(sc) : " "
        }
        return String(kept).split(separator: " ").joined(separator: " ")
    }

    /// Match a now-playing title/artist against the playlist.
    /// Exact normalized title wins. Then a containment match, but an
    /// "acoustic"/"live" mismatch never matches (Everlong != Everlong (Acoustic)).
    static func match(title: String, artist: String) -> Track? {
        let t = normalize(title)
        let a = normalize(artist)
        guard !t.isEmpty else { return nil }
        // Exact title, prefer same artist when several share a title.
        let exact = tracks.filter { normalize($0.title) == t }
        if let sameArtist = exact.first(where: { a.isEmpty || normalize($0.artist) == a }) {
            return sameArtist
        }
        if let only = exact.first, exact.count == 1 { return only }
        // Containment (e.g. "Dial Drunk (feat. ...)" or "Bang Bang - Remaster").
        for track in tracks {
            let tt = normalize(track.title)
            guard t.contains(tt) || tt.contains(t) else { continue }
            let wantsAcoustic = t.contains("acoustic")
            let isAcoustic = tt.contains("acoustic")
            if wantsAcoustic != isAcoustic { continue }
            if t.contains("live") != tt.contains("live") { continue }
            if !a.isEmpty && normalize(track.artist) != a && !a.contains(normalize(track.artist)) {
                continue
            }
            return track
        }
        return nil
    }

    static func next(after track: Track) -> Track? {
        guard let i = tracks.firstIndex(of: track) else { return nil }
        return tracks[(i + 1) % tracks.count]
    }

    /// Unknown song: estimate mph from BPM (running cadence) when the
    /// library item carries a BPM; otherwise a neutral 5.0 to adjust from.
    static func estimateSpeed(bpm: Int) -> Double {
        guard bpm > 0 else { return 5.0 }
        var b = Double(bpm)
        if b > 195 { b /= 2 }          // double-time tag
        if b < 90 { b *= 2 }           // half-time tag
        let raw = (b - 90.0) / 11.0    // 140->4.5, 160->6.4, 180->8.2
        let rounded = (raw * 2).rounded() / 2
        return min(9.0, max(3.0, rounded))
    }
}


/// Dynamic speed for ANY song, computed from tempo + energy.
/// Priority in the app: analyzed audio > BPM metadata > known playlist
/// speed > genre/default estimate. The fixed list is now only a fallback.
enum SpeedEngine {
    /// Fold a musical BPM into running-cadence range (steps/min):
    /// a 85 BPM song is run at double-time 170, a 190 BPM song at 95->190.
    static func cadence(fromBPM bpm: Double) -> Double {
        guard bpm > 0 else { return 0 }
        var c = bpm
        while c < 130 { c *= 2 }
        while c > 195 { c /= 2 }
        return c
    }

    /// mph from cadence, nudged by loudness/energy (dBFS, roughly
    /// -24 quiet .. -6 loud) and a small genre adjustment.
    static func speed(bpm: Double, energyDB: Double?, genre: String) -> Double {
        let c = cadence(fromBPM: bpm)
        guard c > 0 else { return genreDefault(genre) }
        var mph = (c - 95.0) / 10.5        // 140->4.3 155->5.7 170->7.1 185->8.6
        if let db = energyDB {
            // -20 dB -> -0.4, -13 -> 0, -6 -> +0.4 (clamped)
            mph += min(0.5, max(-0.5, (db + 13.0) / 17.5))
        }
        mph += genreAdjustment(genre)
        let rounded = (mph * 2).rounded() / 2
        return min(9.5, max(3.0, rounded))
    }

    static func genreAdjustment(_ genre: String) -> Double {
        let g = genre.lowercased()
        if g.contains("punk") || g.contains("metal") || g.contains("hardcore") { return 0.5 }
        if g.contains("dance") || g.contains("electronic") || g.contains("hip") { return 0.5 }
        if g.contains("rock") || g.contains("alternative") { return 0.0 }
        if g.contains("folk") || g.contains("country") || g.contains("acoustic") { return -0.5 }
        if g.contains("classical") || g.contains("jazz") || g.contains("ambient") { return -1.0 }
        return 0.0
    }

    static func genreDefault(_ genre: String) -> Double {
        min(8.0, max(3.5, 5.5 + genreAdjustment(genre)))
    }

    /// Effort label shown in app + Live Activity, derived from speed.
    static func phase(forSpeed mph: Double) -> String {
        switch mph {
        case ..<4.5: return "Warmup"
        case ..<6.0: return "Build"
        case ..<7.5: return "Peak"
        default: return "Peak sprint"
        }
    }
}
