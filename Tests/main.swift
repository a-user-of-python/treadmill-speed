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


// SpeedEngine: dynamic speed for any song
check(SpeedEngine.cadence(fromBPM: 85) == 170, "85bpm double-time cadence")
check(SpeedEngine.cadence(fromBPM: 170) == 170, "170 stays")
check(SpeedEngine.cadence(fromBPM: 0) == 0, "0 bpm no cadence")
check(SpeedEngine.speed(bpm: 170, energyDB: nil, genre: "Rock") == 7.0, "170bpm rock 7.0")
check(SpeedEngine.speed(bpm: 85, energyDB: nil, genre: "Rock") == 7.0, "85bpm same as 170")
check(SpeedEngine.speed(bpm: 140, energyDB: nil, genre: "") == 4.5, "140bpm 4.5")
check(SpeedEngine.speed(bpm: 150, energyDB: -6, genre: "Punk") > SpeedEngine.speed(bpm: 150, energyDB: -20, genre: "Folk"), "energy+genre raise speed")
check(SpeedEngine.speed(bpm: 0, energyDB: nil, genre: "Punk") == 6.0, "genre default punk")
check(SpeedEngine.speed(bpm: 0, energyDB: nil, genre: "Classical") == 4.5, "genre default classical")
check(SpeedEngine.phase(forSpeed: 3.5) == "Warmup", "phase warmup")
check(SpeedEngine.phase(forSpeed: 8.0) == "Peak sprint", "phase sprint")
check(SpeedEngine.speed(bpm: 195, energyDB: 0, genre: "Metal") <= 9.5, "speed capped")

print("\(checks - failures)/\(checks) checks passed")
if failures > 0 { exit(1) }
