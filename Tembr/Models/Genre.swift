import Foundation

/// Свой список жанров. Пока сопоставление по ключевым словам, позже подключим нейросеть.
enum GenreMapper {
    static let other = "Другое"

    static let all: [String] = [
        "Хип-хоп / Рэп", "Поп", "Рок", "Электроника", "R&B", "Инди",
        "Метал", "Джаз", "Классика", "Фолк", "Аниме / J-Pop", "Другое"
    ]

    private static let rules: [(String, [String])] = [
        ("Аниме / J-Pop", ["anime", "j-pop", "jpop", "j pop", "vocaloid"]),
        ("Хип-хоп / Рэп", ["hip", "rap", "trap", "drill", "рэп", "хип"]),
        ("Метал", ["metal", "hardcore", "метал"]),
        ("Рок", ["rock", "punk", "grunge", "рок", "панк"]),
        ("R&B", ["r&b", "rnb", "soul"]),
        ("Электроника", ["electro", "edm", "house", "techno", "trance", "dubstep", "dance", "synth", "drum", "ambient", "электрон"]),
        ("Джаз", ["jazz", "blues", "джаз"]),
        ("Классика", ["classic", "orchestra", "piano", "opera", "классик"]),
        ("Фолк", ["folk", "country", "acoustic", "фолк"]),
        ("Инди", ["indie", "alternative", "lo-fi", "lofi", "инди"]),
        ("Поп", ["pop", "поп"])
    ]

    static func map(_ raw: String?) -> String {
        guard let s = raw?.lowercased(), !s.isEmpty else { return other }
        for (genre, keys) in rules {
            if keys.contains(where: { s.contains($0) }) { return genre }
        }
        return other
    }

    static func searchTerm(for genre: String) -> String? {
        switch genre {
        case "Хип-хоп / Рэп": return "rap"
        case "Поп": return "pop"
        case "Рок": return "rock"
        case "Электроника": return "electronic"
        case "R&B": return "rnb"
        case "Инди": return "indie"
        case "Метал": return "metal"
        case "Джаз": return "jazz"
        case "Классика": return "classical"
        case "Фолк": return "folk"
        case "Аниме / J-Pop": return "anime"
        default: return nil
        }
    }
}
