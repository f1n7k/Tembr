import AVFoundation
import MediaToolbox
import Foundation

/// Six-band parametric EQ and signal metering in AVPlayer's audio tap.
enum AudioFX {
    static let bands: [Double] = [60, 150, 400, 1_000, 2_400, 15_000]
    static let gainRange: ClosedRange<Double> = -12...12
    private static let settingsLock = NSLock()
    private static var storedGains: [Double] = {
        let saved = UserDefaults.standard.array(forKey: "eq.gains") as? [Double]
        return Array((saved ?? Array(repeating: 0, count: 6)).prefix(6)) + Array(repeating: 0, count: max(0, 6 - (saved?.count ?? 6)))
    }()
    private static var storedEnabled = UserDefaults.standard.object(forKey: "eq.enabled") as? Bool ?? true
    private static var meterLock = NSLock()
    private static var storedLevel: Float = 0
    private static var storedPeak: Float = 0
    private static var storedBass: Float = 0
    private static var storedMid: Float = 0
    private static var storedVocal: Float = 0

    static var gains: [Double] {
        get { settingsLock.lock(); defer { settingsLock.unlock() }; return storedGains }
        set {
            let safe = bands.indices.map { i in min(max(i < newValue.count ? newValue[i] : 0, -12), 12) }
            settingsLock.lock(); storedGains = safe; settingsLock.unlock()
            UserDefaults.standard.set(safe, forKey: "eq.gains")
        }
    }

    static var isEnabled: Bool {
        get { settingsLock.lock(); defer { settingsLock.unlock() }; return storedEnabled }
        set {
            settingsLock.lock(); storedEnabled = newValue; settingsLock.unlock()
            UserDefaults.standard.set(newValue, forKey: "eq.enabled")
        }
    }

    static var level: Float {
        get { meterLock.lock(); defer { meterLock.unlock() }; return storedLevel }
        set { meterLock.lock(); storedLevel = max(0, min(newValue, 1)); meterLock.unlock() }
    }
    static var peak: Float {
        get { meterLock.lock(); defer { meterLock.unlock() }; return storedPeak }
        set { meterLock.lock(); storedPeak = max(0, min(newValue, 1)); meterLock.unlock() }
    }

    static var bassLevel: Float {
        get { meterLock.lock(); defer { meterLock.unlock() }; return storedBass }
        set { meterLock.lock(); storedBass = max(0, min(newValue, 1)); meterLock.unlock() }
    }
    static var midLevel: Float {
        get { meterLock.lock(); defer { meterLock.unlock() }; return storedMid }
        set { meterLock.lock(); storedMid = max(0, min(newValue, 1)); meterLock.unlock() }
    }
    static var vocalLevel: Float {
        get { meterLock.lock(); defer { meterLock.unlock() }; return storedVocal }
        set { meterLock.lock(); storedVocal = max(0, min(newValue, 1)); meterLock.unlock() }
    }

    static func resetMeters() {
        meterLock.lock()
        storedLevel = 0
        storedPeak = 0
        storedBass = 0
        storedMid = 0
        storedVocal = 0
        meterLock.unlock()
    }

    static func attach(to item: AVPlayerItem) {
        Task { @MainActor in
            guard let track = try? await item.asset.loadTracks(withMediaType: .audio).first else { return }
            let context = TapContext()
            var callbacks = MTAudioProcessingTapCallbacks(
                version: kMTAudioProcessingTapCallbacksVersion_0,
                clientInfo: UnsafeMutableRawPointer(Unmanaged.passRetained(context).toOpaque()),
                init: { _, info, storage in storage.pointee = info },
                finalize: { tap in
                    Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).release()
                },
                prepare: { tap, _, format in
                    let c = Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                    c.rate = format.pointee.mSampleRate
                    c.isFloat = format.pointee.mFormatFlags & kAudioFormatFlagIsFloat != 0 && format.pointee.mBitsPerChannel == 32
                    c.channels = max(Int(format.pointee.mChannelsPerFrame), 1)
                },
                unprepare: nil,
                process: { tap, frames, _, buffers, framesOut, flagsOut in
                    let status = MTAudioProcessingTapGetSourceAudio(tap, frames, buffers, flagsOut, nil, framesOut)
                    guard status == noErr else { return }
                    let c = Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                    c.process(UnsafeMutableAudioBufferListPointer(buffers))
                })
            var tap: MTAudioProcessingTap?
            let status = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, &tap)
            guard status == noErr, let created = tap else {
                if let info = callbacks.clientInfo { Unmanaged<TapContext>.fromOpaque(info).release() }
                return
            }
            let params = AVMutableAudioMixInputParameters(track: track)
            params.audioTapProcessor = created
            let mix = AVMutableAudioMix()
            mix.inputParameters = [params]
            item.audioMix = mix
        }
    }
}

private struct BiquadCoefficients {
    let b0: Float; let b1: Float; let b2: Float
    let a1: Float; let a2: Float

    init(frequency: Double, sampleRate: Double, gainDB: Double, q: Double = 1.0) {
        let a = pow(10, gainDB / 40)
        let w = 2 * Double.pi * frequency / sampleRate
        let c = cos(w)
        let alpha = sin(w) / (2 * q)
        let a0 = 1 + alpha / a
        b0 = Float((1 + alpha * a) / a0)
        b1 = Float((-2 * c) / a0)
        b2 = Float((1 - alpha * a) / a0)
        a1 = Float((-2 * c) / a0)
        a2 = Float((1 - alpha / a) / a0)
    }
}

