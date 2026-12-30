# Treadmill Speed

Native SwiftUI iPhone app: shows the treadmill speed (mph) for the song
currently playing, from a fixed 17-song running playlist
(warmup -> build -> peak -> cooldown), with next-song preview,
per-song manual +/- adjustment (remembered), an estimate for unknown
songs, and an optional voice callout on song change.

## Dynamic speed for any song

Speed is computed per song, not just from the fixed list:
1. **Analyzed audio** — when the library file is accessible
   (`MPMediaItem.assetURL` decodable by AVFoundation), the app decodes
   up to 75 s on-device and estimates tempo (onset-envelope
   autocorrelation) + energy (RMS loudness). SoundAnalysis' built-in
   classifier adds a sound label; it does not report BPM.
2. **BPM metadata** — the library item's BPM tag + genre.
3. **Known playlist speed** — the 17-song list, as fallback.
4. **Genre default** — last-resort estimate.

Tempo is folded into running cadence (85 BPM song -> 170 steps/min),
mapped to mph, nudged by energy and genre. The screen labels which
source produced the number.

Limits, honestly: Apple Music catalog streams are DRM-protected —
`assetURL` is nil/undecodable, so no app can analyze that audio; those
songs use metadata fallback. Purchased/downloaded library files are
the analyzable ones. MusicKit catalog songs carry no tempo/BPM
attribute and need a developer token + subscription, so MusicKit
cannot supply speed data.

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
