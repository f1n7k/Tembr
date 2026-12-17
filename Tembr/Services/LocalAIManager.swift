import Foundation
import SwiftUI
import LocalLLMClient
import LocalLLMClientLlama

struct AIChatMessage: Codable, Identifiable {
    enum Role: String, Codable { case user, assistant }
    var id = UUID()
    var role: Role
    var text: String
    var date = Date()
}

@MainActor
final class LocalAIManager: ObservableObject {
    @Published var selectedModel: String {
        didSet {
            UserDefaults.standard.set(selectedModel, forKey: "localAI.model")
            if oldValue != selectedModel {
                session = nil
                isReady = false
                progress = 0
            }
        }
    }
    @Published private(set) var progress: Double = 0
    @Published private(set) var isDownloading = false
    @Published private(set) var isReady = false
    @Published private(set) var isGenerating = false
    @Published var error: String?
    @Published var messages: [AIChatMessage] = [] {
        didSet { persistMessages() }
    }

    private var session: LLMSession?
    private var generationTask: Task<Void, Never>?
    private let historyURL = FileLocations.documents.appendingPathComponent("ai-chat.json")

    init() {
        selectedModel = UserDefaults.standard.string(forKey: "localAI.model") ?? "1.5B"
        if let data = try? Data(contentsOf: historyURL),
           let saved = try? JSONDecoder().decode([AIChatMessage].self, from: data) {
            messages = saved
        }
    }

    var modelDescription: String {
        selectedModel == "3B" ? "Qwen2.5-3B-Instruct · Q4_K_M · около 2 ГБ" : "Qwen2.5-1.5B-Instruct · Q4_K_M · около 1 ГБ"
    }

    func loadModel() async {
        if session != nil { isReady = true; return }
        guard !isDownloading else { return }
        isDownloading = true
        progress = 0
        error = nil
        defer { isDownloading = false }

        let repo = selectedModel == "3B" ? "Qwen/Qwen2.5-3B-Instruct-GGUF" : "Qwen/Qwen2.5-1.5B-Instruct-GGUF"
        let filename = selectedModel == "3B" ? "qwen2.5-3b-instruct-q4_k_m.gguf" : "qwen2.5-1.5b-instruct-q4_k_m.gguf"
        do {
            let model = LLMSession.DownloadModel.llama(
                id: repo,
                model: filename,
                parameter: .init(context: 2048, temperature: 0.65, topK: 40, topP: 0.9)
            )
            try await model.downloadModel { [weak self] value in
                Task { @MainActor in self?.progress = Double(value) }
            }
            session = LLMSession(model: model)
            isReady = true
        } catch {
            self.error = "Не удалось загрузить локальную модель: \(error.localizedDescription)"
            isReady = false
        }
    }

    func send(_ prompt: String, library: LibraryStore) {
        let question = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !question.isEmpty, !isGenerating else { return }
        messages.append(AIChatMessage(role: .user, text: question))
        isGenerating = true
        error = nil
        generationTask = Task { [weak self] in
            guard let self else { return }
            if self.session == nil { await self.loadModel() }
            guard let session = self.session else { self.isGenerating = false; return }
            let liked = library.liked.prefix(30).map { "\($0.artist) — \($0.title) [\($0.genre)]" }.joined(separator: "\n")
            let artists = library.favoriteArtists.prefix(30).map(\.name).joined(separator: ", ")
            let playlists = library.playlists.map { "\($0.name): \($0.tracks.count) треков" }.joined(separator: "; ")
            let system = """
            Ты — локальный музыкальный помощник приложения Тембр. Отвечай по-русски, дружелюбно и конкретно. Работай офлайн. Не выдумывай треки, исполнителей и факты. Если просишь что-то послушать, явно помечай, что это идея для поиска, а не проверенная доступная композиция. Используй только предоставленные сведения о вкусах пользователя и честно говори, когда данных недостаточно.
            Внутренние жанры Тембра: \(GenreMapper.all.joined(separator: ", ")). Не создавай новые категории.
            Лайки пользователя:\n\(liked.isEmpty ? "пока нет данных" : liked)
            Избранные исполнители: \(artists.isEmpty ? "пока нет" : artists)
            Плейлисты: \(playlists.isEmpty ? "пока нет" : playlists)
            """
            let recent = self.messages.dropLast().suffix(12).map { message in
                "\(message.role == .user ? "Пользователь" : "Помощник"): \(message.text)"
            }.joined(separator: "\n")
            session.messages = [.system(system), .user("История диалога:\n\(recent)\n\nОтветь на последнее сообщение пользователя.")]
            do {
                let answer = try await session.respond(to: question)
                guard !Task.isCancelled else { return }
                self.messages.append(AIChatMessage(role: .assistant, text: answer))
            } catch {
                self.error = "Ошибка генерации: \(error.localizedDescription)"
            }
            self.isGenerating = false
        }
    }

    func stopGeneration() {
        generationTask?.cancel()
        generationTask = nil
        isGenerating = false
    }

    func clearHistory() {
        messages = []
        try? FileManager.default.removeItem(at: historyURL)
    }

    private func persistMessages() {
        guard let data = try? JSONEncoder().encode(messages) else { return }
        try? data.write(to: historyURL, options: .atomic)
    }
}
