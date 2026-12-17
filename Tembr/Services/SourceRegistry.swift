import Foundation
import SwiftUI

enum SourceAdapterKind: String, Codable {
    case audius, jamendo, soundcloud, archive, openverse, itunes, deezer, radio
    case embeddedBrowser
}

enum SourceCapability: String, Codable, Hashable, CaseIterable {
    case search, metadata, artwork, playback, preview, download, browser
}

struct SourceRegistryItem: Identifiable, Codable, Hashable {
    var id: String
    var name: String
    var summary: String
    var websiteURL: URL?
    var adapterKind: SourceAdapterKind
    var capabilities: Set<SourceCapability>
    var requiresAuthorization: Bool
    var enabled: Bool
    var priority: Int
    var isBuiltIn: Bool
    var lastChecked: Date?
    var isAvailable: Bool?

    var musicSource: MusicSource? { MusicSource(rawValue: id) }
    var capabilitiesSummary: String {
        let labels: [SourceCapability: String] = [
            .search: "Поиск", .metadata: "Метаданные", .artwork: "Обложки",
            .playback: "Воспроизведение", .preview: "Preview", .download: "Загрузка", .browser: "Браузер"
        ]
        return capabilities.sorted { $0.rawValue < $1.rawValue }.compactMap { labels[$0] }.joined(separator: " · ")
    }

    static func builtIns() -> [SourceRegistryItem] {
        let api: [(MusicSource, String, Set<SourceCapability>, Bool)] = [
            (.audius, "Независимые артисты и полные треки", [.search, .metadata, .artwork, .playback], false),
            (.jamendo, "Музыка с открытыми лицензиями; требуется client ID", [.search, .metadata, .artwork, .playback, .download], true),
            (.soundcloud, "Существующий legacy-адаптер; требуется миграция на OAuth 2.1/PKCE и повторная проверка", [.search, .metadata, .artwork], true),
            (.archive, "Архивные записи и концерты", [.search, .metadata, .artwork, .playback], false),
            (.openverse, "Поиск открыто лицензированного аудио", [.search, .metadata, .artwork], false),
            (.itunes, "Каталог Apple — короткие preview", [.search, .metadata, .artwork, .preview], false),
            (.deezer, "Каталог Deezer — доступность preview зависит от API", [.search, .metadata, .artwork, .preview], false),
            (.radio, "Каталог интернет-радиостанций", [.search, .metadata, .playback], false)
        ]
        var result = api.enumerated().map { index, item in
            let baseURL: URL?
            switch item.0 {
            case .audius: baseURL = URL(string: "https://api.audius.co")
            case .jamendo: baseURL = URL(string: "https://api.jamendo.com")
            case .soundcloud: baseURL = URL(string: "https://api.soundcloud.com")
            case .archive: baseURL = URL(string: "https://archive.org")
            case .openverse: baseURL = URL(string: "https://api.openverse.org")
            case .itunes: baseURL = URL(string: "https://itunes.apple.com")
            case .deezer: baseURL = URL(string: "https://api.deezer.com")
            case .radio: baseURL = URL(string: "https://de1.api.radio-browser.info")
            case .local: baseURL = nil
            }
            return SourceRegistryItem(id: item.0.rawValue, name: item.0.title, summary: item.1,
                               websiteURL: baseURL, adapterKind: SourceAdapterKind(rawValue: item.0.rawValue)!,
                               capabilities: item.2, requiresAuthorization: item.3,
                               enabled: item.0.isEnabled, priority: index, isBuiltIn: true,
                               lastChecked: nil, isAvailable: nil)
        }
        let browserOnly: [(String, String, String)] = [
            ("spotify", "Spotify", "Каталог и воспроизведение доступны только через официальные механизмы; API-поиск/плеер в Tembr пока не подключены."),
            ("youtube", "YouTube", "Браузерный режим. Защищённые аудиопотоки не извлекаются."),
            ("youtube-music", "YouTube Music", "Браузерный режим; официальная интеграция пока не подключена."),
            ("hitmo", "Hitmo", "Только пользовательская навигация в браузере; загрузка доступна лишь при явном разрешении правообладателя."),
            ("drivemusic", "DriveMusic", "Только пользовательская навигация в браузере; загрузка доступна лишь при явном разрешении правообладателя.")
        ]
        for (index, item) in browserOnly.enumerated() {
            let host: String
            switch item.0 {
            case "spotify": host = "open.spotify.com"
            case "youtube": host = "www.youtube.com"
            case "youtube-music": host = "music.youtube.com"
            case "hitmo": host = "rus.hitmos.fm"
            default: host = "ru.drivemusic.me"
            }
            let url = URL(string: "https://\(host)")
            result.append(SourceRegistryItem(id: item.0, name: item.1, summary: item.2,
                                             websiteURL: url, adapterKind: .embeddedBrowser,
                                             capabilities: [.browser], requiresAuthorization: item.0 == "spotify",
                                             enabled: false, priority: 8 + index,
                                             isBuiltIn: true, lastChecked: nil, isAvailable: nil))
        }
        return result
    }
}

