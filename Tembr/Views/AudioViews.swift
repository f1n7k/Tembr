import SwiftUI
import UniformTypeIdentifiers

struct APISettingsView: View {
    @EnvironmentObject var themes: ThemeManager

    var body: some View {
        let t = themes.current
        List {
            Section {
                ForEach(MusicSource.remote, id: \.self) { s in
                    SourceToggle(source: s)
                }
            } footer: {
                Text("Поиск идёт только по включённым. Openverse — открытая музыка. Apple — только отрывки по 30 секунд, зато есть известные исполнители.")
                    .foregroundStyle(t.textSecondary)
            }
            .listRowBackground(t.surface)
        }
        .scrollContentBackground(.hidden)
        .background(t.background)
        .navigationTitle("Музыкальные API")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SourceToggle: View {
    @EnvironmentObject var themes: ThemeManager
    let source: MusicSource
    @State var on = true
    @State var status = "Не проверялся"

    private func check() {
        status = "Проверяю…"
        Task { @MainActor in
            do {
                let found = try await MusicHub.tracks(source, "love")
                status = found.isEmpty ? "Отвечает, но ничего не нашёл" : "Доступен"
            } catch {
                status = "Недоступен: \(error.localizedDescription)"
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Toggle(isOn: $on) {
                Text(source.title)
                Text(source.info).font(.system(size: 12)).foregroundStyle(themes.current.textSecondary)
            }
            HStack {
                Text(status).foregroundStyle(themes.current.textSecondary)
                Spacer()
                Button("Проверить") { check() }.buttonStyle(.borderless)
            }
            .font(.system(size: 12))
        }
            .foregroundStyle(themes.current.textPrimary)
            .onAppear { on = source.isEnabled }
            .onChange(of: on) { _, value in
                UserDefaults.standard.set(!value, forKey: "api.off." + source.rawValue)
            }
    }
}

struct SoundAndBackupSections: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @AppStorage("crossfade") var crossfade = 0.0
    @State var importing = false
    @State var message: String?

    var body: some View {
        let t = themes.current
        Section {
            NavigationLink("Эквалайзер") { EqualizerView() }
            VStack(alignment: .leading) {
                Text(crossfade == 0 ? "Кроссфейд: выключен" : "Кроссфейд: \(Int(crossfade)) с")
                Slider(value: $crossfade, in: 0...12, step: 1)
            }
        } header: {
            Text("Звук").foregroundStyle(t.textSecondary)
        }
        .foregroundStyle(t.textPrimary)
        .listRowBackground(t.surface)

        Section {
            NavigationLink("Музыкальные API") { APISettingsView() }
            ShareLink(item: store.backupURL) {
                Text("Экспортировать библиотеку")
            }
            Button("Импортировать из файла") { importing = true }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                    if case .success(let url) = result {
                        message = store.importBackup(url)
                    }
                }
            if let m = message {
                Text(m).font(.system(size: 13)).foregroundStyle(t.textSecondary)
            }
        } header: {
            Text("Источники и копия").foregroundStyle(t.textSecondary)
        }
        .foregroundStyle(t.textPrimary)
        .listRowBackground(t.surface)
    }
}

struct EqualizerView: View {
    @EnvironmentObject var themes: ThemeManager
    @State var gains = AudioFX.gains

    var body: some View {
        let t = themes.current
        List {
            ForEach(0..<AudioFX.bands.count, id: \.self) { i in
                VStack(alignment: .leading) {
                    Text("\(Int(AudioFX.bands[i])) Гц: \(Int(gains[i])) дБ")
                        .foregroundStyle(t.textPrimary)
                    Slider(value: $gains[i], in: -12...12, step: 1)
                }
                .listRowBackground(t.surface)
            }
            Button("Сбросить") { gains = [0, 0, 0, 0, 0] }
                .listRowBackground(t.surface)
        }
        .scrollContentBackground(.hidden)
        .background(t.background)
        .navigationTitle("Эквалайзер")
        .onChange(of: gains) { _, value in AudioFX.gains = value }
    }
}
