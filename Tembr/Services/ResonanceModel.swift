import Foundation

/// Резонанс: подборка по последним 500 лайкам и любимым авторам.
final class ResonanceModel: ObservableObject {
    @Published var tracks: [Track] = []
    @Published var loading = false
    private var task: Task<Void, Never>?

    func refresh(store: LibraryStore) {
        task?.cancel()
        task = Task { @MainActor [weak self] in
            await self?.build(store)
        }
    }

    @MainActor
    private func build(_ store: LibraryStore) async {
        let recent = Array(store.liked.prefix(500))
        let favorites = store.favoriteArtists
        let blocked = Set(store.liked.map { $0.id }).union(store.disliked)

        if recent.isEmpty && favorites.isEmpty {
            tracks = []
            return
        }
        loading = true
        defer { loading = false }
        try? await Task.sleep(nanoseconds: 600_000_000)
        if Task.isCancelled { return }

        var weights: [String: Double] = [:]
        var artists: [String: Artist] = [:]
        var genreCount: [String: Int] = [:]
        for t in recent {
            if let aid = t.artistID, t.source != .local {
                let a = Artist(source: t.source, sourceID: aid, name: t.artist, avatarURL: nil)
                weights[a.id, default: 0] += 1
                artists[a.id] = a
            }
            if t.genre != GenreMapper.other { genreCount[t.genre, default: 0] += 1 }
        }
        for a in favorites {
            weights[a.id, default: 0] += 3
            artists[a.id] = a
        }
        let top = weights.sorted { $0.value > $1.value }.prefix(6).compactMap { artists[$0.key] }

        var pool: [Track] = []
        await withTaskGroup(of: [Track].self) { group in
            for a in top {
                group.addTask { (try? await MusicHub.artistTracks(a)) ?? [] }
            }
            for await part in group { pool += part.prefix(12) }
        }
        if let g = genreCount.max(by: { $0.value < $1.value })?.key {
            let trending = (try? await AudiusAPI.trending()) ?? []
            pool += trending.filter { $0.genre == g }
        }
        if Task.isCancelled { return }

        var seen = Set<String>()
        let result = pool
            .filter { !blocked.contains($0.id) && seen.insert($0.id).inserted }
            .shuffled()
            .prefix(40)
        tracks = Array(result)
    }
}
