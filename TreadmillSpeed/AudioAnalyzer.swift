import AVFoundation
import Foundation
import SoundAnalysis

struct AudioAnalysis {
    var bpm: Double          // estimated tempo, 0 if unsure
    var energyDB: Double     // RMS loudness, dBFS
    var confidence: Double   // 0...1 tempo confidence
    var soundLabel: String   // SoundAnalysis top label, "" if none
}

/// On-device analysis of a library audio file.
///
/// What is actually accessible, honestly:
/// - Songs downloaded/purchased into the library usually expose an
///   `assetURL` (MPMediaItem) whose audio can be decoded with
///   AVFoundation. Those get real tempo + energy analysis below.
/// - Apple Music catalog streams are DRM-protected: `assetURL` is nil
///   or decoding is refused, so no raw-audio analysis is possible for
///   them — by design, no app can analyze that audio. Those songs fall
///   back to metadata (BPM tag, genre).
/// - MusicKit catalog `Song` attributes carry no tempo/BPM field, and
///   catalog access needs a developer token + subscription, so MusicKit
///   cannot supply speed data here. MediaPlayer metadata + local file
///   analysis is the real route.
/// - SoundAnalysis' built-in classifier labels sounds (music, speech,
///   instruments...); it does not report BPM. It is used only as a
///   sanity label. Tempo/energy come from the DSP below.
enum AudioAnalyzer {

    static func analyze(url: URL) async -> AudioAnalysis? {
        let samples = await decodeMono(url: url, maxSeconds: 75)
        guard samples.count > 22050 * 8 else { return nil }  // need ~8s+
        let sr = 22050.0
        // Energy: RMS loudness.
        var sumSq = 0.0
        for x in samples { sumSq += Double(x) * Double(x) }
        let rms = sqrt(sumSq / Double(samples.count))
        let energyDB = 20.0 * log10(max(rms, 1e-6))
        let (bpm, confidence) = estimateTempo(samples: samples, sampleRate: sr)
        let label = await soundLabel(url: url)
        return AudioAnalysis(bpm: bpm, energyDB: energyDB,
                             confidence: confidence, soundLabel: label)
    }

    /// Decode up to `maxSeconds` (skipping a 15s intro when long enough)
    /// to mono Float32 at 22.05 kHz via AVAssetReader.
    private static func decodeMono(url: URL, maxSeconds: Double) async -> [Float] {
        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first,
              let reader = try? AVAssetReader(asset: asset) else { return [] }
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
            AVNumberOfChannelsKey: 1,
            AVSampleRateKey: 22050,
        ]
        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return [] }
        reader.add(output)
        // Start 15s in when the track is long, so intros don't skew tempo.
        let duration = (try? await asset.load(.duration).seconds) ?? 0
        if duration > 60 {
            reader.timeRange = CMTimeRange(
                start: CMTime(seconds: 15, preferredTimescale: 600),
                duration: CMTime(seconds: maxSeconds, preferredTimescale: 600))
        }
        guard reader.startReading() else { return [] }
        var samples: [Float] = []
        samples.reserveCapacity(Int(22050 * maxSeconds))
        let cap = Int(22050 * maxSeconds)
        while reader.status == .reading, samples.count < cap,
              let buffer = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(buffer) else { continue }
            let length = CMBlockBufferGetDataLength(block)
            var data = Data(count: length)
            let ok = data.withUnsafeMutableBytes { raw -> Bool in
                guard let base = raw.baseAddress else { return false }
                return CMBlockBufferCopyDataBytes(block, atOffset: 0,
                                                  dataLength: length,
                                                  destination: base) == kCMBlockBufferNoErr
            }
            guard ok else { continue }
            data.withUnsafeBytes { raw in
                let floats = raw.bindMemory(to: Float.self)
                samples.append(contentsOf: floats.prefix(cap - samples.count))
            }
        }
        reader.cancelReading()
        return samples
    }

    /// Tempo via onset-envelope autocorrelation (60...200 BPM).
    private static func estimateTempo(samples: [Float],
                                      sampleRate: Double) -> (Double, Double) {
        let hop = 512
        let frame = 1024
        let frames = max(0, (samples.count - frame) / hop)
        guard frames > 200 else { return (0, 0) }
        var energy = [Double](repeating: 0, count: frames)
        for f in 0..<frames {
            var acc = 0.0
            let base = f * hop
            for i in 0..<frame {
                let x = Double(samples[base + i])
                acc += x * x
            }
            energy[f] = sqrt(acc / Double(frame))
        }
        // Onset strength: positive energy increases.
        var onset = [Double](repeating: 0, count: frames)
        for f in 1..<frames { onset[f] = max(0, energy[f] - energy[f - 1]) }
        let mean = onset.reduce(0, +) / Double(frames)
        for f in 0..<frames { onset[f] -= mean }

        let fps = sampleRate / Double(hop)          // onset frames per second
        let minLag = Int(fps * 60.0 / 200.0)        // 200 BPM
        let maxLag = min(frames / 2, Int(fps * 60.0 / 60.0))  // 60 BPM
        guard maxLag > minLag else { return (0, 0) }
        var bestLag = 0
        var bestScore = -Double.greatestFiniteMagnitude
        var scores: [Int: Double] = [:]
        for lag in minLag...maxLag {
            var acc = 0.0
            for f in lag..<frames { acc += onset[f] * onset[f - lag] }
            let score = acc / Double(frames - lag)
            scores[lag] = score
            if score > bestScore { bestScore = score; bestLag = lag }
        }
        guard bestLag > 0, bestScore > 0 else { return (0, 0) }
        // Octave check: prefer double tempo if nearly as strong
        // (running cadence lives at the faster octave).
        var lag = bestLag
        while lag / 2 >= minLag, let half = scores[lag / 2], half > bestScore * 0.85 {
            lag /= 2
        }
        let bpm = 60.0 * fps / Double(lag)
        // Confidence: peak vs mean score.
        let meanScore = scores.values.reduce(0, +) / Double(scores.count)
        let confidence = meanScore > 0
            ? min(1.0, max(0.0, (bestScore / meanScore - 1.0) / 3.0)) : 0
        return (bpm, confidence)
    }

    /// SoundAnalysis built-in classifier top label (e.g. "music").
    /// Best-effort only; failure returns "".
    private static func soundLabel(url: URL) async -> String {
        await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .utility).async {
                var label = ""
                if let analyzer = try? SNAudioFileAnalyzer(url: url),
                   let request = try? SNClassifySoundRequest(
                       classifierIdentifier: .version1) {
                    let observer = LabelObserver { label = $0 }
                    if (try? analyzer.add(request, withObserver: observer)) != nil {
                        analyzer.analyze()
                    }
                }
                continuation.resume(returning: label)
            }
        }
    }

    private final class LabelObserver: NSObject, SNResultsObserving {
        private let onLabel: (String) -> Void
        private var bestConfidence: Double = 0
        init(onLabel: @escaping (String) -> Void) { self.onLabel = onLabel }
        func request(_ request: SNRequest, didProduce result: SNResult) {
            guard let r = result as? SNClassificationResult,
                  let top = r.classifications.first,
                  top.confidence > bestConfidence else { return }
            bestConfidence = top.confidence
            onLabel(top.identifier)
        }
        func request(_ request: SNRequest, didFailWithError error: Error) {}
        func requestDidComplete(_ request: SNRequest) {}
    }
}
