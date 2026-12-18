import SwiftUI

struct BrowserHubView: View {
    @EnvironmentObject private var themes: ThemeManager
    @StateObject private var registry = SourceRegistry.shared

    private var websites: [SourceRegistryItem] {
        registry.items
            .filter { $0.adapterKind == .embeddedBrowser && $0.websiteURL != nil }
            .sorted { $0.priority < $1.priority }
    }

    var body: some View {
        let t = themes.current
        List {
            Section {
                ForEach(websites) { item in
                    if let url = item.websiteURL {
                        NavigationLink {
                            SourceBrowserView(initialURL: url)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(item.name)
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(t.textPrimary)
                                Text(item.summary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(t.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.vertical, 5)
                        }
                    }
                }
            } header: {
                Text("Музыкальные сайты")
            } footer: {
                Text("Сайты открываются внутри Tembr. Если сайт предоставляет прямую аудиозагрузку, Tembr перехватит её и добавит файл в «Мои загруженные треки». Доступность загрузки зависит от самого сайта и прав на файл.")
            }
        }
        .scrollContentBackground(.hidden)
        .background(t.background)
        .navigationTitle("Браузер")
        .navigationBarTitleDisplayMode(.inline)
    }
}
