import AVFoundation
import MediaToolbox

/// Эквалайзер и измерение громкости прямо в потоке AVPlayer.
enum AudioFX {
    static let bands: [Double] = [60, 230, 910, 3600, 14000]
    static var gains: [Double] = UserDefaults.standard.array(forKey: "eq.gains") as? [Double] ?? [0, 0, 0, 0, 0] {
        didSet { UserDefaults.standard.set(gains, forKey: "eq.gains") }
    }
    static var level: Float = 0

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
                    c.isFloat = format.pointee.mFormatFlags & kAudioFormatFlagIsFloat != 0
                        && format.pointee.mBitsPerChannel == 32
                },
                unprepare: nil,
                process: { tap, frames, _, buffers, framesOut, flagsOut in
                    let status = MTAudioProcessingTapGetSourceAudio(tap, frames, buffers, flagsOut, nil, framesOut)
                    guard status == noErr else { return }
                    let c = Unmanaged<TapContext>.fromOpaque(MTAudioProcessingTapGetStorage(tap)).takeUnretainedValue()
                    c.process(UnsafeMutableAudioBufferListPointer(buffers))
                })
            var tap: Unmanaged<MTAudioProcessingTap>?
            let status = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks,
                                                    kMTAudioProcessingTapCreationFlag_PostEffects, &tap)
            // Create возвращает +1: владение передаём ARC
            guard status == noErr, let created = tap?.takeRetainedValue() else {
                // finalize не вызовется, освобождаем контекст сами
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

final class TapContext {
    var rate: Double = 44100
    var isFloat = true
    private var state = [Float](repeating: 0, count: 8 * 5 * 2)

    func process(_ list: UnsafeMutableAudioBufferListPointer) {
        guard isFloat else { return }
        let gains = AudioFX.gains
        var sum: Float = 0
        var count = 0
        var channel = 0
        for buffer in list {
            guard let raw = buffer.mData else { continue }
            let data = raw.assumingMemoryBound(to: Float.self)
            let stride = max(Int(buffer.mNumberChannels), 1)
            let total = Int(buffer.mDataByteSize) / MemoryLayout<Float>.size
            for ch in 0..<stride where channel + ch < 8 {
                for band in 0..<min(gains.count, 5) where gains[band] != 0 && AudioFX.bands[band] < rate / 2 {
                    // пиковый фильтр (RBJ), Q = 1
                    let a = pow(10, gains[band] / 40)
                    let w = 2 * Double.pi * AudioFX.bands[band] / rate
                    let alpha = sin(w) / 2
                    let a0 = 1 + alpha / a
                    let b0 = Float((1 + alpha * a) / a0)
                    let b1 = Float(-2 * cos(w) / a0)
                    let b2 = Float((1 - alpha * a) / a0)
                    let a2 = Float((1 - alpha / a) / a0)
                    let k = ((channel + ch) * 5 + band) * 2
                    var z1 = state[k]
                    var z2 = state[k + 1]
                    var i = ch
                    while i < total {
                        let x = data[i]
                        let y = b0 * x + z1
                        z1 = b1 * x - b1 * y + z2
                        z2 = b2 * x - a2 * y
                        data[i] = y
                        i += stride
                    }
                    state[k] = z1
                    state[k + 1] = z2
                }
            }
            var i = 0
            while i < total {
                sum += data[i] * data[i]
                count += 1
                i += 8
            }
            channel += stride
        }
        if count > 0 { AudioFX.level = (sum / Float(count)).squareRoot() }
    }
}
