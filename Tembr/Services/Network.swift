import Foundation

enum ProviderError: LocalizedError {
    case missingKey
    case http(Int)
    case badData
    case noStream

    var errorDescription: String? {
        switch self {
        case .missingKey: return "ключ не задан"
        case .http(let code):
            if code == 401 || code == 403 { return "ключ не принят (код \(code))" }
            return "сервер ответил ошибкой \(code)"
        case .badData: return "непонятный ответ сервера"
        case .noStream: return "не удалось получить аудио"
        }
    }
}

extension Dictionary where Key == String, Value == Any {
    func s(_ k: String) -> String? {
        if let v = self[k] as? String { return v }
        if let n = self[k] as? NSNumber { return n.stringValue }
        return nil
    }
    func d(_ k: String) -> Double? {
        if let n = self[k] as? NSNumber { return n.doubleValue }
        if let s = self[k] as? String { return Double(s) }
        return nil
    }
    func o(_ k: String) -> [String: Any]? { self[k] as? [String: Any] }
    func a(_ k: String) -> [[String: Any]] { (self[k] as? [[String: Any]]) ?? [] }
}

enum Keys {
    static func get(_ name: String) -> String {
        (UserDefaults.standard.string(forKey: "apikey.\(name)") ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum HTTP {
    static func json(_ url: URL) async throws -> Any {
        var req = URLRequest(url: url)
        req.timeoutInterval = 15
        let (data, resp) = try await URLSession.shared.data(for: req)
        if let h = resp as? HTTPURLResponse, !(200..<300).contains(h.statusCode) {
            throw ProviderError.http(h.statusCode)
        }
        return try JSONSerialization.jsonObject(with: data)
    }

    static func enc(_ s: String) -> String {
        var allowed = CharacterSet.alphanumerics
        allowed.insert(charactersIn: "-._~")
        return s.addingPercentEncoding(withAllowedCharacters: allowed) ?? s
    }
}
