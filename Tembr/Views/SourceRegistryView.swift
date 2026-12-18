import SwiftUI
import WebKit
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
                    let ids = offsets.map { registry.items[$0].id }
                    ids.forEach(registry.remove)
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
    @EnvironmentObject private var store: LibraryStore
    let initialURL: URL
    @State private var address: String
    @State private var submittedURL: URL
    @State private var downloadMessage: String?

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
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if let downloadMessage {
                Text(downloadMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 12)
                    .padding(.bottom, 6)
            }

            BrowserWebView(
                url: submittedURL,
                onDownloadComplete: { importDownloadedFile($0) },
                onDownloadError: { downloadMessage = $0 }
            )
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

    private func importDownloadedFile(_ fileURL: URL) {
        let fileName = fileURL.lastPathComponent
        let track = Track(
            id: "local:browser:\(UUID().uuidString)",
            source: .local,
            sourceID: fileName,
            title: fileURL.deletingPathExtension().lastPathComponent,
            artist: submittedURL.host ?? "Импорт из браузера",
            artistID: nil,
            album: nil,
            artworkURL: nil,
            streamURL: nil,
            duration: 0,
            genre: "Неизвестно",
            localFileName: fileName,
            localArtworkName: nil
        )
        store.addUploaded(track)
        downloadMessage = "Импортировано в «Мои загруженные треки»: \(track.title)"
    }
}

private struct BrowserWebView: UIViewRepresentable {
    let url: URL
    let onDownloadComplete: (URL) -> Void
    let onDownloadError: (String) -> Void

    final class Coordinator: NSObject, WKNavigationDelegate, WKUIDelegate, WKDownloadDelegate {
        var onDownloadComplete: (URL) -> Void
        var onDownloadError: (String) -> Void
        private var destinations: [ObjectIdentifier: URL] = [:]

        init(onDownloadComplete: @escaping (URL) -> Void,
             onDownloadError: @escaping (String) -> Void) {
            self.onDownloadComplete = onDownloadComplete
            self.onDownloadError = onDownloadError
        }

        // Sites frequently open the actual MP3 in target=_blank. Keep that navigation
        // in this WKWebView so the navigation delegate can convert it into WKDownload.
        func webView(_ webView: WKWebView, createWebViewWith configuration: WKWebViewConfiguration,
                     for navigationAction: WKNavigationAction, windowFeatures: WKWindowFeatures) -> WKWebView? {
            guard navigationAction.targetFrame == nil else { return nil }
            if let requestURL = navigationAction.request.url,
               requestURL.scheme?.lowercased() == "https" {
                webView.load(navigationAction.request)
            }
            return nil
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                     decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let target = navigationAction.request.url,
                  target.scheme?.lowercased() == "https" else {
                decisionHandler(.cancel)
                return
            }
            if navigationAction.shouldPerformDownload || Self.isAudioURL(target) {
                decisionHandler(.download)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView, decidePolicyFor navigationResponse: WKNavigationResponse,
                     decisionHandler: @escaping (WKNavigationResponsePolicy) -> Void) {
            let mime = navigationResponse.response.mimeType?.lowercased() ?? ""
            let target = navigationResponse.response.url
            if mime.hasPrefix("audio/") || target.map(Self.isAudioURL) == true {
                decisionHandler(.download)
            } else {
                decisionHandler(.allow)
            }
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
        }

        func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                      suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
            let responseURL = response.url
            let suggested = URL(fileURLWithPath: suggestedFilename).lastPathComponent
            let rawExtension = URL(fileURLWithPath: suggested).pathExtension.lowercased()
            let responseExtension = responseURL?.pathExtension.lowercased() ?? ""
            let mime = response.mimeType?.lowercased() ?? ""
            let ext: String
            if FileLocations.audioExtensions.contains(rawExtension) {
                ext = rawExtension
            } else if FileLocations.audioExtensions.contains(responseExtension) {
                ext = responseExtension
            } else if mime.contains("mpeg") || mime.contains("mp3") {
                ext = "mp3"
            } else if mime.contains("mp4") || mime.contains("m4a") {
                ext = "m4a"
            } else if mime.contains("aac") {
                ext = "aac"
            } else if mime.contains("flac") {
                ext = "flac"
            } else if mime.contains("wav") {
                ext = "wav"
            } else {
                onDownloadError("Сайт передал файл, который Tembr не распознал как аудио.")
                completionHandler(nil)
                return
            }

            let baseName = URL(fileURLWithPath: suggested).deletingPathExtension().lastPathComponent
            let cleanBase = baseName.isEmpty ? "audio" : baseName
                .replacingOccurrences(of: "/", with: "_")
                .replacingOccurrences(of: ":", with: "_")
            let fileName = "browser-\(UUID().uuidString)-\(cleanBase).\(ext)"
            let destination = FileLocations.uploads.appendingPathComponent(fileName)
            destinations[ObjectIdentifier(download)] = destination
            completionHandler(destination)
        }

        func downloadDidFinish(_ download: WKDownload) {
            guard let destination = destinations.removeValue(forKey: ObjectIdentifier(download)) else { return }
            DispatchQueue.main.async { self.onDownloadComplete(destination) }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            destinations.removeValue(forKey: ObjectIdentifier(download))
            DispatchQueue.main.async {
                self.onDownloadError("Ошибка загрузки: \(error.localizedDescription)")
            }
        }

        private static func isAudioURL(_ url: URL) -> Bool {
            FileLocations.audioExtensions.contains(url.pathExtension.lowercased())
        }
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(onDownloadComplete: onDownloadComplete, onDownloadError: onDownloadError)
    }

    func makeUIView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.uiDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = true
        view.load(URLRequest(url: url))
        return view
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {
        context.coordinator.onDownloadComplete = onDownloadComplete
        context.coordinator.onDownloadError = onDownloadError
        if uiView.url != url { uiView.load(URLRequest(url: url)) }
    }
}
