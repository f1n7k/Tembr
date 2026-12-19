import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var themes: ThemeManager

    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var downloads: DownloadManager
    @AppStorage(DownloadManager.autoKey) var autoDownload = false
    @AppStorage("navigation.swipeEnabled") private var swipeNavigation = true
    @AppStorage("resonance.shakeEnabled") private var shakeEnabled = true

    @AppStorage("apikey.audius") private var audiusKey = ""
    @AppStorage("apikey.jamendo") private var jamendoKey = ""
    @AppStorage("apikey.soundcloud") private var soundcloudKey = ""

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
    private var displayedVersion: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.7"
        return "Beta (version)"
    }

    var body: some View {
        let t = themes.current
        List {
            Section {
                LazyVGrid(columns: columns, spacing: 16) {
                    ForEach(AppTheme.all) { theme in
                        ThemeSwatch(theme: theme, selected: theme == t)
                            .onTapGesture { themes.current = theme }
                    }
                }
                .padding(.vertical, 8)
            } header: {
                Text("Тема").foregroundStyle(t.textSecondary)
            }
            .listRowBackground(t.surface)

            Section {
                NavigationLink("Локальная нейросеть") { LocalAISettingsView() }
                Toggle("Свайпы между разделами", isOn: $swipeNavigation)
                Toggle("Встряхивание для обновления Резонанса", isOn: $shakeEnabled)
            } header: {
                Text("Интеллект").foregroundStyle(t.textSecondary)
            }
            .listRowBackground(t.surface)

            SoundAndBackupSections()

            Section {
                Toggle("Скачивать лайки автоматически", isOn: $autoDownload)
                    .foregroundStyle(t.textPrimary)
                    .onChange(of: autoDownload) { _, on in
                        if on { downloads.download(store.liked) }
                    }
                NavigationLink {
                    DownloadsView()
                } label: {
                    HStack {
                        Text("Скачанное").foregroundStyle(t.textPrimary)
                        Spacer()
                        Text(downloads.sizeText).foregroundStyle(t.textSecondary)
                    }
                }
            } header: {
                Text("Офлайн").foregroundStyle(t.textSecondary)
            }
            .listRowBackground(t.surface)

            Section {
                KeyRow(name: "Audius (необязательно)", key: $audiusKey)
                KeyRow(name: "Jamendo", key: $jamendoKey)
                KeyRow(name: "SoundCloud", key: $soundcloudKey)
                HStack {
                    Text("Internet Archive").foregroundStyle(t.textPrimary)
                    Spacer()
                    Text("ключ не нужен")
                        .font(.system(size: 13))
                        .foregroundStyle(t.textSecondary)
                }
            } header: {
                Text("Музыкальные API").foregroundStyle(t.textSecondary)
            } footer: {
                Text("Ключи хранятся только на этом телефоне.")
                    .foregroundStyle(t.textSecondary)
            }
            .listRowBackground(t.surface)

            Section {
                HStack {
                    Text("Версия").foregroundStyle(t.textPrimary)
                    Spacer()
                    Text(displayedVersion).foregroundStyle(t.textSecondary)
                        .monospacedDigit()
                }
            } header: {
                Text("О приложении").foregroundStyle(t.textSecondary)
            }
            .listRowBackground(t.surface)
        }
        .scrollContentBackground(.hidden)
        .background(t.background)
        .navigationTitle("Настройки")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ThemeSwatch: View {
    let theme: AppTheme
    let selected: Bool

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(theme.background)
                Circle()
                    .fill(LinearGradient(colors: [theme.accent, theme.accent2],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(width: 26, height: 26)
                Circle().stroke(selected ? theme.accent : Color.gray.opacity(0.35),
                                lineWidth: selected ? 3 : 1)
            }
            .frame(width: 52, height: 52)

            Text(theme.name)
                .font(.system(size: 11))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .foregroundStyle(selected ? theme.accent : Color.gray)
        }
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }
}

struct KeyRow: View {
    @EnvironmentObject var themes: ThemeManager
    let name: String
    @Binding var key: String

    var body: some View {
        let t = themes.current
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(name).foregroundStyle(t.textPrimary)
                Spacer()
                Text(key.isEmpty ? "не задан" : "задан")
                    .font(.system(size: 12))
                    .foregroundStyle(key.isEmpty ? Color.orange : t.accent)
            }
            SecureField("Вставь API-ключ", text: $key)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .foregroundStyle(t.textPrimary)
        }
        .padding(.vertical, 4)
    }
}
