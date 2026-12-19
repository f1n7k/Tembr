import SwiftUI

final class LibraryStore: ObservableObject {
    @Published var liked: [Track] = [] { didSet { save() } }
    @Published var disliked: [String] = [] { didSet { save() } }
    @Published var playlists: [Playlist] = [] { didSet { save() } }
    @Published var favoriteArtists: [Artist] = [] { didSet { save() } }
    @Published var searchHistory: [String] = [] { didSet { save() } }
    @Published var uploaded: [Track] = [] { didSet { save() } }
    @Published var lyrics: [String: String] = [:] { didSet { save() } }
    @Published var bannerItems: [BannerItem] = [] { didSet { save() } }

    private var loading = true
    private let fileURL = FileLocations.documents.appendingPathComponent("library.json")

    private struct Snapshot: Codable {
        var liked: [Track] = []
        var disliked: [String] = []
        var playlists: [Playlist] = []
        var favoriteArtists: [Artist] = []
        var searchHistory: [String] = []
        var uploaded: [Track] = []
        var lyrics: [String: String] = [:]
        var bannerItems: [BannerItem] = []

        init() {}

        init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            liked = try c.decodeIfPresent([Track].self, forKey: .liked) ?? []
            disliked = try c.decodeIfPresent([String].self, forKey: .disliked) ?? []
            playlists = try c.decodeIfPresent([Playlist].self, forKey: .playlists) ?? []
            favoriteArtists = try c.decodeIfPresent([Artist].self, forKey: .favoriteArtists) ?? []
            searchHistory = try c.decodeIfPresent([String].self, forKey: .searchHistory) ?? []
            uploaded = try c.decodeIfPresent([Track].self, forKey: .uploaded) ?? []
            lyrics = try c.decodeIfPresent([String: String].self, forKey: .lyrics) ?? [:]
            bannerItems = try c.decodeIfPresent([BannerItem].self, forKey: .bannerItems) ?? []
        }
    }

    init() {
        load()
        loading = false
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL),
              let s = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        liked = s.liked
        disliked = s.disliked
        playlists = s.playlists
        favoriteArtists = s.favoriteArtists
        searchHistory = s.searchHistory
        uploaded = s.uploaded
        lyrics = s.lyrics
        bannerItems = s.bannerItems
    }

    private func save() {
        guard !loading else { return }
        var s = Snapshot()
        s.liked = liked
        s.disliked = disliked
        s.playlists = playlists
        s.favoriteArtists = favoriteArtists
        s.searchHistory = searchHistory
        s.uploaded = uploaded
        s.lyrics = lyrics
        s.bannerItems = bannerItems
        if let data = try? JSONEncoder().encode(s) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }

    // MARK: Лайки

    func isLiked(_ t: Track) -> Bool { liked.contains(where: { $0.id == t.id }) }

    func toggleLike(_ t: Track) {
        if let i = liked.firstIndex(where: { $0.id == t.id }) {
            liked.remove(at: i)
        } else {
            liked.insert(t, at: 0)
            disliked.removeAll(where: { $0 == t.id })
        }
    }

    /// «Не нравится»: убрать из лайков и больше не предлагать в Резонансе
    func dislike(_ t: Track) {
        liked.removeAll(where: { $0.id == t.id })
        if !disliked.contains(t.id) { disliked.append(t.id) }
    }

    // MARK: Плейлисты

    @discardableResult
    func createPlaylist(_ name: String) -> UUID {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let p = Playlist(name: clean.isEmpty ? "Новый плейлист" : clean)
        playlists.append(p)
        return p.id
    }

    func deletePlaylist(_ id: UUID) { playlists.removeAll(where: { $0.id == id }) }

    func updatePlaylist(_ id: UUID, name: String, details: String) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !clean.isEmpty { playlists[i].name = clean }
        playlists[i].details = details
    }

    func add(_ t: Track, to id: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        if !playlists[i].tracks.contains(where: { $0.id == t.id }) { playlists[i].tracks.append(t) }
    }

    func remove(trackIDs: [String], from id: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[i].tracks.removeAll(where: { trackIDs.contains($0.id) })
    }

    func moveTracks(in id: UUID, from: IndexSet, to: Int) {
        guard let i = playlists.firstIndex(where: { $0.id == id }) else { return }
        playlists[i].tracks.move(fromOffsets: from, toOffset: to)
    }

    /// Permanently randomizes the stored playlist order, not just the playback queue.
    func shufflePlaylist(_ id: UUID) {
        guard let i = playlists.firstIndex(where: { $0.id == id }), playlists[i].tracks.count > 1 else { return }
        playlists[i].tracks.shuffle()
    }

    // MARK: Авторы

    func isFavorite(_ a: Artist) -> Bool { favoriteArtists.contains(where: { $0.id == a.id }) }

    func toggleFavorite(_ a: Artist) {
        if let i = favoriteArtists.firstIndex(where: { $0.id == a.id }) {
            favoriteArtists.remove(at: i)
        } else {
            favoriteArtists.insert(a, at: 0)
        }
    }

    // MARK: История поиска

    func addHistory(_ q: String) {
        searchHistory.removeAll(where: { $0.lowercased() == q.lowercased() })
        searchHistory.insert(q, at: 0)
        if searchHistory.count > 50 { searchHistory = Array(searchHistory.prefix(50)) }
    }

    func removeHistory(_ q: String) { searchHistory.removeAll(where: { $0 == q }) }
    func clearHistory() { searchHistory = [] }

    // MARK: Свои треки

    func addUploaded(_ t: Track) { uploaded.insert(t, at: 0) }

    func updateUploadedMetadata(trackID: String, title: String, artist: String, genre: String) {
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanArtist = artist.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanTitle.isEmpty, !cleanArtist.isEmpty else { return }
        func updated(_ track: Track) -> Track {
            var copy = track
            copy.title = cleanTitle
            copy.artist = cleanArtist
            copy.genre = genre
            return copy
        }
        uploaded = uploaded.map { $0.id == trackID ? updated($0) : $0 }
        liked = liked.map { $0.id == trackID ? updated($0) : $0 }
        for playlistIndex in playlists.indices {
            playlists[playlistIndex].tracks = playlists[playlistIndex].tracks.map {
                $0.id == trackID ? updated($0) : $0
            }
        }
    }

    /// Saves a user-selected cover for any track ID. Track.artworkLocation resolves this override globally.
    func saveArtwork(for trackID: String, data: Data) -> Bool {
        guard !trackID.isEmpty, !data.isEmpty else { return false }
        let destination = FileLocations.downloadedArtwork(trackID)
        do {
            try data.write(to: destination, options: .atomic)
            objectWillChange.send()
            return true
        } catch {
            return false
        }
    }

    func deleteUploaded(_ t: Track) {
        uploaded.removeAll(where: { $0.id == t.id })
        liked.removeAll(where: { $0.id == t.id })
        for i in playlists.indices { playlists[i].tracks.removeAll(where: { $0.id == t.id }) }
        if let f = t.localFileURL { try? FileManager.default.removeItem(at: f) }
        if let n = t.localArtworkName {
            try? FileManager.default.removeItem(at: FileLocations.uploads.appendingPathComponent(n))
        }
    }
}

// MARK: Резервная копия

extension LibraryStore {
    var backupURL: URL { fileURL }

    /// Добавляет данные из копии к текущим, ничего не удаляя. Свои файлы в копию не входят.
    func importBackup(_ url: URL) -> String {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url),
              let s = try? JSONDecoder().decode(Snapshot.self, from: data) else {
            return "Не получилось прочитать файл"
        }
        liked += s.liked.filter { n in n.source != .local && !liked.contains(where: { $0.id == n.id }) }
        disliked += s.disliked.filter { !disliked.contains($0) }
        for var p in s.playlists where !playlists.contains(where: { $0.id == p.id }) {
            p.tracks.removeAll(where: { $0.source == .local })
            playlists.append(p)
        }
        favoriteArtists += s.favoriteArtists.filter { n in !favoriteArtists.contains(where: { $0.id == n.id }) }
        searchHistory += s.searchHistory.filter { !searchHistory.contains($0) }
        for p in s.playlists {
            for t in p.tracks where t.source != .local { add(t, to: p.id) }
        }
        lyrics.merge(s.lyrics) { old, _ in old }
        return "Импортировано"
    }
}
