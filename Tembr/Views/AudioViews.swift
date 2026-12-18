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
                SourceRegistry.shared.setEnabled(value, for: source.rawValue)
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
            NavigationLink("Реестр источников") { SourceRegistryView() }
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

struct EqualizerPreset: Identifiable {
    let name: String
    let gains: [Double]
    var id: String { name }

    static let builtIns: [EqualizerPreset] = [
        .init(name: "По умолчанию", gains: [0, 0, 0, 0, 0, 0]),
        .init(name: "Классическая музыка", gains: [1, 1, 0, -1, 1, 2]),
        .init(name: "Клубная музыка", gains: [4, 3, 1, 1, 2, 2]),
        .init(name: "Рок", gains: [3, 2, -1, 2, 3, 2]),
        .init(name: "Поп", gains: [2, 2, 0, 1, 2, 2]),
        .init(name: "J-Pop", gains: [2, 1, 0, 2, 3, 2]),
        .init(name: "Электроника", gains: [3, 2, 0, 1, 2, 3]),
        .init(name: "Бас", gains: [5, 4, 2, 0, 0, 0]),
        .init(name: "Вокал", gains: [-2, -1, 2, 3, 2, 0]),
        .init(name: "Акустика", gains: [2, 1, 0, 2, 2, 1])
    ]
}

struct EqualizerView: View {
    @EnvironmentObject var themes: ThemeManager
    @State private var gains = AudioFX.gains
    @State private var enabled = AudioFX.isEnabled
    @State private var selectedBand: Int?
    @State private var customName = ""
    @State private var showSave = false
    @AppStorage("eq.customPresets") private var customPresetsData = Data()

    private var customPresets: [EqualizerPreset] {
        (try? JSONDecoder().decode([String: [Double]].self, from: customPresetsData))?.map {
            EqualizerPreset(name: $0.key, gains: $0.value)
        }.sorted { $0.name < $1.name } ?? []
    }

    var body: some View {
        let t = themes.current
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                curve(t)
                    .frame(height: 245)
                    .padding(.top, 8)

                Toggle("Эквалайзер", isOn: $enabled)
                    .font(.system(size: 19, weight: .semibold))
                    .tint(t.accent)
                    .onChange(of: enabled) { _, value in AudioFX.isEnabled = value }

                VStack(alignment: .leading, spacing: 12) {
                    Text("Пресеты").font(.system(size: 21, weight: .bold)).foregroundStyle(t.textPrimary)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(EqualizerPreset.builtIns + customPresets) { preset in
                            Button { apply(preset) } label: {
                                HStack {
                                    Text(preset.name).lineLimit(1).minimumScaleFactor(0.8)
                                    Spacer(minLength: 2)
                                    if gains == preset.gains { Image(systemName: "checkmark.circle.fill") }
                                }
                                .font(.system(size: 14, weight: .medium))
                                .foregroundStyle(gains == preset.gains ? t.onAccent : t.textPrimary)
                                .padding(.horizontal, 12).padding(.vertical, 12)
                                .background(gains == preset.gains ? t.accent : t.surface, in: RoundedRectangle(cornerRadius: 13))
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                if customPresets.contains(where: { $0.id == preset.id }) {
                                    Button("Удалить пресет", role: .destructive) { deletePreset(preset.name) }
                                }
                            }
                        }
                    }
                    Button { customName = ""; showSave = true } label: {
                        Label("Сохранить свою настройку", systemImage: "plus.circle")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(t.accent)
                    }
                }
                .padding(.top, 2)

