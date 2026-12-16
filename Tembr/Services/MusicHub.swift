import Foundation

enum MusicHub {
    struct SearchOutput {
        var tracks: [Track] = []
        var artists: [Artist] = []
        var warnings: [String] = []
    }

    private struct Part {
        var source: MusicSource
        var tracks: [Track]
        var artists: [Artist]
        var warning: String?
    }

    // MARK: Поиск

    static func search(_ query: String) async -> SearchOutput {
        var parts: [MusicSource: Part] = [:]
        await withTaskGroup(of: Part.self) { group in
            for s in MusicSource.enabled {
                group.addTask { await searchOne(s, query) }
            }
            for await p in group { parts[p.source] = p }
        }

        var out = SearchOutput()
        var lists: [[Track]] = []
        for s in MusicSource.enabled {
            guard let p = parts[s] else { continue }
            lists.append(p.tracks)
            out.artists += p.artists
            if let w = p.warning { out.warnings.append(w) }
        }
        // чередуем источники, чтобы один не забивал всю выдачу
        var i = 0
        var added = true
        while added {
            added = false
            for l in lists where i < l.count {
                out.tracks.append(l[i])
                added = true
            }
            i += 1
        }
        return out
    }

    private static func searchOne(_ s: MusicSource, _ q: String) async -> Part {
        do {
            async let t = tracks(s, q)
            async let a = artists(s, q)
            let ar = (try? await a) ?? []
            let tr = try await t
            var arts = ar
            if s == .archive { arts = ArchiveAPI.searchArtists(tr) }
            return Part(source: s, tracks: tr, artists: arts, warning: nil)
        } catch {
            return Part(source: s, tracks: [], artists: [],
                        warning: "\(s.title): \(error.localizedDescription)")
        }
    }

    static func tracks(_ s: MusicSource, _ q: String) async throws -> [Track] {
        switch s {
        case .audius: return try await AudiusAPI.searchTracks(q)
        case .jamendo: return try await JamendoAPI.searchTracks(q)
        case .soundcloud: return try await SoundCloudAPI.searchTracks(q)
        case .archive: return try await ArchiveAPI.searchTracks(q)
        case .openverse: return try await OpenAPI.openverse(q)
        case .itunes: return try await OpenAPI.itunes(q)
        case .deezer: return try await DeezerAPI.search(q)
        case .radio: return try await RadioAPI.search(q)
        case .local: return []
        }
    }

    static func artists(_ s: MusicSource, _ q: String) async throws -> [Artist] {
        switch s {
        case .audius: return try await AudiusAPI.searchArtists(q)
        case .jamendo: return try await JamendoAPI.searchArtists(q)
        case .soundcloud: return try await SoundCloudAPI.searchArtists(q)
        case .archive, .openverse, .itunes, .deezer, .radio, .local: return []
        }
    }

    // MARK: Авторы

    static func artistTracks(_ a: Artist) async throws -> [Track] {
        switch a.source {
        case .audius: return try await AudiusAPI.artistTracks(a.sourceID)
        case .jamendo: return try await JamendoAPI.artistTracks(a.sourceID)
        case .soundcloud: return try await SoundCloudAPI.artistTracks(a.sourceID)
        case .archive: return try await ArchiveAPI.searchTracks(a.sourceID, creator: true)
        case .openverse, .itunes, .deezer, .radio, .local: return []
        }
    }

    /// Треки автора со всех сервисов, где нашёлся автор с таким же именем.
    static func artistTracksMerged(_ a: Artist) async -> (tracks: [Track], sources: [MusicSource], error: String?) {
        var all: [Track] = []
        var failure: String?
        do { all = try await artistTracks(a) } catch { failure = "\(a.source.title): \(error.localizedDescription)" }
        var sources: [MusicSource] = [a.source]
        let name = a.name.lowercased()
        for s in MusicSource.enabled where s != a.source && s != .archive {
            guard let found = try? await artists(s, a.name),
                  let match = found.first(where: { $0.name.lowercased() == name }),
                  let extra = try? await artistTracks(match), !extra.isEmpty else { continue }
            all += extra
            sources.append(s)
        }
        return (all, sources, all.isEmpty ? failure : nil)
    }

    // MARK: Воспроизведение

    static func playableURL(for t: Track) async throws -> URL {
        if let f = FileLocations.downloadedAudio(t.id) { return f }
        if t.source == .local {
            guard let f = t.localFileURL, FileManager.default.fileExists(atPath: f.path) else {
                throw ProviderError.noStream
            }
            return f
        }
        if t.source == .archive { return try await ArchiveAPI.resolveStream(t.sourceID) }
        // ссылки на отрывки Deezer временные, берём свежую
        if t.source == .deezer { return try await DeezerAPI.preview(t.sourceID) }
        guard let u = t.streamURL else { throw ProviderError.noStream }
        return u
    }

    // MARK: Баннеры

    static func initialBanners() async -> [BannerItem] {
        let tr = (try? await AudiusAPI.trending()) ?? []
        return bannerItems(from: tr, limit: 8)
    }

    static func banners(for out: SearchOutput) async -> [BannerItem] {
        var items: [BannerItem] = []
        var seen = Set<String>()

        func add(_ a: Artist, image: URL?) {
            guard seen.insert(a.name.lowercased()).inserted else { return }
            items.append(BannerItem(title: a.name, imageURL: a.avatarURL ?? image, artist: a))
        }

        for a in out.artists {
            let art = out.tracks.first(where: { $0.source == a.source && $0.artistID == a.sourceID })?.artworkURL
            add(a, image: art)
        }

        var counts: [String: Int] = [:]
        for t in out.tracks where t.genre != GenreMapper.other { counts[t.genre, default: 0] += 1 }
        if let g = counts.max(by: { $0.value < $1.value })?.key, let term = GenreMapper.searchTerm(for: g) {
            async let au = AudiusAPI.searchTracks(term)
            async let ja = JamendoAPI.searchTracks(term)
            var more = (try? await au) ?? []
            more += (try? await ja) ?? []
            for t in more {
                add(Artist(source: t.source, sourceID: t.artistID ?? t.sourceID, name: t.artist, avatarURL: nil),
                    image: t.artworkURL)
            }
        }
        return Array(items.prefix(10))
    }

    private static func bannerItems(from tracks: [Track], limit: Int) -> [BannerItem] {
        var seen = Set<String>()
        var items: [BannerItem] = []
        for t in tracks {
            guard seen.insert(t.artist.lowercased()).inserted else { continue }
            let a = Artist(source: t.source, sourceID: t.artistID ?? t.sourceID, name: t.artist, avatarURL: nil)
            items.append(BannerItem(title: t.artist, imageURL: t.artworkURL, artist: a))
            if items.count >= limit { break }
        }
        return items
    }
}
