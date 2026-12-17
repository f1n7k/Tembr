import SwiftUI
import WebKit

struct SourceRegistryView: View {
    @EnvironmentObject var themes: ThemeManager
    @StateObject private var registry = SourceRegistry.shared
    @State private var showAddWebsite = false
    @State private var websiteName = ""
    @State private var websiteURL = ""
    @State private var message: String?
    @State private var editMode: EditMode = .inactive

    var body: some View {
        let t = themes.current
        List {
            Section {
                ForEach(registry.items) { item in
                    VStack(alignment: .leading, spacing: 7) {
                        Toggle(isOn: Binding(
                            get: { item.enabled },
                            set: { registry.setEnabled($0, for: item.id) }
                        )) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(item.name).foregroundStyle(t.textPrimary)
                                Text(item.summary)
                                    .font(.system(size: 12))
                                    .foregroundStyle(t.textSecondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Text(item.capabilitiesSummary)
                            .font(.system(size: 11))
                            .foregroundStyle(t.textSecondary)
                        HStack(spacing: 12) {
                            if item.musicSource == nil, item.enabled, let url = item.websiteURL {
                                NavigationLink {
                                    SourceBrowserView(initialURL: url)
                                } label: {
                                    Label("Открыть внутри Tembr", systemImage: "safari")
                                }
                                .font(.system(size: 12))
                            } else if item.musicSource == nil {
                                Text("Выключен").font(.system(size: 11)).foregroundStyle(t.textSecondary)
                            }
                            Text(item.requiresAuthorization ? "Требуется ключ / авторизация" : (item.musicSource != nil ? "Без ключа" : "Браузер"))
                                .font(.system(size: 11))
                                .foregroundStyle(t.textSecondary)
                            Spacer()
                            Button("Проверить") {
                                Task { await registry.checkAvailability(item.id) }
                            }
                            .font(.system(size: 12))
                            .buttonStyle(.borderless)
                        }
                        if let checked = item.lastChecked {
                            Text("\(item.isAvailable == true ? "Доступен" : "Нет ответа") · \(checked.formatted(date: .omitted, time: .shortened))")
                                .font(.system(size: 11))
                                .foregroundStyle(item.isAvailable == true ? t.accent : t.textSecondary)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onMove(perform: registry.move)
                .onDelete { offsets in
                    for index in offsets {
                        let item = registry.items[index]
                        registry.remove(item.id)
                    }
                }
            } header: {
                Text("Источники и приоритет поиска")
            } footer: {
                Text("Перетаскивай строки в режиме редактирования, чтобы изменить порядок. Встроенные API участвуют в поиске; сайты открываются во встроенном браузере и пока не подключены к поисковому API Tembr.")
            }

            Section {
                Button {
                    Task {
                        do {
                            try await registry.refreshRemoteCatalog()
                            message = "Каталог обновлён."
                        } catch {
                            message = "Не удалось обновить каталог: \(error.localizedDescription)"
                        }
                    }
                } label: {
                    Label("Обновить каталог источников", systemImage: "arrow.clockwise")
                }
                if let message {
                    Text(message).font(.system(size: 12)).foregroundStyle(t.textSecondary)
                }
                Button {
                    websiteName = ""
                    websiteURL = ""
                    showAddWebsite = true
                } label: {
                    Label("Добавить сайт вручную", systemImage: "plus")
                }
            } header: {
                Text("Каталог")
            }
        }
        .environment(\.editMode, $editMode)
        .scrollContentBackground(.hidden)
        .background(t.background)
        .navigationTitle("Реестр источников")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { EditButton() }
        .sheet(isPresented: $showAddWebsite) {
            NavigationStack {
                Form {
                    TextField("Название", text: $websiteName)
                    TextField("HTTPS-адрес", text: $websiteURL)
                        .textInputAutocapitalization(.never)
                        .keyboardType(.URL)
                        .autocorrectionDisabled()
                    Text("Пользовательские сайты открываются только во встроенном браузере. Tembr не извлекает скрытые аудиопотоки и не обходит ограничения.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                }
                .navigationTitle("Новый источник")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") { showAddWebsite = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Добавить") {
                            if registry.addWebsite(name: websiteName, urlString: websiteURL) {
                                showAddWebsite = false
                            } else {
                                message = "Проверь название, HTTPS-адрес и отсутствие дубликата."
                            }
                        }
                    }
                }
            }
        }
    }
}

struct SourceBrowserView: View {
    let initialURL: URL
    @State private var address: String
    @State private var submittedURL: URL

    init(initialURL: URL) {
        self.initialURL = initialURL
        _address = State(initialValue: initialURL.absoluteString)
        _submittedURL = State(initialValue: initialURL)
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                TextField("HTTPS-адрес", text: $address)
                    .textInputAutocapitalization(.never)
                    .keyboardType(.URL)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { navigate() }
                Button("Перейти", action: navigate)
                    .font(.system(size: 13, weight: .semibold))
            }
            BrowserWebView(url: submittedURL)
        }
        .navigationTitle(submittedURL.host ?? "Браузер")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func navigate() {
        guard let url = URL(string: address),
              url.scheme?.lowercased() == "https",
              url.host != nil, url.user == nil, url.password == nil else { return }
        submittedURL = url
    }
}

private struct BrowserWebView: UIViewRepresentable {
    let url: URL

    final class Coordinator: NSObject, WKNavigationDelegate {
        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let target = navigationAction.request.url,
                  target.scheme?.lowercased() == "https" else {
                decisionHandler(.cancel)
                return
            }
            decisionHandler(.allow)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        if uiView.url != url { uiView.load(URLRequest(url: url)) }
    }
}
