import SwiftUI
import PhotosUI
import UIKit

struct ArtworkView: View {
    @EnvironmentObject var themes: ThemeManager
    let url: URL?
    var corner: CGFloat = 10
    var placeholder: String = "music.note"

    var body: some View {
        let t = themes.current
        Color.clear
            .overlay {
                ZStack {
                    LinearGradient(colors: [t.accent.opacity(0.75), t.accent2.opacity(0.55)],
                                   startPoint: .topLeading, endPoint: .bottomTrailing)
                    Image(systemName: placeholder)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color.white.opacity(0.85))
                    if let url = url {
                        if url.isFileURL, let image = UIImage(contentsOfFile: url.path) {
                            Image(uiImage: image).resizable().scaledToFill()
                        } else {
                            AsyncImage(url: url) { phase in
                                if let image = phase.image {
                                    image.resizable().scaledToFill()
                                } else {
                                    Color.clear
                                }
                            }
                        }
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
    }
}

struct Chip: View {
    @EnvironmentObject var themes: ThemeManager
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        let t = themes.current
        Button(action: action) {
            Text(title)
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(selected ? t.onAccent : t.textPrimary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(selected ? t.accent : t.surfaceHigh, in: Capsule())
        }
        .buttonStyle(.plain)
    }
}

struct GenreFilterBar: View {
    let tracks: [Track]
    @Binding var selection: String?

    var body: some View {
        let genres = GenreMapper.all.filter { g in tracks.contains(where: { $0.genre == g }) }
        if genres.count > 1 {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    Chip(title: "Все жанры", selected: selection == nil) { selection = nil }
                    ForEach(genres, id: \.self) { g in
                        Chip(title: g, selected: selection == g) {
                            selection = (selection == g) ? nil : g
                        }
                    }
                }
            }
        }
    }
}

struct TrackRow: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var downloads: DownloadManager

    let track: Track
    let queue: [Track]
    var showSource = false

    @State var showPlaylists = false
    @State var showLyrics = false
    @State private var metadataDraft: UploadDraft?
    @State private var artworkPicker: PhotosPickerItem?
    @State private var showArtworkPicker = false

    var body: some View {
        let t = themes.current
        let isCurrent = player.current?.id == track.id
        let liked = store.isLiked(track)
        HStack(spacing: 12) {
            Button {
                let i = queue.firstIndex(where: { $0.id == track.id }) ?? 0
                player.play(queue, startAt: i)
            } label: {
                HStack(spacing: 12) {
                    ArtworkView(url: track.artworkLocation, corner: 8)
                        .frame(width: 50, height: 50)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(showSource && track.source != .local ? "\(track.title) (\(track.source.title))" : track.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(isCurrent ? t.accent : t.textPrimary)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.system(size: 13))
                            .foregroundStyle(t.textSecondary)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if downloads.isDownloading(track) {
                        ProgressView()
                    } else if downloads.isDownloaded(track) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(t.accent)
                    }
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Menu {
                Button {
                    store.toggleLike(track)
                } label: {
                    Label(liked ? "Убрать из «Мне нравится»" : "Мне нравится",
                          systemImage: liked ? "heart.slash" : "heart")
                }
                if track.source.canDownload {
                    if downloads.isDownloaded(track) || downloads.isDownloading(track) {
                        Button(role: .destructive) { downloads.delete([track]) } label: {
                            Label("Удалить из скачанного", systemImage: "trash")
                        }
                    } else {
                        Button { downloads.download([track]) } label: {
                            Label("Скачать", systemImage: "arrow.down.circle")
                        }
                    }
                }
                Button {
                    showArtworkPicker = true
                } label: {
                    Label("Изменить обложку", systemImage: "photo")
                }
                if track.localFileName != nil {
                    Button {
                        metadataDraft = UploadDraft(
                            fileName: track.localFileName ?? "",
                            title: track.title,
                            artist: track.artist,
                            genre: track.genre,
                            duration: track.duration,
                            artworkName: track.localArtworkName
                        )
                    } label: {
                        Label("Изменить метаданные", systemImage: "pencil")
                    }
                }
                Button { showPlaylists = true } label: {
                    Label("Добавить в плейлист", systemImage: "text.badge.plus")
                }
                Button { player.playNext(track) } label: {
                    Label("Играть следующим", systemImage: "text.insert")
                }
                Button { player.enqueue(track) } label: {
                    Label("В конец очереди", systemImage: "text.append")
                }
                Button { showLyrics = true } label: {
                    Label("Текст песни", systemImage: "text.quote")
                }
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(t.textSecondary)
                    .frame(width: 36, height: 40)
                    .contentShape(Rectangle())
            }
        }
        .photosPicker(isPresented: $showArtworkPicker, selection: $artworkPicker, matching: .images)
        .onChange(of: artworkPicker) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    _ = store.saveArtwork(for: track.id, data: data)
                }
                artworkPicker = nil
            }
        }
        .sheet(isPresented: $showPlaylists) { AddToPlaylistSheet(track: track) }
        .sheet(isPresented: $showLyrics) { LyricsSheet(track: track) }
        .sheet(item: $metadataDraft) { draft in
            UploadEditSheet(
                draft: draft,
                onSave: { edited in
                    store.updateUploadedMetadata(
                        trackID: track.id,
                        title: edited.title,
                        artist: edited.artist,
                        genre: edited.genre
                    )
                },
                onCancel: {}
            )
        }
    }
}

