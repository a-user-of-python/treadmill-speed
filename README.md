# Treadmill Speed

Native SwiftUI iPhone app: shows the treadmill speed (mph) for the song
currently playing, from a fixed 17-song running playlist
(warmup -> build -> peak -> cooldown), with next-song preview,
per-song manual +/- adjustment (remembered), an estimate for unknown
songs, and an optional voice callout on song change.

## How it sees playback (no microphone)

It does not listen to audio. `MPMusicPlayerController.systemMusicPlayer`
is iOS's handle on the Music app's player; its `nowPlayingItem` reports
the current library song's title/artist/BPM and posts a notification on
every track change. The app also polls once a second so the speed can
never go stale.

Limits, honestly: this only sees playback from Apple's Music app
(library / Apple Music). iOS does not let an app read another app's
now-playing info, so Spotify etc. are invisible to it.
`MPNowPlayingInfoCenter` is the reverse direction (publishing your own
app's playback to the lock screen) and cannot read other apps.

First launch asks for Media & Apple Music permission
(`NSAppleMusicUsageDescription`).

Unknown songs: if the library item has a BPM tag, speed is estimated
from running cadence; otherwise it shows 5.0 mph labelled as an
estimate, adjustable with the +/- buttons. Adjustments are saved
per song.

## Live Activity

While a song plays, a Live Activity shows the current mph + song (and
next song) on the Lock Screen and in the Dynamic Island, updating on
every track/speed change. Local updates only, no push. If it does not
appear, check Settings -> Treadmill Speed -> Live Activities is on.

## Build

Unsigned IPA via GitHub Actions (`.github/workflows/build-ipa.yml`):
logic tests compile `Tracklist.swift` + `Tests/main.swift` with
`swiftc` and run them, then `xcodebuild` builds the app and packages
`Treadmill Speed v1.0.ipa`. Sign/install with your usual signer.

Bundle id: `com.user.treadmillspeed`. Version 1.0.

## License

Apache-2.0. See `LICENSE`.
