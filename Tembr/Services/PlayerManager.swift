import SwiftUI
import AVFoundation
import MediaPlayer
import UIKit

enum RepeatMode { case off, all, one }

final class PlayerManager: ObservableObject {
    @Published private(set) var queue: [Track] = []
    @Published private(set) var index: Int = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published var repeatMode: RepeatMode = .off
    @Published var shuffle = false { didSet { if shuffle { shuffleUpcoming() } } }
    @Published var errorText: String?

    private var player = AVPlayer()
    private var outgoing: AVPlayer?
    private var fadeTimer: Timer?
    private var timeObserver: Any?
    private var endObserver: NSObjectProtocol?
    private var artworkImage: UIImage?

    var current: Track? { queue.indices.contains(index) ? queue[index] : nil }

    init() {
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
        try? AVAudioSession.sharedInstance().setActive(true)
        observe()
        setupRemoteCommands()
    }

    private func observe() {
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            self?.tick(time)
        }
    }

    // MARK: Кроссфейд

    private func startCrossfade() {
        let fade = UserDefaults.standard.double(forKey: "crossfade")
        guard fade > 0, outgoing == nil, !isLoading, isPlaying, repeatMode != .one,
              duration > fade * 2, duration - currentTime <= fade else { return }
        let nextIndex = index + 1 < queue.count ? index + 1 : (repeatMode == .all ? 0 : -1)
        guard nextIndex >= 0 else { return }
        if let o = endObserver { NotificationCenter.default.removeObserver(o) }
        endObserver = nil
        if let o = timeObserver { player.removeTimeObserver(o) }
        outgoing = player
        player = AVPlayer()
        observe()
        index = nextIndex
        load()
    }

    private func ramp() {
        let fade = max(UserDefaults.standard.double(forKey: "crossfade"), 1)
        player.volume = 0
        fadeTimer?.invalidate()
        fadeTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            guard let self = self else { return }
            let v = min(self.player.volume + Float(0.1 / fade), 1)
            self.player.volume = v
            self.outgoing?.volume = 1 - v
            if v >= 1 { self.finishFade() }
        }
    }

    private func finishFade() {
        fadeTimer?.invalidate()
        fadeTimer = nil
        outgoing?.pause()
        outgoing = nil
        player.volume = 1
    }

    // MARK: Управление

    func play(_ tracks: [Track], startAt: Int = 0) {
        finishFade()
        guard !tracks.isEmpty else { return }
        queue = tracks
        index = min(max(startAt, 0), tracks.count - 1)
        if shuffle { shuffleUpcoming() }
        load()
    }

    /// Starts a new recommendation while fading the currently playing item out.
    func playCrossfaded(_ tracks: [Track], startAt: Int = 0) {
        guard !tracks.isEmpty else { return }
        if outgoing != nil { finishFade() }
        if let observer = timeObserver { player.removeTimeObserver(observer) }
        timeObserver = nil
        if let observer = endObserver { NotificationCenter.default.removeObserver(observer) }
        endObserver = nil
        outgoing = player
        player = AVPlayer()
        player.volume = 0
        observe()
        queue = tracks
        index = min(max(startAt, 0), tracks.count - 1)
        if shuffle { shuffleUpcoming() }
        load()
    }

    func toggle() { isPlaying ? pause() : resume() }

    func resume() {
        if player.currentItem == nil {
            load()
        } else {
            player.play()
            isPlaying = true
            updateNowPlaying()
        }
    }

    func pause() {
        finishFade()
        player.pause()
        AudioFX.level = 0
        isPlaying = false
        updateNowPlaying()
    }

    func next() {
        finishFade()
        guard !queue.isEmpty else { return }
        if index + 1 < queue.count {
            index += 1
            load()
        } else if repeatMode == .all {
            index = 0
            load()
        } else {
            pause()
            seek(to: 0)
        }
    }

    func previous() {
        finishFade()
        if currentTime > 3 { seek(to: 0); return }
        if index > 0 {
            index -= 1
            load()
        } else {
            seek(to: 0)
        }
    }

    func seek(to seconds: Double) {
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600))
        currentTime = seconds
        updateNowPlaying()
    }

    func cycleRepeat() {
        switch repeatMode {
        case .off: repeatMode = .all
        case .all: repeatMode = .one
        case .one: repeatMode = .off
        }
    }

    func stop() {
        finishFade()
        player.pause()
        player.replaceCurrentItem(with: nil)
        queue = []
        index = 0
        isPlaying = false
        isLoading = false
        currentTime = 0
        duration = 0
        updateNowPlaying()
    }

    // MARK: Очередь

    func playNext(_ t: Track) {
        if queue.isEmpty { play([t]); return }
        queue.insert(t, at: index + 1)
    }

    func enqueue(_ t: Track) {
        if queue.isEmpty { play([t]); return }
        queue.append(t)
    }

    func jump(to i: Int) {
        finishFade()
        guard queue.indices.contains(i) else { return }
        index = i
        load()
    }

    func removeFromQueue(at offsets: IndexSet) {
        finishFade()
        let removingCurrent = offsets.contains(index)
        let before = offsets.filter { $0 < index }.count
        queue.remove(atOffsets: offsets)
        index -= before
        if queue.isEmpty { stop(); return }
        if removingCurrent {
            index = min(index, queue.count - 1)
            load()
        }
    }

    func moveInQueue(from: IndexSet, to: Int) {
        let cur = index
        var order = Array(queue.indices)
        order.move(fromOffsets: from, toOffset: to)
        let old = queue
        queue = order.map { old[$0] }
        index = order.firstIndex(of: cur) ?? 0
    }

    private func shuffleUpcoming() {
        guard queue.count > index + 1 else { return }
        let head = Array(queue[0...index])
        let tail = Array(queue[(index + 1)...]).shuffled()
        queue = head + tail
    }

    // MARK: Загрузка трека

    private func load() {
        guard let track = current else { return }
        isLoading = true
        errorText = nil
        currentTime = 0
        duration = track.duration
        artworkImage = nil
        loadArtwork(track)
        Task { @MainActor [weak self] in
            do {
                let url = try await MusicHub.playableURL(for: track)
                guard let self = self, self.current?.id == track.id else { return }
                self.startItem(url)
            } catch {
                guard let self = self, self.current?.id == track.id else { return }
                self.finishFade()
                self.errorText = "Не получилось включить «\(track.title)»: \(error.localizedDescription)"
                self.isLoading = false
                self.isPlaying = false
            }
        }
    }

    private func startItem(_ url: URL) {
        let item = AVPlayerItem(url: url)
        if let o = endObserver { NotificationCenter.default.removeObserver(o) }
        endObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main
        ) { [weak self] _ in
            self?.trackEnded()
        }
        AudioFX.level = 0
        AudioFX.peak = 0
        AudioFX.attach(to: item)
        player.replaceCurrentItem(with: item)
        if outgoing != nil { ramp() }
        player.play()
        isPlaying = true
        isLoading = false
        updateNowPlaying()
    }

    private func trackEnded() {
        if repeatMode == .one {
            seek(to: 0)
            player.play()
        } else {
            next()
        }
    }

    private func tick(_ time: CMTime) {
        let s = time.seconds
        if s.isFinite { currentTime = s }
        if let d = player.currentItem?.duration.seconds, d.isFinite, d > 0 {
            duration = d
        }
        if player.currentItem != nil {
            let playing = player.timeControlStatus != .paused
            if playing != isPlaying && !isLoading { isPlaying = playing }
            if isLoading && player.timeControlStatus == .playing { isLoading = false }
            startCrossfade()
        }
    }

    // MARK: Экран блокировки

    private func setupRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.resume() }
            return .success
        }
        c.pauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.pause() }
            return .success
        }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.toggle() }
            return .success
        }
        c.nextTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.next() }
            return .success
        }
        c.previousTrackCommand.addTarget { [weak self] _ in
            DispatchQueue.main.async { self?.previous() }
            return .success
        }
        c.changePlaybackPositionCommand.addTarget { [weak self] event in
            if let e = event as? MPChangePlaybackPositionCommandEvent {
                let p = e.positionTime
                DispatchQueue.main.async { self?.seek(to: p) }
            }
            return .success
        }
    }

    private func loadArtwork(_ track: Track) {
        guard let url = track.artworkLocation else { return }
        Task { @MainActor [weak self] in
            let data: Data?
            if url.isFileURL {
                data = try? Data(contentsOf: url)
            } else {
                data = try? await URLSession.shared.data(from: url).0
            }
            guard let data, let img = UIImage(data: data),
                  let self = self, self.current?.id == track.id else { return }
            self.artworkImage = img
            self.updateNowPlaying()
        }
    }

    private func updateNowPlaying() {
        guard let t = current else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: t.title,
            MPMediaItemPropertyArtist: t.artist,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
        if let art = artworkImage {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: art.size) { _ in art }
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }
}
