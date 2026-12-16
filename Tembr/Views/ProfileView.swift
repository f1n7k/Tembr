import SwiftUI
import UniformTypeIdentifiers

struct UploadDraft: Identifiable {
    let id = UUID()
    var fileName: String
    var title: String
    var artist: String
    var genre: String
    var duration: Double
    var artworkName: String?
}

struct ProfileView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore

    @State var importing = false
    @State var draft: UploadDraft?
    @State var importError: String?

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        ScreenTitle(text: "Профиль")
                        NavigationLink {
                            SettingsView()
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 20, weight: .semibold))
                                .foregroundStyle(t.textPrimary)
                                .frame(width: 42, height: 42)
                                .background(t.surfaceHigh, in: Circle())
                        }
                    }

                    HStack(spacing: 14) {
                        Circle()
                            .fill(LinearGradient(colors: [t.accent, t.accent2],
                                                 startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 64, height: 64)
                            .overlay(
                                Image(systemName: "person.fill")
                                    .font(.system(size: 28))
                                    .foregroundStyle(t.onAccent)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Мой аккаунт")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(t.textPrimary)
                            Text("Всё хранится только на этом телефоне")
                                .font(.system(size: 13))
                                .foregroundStyle(t.textSecondary)
                        }
                    }

                    VStack(spacing: 0) {
                        NavigationLink { FavoriteArtistsView() } label: {
                            ProfileRow(icon: "star.fill", title: "Избранные авторы",
                                       note: "\(store.favoriteArtists.count)")
                        }
                        .buttonStyle(.plain)

                        Button { importing = true } label: {
                            ProfileRow(icon: "square.and.arrow.up.fill", title: "Загрузить свой трек", note: "")
                        }
                        .buttonStyle(.plain)

                        NavigationLink { UploadsView() } label: {
                            ProfileRow(icon: "folder.fill", title: "Мои загруженные треки",
                                       note: "\(store.uploaded.count)")
                        }
                        .buttonStyle(.plain)

                        NavigationLink { DownloadsView() } label: {
                            ProfileRow(icon: "arrow.down.circle.fill", title: "Скачанное", note: "")
                        }
                        .buttonStyle(.plain)

                        NavigationLink {
                            LocalAIChatView()
                        } label: {
                            ProfileRow(icon: "sparkles", title: "Чат с нейросетью", note: "Qwen2.5")
                        }
                        .buttonStyle(.plain)
                    }
                    .background(t.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))

                    if let e = importError {
                        Text(e).font(.system(size: 13)).foregroundStyle(Color.orange)
                    }
                }
                .padding(16)
            }
            .contentMargins(.bottom, 22, for: .scrollContent)
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Artist.self) { ArtistView(artist: $0) }
            .fileImporter(isPresented: $importing,
                          allowedContentTypes: [.audio],
                          allowsMultipleSelection: false) { result in
                switch result {
                case .success(let urls):
                    if let u = urls.first { Task { await prepareUpload(u) } }
                case .failure(let e):
                    importError = e.localizedDescription
                }
            }
            .sheet(item: $draft) { d in
                UploadEditSheet(
                    draft: d,
                    onSave: { edited in
                        let track = Track(
                            id: "local:\(edited.id.uuidString)", source: .local,
                            sourceID: edited.fileName,
                            title: edited.title, artist: edited.artist,
                            artistID: nil, album: nil, artworkURL: nil, streamURL: nil,
                            duration: edited.duration, genre: edited.genre,
                            localFileName: edited.fileName, localArtworkName: edited.artworkName
                        )
                        store.addUploaded(track)
                    },
                    onCancel: {
                        try? FileManager.default.removeItem(
                            at: FileLocations.uploads.appendingPathComponent(d.fileName))
                        if let n = d.artworkName {
                            try? FileManager.default.removeItem(
                                at: FileLocations.uploads.appendingPathComponent(n))
                        }
                    }
                )
            }
        }
    }

    private func prepareUpload(_ url: URL) async {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }

        let ext = url.pathExtension.isEmpty ? "mp3" : url.pathExtension
        let name = UUID().uuidString + "." + ext
        let dest = FileLocations.uploads.appendingPathComponent(name)
        do {
            try FileManager.default.copyItem(at: url, to: dest)
        } catch {
            importError = "Не удалось скопировать файл: \(error.localizedDescription)"
            return
        }
        importError = nil

        let meta = await LocalAudio.readMetadata(dest)
        var artName: String?
        if let data = meta.artwork, let img = UIImage(data: data), let jpg = img.jpegData(compressionQuality: 0.85) {
            let n = UUID().uuidString + ".jpg"
            try? jpg.write(to: FileLocations.uploads.appendingPathComponent(n))
            artName = n
        }
        draft = UploadDraft(
            fileName: name,
            title: meta.title ?? url.deletingPathExtension().lastPathComponent,
            artist: meta.artist ?? "Неизвестный автор",
            genre: GenreMapper.other,
            duration: meta.duration,
            artworkName: artName
        )
    }
}

