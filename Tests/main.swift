import Foundation

var failures = 0
var checks = 0
func check(_ cond: Bool, _ name: String) {
    checks += 1
    if !cond { failures += 1; print("FAIL: \(name)") }
}

check(Tracklist.tracks.count == 17, "17 tracks")
check(Tracklist.tracks.first?.title == "Chasing Cars", "first warmup")
check(Tracklist.tracks.last?.speed == 3.0, "last cooldown 3.0")
check(Set(Tracklist.tracks.map { Tracklist.normalize($0.title) }).count == 17, "unique titles")
for t in Tracklist.tracks {
    check(t.speed >= 3.0 && t.speed <= 8.0, "speed range \(t.title)")
    check(Tracklist.match(title: t.title, artist: t.artist) == t, "exact match \(t.title)")
}
check(Tracklist.match(title: "look ma, no brains!", artist: "green day")?.speed == 7.5, "punct/case match")
check(Tracklist.match(title: "Dial Drunk (feat. Post Malone)", artist: "Noah Kahan")?.speed == 5.0, "feat match")
check(Tracklist.match(title: "Bang Bang", artist: "Green Day")?.speed == 6.5, "bang bang")
check(Tracklist.match(title: "Everlong", artist: "Foo Fighters") == nil, "Everlong original must NOT match acoustic")
check(Tracklist.match(title: "Everlong (Acoustic)", artist: "Foo Fighters")?.speed == 3.0, "acoustic matches")
check(Tracklist.match(title: "Some Other Song", artist: "Nobody") == nil, "unknown nil")
check(Tracklist.match(title: "", artist: "") == nil, "empty nil")
check(Tracklist.normalize("You're All I Have") == "you re all i have", "normalize apostrophe")
if let jaded = Tracklist.match(title: "Jaded", artist: "Green Day") {
    check(Tracklist.next(after: jaded)?.title == "Let Yourself Go", "next after Jaded")
} else { check(false, "jaded found") }
if let last = Tracklist.tracks.last {
    check(Tracklist.next(after: last)?.title == "Chasing Cars", "next wraps")
}
check(Tracklist.estimateSpeed(bpm: 0) == 5.0, "no bpm default 5")
check(Tracklist.estimateSpeed(bpm: 160) == 6.5, "160bpm 6.5")
check(Tracklist.estimateSpeed(bpm: 120) == 3.0, "120bpm floor-ish")
check(Tracklist.estimateSpeed(bpm: 320) == 6.5, "double-time halved")
check(Tracklist.estimateSpeed(bpm: 80) == 6.5, "half-time doubled")
check(Tracklist.estimateSpeed(bpm: 200) <= 9.0, "estimate capped")

print("\(checks - failures)/\(checks) checks passed")
if failures > 0 { exit(1) }
