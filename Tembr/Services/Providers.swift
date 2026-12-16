import Foundation

// MARK: - Audius

enum AudiusAPI {
    static let base = "https://api.audius.co/v1"

    static func url(_ path: String, _ q: [String: String] = [:]) -> URL? {
        var c = URLComponents(string: base + path)
        var items = q.map { URLQueryItem(name: $0.key, value: $0.value) }
        items.append(URLQueryItem(name: "app_name", value: "Tembr"))
        let key = Keys.get("audius")
        if !key.isEmpty { items.append(URLQueryItem(name: "api_key", value: key)) }
        c?.queryItems = items
        return c?.url
    }

    static func image(_ d: [String: Any]?) -> URL? {
        guard let d = d else { return nil }
        let s = d.s("480x480") ?? d.s("1000x1000") ?? d.s("150x150")
        return s.flatMap { URL(string: $0) }
    }

    static func track(_ d: [String: Any]) -> Track? {
        guard let id = d.s("id"), let title = d.s("title") else { return nil }
        let user = d.o("user")
        return Track(
            id: "audius:\(id)", source: .audius, sourceID: id,
            title: title,
            artist: user?.s("name") ?? "Неизвестный автор",
            artistID: user?.s("id"),
            album: nil,
            artworkURL: image(d.o("artwork")),
            streamURL: url("/tracks/\(id)/stream"),
            duration: d.d("duration") ?? 0,
            genre: GenreMapper.map(d.s("genre"))
        )
    }

    static func artist(_ d: [String: Any]) -> Artist? {
        guard let id = d.s("id"), let name = d.s("name") else { return nil }
        return Artist(source: .audius, sourceID: id, name: name, avatarURL: image(d.o("profile_picture")))
    }

    private static func data(_ u: URL?) async throws -> [[String: Any]] {
        guard let u = u else { throw ProviderError.badData }
        guard let root = try await HTTP.json(u) as? [String: Any] else { throw ProviderError.badData }
        return root.a("data")
    }

    static func searchTracks(_ q: String) async throws -> [Track] {
        try await data(url("/tracks/search", ["query": q, "limit": "20"])).compactMap { track($0) }
    }

    static func searchArtists(_ q: String) async throws -> [Artist] {
        try await data(url("/users/search", ["query": q, "limit": "8"])).compactMap { artist($0) }
    }

    static func artistTracks(_ id: String) async throws -> [Track] {
        try await data(url("/users/\(id)/tracks", ["limit": "50"])).compactMap { track($0) }
    }

    static func trending() async throws -> [Track] {
        try await data(url("/tracks/trending", ["limit": "20"])).compactMap { track($0) }
    }
}

// MARK: - Jamendo

enum JamendoAPI {
    static func url(_ path: String, _ q: [String: String]) throws -> URL {
        let key = Keys.get("jamendo")
        guard !key.isEmpty else { throw ProviderError.missingKey }
        var c = URLComponents(string: "https://api.jamendo.com/v3.0" + path)
        var items = [URLQueryItem(name: "client_id", value: key),
                     URLQueryItem(name: "format", value: "json")]
        items += q.map { URLQueryItem(name: $0.key, value: $0.value) }
        c?.queryItems = items
        guard let u = c?.url else { throw ProviderError.badData }
        return u
    }

    static func track(_ d: [String: Any]) -> Track? {
        guard let id = d.s("id"), let name = d.s("name"),
              let audio = d.s("audio"), let stream = URL(string: audio) else { return nil }
        let genres = (d.o("musicinfo")?.o("tags")?["genres"] as? [String]) ?? []
        let art = d.s("image") ?? d.s("album_image")
        return Track(
            id: "jamendo:\(id)", source: .jamendo, sourceID: id,
            title: name,
            artist: d.s("artist_name") ?? "Неизвестный автор",
            artistID: d.s("artist_id"),
            album: d.s("album_name"),
            artworkURL: art.flatMap { URL(string: $0) },
            streamURL: stream,
            duration: d.d("duration") ?? 0,
            genre: GenreMapper.map(genres.first)
        )
    }

    private static func results(_ u: URL) async throws -> [[String: Any]] {
        guard let root = try await HTTP.json(u) as? [String: Any] else { throw ProviderError.badData }
        return root.a("results")
    }

    static func searchTracks(_ q: String) async throws -> [Track] {
        let u = try url("/tracks/", ["search": q, "limit": "20", "include": "musicinfo"])
        return try await results(u).compactMap { track($0) }
    }

    static func searchArtists(_ q: String) async throws -> [Artist] {
        let u = try url("/artists/", ["namesearch": q, "limit": "8"])
        return try await results(u).compactMap { d in
            guard let id = d.s("id"), let name = d.s("name") else { return nil }
            return Artist(source: .jamendo, sourceID: id, name: name,
                          avatarURL: d.s("image").flatMap { URL(string: $0) })
        }
    }

