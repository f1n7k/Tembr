import Foundation

struct LyricsResult: Decodable {
    let plainLyrics: String?
    let syncedLyrics: String?
}

enum LyricsService {
    static func fetch(track: Track) async throws -> String {
        var components = URLComponents(string: "https://lrclib.net/api/get")!
        components.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist)
        ]
        guard let url = components.url else { throw ProviderError.badData }
        var request = URLRequest(url: url)
        request.timeoutInterval = 12
        request.setValue("Tembr/0.6", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw ProviderError.badData }
        guard http.statusCode == 200 else {
            if http.statusCode == 404 { throw NSError(domain: "TembrLyrics", code: 404, userInfo: [NSLocalizedDescriptionKey: "Текст не найден"]) }
            throw ProviderError.http(http.statusCode)
        }
        let result = try JSONDecoder().decode(LyricsResult.self, from: data)
        if let synced = result.syncedLyrics, !synced.isEmpty { return synced }
        if let plain = result.plainLyrics, !plain.isEmpty { return plain }
        throw NSError(domain: "TembrLyrics", code: 404, userInfo: [NSLocalizedDescriptionKey: "Для этой композиции нет текста"])
    }
}