struct ProfileRow: View {
    @EnvironmentObject var themes: ThemeManager
    let icon: String
    let title: String
    let note: String

    var body: some View {
        let t = themes.current
        HStack(spacing: 14) {
            Image(systemName: icon)
                .frame(width: 26)
                .foregroundStyle(t.accent)
            Text(title).foregroundStyle(t.textPrimary)
            Spacer()
            Text(note)
                .font(.system(size: 13))
                .foregroundStyle(t.textSecondary)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(t.textSecondary)
        }
        .font(.system(size: 16))
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
        .contentShape(Rectangle())
    }
}

struct UploadEditSheet: View {
    @EnvironmentObject var themes: ThemeManager
    @Environment(\.dismiss) var dismiss

    @State var draft: UploadDraft
    let onSave: (UploadDraft) -> Void
    let onCancel: () -> Void

    var body: some View {
        let t = themes.current
        NavigationStack {
            Form {
                Section("Трек") {
                    TextField("Название", text: $draft.title)
                    TextField("Автор", text: $draft.artist)
                    Picker("Жанр", selection: $draft.genre) {
                        ForEach(GenreMapper.all, id: \.self) { g in Text(g).tag(g) }
                    }
                }
                .listRowBackground(t.surface)
            }
            .scrollContentBackground(.hidden)
            .background(t.background)
            .navigationTitle("Новый трек")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        onSave(draft)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct FavoriteArtistsView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore

    var body: some View {
        let t = themes.current
        ScrollView {
            LazyVStack(spacing: 10) {
                if store.favoriteArtists.isEmpty {
                    Text("Открой страницу автора и нажми на звёздочку.")
                        .font(.system(size: 15))
                        .foregroundStyle(t.textSecondary)
                        .padding(.top, 30)
                }
                ForEach(store.favoriteArtists) { a in
                    NavigationLink(value: a) {
                        HStack(spacing: 14) {
                            ArtworkView(url: a.avatarURL, corner: 28, placeholder: "person.fill")
                                .frame(width: 56, height: 56)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(a.name)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(t.textPrimary)
                                Text(a.source.title)
                                    .font(.system(size: 13))
                                    .foregroundStyle(t.textSecondary)
                            }
                            Spacer()
                            Image(systemName: "chevron.right")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(t.textSecondary)
                        }
                        .padding(12)
                        .background(t.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(16)
        }
        .background(t.background)
        .navigationTitle("Избранные авторы")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct UploadsView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @State var genre: String?

    var body: some View {
        let t = themes.current
        let shown = genre == nil ? store.uploaded : store.uploaded.filter { $0.genre == genre }
        List {
            GenreFilterBar(tracks: store.uploaded, selection: $genre)
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            if store.uploaded.isEmpty {
                Text("Пока ничего не загружено. В профиле нажми «Загрузить свой трек».")
                    .font(.system(size: 15))
                    .foregroundStyle(t.textSecondary)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            ForEach(shown) { tr in
                TrackRow(track: tr, queue: shown)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .onDelete { offsets in
                let items = offsets.map { shown[$0] }
                for item in items { store.deleteUploaded(item) }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .contentMargins(.bottom, 22, for: .scrollContent)
        .background(t.background)
        .navigationTitle("Мои треки")
        .navigationBarTitleDisplayMode(.inline)
    }
}