    static func artistTracks(_ id: String) async throws -> [Track] {
        let u = try url("/tracks/", ["artist_id": id, "limit": "50", "include": "musicinfo"])
        return try await results(u).compactMap { track($0) }
    }
}

// MARK: - SoundCloud

enum SoundCloudAPI {
    static func url(_ path: String, _ q: [String: String]) throws -> URL {
        let key = Keys.get("soundcloud")
        guard !key.isEmpty else { throw ProviderError.missingKey }
        var c = URLComponents(string: "https://api.soundcloud.com" + path)
        var items = [URLQueryItem(name: "client_id", value: key)]
        items += q.map { URLQueryItem(name: $0.key, value: $0.value) }
        c?.queryItems = items
        guard let u = c?.url else { throw ProviderError.badData }
        return u
    }

    static func track(_ d: [String: Any]) -> Track? {
        guard let id = d.s("id"), let title = d.s("title"),
              let su = d.s("stream_url") else { return nil }
        let key = Keys.get("soundcloud")
        let stream = URL(string: su + (su.contains("?") ? "&" : "?") + "client_id=\(key)")
        let user = d.o("user")
        let art = (d.s("artwork_url") ?? user?.s("avatar_url"))?
            .replacingOccurrences(of: "-large", with: "-t500x500")
        return Track(
            id: "soundcloud:\(id)", source: .soundcloud, sourceID: id,
            title: title,
            artist: user?.s("username") ?? "Неизвестный автор",
            artistID: user?.s("id"),
            album: nil,
            artworkURL: art.flatMap { URL(string: $0) },
            streamURL: stream,
            duration: (d.d("duration") ?? 0) / 1000.0,
            genre: GenreMapper.map(d.s("genre"))
        )
    }

    private static func array(_ u: URL) async throws -> [[String: Any]] {
        let root = try await HTTP.json(u)
        if let arr = root as? [[String: Any]] { return arr }
        if let dict = root as? [String: Any] { return dict.a("collection") }
        throw ProviderError.badData
    }

    static func searchTracks(_ q: String) async throws -> [Track] {
        let u = try url("/tracks", ["q": q, "limit": "20"])
        return try await array(u).compactMap { track($0) }
    }

    static func searchArtists(_ q: String) async throws -> [Artist] {
        let u = try url("/users", ["q": q, "limit": "8"])
        return try await array(u).compactMap { d in
            guard let id = d.s("id"), let name = d.s("username") else { return nil }
            return Artist(source: .soundcloud, sourceID: id, name: name,
                          avatarURL: d.s("avatar_url").flatMap { URL(string: $0) })
        }
    }

    static func artistTracks(_ id: String) async throws -> [Track] {
        let u = try url("/users/\(id)/tracks", ["limit": "50"])
        return try await array(u).compactMap { track($0) }
    }
}

// MARK: - Internet Archive

enum ArchiveAPI {
    static func searchTracks(_ q: String, creator: Bool = false) async throws -> [Track] {
        let query = creator ? "creator:(\(q)) AND mediatype:audio" : "(\(q)) AND mediatype:audio"
        let s = "https://archive.org/advancedsearch.php?q=\(HTTP.enc(query))"
            + "&fl%5B%5D=identifier&fl%5B%5D=title&fl%5B%5D=creator&rows=20&output=json"
        guard let u = URL(string: s) else { throw ProviderError.badData }
        guard let root = try await HTTP.json(u) as? [String: Any],
              let docs = root.o("response")?.a("docs") else { throw ProviderError.badData }
        return docs.compactMap { d in
            guard let id = d.s("identifier") else { return nil }
            var creatorName = d.s("creator")
            if creatorName == nil, let arr = d["creator"] as? [String] { creatorName = arr.first }
            return Track(
                id: "archive:\(id)", source: .archive, sourceID: id,
                title: d.s("title") ?? id,
                artist: creatorName ?? "Internet Archive",
                artistID: creatorName,
                album: nil,
                artworkURL: URL(string: "https://archive.org/services/img/\(id)"),
                streamURL: nil,
                duration: 0,
                genre: GenreMapper.other
            )
        }
    }

    static func searchArtists(_ tracks: [Track]) -> [Artist] {
        var seen = Set<String>()
        var out: [Artist] = []
        for t in tracks {
            guard let name = t.artistID, seen.insert(name.lowercased()).inserted else { continue }
            out.append(Artist(source: .archive, sourceID: name, name: name, avatarURL: t.artworkURL))
        }
        return out
    }

