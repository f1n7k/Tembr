import SwiftUI

final class SearchModel: ObservableObject {
    @Published var tracks: [Track] = []
    @Published var artists: [Artist] = []
    @Published var warnings: [String] = []
    @Published var loading = false
    @Published var lastQuery: String?
    @Published var banners: [BannerItem] = []
    private var task: Task<Void, Never>?

    func run(_ q: String, store: LibraryStore) {
        let query = q.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        store.addHistory(query)
        task?.cancel()
        loading = true
        lastQuery = query
        task = Task { @MainActor [weak self] in
            let out = await MusicHub.search(query)
            if Task.isCancelled { return }
            guard let self = self else { return }
            self.tracks = out.tracks
            self.artists = out.artists
            self.warnings = out.warnings
            self.loading = false
            let b = await MusicHub.banners(for: out)
            if Task.isCancelled { return }
            if !b.isEmpty {
                self.banners = b
                store.bannerItems = b
            }
        }
    }

    func clear() {
        task?.cancel()
        lastQuery = nil
        loading = false
        tracks = []
        artists = []
        warnings = []
    }

    @MainActor
    func loadInitial(store: LibraryStore) async {
        if !banners.isEmpty { return }
        banners = store.bannerItems
        if banners.isEmpty {
            let b = await MusicHub.initialBanners()
            banners = b
            if !b.isEmpty { store.bannerItems = b }
        }
    }
}

struct SearchView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @StateObject var model = SearchModel()
    @State var query = ""
    @State var sourceFilter: MusicSource?
    @State var genreFilter: String?
    @FocusState var focused: Bool

    private var trimmed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var showHistory: Bool { focused && trimmed.isEmpty }
    private var showResults: Bool { model.lastQuery != nil && !trimmed.isEmpty }

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenTitle(text: "Поиск")
                    HStack(spacing: 10) {
                        searchField(t)
                            .frame(maxWidth: .infinity)
                        NavigationLink {
                            BrowserHubView()
                        } label: {
                            VStack(spacing: 3) {
                                Image(systemName: "safari")
                                    .font(.system(size: 17, weight: .semibold))
                                Text("Браузер")
                                    .font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(t.textPrimary)
                            .frame(width: 76, height: 48)
                            .background(t.surface, in: Capsule())
                        }
                        .buttonStyle(.plain)
                    }
                    if showHistory {
                        historyView(t)
                    } else if showResults {
                        resultsView(t)
                    } else {
                        bannersView(t)
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Artist.self) { ArtistView(artist: $0) }
            .task { await model.loadInitial(store: store) }
        }
    }

    // MARK: Строка поиска

    private func searchField(_ t: AppTheme) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(t.textSecondary)
            TextField("Треки, авторы, жанры", text: $query)
                .focused($focused)
                .submitLabel(.search)
                .onSubmit { submit() }
                .foregroundStyle(t.textPrimary)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                    model.clear()
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(t.textSecondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(14)
        .background(t.surface, in: Capsule())
    }

    private func submit() {
        guard !trimmed.isEmpty else { return }
        focused = false
        sourceFilter = nil
        genreFilter = nil
        model.run(trimmed, store: store)
    }

    // MARK: История

    private func historyView(_ t: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("История поиска")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(t.textPrimary)
                Spacer()
                if !store.searchHistory.isEmpty {
                    Button("Очистить всё") { store.clearHistory() }
                        .font(.system(size: 14))
                }
            }
            if store.searchHistory.isEmpty {
                Text("Пока пусто")
                    .font(.system(size: 15))
                    .foregroundStyle(t.textSecondary)
                    .padding(.top, 8)
            }
            ForEach(store.searchHistory, id: \.self) { q in
                HStack(spacing: 12) {
                    Button {
                        query = q
                        submit()
                    } label: {
                        HStack(spacing: 12) {
                            Image(systemName: "clock.arrow.circlepath")
                                .foregroundStyle(t.textSecondary)
                            Text(q)
                                .foregroundStyle(t.textPrimary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    Button { store.removeHistory(q) } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(t.textSecondary)
                            .frame(width: 32, height: 32)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 6)
            }
        }
    }

    // MARK: Результаты

    private var filteredTracks: [Track] {
        model.tracks.filter { tr in
            (sourceFilter == nil || tr.source == sourceFilter) &&
            (genreFilter == nil || tr.genre == genreFilter)
        }
    }

    private var filteredArtists: [Artist] {
        model.artists.filter { sourceFilter == nil || $0.source == sourceFilter }
    }

    private func resultsView(_ t: AppTheme) -> some View {
        let shown = filteredTracks
        let presentSources = MusicSource.remote.filter { s in model.tracks.contains(where: { $0.source == s }) }
        return VStack(alignment: .leading, spacing: 14) {
            ForEach(model.warnings, id: \.self) { w in
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(w)
                }
                .font(.system(size: 13))
                .foregroundStyle(Color.orange)
            }

            if model.loading && model.tracks.isEmpty {
                ProgressView().frame(maxWidth: .infinity).padding(.top, 40)
            } else {
                if presentSources.count > 1 {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            Chip(title: "Все источники", selected: sourceFilter == nil) { sourceFilter = nil }
                            ForEach(presentSources, id: \.self) { s in
                                Chip(title: s.title, selected: sourceFilter == s) {
                                    sourceFilter = (sourceFilter == s) ? nil : s
                                }
                            }
                        }
                    }
                }
                GenreFilterBar(tracks: model.tracks, selection: $genreFilter)

                if !filteredArtists.isEmpty {
                    Text("Авторы")
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(t.textPrimary)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(filteredArtists) { a in
                                NavigationLink(value: a) {
                                    VStack(spacing: 6) {
                                        ArtworkView(url: a.avatarURL, corner: 40, placeholder: "person.fill")
                                            .frame(width: 80, height: 80)
                                        Text("\(a.name) (\(a.source.title))")
                                            .font(.system(size: 12))
                                            .foregroundStyle(t.textPrimary)
                                            .lineLimit(2)
                                            .multilineTextAlignment(.center)
                                            .frame(width: 96)
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                Text("Треки")
                    .font(.system(size: 20, weight: .bold))
                    .foregroundStyle(t.textPrimary)
                if shown.isEmpty {
                    Text("Ничего не найдено")
                        .font(.system(size: 15))
                        .foregroundStyle(t.textSecondary)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { tr in
                            TrackRow(track: tr, queue: shown, showSource: true)
                        }
                    }
                }
            }
        }
    }

    // MARK: Баннеры

    private func bannersView(_ t: AppTheme) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(store.searchHistory.isEmpty ? "Авторы для тебя" : "Авторы по твоим запросам")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(t.textPrimary)
            if model.banners.isEmpty {
                Text("Здесь появятся авторы. Найди что-нибудь, и подборка подстроится.")
                    .font(.system(size: 15))
                    .foregroundStyle(t.textSecondary)
            } else {
                MasonryBanners(items: model.banners)
            }
        }
    }
}