private final class TapContext {
    var rate: Double = 44_100
    var channels = 2
    var isFloat = true
    private var state = Array(repeating: Float(0), count: 8 * 6 * 2)
    private var currentGains = Array(repeating: 0.0, count: 6)
    private var smoothedRMS: Float = 0
    private var smoothedPeak: Float = 0
    private var bandState = Array(repeating: Float(0), count: 8 * 3 * 2)
    private var smoothedBands = Array(repeating: Float(0), count: 3)

    func process(_ list: UnsafeMutableAudioBufferListPointer) {
        guard isFloat else { AudioFX.resetMeters(); return }
        let targetGains = AudioFX.isEnabled ? AudioFX.gains : Array(repeating: 0.0, count: 6)
        for i in 0..<6 { currentGains[i] += (targetGains[i] - currentGains[i]) * 0.18 }
        let nyquist = rate / 2
        let coefficients = AudioFX.bands.enumerated().map { i, frequency in
            BiquadCoefficients(frequency: min(frequency, nyquist * 0.92), sampleRate: rate,
                               gainDB: frequency < nyquist ? currentGains[i] : 0, q: 1.0)
        }
        let ranges: [(Double, Double)] = [(25, 240), (500, 2_000), (2_000, 7_500)]
        let bandCoefficients = ranges.map { range in
            let lower = range.0
            let upper = range.1
            let center = min(sqrt(lower * upper), nyquist * 0.88)
            let bandwidth = max(upper - lower, 1)
            return BiquadBandpass(frequency: center, sampleRate: rate,
                                  q: max(0.35, center / bandwidth))
        }
        var bandSquares = Array(repeating: Double(0), count: 3)
        var sumSquares: Double = 0
        var peak: Float = 0
        var sampleCount = 0
        var channelOffset = 0
        let headroom = Float(pow(10, -max(0, currentGains.max() ?? 0) * 0.55 / 20))

        for buffer in list {
            guard let raw = buffer.mData else { continue }
            let data = raw.assumingMemoryBound(to: Float.self)
            let stride = max(Int(buffer.mNumberChannels), 1)
            let total = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
            for ch in 0..<stride {
                let channel = min(channelOffset + ch, 7)
                let stateBase = channel * 12
                var sampleIndex = ch
                while sampleIndex < total {
                    let original = data[sampleIndex]
                    // Meter the source signal in parallel band-pass filters before EQ.
                    for band in 0..<3 {
                        let k = channel * 6 + band * 2
                        let c = bandCoefficients[band]
                        let y = c.b0 * original + bandState[k]
                        bandState[k] = c.b1 * original - c.a1 * y + bandState[k + 1]
                        bandState[k + 1] = c.b2 * original - c.a2 * y
                        bandSquares[band] += Double(y * y)
                    }
                    var x = original
                    for band in 0..<6 {
                        let k = stateBase + band * 2
                        let z1 = state[k]
                        let z2 = state[k + 1]
                        let c = coefficients[band]
                        let y = c.b0 * x + z1
                        state[k] = c.b1 * x - c.a1 * y + z2
                        state[k + 1] = c.b2 * x - c.a2 * y
                        x = y
                    }
                    // Reserve headroom and prevent hard digital clipping after stacked boosts.
                    x *= headroom
                    let rawMagnitude = abs(x)
                    if rawMagnitude > 0.98 {
                        let limited = 0.98 + 0.02 * (1 - exp(-Double(rawMagnitude - 0.98) / 0.02))
                        x = (x < 0 ? -1 : 1) * Float(min(limited, 1))
                    }
                    data[sampleIndex] = x
                    let magnitude = abs(x)
                    peak = max(peak, magnitude)
                    sumSquares += Double(x * x)
                    sampleCount += 1
                    sampleIndex += stride
                }
            }
            channelOffset += stride
        }

        guard sampleCount > 0 else { return }
        let rms = Float(sqrt(sumSquares / Double(sampleCount)))
        // Fast attack, slower release to avoid a nervous-looking visualizer.
        let rmsFactor: Float = rms > smoothedRMS ? 0.55 : 0.12
        let peakFactor: Float = peak > smoothedPeak ? 0.72 : 0.18
        smoothedRMS += (rms - smoothedRMS) * rmsFactor
        smoothedPeak += (peak - smoothedPeak) * peakFactor
        AudioFX.level = smoothedRMS
        AudioFX.peak = smoothedPeak
        for band in 0..<3 {
            let raw = Float(sqrt(bandSquares[band] / Double(sampleCount)))
            let sensitivity: Float = [7.0, 9.0, 8.0][band]
            let normalized = Float(pow(Double(min(1, raw * sensitivity)), 0.72))
            let factor: Float = normalized > smoothedBands[band] ? 0.48 : 0.13
            smoothedBands[band] += (normalized - smoothedBands[band]) * factor
        }
        AudioFX.bassLevel = smoothedBands[0]
        AudioFX.midLevel = smoothedBands[1]
        AudioFX.vocalLevel = smoothedBands[2]
    }
}


private struct BiquadBandpass {
    let b0: Float
    let b1: Float
    let b2: Float
    let a1: Float
    let a2: Float

    init(frequency: Double, sampleRate: Double, q: Double) {
        let w = 2 * Double.pi * frequency / sampleRate
        let alpha = sin(w) / (2 * q)
        let a0 = 1 + alpha
        b0 = Float(alpha / a0)
        b1 = 0
        b2 = Float(-alpha / a0)
        a1 = Float((-2 * cos(w)) / a0)
        a2 = Float((1 - alpha) / a0)
    }
}