private struct RemoteSourceCatalog: Decodable {
    struct Entry: Decodable {
        let id: String
        let name: String
        let summary: String
        let websiteURL: URL
        let adapterKind: SourceAdapterKind
        let capabilities: Set<SourceCapability>
        let requiresAuthorization: Bool
        let priority: Int?
    }
    let version: Int
    let sources: [Entry]
}

/// Persistent source registry. Remote catalog entries are data-only; no downloaded code is executed.
final class SourceRegistry: ObservableObject {
    static let shared = SourceRegistry()
    private let storageKey = "sourceRegistry.items.v1"
    private let catalogVersionKey = "sourceRegistry.catalogVersion"
    private let allowedCatalogHosts: Set<String> = ["open.spotify.com", "www.youtube.com", "music.youtube.com", "rus.hitmos.fm", "ru.drivemusic.me"]
    private let catalogURL = URL(string: "https://raw.githubusercontent.com/f1n7k/Tembr/main/source-catalog.json")!

    @Published private(set) var items: [SourceRegistryItem]

    private init() {
        let defaults = SourceRegistryItem.builtIns()
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([SourceRegistryItem].self, from: data) {
            var merged = defaults
            for item in saved {
                if let index = merged.firstIndex(where: { $0.id == item.id }) {
                    merged[index].enabled = item.enabled
                    merged[index].priority = item.priority
                    merged[index].lastChecked = item.lastChecked
                    merged[index].isAvailable = item.isAvailable
                } else if !item.isBuiltIn, Self.isSafeHTTPS(item.websiteURL) {
                    merged.append(item)
                }
            }
            items = merged.sorted { $0.priority < $1.priority }
        } else {
            items = defaults
        }
        normalizePriorities()
    }

    var orderedMusicSources: [MusicSource] {
        items.sorted { $0.priority < $1.priority }
            .compactMap { $0.enabled ? $0.musicSource : nil }
            .filter { $0 != .local && MusicSource.remote.contains($0) }
    }

    func setEnabled(_ enabled: Bool, for id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        guard items[index].isBuiltIn || Self.isSafeHTTPS(items[index].websiteURL) else { return }
        items[index].enabled = enabled
        if let source = items[index].musicSource {
            UserDefaults.standard.set(!enabled, forKey: "api.off." + source.rawValue)
        }
        persist()
    }

    func move(from source: IndexSet, to destination: Int) {
        items.move(fromOffsets: source, toOffset: destination)
        normalizePriorities()
        persist()
    }

    @discardableResult
    func addWebsite(name: String, urlString: String) -> Bool {
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanName.isEmpty, let url = URL(string: urlString),
              Self.isSafeHTTPS(url), let host = url.host?.lowercased() else { return false }
        let id = "website:" + host
        guard !items.contains(where: { $0.id == id }) else { return false }
        items.append(SourceRegistryItem(id: id, name: cleanName, summary: "Пользовательский сайт — браузерный режим.",
                                        websiteURL: url, adapterKind: .embeddedBrowser,
                                        capabilities: [.browser], requiresAuthorization: false,
                                        enabled: true, priority: items.count, isBuiltIn: false,
                                        lastChecked: nil, isAvailable: nil))
        persist()
        return true
    }

    func remove(_ id: String) {
        guard let index = items.firstIndex(where: { $0.id == id }), !items[index].isBuiltIn else { return }
        items.remove(at: index)
        normalizePriorities()
        persist()
    }

