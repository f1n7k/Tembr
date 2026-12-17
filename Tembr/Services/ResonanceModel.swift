import Foundation

/// Recommendation session with deduplication, refresh rotation and incremental batches.
final class ResonanceModel: ObservableObject {
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var loading = false
    @Published private(set) var loadingMore = false
    @Published private(set) var hasMore = false
    @Published private(set) var errorMessage: String?

    private var task: Task<Void, Never>?
    private var candidates: [Track] = []
    private var cursor = 0
    private var recentIDs: [String] = []
    private let pageSize = 12
    private var generation = 0

    func refresh(store: LibraryStore) {
        task?.cancel()
        generation += 1
        let requestGeneration = generation
        loading = true
        loadingMore = false
        errorMessage = nil
        task = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.build(store, generation: requestGeneration)
        }
    }

    @MainActor
    func loadMore() {
        guard !loading, !loadingMore, hasMore else { return }
        loadingMore = true
        defer { loadingMore = false }
        appendNextPage()
    }

    @MainActor
    private func build(_ store: LibraryStore, generation requestGeneration: Int) async {
        defer {
            if generation == requestGeneration { loading = false }
        }

        let liked = Array(store.liked.prefix(500))
        let favorites = store.favoriteArtists
        let blocked = Set(store.liked.map(\.id)).union(store.disliked)
        guard !liked.isEmpty || !favorites.isEmpty else {
            tracks = []
            candidates = []
            cursor = 0
            hasMore = false
            errorMessage = "Добавь лайки или любимых исполнителей, чтобы собрать рекомендации."
            return
        }

        var weights: [String: Double] = [:]
        var artists: [String: Artist] = [:]
        var genreCount: [String: Int] = [:]
        for track in liked {
            if let artistID = track.artistID, track.source != .local {
                let artist = Artist(source: track.source, sourceID: artistID, name: track.artist, avatarURL: nil)
                weights[artist.id, default: 0] += 1
                artists[artist.id] = artist
            }
            if track.genre != GenreMapper.other { genreCount[track.genre, default: 0] += 1 }
        }
        for artist in favorites {
            weights[artist.id, default: 0] += 3
            artists[artist.id] = artist
        }
        let topArtists = weights.sorted { $0.value > $1.value }.prefix(8).compactMap { artists[$0.key] }
        let preferredGenre = genreCount.max(by: { $0.value < $1.value })?.key
        var pool: [Track] = []

        await withTaskGroup(of: [Track].self) { group in
            for artist in topArtists {
                group.addTask { (try? await MusicHub.artistTracks(artist)) ?? [] }
            }
            if let genre = preferredGenre, let term = GenreMapper.searchTerm(for: genre) {
                group.addTask { (try? await MusicHub.tracks(.audius, term)) ?? [] }
                group.addTask { (try? await MusicHub.tracks(.jamendo, term)) ?? [] }
            }
            group.addTask { (try? await AudiusAPI.trending()) ?? [] }
            for await result in group {
                if Task.isCancelled { group.cancelAll(); return }
                pool.append(contentsOf: result)
            }
        }

        guard !Task.isCancelled, generation == requestGeneration else { return }
        var seen = Set<String>()
        let unique = pool.filter { track in
            !blocked.contains(track.id) && seen.insert(track.id).inserted
        }
        guard !unique.isEmpty else {
            candidates = []
            tracks = []
            cursor = 0
            hasMore = false
            errorMessage = "Пока не удалось найти новые треки. Попробуй обновить подборку позже."
            return
        }

        // Prefer tracks not shown in recent refreshes, but fall back to the full pool
        // when the catalogue is small so the user never gets a permanently empty page.
        let recent = Set(recentIDs)
        let fresh = unique.filter { !recent.contains($0.id) }.shuffled()
        candidates = (fresh.isEmpty ? unique.shuffled() : fresh) + unique.filter { recent.contains($0.id) }.shuffled()
        cursor = 0
        tracks = []
        appendNextPage()
        errorMessage = tracks.isEmpty ? "Не нашлось доступных рекомендаций." : nil
    }

    @MainActor
    private func appendNextPage() {
        guard cursor < candidates.count else {
            hasMore = false
            return
        }
        let end = min(cursor + pageSize, candidates.count)
        let page = Array(candidates[cursor..<end])
        cursor = end
        let existing = Set(tracks.map(\.id))
        let fresh = page.filter { !existing.contains($0.id) }
        tracks.append(contentsOf: fresh)
        for track in fresh {
            recentIDs.append(track.id)
        }
        if recentIDs.count > 240 { recentIDs.removeFirst(recentIDs.count - 240) }
        hasMore = cursor < candidates.count
    }
}
