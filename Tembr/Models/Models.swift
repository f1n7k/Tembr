import Foundation

enum MusicSource: String, Codable, CaseIterable, Hashable {
    case audius, jamendo, soundcloud, archive, openverse, itunes, deezer, radio, local

    var title: String {
        switch self {
        case .audius: return "Audius"
        case .jamendo: return "Jamendo"
        case .soundcloud: return "SoundCloud"
        case .archive: return "Internet Archive"
        case .openverse: return "Openverse"
        case .itunes: return "Apple, 30 сек"
        case .deezer: return "Deezer, 30 сек"
        case .radio: return "Радио"
        case .local: return "Мой файл"
        }
    }

    static let remote: [MusicSource] = [.audius, .jamendo, .soundcloud, .archive, .openverse, .itunes, .deezer, .radio]

    var info: String {
        switch self {
        case .audius: return "Независимые артисты, полные треки"
        case .jamendo: return "Музыка Creative Commons, нужен ключ"
        case .soundcloud: return "Каталог SoundCloud, нужен ключ"
        case .archive: return "Архивные записи и концерты"
        case .openverse: return "Открыто лицензированное аудио"
        case .itunes: return "Отрывки из каталога Apple"
        case .deezer: return "Отрывки из каталога Deezer"
        case .radio: return "Radio Browser: прямые эфиры, поиск по названию"
        case .local: return ""
        }
    }

    var isEnabled: Bool { !UserDefaults.standard.bool(forKey: "api.off." + rawValue) }
    static var enabled: [MusicSource] { SourceRegistry.shared.orderedMusicSources.filter { $0.isEnabled } }
    var canDownload: Bool { ![.local, .itunes, .deezer, .radio].contains(self) }
}

enum FileLocations {
    static var documents: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }
    static var uploads: URL {
        let url = documents.appendingPathComponent("Uploads", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }
}

struct Track: Identifiable, Codable, Hashable {
    var id: String
    var source: MusicSource
    var sourceID: String
    var title: String
    var artist: String
    var artistID: String?
    var album: String?
    var artworkURL: URL?
    var streamURL: URL?
    var duration: Double
    var genre: String
    var localFileName: String?
    var localArtworkName: String?

    var artworkLocation: URL? {
        if let n = localArtworkName { return FileLocations.uploads.appendingPathComponent(n) }
        let saved = FileLocations.downloadedArtwork(id)
        if FileManager.default.fileExists(atPath: saved.path) { return saved }
        return artworkURL
    }

    var localFileURL: URL? {
        guard let n = localFileName else { return nil }
        return FileLocations.uploads.appendingPathComponent(n)
    }
}

struct Artist: Identifiable, Codable, Hashable {
    var source: MusicSource
    var sourceID: String
    var name: String
    var avatarURL: URL?

    var id: String { "\(source.rawValue):\(sourceID)" }
}

struct BannerItem: Identifiable, Codable, Hashable {
    var title: String
    var imageURL: URL?
    var artist: Artist?

    var id: String { artist?.id ?? title }
}

struct Playlist: Identifiable, Codable, Hashable {
    var id = UUID()
    var name: String
    var details: String = ""
    var tracks: [Track] = []
    var createdAt = Date()
}