struct MasonryBanners: View {
    let items: [BannerItem]
    private let tall: CGFloat = 230
    private let short: CGFloat = 150

    var body: some View {
        let left = items.enumerated().filter { $0.offset % 2 == 0 }.map { $0.element }
        let right = items.enumerated().filter { $0.offset % 2 == 1 }.map { $0.element }
        HStack(alignment: .top, spacing: 12) {
            column(left, startTall: false)
            column(right, startTall: true)
        }
    }

    private func column(_ list: [BannerItem], startTall: Bool) -> some View {
        VStack(spacing: 12) {
            ForEach(Array(list.enumerated()), id: \.element.id) { i, item in
                BannerTile(item: item, height: ((i % 2 == 0) == startTall) ? tall : short)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

struct BannerTile: View {
    let item: BannerItem
    let height: CGFloat

    var body: some View {
        if let a = item.artist {
            NavigationLink(value: a) { tile }
                .buttonStyle(.plain)
        } else {
            tile
        }
    }

    private var tile: some View {
        ArtworkView(url: item.imageURL, corner: 18, placeholder: "person.fill")
            .frame(height: height)
            .overlay {
                LinearGradient(colors: [Color.black.opacity(0.6), Color.clear],
                               startPoint: .top, endPoint: .center)
            }
            .overlay(alignment: .topLeading) {
                Text(item.title)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(Color.white)
                    .lineLimit(2)
                    .padding(14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

// MARK: - Страница автора

final class ArtistModel: ObservableObject {
    @Published var tracks: [Track] = []
    @Published var sources: [MusicSource] = []
    @Published var loading = true
    @Published var error: String?

    @MainActor
    func load(_ a: Artist) async {
        let r = await MusicHub.artistTracksMerged(a)
        tracks = r.tracks
        sources = r.sources
        error = r.error
        loading = false
    }
}

struct ArtistView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager

    let artist: Artist
    @StateObject var model = ArtistModel()
    @State var genre: String?

    var body: some View {
        let t = themes.current
        let shown = genre == nil ? model.tracks : model.tracks.filter { $0.genre == genre }
        let fav = store.isFavorite(artist)
        ScrollView {
            VStack(spacing: 14) {
                ArtworkView(url: artist.avatarURL, corner: 70, placeholder: "person.fill")
                    .frame(width: 140, height: 140)
                Text(artist.name)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundStyle(t.textPrimary)
                    .multilineTextAlignment(.center)
                Text(model.sources.map { $0.title }.joined(separator: " · "))
                    .font(.system(size: 13))
                    .foregroundStyle(t.textSecondary)

                HStack(spacing: 10) {
                    Button {
                        player.play(shown, startAt: 0)
                    } label: {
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
                    Button { store.toggleFavorite(artist) } label: {
                        Image(systemName: fav ? "star.fill" : "star")
                            .font(.system(size: 18, weight: .semibold))
                            .foregroundStyle(fav ? t.accent : t.textPrimary)
                            .frame(width: 46, height: 46)
                            .background(t.surfaceHigh, in: Circle())
                    }
                }

                GenreFilterBar(tracks: model.tracks, selection: $genre)

                if model.loading {
                    ProgressView().padding(.top, 30)
                } else if shown.isEmpty {
                    Text(model.error ?? "Треков не найдено")
                        .font(.system(size: 14))
                        .foregroundStyle(model.error == nil ? t.textSecondary : Color.orange)
                        .padding(.top, 20)
                } else {
                    LazyVStack(spacing: 10) {
                        ForEach(shown) { tr in
                            TrackRow(track: tr, queue: shown, showSource: model.sources.count > 1)
                        }
                    }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity)
        }
        .scrollDismissesKeyboard(.immediately)
        .background(t.background)
        .navigationBarTitleDisplayMode(.inline)
        .task { await model.load(artist) }
    }
}