    static func resolveStream(_ id: String) async throws -> URL {
        guard let u = URL(string: "https://archive.org/metadata/\(HTTP.enc(id))") else { throw ProviderError.badData }
        guard let root = try await HTTP.json(u) as? [String: Any] else { throw ProviderError.badData }
        let files = root.a("files")
        let exts = ["mp3", "m4a", "flac", "wav"]
        var pick: String?
        for ext in exts {
            let matches = files.filter { ($0.s("name") ?? "").lowercased().hasSuffix("." + ext) }
            if let m = matches.first(where: { ($0.s("format") ?? "").contains("VBR") }) ?? matches.first {
                pick = m.s("name")
                break
            }
        }
        guard let name = pick,
              let encName = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://archive.org/download/\(HTTP.enc(id))/\(encName)") else {
            throw ProviderError.noStream
        }
        return url
    }
}

// MARK: - Openverse и Apple (отрывки)

enum OpenAPI {
    private static func list(_ base: String, _ q: [String: String]) async throws -> [[String: Any]] {
        var c = URLComponents(string: base)
        c?.queryItems = q.map { URLQueryItem(name: $0.key, value: $0.value) }
        guard let u = c?.url,
              let root = try await HTTP.json(u) as? [String: Any] else { throw ProviderError.badData }
        return root.a("results")
    }

    static func openverse(_ q: String) async throws -> [Track] {
        let items = try await list("https://api.openverse.org/v1/audio/", ["q": q, "page_size": "20"])
        return items.compactMap { d -> Track? in
            guard let id = d.s("id"), let title = d.s("title"),
                  let url = d.s("url").flatMap({ URL(string: $0) }) else { return nil }
            return Track(
                id: "openverse:\(id)", source: .openverse, sourceID: id,
                title: title, artist: d.s("creator") ?? "Неизвестный автор",
                artistID: nil, album: nil,
                artworkURL: d.s("thumbnail").flatMap { URL(string: $0) },
                streamURL: url, duration: (d.d("duration") ?? 0) / 1000.0,
                genre: GenreMapper.map((d["genres"] as? [String])?.first)
            )
        }
    }

    static func itunes(_ q: String) async throws -> [Track] {
        let items = try await list("https://itunes.apple.com/search",
                                   ["term": q, "media": "music", "entity": "song", "limit": "20", "country": "RU"])
        return items.compactMap { d -> Track? in
            guard let name = d.s("trackName"), let preview = d.s("previewUrl"),
                  let url = URL(string: preview) else { return nil }
            let id = d.s("trackId") ?? preview
            return Track(
                id: "itunes:\(id)", source: .itunes, sourceID: id,
                title: name, artist: d.s("artistName") ?? "Неизвестный автор",
                artistID: nil, album: d.s("collectionName"),
                artworkURL: d.s("artworkUrl100").flatMap { URL(string: $0.replacingOccurrences(of: "100x100", with: "500x500")) },
                streamURL: url, duration: 30,
                genre: GenreMapper.map(d.s("primaryGenreName"))
            )
        }
    }
}

// MARK: - Deezer (отрывки) и Radio Browser

enum DeezerAPI {
    static func search(_ q: String) async throws -> [Track] {
        guard let u = URL(string: "https://api.deezer.com/search?limit=20&q=\(HTTP.enc(q))"),
              let root = try await HTTP.json(u) as? [String: Any], root["error"] == nil else { throw ProviderError.badData }
        return root.a("data").compactMap { d -> Track? in
            guard let id = d.s("id"), let title = d.s("title"),
                  let url = d.s("preview").flatMap({ URL(string: $0) }) else { return nil }
            let album = d.o("album")
            return Track(id: "deezer:\(id)", source: .deezer, sourceID: id, title: title,
                         artist: d.o("artist")?.s("name") ?? "Неизвестный автор", artistID: nil,
                         album: album?.s("title"), artworkURL: album?.s("cover_big").flatMap { URL(string: $0) },
                         streamURL: url, duration: 30, genre: GenreMapper.other)
        }
    }

    static func preview(_ id: String) async throws -> URL {
        guard let u = URL(string: "https://api.deezer.com/track/\(HTTP.enc(id))"),
              let root = try await HTTP.json(u) as? [String: Any],
              let url = root.s("preview").flatMap({ URL(string: $0) }) else { throw ProviderError.noStream }
        return url
    }
}

enum RadioAPI {
    static func search(_ q: String) async throws -> [Track] {
        let s = "https://all.api.radio-browser.info/json/stations/search?limit=20&hidebroken=true&order=clickcount&reverse=true&name=\(HTTP.enc(q))"
        guard let u = URL(string: s), let list = try await HTTP.json(u) as? [[String: Any]] else { throw ProviderError.badData }
        return list.compactMap { d -> Track? in
            guard let id = d.s("stationuuid"), let name = d.s("name"),
                  let url = d.s("url_resolved").flatMap({ URL(string: $0) }) else { return nil }
            return Track(id: "radio:\(id)", source: .radio, sourceID: id, title: name,
                         artist: d.s("country") ?? "Радио", artistID: nil, album: nil,
                         artworkURL: d.s("favicon").flatMap { URL(string: $0) },
                         streamURL: url, duration: 0, genre: GenreMapper.other)
        }
    }
}
