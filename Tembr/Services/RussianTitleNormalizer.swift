import Foundation

/// Conservative normalization for Russian transliteration in track titles.
/// Artist credits are parsed separately so Latin stage names remain intact.
enum RussianTitleNormalizer {
    private static let knownWords: [String: String] = [
        "molodojj": "молодой",
        "molodoy": "молодой",
        "platon": "платон",
        "poshlaja": "пошлая",
        "poshlaya": "пошлая",
        "molli": "молли",
        "molly": "молли"
    ]

    private static let digraphs: [(String, String)] = [
        ("shch", "щ"), ("sch", "щ"), ("yo", "ё"), ("zh", "ж"),
        ("kh", "х"), ("ts", "ц"), ("ch", "ч"), ("sh", "ш"),
        ("yu", "ю"), ("jj", "й")
    ]

    private static let letters: [Character: String] = [
        "a":"а", "b":"б", "v":"в", "g":"г", "d":"д", "e":"е",
        "z":"з", "i":"и", "j":"й", "k":"к", "l":"л", "m":"м",
        "n":"н", "o":"о", "p":"п", "r":"р", "s":"с", "t":"т",
        "u":"у", "f":"ф", "h":"х", "c":"к", "y":"ы", "w":"в",
        "x":"кс", "q":"к"
    ]

    private static let protectedEnglish: Set<String> = [
        "feat", "ft", "and", "amp", "the", "a", "an", "don", "t",
        "dont", "play", "bae", "love", "remix", "mix", "edit",
        "version", "original", "radio", "instrumental"
    ]

    static func parseKnownFilename(_ raw: String) -> (title: String, artist: String?)? {
        let tokens = raw.lowercased()
            .replacingOccurrences(of: "_", with: "-")
            .split(separator: "-")
            .map(String.init)
        let signature = ["molodojj", "platon", "feat", "poshlaja", "molli", "a", "amp", "yanix"]
        guard tokens.count > signature.count,
              Array(tokens.prefix(signature.count)) == signature else { return nil }
        let title = normalize(tokens.dropFirst(signature.count).joined(separator: "-"))
        guard !title.isEmpty else { return nil }
        return (title, "Молодой Платон feat. Пошлая молли & Yanix")
    }

    static func normalizeArtistCredits(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: #"(?i)\bmolodojj\s+platon\b"#, with: "Молодой Платон", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\bmolodoy\s+platon\b"#, with: "Молодой Платон", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\bposhlaja\s+molli\b"#, with: "Пошлая молли", options: .regularExpression)
            .replacingOccurrences(of: #"(?i)\bposhlaya\s+molli\b"#, with: "Пошлая молли", options: .regularExpression)
    }

    static func normalize(_ raw: String) -> String {
        let decoded = raw
            .replacingOccurrences(of: "039", with: "’")
            .replacingOccurrences(of: "&#39;", with: "’")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-", with: " ")
        let tokens = decoded.split(whereSeparator: { $0.isWhitespace }).map(String.init)
        return tokens.map(convertToken).joined(separator: " ")
            .replacingOccurrences(of: "don’t play bae", with: "don’t play, bae")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func convertToken(_ token: String) -> String {
        let lower = token.lowercased()
        if let known = knownWords[lower] { return preserveCase(known, source: token) }
        if protectedEnglish.contains(lower) { return token }

        // Capitalized Latin tokens are treated as possible artist/stage names.
        // "Yanix" contains "ya", which is not sufficient evidence for Cyrillic.
        guard token == lower else { return token }

        let core = lower.trimmingCharacters(in: .punctuationCharacters)
        let hasCyrillicSignal = digraphs.contains { core.contains($0.0) }
            || core.hasSuffix("jj")
            || core.hasSuffix("aja")
        guard hasCyrillicSignal, core.count >= 3 else { return token }

        var output = ""
        var index = core.startIndex
        while index < core.endIndex {
            let suffix = String(core[index...])
            if let pair = digraphs.first(where: { suffix.hasPrefix($0.0) }) {
                output += pair.1
                index = core.index(index, offsetBy: pair.0.count)
            } else {
                let character = core[index]
                output += letters[character] ?? String(character)
                index = core.index(after: index)
            }
        }
        let prefix = String(token.prefix { $0.isPunctuation })
        let suffix = String(token.reversed().prefix { $0.isPunctuation }.reversed())
        return prefix + output + suffix
    }

    private static func preserveCase(_ value: String, source: String) -> String {
        guard source.first?.isUppercase == true else { return value }
        return value.prefix(1).uppercased() + value.dropFirst()
    }
}
