import SwiftUI

enum LibraryRoute: Hashable {
    case liked
    case playlist(UUID)
}

struct LibraryView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @State var creating = false
    @State var newName = ""

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    HStack {
                        ScreenTitle(text: "Моя музыка")
                        Button { creating = true } label: {
                            Image(systemName: "plus")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(t.textPrimary)
                                .frame(width: 40, height: 40)
                                .background(t.surfaceHigh, in: Circle())
                        }
                    }

                    NavigationLink(value: LibraryRoute.liked) {
                        likedCard(t)
                    }
                    .buttonStyle(.plain)

                    Text("Плейлисты")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(t.textPrimary)

                    if store.playlists.isEmpty {
                        VStack(spacing: 14) {
                            Image(systemName: "music.note.list")
                                .font(.system(size: 34))
                                .foregroundStyle(t.textSecondary)
                            Text("У тебя пока нет плейлистов")
                                .font(.system(size: 15))
                                .foregroundStyle(t.textSecondary)
                            Button { creating = true } label: {
                                Text("Создать первый плейлист")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(t.onAccent)
                                    .padding(.horizontal, 22)
                                    .padding(.vertical, 12)
                                    .background(t.accent, in: Capsule())
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 28)
                        .background(t.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(store.playlists) { p in
                                NavigationLink(value: LibraryRoute.playlist(p.id)) {
                                    playlistRow(p, t)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: LibraryRoute.self) { route in
                switch route {
                case .liked: LikedView()
                case .playlist(let id): PlaylistView(id: id)
                }
            }
            .navigationDestination(for: Artist.self) { ArtistView(artist: $0) }
            .alert("Новый плейлист", isPresented: $creating) {
                TextField("Название", text: $newName)
                Button("Создать") {
                    store.createPlaylist(newName)
                    newName = ""
                }
                Button("Отмена", role: .cancel) { newName = "" }
            }
        }
    }

    private func likedCard(_ t: AppTheme) -> some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(colors: [t.accent, t.accent2],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: "heart.fill")
                .font(.system(size: 120))
                .foregroundStyle(t.onAccent.opacity(0.18))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(24)
            VStack(alignment: .leading, spacing: 6) {
                Text("Мне нравится").font(.system(size: 28, weight: .bold))
                Text("\(store.liked.count) треков").font(.system(size: 15)).opacity(0.8)
            }
            .foregroundStyle(t.onAccent)
            .padding(22)
        }
        .containerRelativeFrame(.vertical) { height, _ in height * 0.38 }
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private func playlistRow(_ p: Playlist, _ t: AppTheme) -> some View {
        HStack(spacing: 14) {
            ArtworkView(url: p.tracks.first?.artworkLocation, corner: 12)
                .frame(width: 56, height: 56)
            VStack(alignment: .leading, spacing: 3) {
                Text(p.name)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(t.textPrimary)
                    .lineLimit(1)
                Text("\(p.tracks.count) треков")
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
}

struct LikedView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @State var genre: String?

    var body: some View {
        let t = themes.current
        let shown = genre == nil ? store.liked : store.liked.filter { $0.genre == genre }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 10) {
                    Button { player.play(shown, startAt: 0) } label: {
                        Label("Слушать", systemImage: "play.fill")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(t.onAccent)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 12)
                            .background(t.accent, in: Capsule())
                    }
                    .disabled(shown.isEmpty)
                    Button {
                        player.shuffle = true
                        player.play(shown.shuffled(), startAt: 0)
                    } label: {
                        Image(systemName: "shuffle")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(t.textPrimary)
                            .frame(width: 46, height: 46)
                            .background(t.surfaceHigh, in: Circle())
                    }
                    .disabled(shown.isEmpty)
                    DownloadAllButton(tracks: shown)
                }
                GenreFilterBar(tracks: store.liked, selection: $genre)
                if shown.isEmpty {
                    Text("Нажми сердечко у трека, и он появится здесь.")
                        .font(.system(size: 15))
                        .foregroundStyle(t.textSecondary)
                        .padding(.top, 20)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { tr in
                            TrackRow(track: tr, queue: shown, showSource: true)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(t.background)
        .navigationTitle("Мне нравится")
        .navigationBarTitleDisplayMode(.inline)
    }
}

enum PlaylistSort: String, CaseIterable {
    case manual = "Как добавлено"
    case title = "По названию"
    case artist = "По автору"
}

struct PlaylistView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @Environment(\.dismiss) var dismiss

    let id: UUID
    @State var genre: String?
    @State var sort: PlaylistSort = .manual
    @State var editing = false
    @State var nameDraft = ""
    @State var descDraft = ""
    @State var confirmDelete = false

    private var playlist: Playlist? { store.playlists.first(where: { $0.id == id }) }

    private func displayed(_ p: Playlist) -> [Track] {
        var list = p.tracks
        if let g = genre { list = list.filter { $0.genre == g } }
        switch sort {
        case .manual: break
        case .title: list.sort { $0.title.lowercased() < $1.title.lowercased() }
        case .artist: list.sort { $0.artist.lowercased() < $1.artist.lowercased() }
        }
        return list
    }

    var body: some View {
        let t = themes.current
        Group {
            if let p = playlist {
                let shown = displayed(p)
                List {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 14) {
                            ArtworkView(url: p.tracks.first?.artworkLocation, corner: 16)
                                .frame(width: 96, height: 96)
                            VStack(alignment: .leading, spacing: 4) {
                                Text(p.name)
                                    .font(.system(size: 22, weight: .bold))
                                    .foregroundStyle(t.textPrimary)
                                Text("\(p.tracks.count) треков")
                                    .font(.system(size: 13))
                                    .foregroundStyle(t.textSecondary)
                                if !p.details.isEmpty {
                                    Text(p.details)
                                        .font(.system(size: 13))
                                        .foregroundStyle(t.textSecondary)
                                        .lineLimit(3)
                                }
                            }
                        }
                        HStack(spacing: 10) {
                            Button { player.play(shown, startAt: 0) } label: {
                                Label("Слушать", systemImage: "play.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(t.onAccent)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 12)
                                    .background(t.accent, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(shown.isEmpty)
                            Button {
                                store.shufflePlaylist(id)
                                sort = .manual
                                genre = nil
                                player.shuffle = false
                                if let updated = store.playlists.first(where: { $0.id == id }) {
                                    player.play(updated.tracks)
                                }
                            } label: {
                                Label("Перемешать всё", systemImage: "shuffle")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(t.textPrimary)
                                    .padding(.horizontal, 13)
                                    .padding(.vertical, 12)
                                    .background(t.surfaceHigh, in: Capsule())
                            }
                            .buttonStyle(.plain)
                            .disabled(p.tracks.count < 2)
                            DownloadAllButton(tracks: p.tracks)
                            Menu {
                                Picker("Сортировка", selection: $sort) {
                                    ForEach(PlaylistSort.allCases, id: \.self) { s in
                                        Text(s.rawValue).tag(s)
                                    }
                                }
                            } label: {
                                Label(sort.rawValue, systemImage: "arrow.up.arrow.down")
                                    .font(.system(size: 14, weight: .medium))
                                    .foregroundStyle(t.textPrimary)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 12)
                                    .background(t.surfaceHigh, in: Capsule())
                                    .lineLimit(1)
                            }
                        }
                        GenreFilterBar(tracks: p.tracks, selection: $genre)
                    }
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)

                    ForEach(shown) { tr in
                        TrackRow(track: tr, queue: shown, showSource: true)
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .onDelete { offsets in
                        store.remove(trackIDs: offsets.map { shown[$0].id }, from: id)
                    }
                    .onMove { from, to in
                        guard sort == .manual, genre == nil else { return }
                        store.moveTracks(in: id, from: from, to: to)
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .navigationTitle(p.name)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .navigationBarTrailing) {
                        HStack {
                            EditButton()
                            Menu {
                                Button {
                                    nameDraft = p.name
                                    descDraft = p.details
                                    editing = true
                                } label: { Label("Название и описание", systemImage: "pencil") }
                                Button(role: .destructive) { confirmDelete = true } label: {
                                    Label("Удалить плейлист", systemImage: "trash")
                                }
                            } label: { Image(systemName: "ellipsis.circle") }
                        }
                    }
                }
                .alert("Изменить плейлист", isPresented: $editing) {
                    TextField("Название", text: $nameDraft)
                    TextField("Описание", text: $descDraft)
                    Button("Сохранить") { store.updatePlaylist(id, name: nameDraft, details: descDraft) }
                    Button("Отмена", role: .cancel) {}
                }
                .confirmationDialog("Удалить плейлист?", isPresented: $confirmDelete, titleVisibility: .visible) {
                    Button("Удалить", role: .destructive) {
                        store.deletePlaylist(id)
                        dismiss()
                    }
                }
            } else {
                Text("Плейлист удалён").foregroundStyle(t.textSecondary)
            }
        }
        .background(t.background)
    }
}