    func checkAvailability(_ id: String) async {
        guard let index = items.firstIndex(where: { $0.id == id }),
              let url = items[index].websiteURL ?? Self.baseURL(for: items[index].musicSource) else { return }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 10
        let available: Bool
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            available = (200..<500).contains(status)
        } catch {
            available = false
        }
        await MainActor.run {
            if let current = self.items.firstIndex(where: { $0.id == id }) {
                self.items[current].lastChecked = Date()
                self.items[current].isAvailable = available
                self.persist()
            }
        }
    }

    func refreshRemoteCatalog() async throws {
        guard catalogURL.scheme == "https", catalogURL.host == "raw.githubusercontent.com" else {
            throw ProviderError.badData
        }
        let (data, response) = try await URLSession.shared.data(from: catalogURL)
        guard (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) == true,
              data.count <= 1_000_000 else { throw ProviderError.badData }
        let catalog = try JSONDecoder().decode(RemoteSourceCatalog.self, from: data)
        guard catalog.version >= UserDefaults.standard.integer(forKey: catalogVersionKey),
              catalog.sources.count <= 100 else { throw ProviderError.badData }
        var seen = Set<String>()
        for entry in catalog.sources {
            guard !entry.id.isEmpty, entry.id.count <= 80,
                  seen.insert(entry.id).inserted, Self.isSafeHTTPS(entry.websiteURL),
                  allowedCatalogHosts.contains(entry.websiteURL.host?.lowercased() ?? ""),
                  entry.adapterKind == .embeddedBrowser else { throw ProviderError.badData }
        }
        await MainActor.run {
            for entry in catalog.sources {
                let item = SourceRegistryItem(id: entry.id, name: entry.name, summary: entry.summary,
                                              websiteURL: entry.websiteURL, adapterKind: entry.adapterKind,
                                              capabilities: entry.capabilities, requiresAuthorization: entry.requiresAuthorization,
                                              enabled: false, priority: self.items.count + (entry.priority ?? 0), isBuiltIn: false,
                                              lastChecked: nil, isAvailable: nil)
                if let index = self.items.firstIndex(where: { $0.id == item.id }) {
                    self.items[index].name = item.name
                    self.items[index].summary = item.summary
                    self.items[index].websiteURL = item.websiteURL
                    self.items[index].capabilities = item.capabilities
                    self.items[index].requiresAuthorization = item.requiresAuthorization
                    self.items[index].priority = 8 + (entry.priority ?? index)
                } else {
                    self.items.append(item)
                }
            }
            UserDefaults.standard.set(catalog.version, forKey: self.catalogVersionKey)
            self.persist()
        }
    }

    private static func isSafeHTTPS(_ url: URL?) -> Bool {
        guard let url, url.scheme?.lowercased() == "https",
              let host = url.host?.lowercased(), host.contains("."),
              !host.hasSuffix(".local"), host != "localhost",
              !host.split(separator: ".").allSatisfy({ Int($0) != nil }),
              url.user == nil, url.password == nil else { return false }
        return true
    }

    static func baseURL(for source: MusicSource?) -> URL? {
        guard let source else { return nil }
        switch source {
        case .audius: return URL(string: "https://api.audius.co")
        case .jamendo: return URL(string: "https://api.jamendo.com")
        case .soundcloud: return URL(string: "https://api.soundcloud.com")
        case .archive: return URL(string: "https://archive.org")
        case .openverse: return URL(string: "https://api.openverse.org")
        case .itunes: return URL(string: "https://itunes.apple.com")
        case .deezer: return URL(string: "https://api.deezer.com")
        case .radio: return URL(string: "https://de1.api.radio-browser.info")
        case .local: return nil
        }
    }

    private func normalizePriorities() {
        for index in items.indices { items[index].priority = index }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(items) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
        objectWillChange.send()
    }
}

protocol MusicSourceAdapter {
    func searchTracks(_ query: String) async throws -> [Track]
    func searchArtists(_ query: String) async throws -> [Artist]
    func artistTracks(_ artist: Artist) async throws -> [Track]
    func checkAvailability() async throws -> Bool
}

struct BuiltInMusicSourceAdapter: MusicSourceAdapter {
    let source: MusicSource

    func searchTracks(_ query: String) async throws -> [Track] {
        switch source {
        case .audius: return try await AudiusAPI.searchTracks(query)
        case .jamendo: return try await JamendoAPI.searchTracks(query)
        case .soundcloud: return try await SoundCloudAPI.searchTracks(query)
        case .archive: return try await ArchiveAPI.searchTracks(query)
        case .openverse: return try await OpenAPI.openverse(query)
        case .itunes: return try await OpenAPI.itunes(query)
        case .deezer: return try await DeezerAPI.search(query)
        case .radio: return try await RadioAPI.search(query)
        case .local: return []
        }
    }

    func searchArtists(_ query: String) async throws -> [Artist] {
        switch source {
        case .audius: return try await AudiusAPI.searchArtists(query)
        case .jamendo: return try await JamendoAPI.searchArtists(query)
        case .soundcloud: return try await SoundCloudAPI.searchArtists(query)
        default: return []
        }
    }

    func artistTracks(_ artist: Artist) async throws -> [Track] {
        switch source {
        case .audius: return try await AudiusAPI.artistTracks(artist.sourceID)
        case .jamendo: return try await JamendoAPI.artistTracks(artist.sourceID)
        case .soundcloud: return try await SoundCloudAPI.artistTracks(artist.sourceID)
        case .archive: return try await ArchiveAPI.searchTracks(artist.sourceID, creator: true)
        default: return []
        }
    }

    func checkAvailability() async throws -> Bool {
        guard let url = SourceRegistry.baseURL(for: source) else { return false }
        var request = URLRequest(url: url)
        request.httpMethod = "HEAD"
        request.timeoutInterval = 10
        let (_, response) = try await URLSession.shared.data(for: request)
        return (200..<500).contains((response as? HTTPURLResponse)?.statusCode ?? 0)
    }
}
