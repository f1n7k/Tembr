import Foundation

extension FileLocations {
    static var downloads: URL {
        let url = documents.appendingPathComponent("Downloads", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    static let audioExtensions = ["mp3", "m4a", "aac", "flac", "wav"]

    static func safeName(_ id: String) -> String {
        String(HTTP.enc(id).suffix(180))
    }

    static func downloadedAudio(_ id: String) -> URL? {
        let base = downloads.appendingPathComponent(safeName(id))
        for ext in audioExtensions {
            let url = base.appendingPathExtension(ext)
            if FileManager.default.fileExists(atPath: url.path) { return url }
        }
        return nil
    }

    static func downloadedArtwork(_ id: String) -> URL {
        downloads.appendingPathComponent(safeName(id)).appendingPathExtension("art")
    }

    static func removeDownload(_ id: String) {
        if let f = downloadedAudio(id) { try? FileManager.default.removeItem(at: f) }
        try? FileManager.default.removeItem(at: downloadedArtwork(id))
    }
}

/// Офлайн-копии треков. Все методы вызываются с главного потока.
final class DownloadManager: ObservableObject {
    static let autoKey = "autoDownloadLiked"

    @Published private(set) var tracks: [Track] = []
    @Published private(set) var active: Set<String> = []
    @Published private(set) var totalBytes: Int64 = 0
    @Published var lastError: String?

    /// Удалённые вручную: автоскачивание их не возвращает
    private var excluded: Set<String> = []
    private var pending: [Track] = []
    private var running = 0
    private let indexURL = FileLocations.documents.appendingPathComponent("downloads.json")

    private struct Index: Codable {
        var tracks: [Track]
        var excluded: Set<String>
    }

    init() {
        if let data = try? Data(contentsOf: indexURL),
           let index = try? JSONDecoder().decode(Index.self, from: data) {
            tracks = index.tracks.filter { FileLocations.downloadedAudio($0.id) != nil }
            excluded = index.excluded
        }
        updateSize()
    }

    func isDownloaded(_ t: Track) -> Bool { tracks.contains(where: { $0.id == t.id }) }
    func isDownloading(_ t: Track) -> Bool { active.contains(t.id) }

    func download(_ list: [Track]) {
        lastError = nil
        for t in list where t.source.canDownload && !isDownloaded(t) && !active.contains(t.id) {
            excluded.remove(t.id)
            active.insert(t.id)
            pending.append(t)
        }
        pump()
    }

    func autoDownload(_ list: [Track]) {
        guard UserDefaults.standard.bool(forKey: Self.autoKey) else { return }
        download(list.filter { !excluded.contains($0.id) })
    }

    func delete(_ list: [Track]) {
        for t in list {
            excluded.insert(t.id)
            active.remove(t.id)
            pending.removeAll(where: { $0.id == t.id })
            FileLocations.removeDownload(t.id)
            tracks.removeAll(where: { $0.id == t.id })
        }
        save()
    }

    func deleteAll() {
        delete(tracks + pending)
    }

    private func pump() {
        while running < 2 && !pending.isEmpty {
            let t = pending.removeFirst()
            running += 1
            Task { @MainActor [weak self] in
                await self?.fetch(t)
            }
        }
    }

    @MainActor
    private func fetch(_ t: Track) async {
        do {
            try await Self.saveFiles(t)
            if active.contains(t.id) {
                tracks.insert(t, at: 0)
                save()
            } else {
                FileLocations.removeDownload(t.id)
            }
        } catch {
            lastError = "Не скачалось «\(t.title)»: \(error.localizedDescription)"
        }
        active.remove(t.id)
        running -= 1
        pump()
    }

    private static func saveFiles(_ t: Track) async throws {
        let source = try await MusicHub.playableURL(for: t)
        let result = try await URLSession.shared.download(from: source)
        let temp = result.0
        let response = result.1
        if let h = response as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            throw ProviderError.http(h.statusCode)
        }
        let mime = response.mimeType?.lowercased() ?? ""
        if mime.hasPrefix("text/") || mime.contains("json") { throw ProviderError.noStream }

        var ext = source.pathExtension.lowercased()
        if mime.contains("mpeg") || mime.contains("mp3") { ext = "mp3" }
        else if mime.contains("mp4") || mime.contains("m4a") { ext = "m4a" }
        else if mime.contains("aac") { ext = "aac" }
        else if mime.contains("flac") { ext = "flac" }
        else if mime.contains("wav") { ext = "wav" }
        if !FileLocations.audioExtensions.contains(ext) { ext = "mp3" }

        let dest = FileLocations.downloads
            .appendingPathComponent(FileLocations.safeName(t.id))
            .appendingPathExtension(ext)
        try? FileManager.default.removeItem(at: dest)
        try FileManager.default.moveItem(at: temp, to: dest)

        if let art = t.artworkURL,
           let response = try? await URLSession.shared.data(from: art) {
            try? response.0.write(to: FileLocations.downloadedArtwork(t.id))
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(Index(tracks: tracks, excluded: excluded)) {
            try? data.write(to: indexURL, options: .atomic)
        }
        updateSize()
    }

    private func updateSize() {
        var sum: Int64 = 0
        let files = (try? FileManager.default.contentsOfDirectory(
            at: FileLocations.downloads, includingPropertiesForKeys: [.fileSizeKey])) ?? []
        for f in files {
            sum += Int64((try? f.resourceValues(forKeys: [.fileSizeKey]))?.fileSize ?? 0)
        }
        totalBytes = sum
    }

    var sizeText: String {
        ByteCountFormatter.string(fromByteCount: totalBytes, countStyle: .file)
    }
}