struct AddToPlaylistSheet: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @Environment(\.dismiss) var dismiss

    let track: Track
    @State var creating = false
    @State var newName = ""

    var body: some View {
        let t = themes.current
        NavigationStack {
            List {
                Button { creating = true } label: {
                    Label("Новый плейлист", systemImage: "plus.circle.fill")
                }
                .listRowBackground(t.surface)

                ForEach(store.playlists) { p in
                    Button {
                        store.add(track, to: p.id)
                        dismiss()
                    } label: {
                        HStack {
                            Text(p.name).foregroundStyle(t.textPrimary)
                            Spacer()
                            Text("\(p.tracks.count)").foregroundStyle(t.textSecondary)
                        }
                    }
                    .listRowBackground(t.surface)
                }
            }
            .scrollContentBackground(.hidden)
            .background(t.background)
            .navigationTitle("В плейлист")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
            .alert("Новый плейлист", isPresented: $creating) {
                TextField("Название", text: $newName)
                Button("Создать") {
                    let id = store.createPlaylist(newName)
                    store.add(track, to: id)
                    newName = ""
                    dismiss()
                }
                Button("Отмена", role: .cancel) { newName = "" }
            }
        }
    }
}

struct LyricsSheet: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @Environment(\.dismiss) var dismiss

    let track: Track
    @State private var isLoading = false
    @State private var lookupError: String?

    var body: some View {
        let t = themes.current
        let text = Binding<String>(
            get: { store.lyrics[track.id] ?? "" },
            set: { store.lyrics[track.id] = $0 }
        )
        NavigationStack {
            VStack(alignment: .leading, spacing: 8) {
                Text("\(track.title), \(track.artist)")
                    .font(.system(size: 14))
                    .foregroundStyle(t.textSecondary)
                HStack {
                    Button {
                        isLoading = true
                        lookupError = nil
                        Task {
                            do { text.wrappedValue = try await LyricsService.fetch(track: track) }
                            catch { lookupError = error.localizedDescription }
                            isLoading = false
                        }
                    } label: {
                        if isLoading { ProgressView() }
                        else { Label("Найти текст онлайн", systemImage: "magnifyingglass") }
                    }
                    .disabled(isLoading)
                    Spacer()
                }
                if let lookupError { Text(lookupError).font(.system(size: 12)).foregroundStyle(.orange) }
                TextEditor(text: text)
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .background(t.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    .foregroundStyle(t.textPrimary)
                Text("Текст можно найти через LRCLIB или добавить вручную. Он сохранится на телефоне. Синхронизированные строки сохраняются с временными метками, но пока отображаются как обычный текст.")
                    .font(.system(size: 12))
                    .foregroundStyle(t.textSecondary)
            }
            .padding(16)
            .background(t.background)
            .navigationTitle("Текст песни")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
