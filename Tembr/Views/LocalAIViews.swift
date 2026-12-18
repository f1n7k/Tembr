import SwiftUI

struct LocalAISettingsView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var ai: LocalAIManager

    var body: some View {
        let t = themes.current
        Form {
            Section("Модель") {
                Picker("Размер", selection: $ai.selectedModel) {
                    Text("Qwen2.5 1.5B · по умолчанию").tag("1.5B")
                    Text("Qwen2.5 3B · требовательнее к памяти").tag("3B")
                }
                .disabled(ai.isDownloading)
                Text(ai.modelDescription)
                    .font(.system(size: 12)).foregroundStyle(t.textSecondary)
                if ai.isDownloading {
                    ProgressView(value: ai.progress)
                    Text("Загрузка: \(Int(ai.progress * 100))%")
                        .font(.system(size: 12)).foregroundStyle(t.textSecondary)
                } else if ai.isReady {
                    Label("Модель готова к работе", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Button { Task { await ai.loadModel() } } label: {
                        Label("Загрузить модель", systemImage: "arrow.down.circle")
                    }
                }
                if let error = ai.error {
                    Text(error).font(.system(size: 12)).foregroundStyle(.orange)
                }
            }
            Section {
                Text("Модель скачивается по запросу и генерирует ответы локально на устройстве. Для первой загрузки нужен интернет и свободное место. Qwen 3B может испытывать нехватку памяти на iPhone 13; начни с 1.5B.")
                    .font(.system(size: 13)).foregroundStyle(t.textSecondary)
            } header: { Text("Конфиденциальность и память") }
        }
        .scrollContentBackground(.hidden)
        .background(t.background)
        .navigationTitle("Локальная нейросеть")
        .navigationBarTitleDisplayMode(.inline)
        .tint(t.accent)
    }
}

struct LocalAIChatView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var ai: LocalAIManager
    @State private var draft = ""
    @FocusState private var focused: Bool

    var body: some View {
        let t = themes.current
        VStack(spacing: 0) {
            if !ai.isReady {
                VStack(spacing: 12) {
                    Image(systemName: "brain.head.profile")
                        .font(.system(size: 42)).foregroundStyle(t.accent)
                    Text("Локальный музыкальный помощник")
                        .font(.system(size: 19, weight: .bold)).foregroundStyle(t.textPrimary)
                    Text("Сначала загрузи Qwen2.5. После этого чат будет работать без интернета.")
                        .font(.system(size: 14)).multilineTextAlignment(.center).foregroundStyle(t.textSecondary)
                    if ai.isDownloading {
                        ProgressView(value: ai.progress).padding(.horizontal, 35)
                        Text("Загрузка модели: \(Int(ai.progress * 100))%")
                            .font(.system(size: 12)).foregroundStyle(t.textSecondary)
                    } else {
                        Button("Загрузить Qwen2.5") { Task { await ai.loadModel() } }
                            .buttonStyle(.borderedProminent)
                    }
                    NavigationLink("Настройки модели") { LocalAISettingsView() }
                        .font(.system(size: 13))
                    if let error = ai.error { Text(error).font(.system(size: 12)).foregroundStyle(.orange) }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(24)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 12) {
                            ForEach(ai.messages) { message in
                                HStack {
                                    if message.role == .assistant { bubble(message.text, isUser: false, theme: t); Spacer(minLength: 35) }
                                    else { Spacer(minLength: 35); bubble(message.text, isUser: true, theme: t) }
                                }
                                .id(message.id)
                            }
                            if ai.isGenerating {
                                HStack(spacing: 8) { ProgressView(); Text("Qwen думает…").font(.system(size: 13)).foregroundStyle(t.textSecondary) }
                                    .padding(12)
                            }
                        }
                        .padding(14)
                    }
                    .onChange(of: ai.messages.count) { _, _ in
                        if let last = ai.messages.last { withAnimation(.easeOut(duration: 0.2)) { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }
            }

            if let error = ai.error, ai.isReady {
                Text(error).font(.system(size: 12)).foregroundStyle(.orange).padding(.horizontal, 14)
            }
            HStack(spacing: 10) {
                TextField("Спроси о музыке…", text: $draft, axis: .vertical)
                    .lineLimit(1...4).focused($focused)
                    .padding(12).background(t.surface, in: RoundedRectangle(cornerRadius: 16))
                    .foregroundStyle(t.textPrimary)
                if ai.isGenerating {
                    Button { ai.stopGeneration() } label: {
                        Image(systemName: "stop.fill").foregroundStyle(.white).frame(width: 44, height: 44).background(Color.red, in: Circle())
                    }
                } else {
                    Button(action: send) {
                        Image(systemName: "arrow.up").foregroundStyle(t.onAccent).frame(width: 44, height: 44).background(t.accent, in: Circle())
                    }
                    .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !ai.isReady)
                }
            }
            .padding(12)
            .background(t.background)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(t.background)
        .navigationTitle("Чат с нейросетью")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink { LocalAISettingsView() } label: { Image(systemName: "cpu") }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button("Очистить историю", role: .destructive) { ai.clearHistory() }
                } label: { Image(systemName: "ellipsis.circle") }
            }
        }
    }

    private func bubble(_ text: String, isUser: Bool, theme: AppTheme) -> some View {
        Text(text)
            .font(.system(size: 15))
            .foregroundStyle(isUser ? theme.onAccent : theme.textPrimary)
            .padding(12)
            .background(isUser ? theme.accent : theme.surface, in: RoundedRectangle(cornerRadius: 17))
            .textSelection(.enabled)
    }

    private func send() {
        let value = draft
        draft = ""
        focused = false
        ai.send(value, library: store)
    }
}