                Text("Настройка каждой полосы: от −12 до +12 дБ. Коснись точки и перетащи её вверх или вниз. При усилении низких и высоких частот приложение автоматически оставляет запас по уровню.")
                    .font(.system(size: 13)).foregroundStyle(t.textSecondary)
            }
            .padding(.horizontal, 18)
            .padding(.bottom, 28)
        }
        .background(t.background)
        .navigationTitle("Эквалайзер")
        .navigationBarTitleDisplayMode(.inline)
        .onChange(of: gains) { _, value in
            AudioFX.gains = value
            if !enabled { enabled = true }
            AudioFX.isEnabled = true
        }
        .alert("Сохранить пресет", isPresented: $showSave) {
            TextField("Название", text: $customName)
            Button("Сохранить") { savePreset() }
            Button("Отмена", role: .cancel) { }
        }
    }

    private func curve(_ t: AppTheme) -> some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                let size = geo.size
                let points = AudioFX.bands.indices.map { i in
                    CGPoint(x: xPosition(i, width: size.width), y: yPosition(gains[i], height: size.height))
                }
                ZStack {
                    ForEach([-12, -6, 0, 6, 12], id: \.self) { db in
                        let y = yPosition(Double(db), height: size.height)
                        Path { p in p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y)) }
                            .stroke(db == 0 ? t.textSecondary.opacity(0.5) : t.textSecondary.opacity(0.16), lineWidth: db == 0 ? 1.2 : 0.7)
                    }
                    smoothPath(points)
                        .stroke(LinearGradient(colors: [t.accent2, t.accent, Color.orange], startPoint: .leading, endPoint: .trailing), style: StrokeStyle(lineWidth: 3.2, lineCap: .round, lineJoin: .round))
                        .shadow(color: t.accent.opacity(0.35), radius: 5)
                    ForEach(points.indices, id: \.self) { i in
                        Circle()
                            .fill(t.background)
                            .frame(width: selectedBand == i ? 22 : 17, height: selectedBand == i ? 22 : 17)
                            .overlay(Circle().stroke(i == selectedBand ? t.accent : (i == 5 ? Color.orange : t.accent2), lineWidth: 3))
                            .position(points[i])
                    }
                }
                .animation(.easeInOut(duration: 0.24), value: gains)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        // Lock the band on the first event; never re-select while dragging.
                        if selectedBand == nil {
                            selectedBand = EqualizerInteraction.bandIndex(forX: value.startLocation.x,
                                                                         width: size.width,
                                                                         count: AudioFX.bands.count)
                        }
                        guard let index = selectedBand else { return }
                        gains[index] = EqualizerInteraction.gain(forY: value.location.y, height: size.height)
                    }
                    .onEnded { _ in selectedBand = nil })
            }
            HStack {
                ForEach(AudioFX.bands.indices, id: \.self) { i in
                    VStack(spacing: 3) {
                        Text(freqLabel(AudioFX.bands[i]))
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(t.textSecondary)
                            .lineLimit(1).minimumScaleFactor(0.7)
                        Text("\(gains[i], specifier: "%+.1f")")
                            .font(.system(size: 10, weight: .semibold, design: .rounded)).foregroundStyle(t.textPrimary)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .accessibilityLabel("Интерактивная кривая шестиполосного эквалайзера")
    }

    private func xPosition(_ index: Int, width: CGFloat) -> CGFloat {
        CGFloat(index) / CGFloat(max(AudioFX.bands.count - 1, 1)) * width
    }
    private func yPosition(_ gain: Double, height: CGFloat) -> CGFloat {
        CGFloat((12 - gain) / 24) * height
    }
    private func smoothPath(_ points: [CGPoint]) -> Path {
        let samples = EqualizerInteraction.sigmoidSamples(points: points)
        return Path { path in
            guard let first = samples.first else { return }
            path.move(to: first)
            for point in samples.dropFirst() { path.addLine(to: point) }
        }
    }
    private func freqLabel(_ f: Double) -> String {
        f >= 1000 ? String(format: "%.1f kHz", f / 1000) : "\(Int(f)) Hz"
    }
    private func apply(_ preset: EqualizerPreset) {
        withAnimation(.easeInOut(duration: 0.24)) {
            gains = preset.gains
            enabled = true
        }
        AudioFX.gains = preset.gains
        AudioFX.isEnabled = true
    }
    private func savePreset() {
        let name = customName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }
        var all = (try? JSONDecoder().decode([String: [Double]].self, from: customPresetsData)) ?? [:]
        all[name] = gains
        customPresetsData = (try? JSONEncoder().encode(all)) ?? Data()
    }
    private func deletePreset(_ name: String) {
        var all = (try? JSONDecoder().decode([String: [Double]].self, from: customPresetsData)) ?? [:]
        all.removeValue(forKey: name)
        customPresetsData = (try? JSONEncoder().encode(all)) ?? Data()
    }
}
