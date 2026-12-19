import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    let onTap: () -> Void
    let namespace: Namespace.ID
    var onHorizontalSwipeStateChange: (Bool) -> Void = { _ in }
    @State private var horizontalSwipeActive = false

    var body: some View {
        let t = themes.current
        let accent = themes.dynamicAccent ?? t.accent
        if let track = player.current {
            let liked = store.isLiked(track)
            HStack(spacing: 12) {
                Button { player.toggle() } label: {
                    ZStack {
                        Circle().fill(accent).frame(width: 46, height: 46)
                        if player.isLoading {
                            ProgressView().tint(t.onAccent)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .foregroundStyle(t.onAccent)
                        }
                    }
                }
                .buttonStyle(.plain)

                Button(action: onTap) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(t.textPrimary)
                            .lineLimit(1)
                        Text(track.artist)
                            .font(.system(size: 13))
                            .foregroundStyle(t.textSecondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button { store.toggleLike(track) } label: {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 22))
                        .foregroundStyle(liked ? t.accent : t.textSecondary)
                        .frame(width: 36, height: 36)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(t.surface, in: Capsule())
            .overlay(Capsule().stroke(t.surfaceHigh, lineWidth: 1))
            .overlay(alignment: .bottomLeading) {
                GeometryReader { geometry in
                    Capsule().fill(accent.opacity(0.95))
                        .frame(width: geometry.size.width * min(max(player.currentTime / max(player.duration, 1), 0), 1), height: 2)
                        .frame(maxHeight: .infinity, alignment: .bottomLeading)
                }
                .padding(.horizontal, 14)
                .padding(.bottom, 1)
                .allowsHitTesting(false)
            }
            .matchedGeometryEffect(id: "tembr-mini-player", in: namespace)
            .contentShape(Capsule())
            .highPriorityGesture(DragGesture(minimumDistance: 24)
                .onChanged { value in
                    if !horizontalSwipeActive,
                       abs(value.translation.width) > 12,
                       abs(value.translation.width) > abs(value.translation.height) * 1.2 {
                        horizontalSwipeActive = true
                        onHorizontalSwipeStateChange(true)
                    }
                }
                .onEnded { value in
                    let isHorizontal = abs(value.translation.width) > 42 &&
                        abs(value.translation.width) > abs(value.translation.height) * 1.35
                    if isHorizontal {
                        if value.translation.width < 0 { player.next() } else { player.previous() }
                    }
                    if horizontalSwipeActive {
                        horizontalSwipeActive = false
                        DispatchQueue.main.async {
                            onHorizontalSwipeStateChange(false)
                        }
                    }
                })
        }
    }
}

struct PlayerView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @Environment(\.dismiss) var dismiss

    @State var dragging = false
    @State var dragValue: Double = 0
    @State var showQueue = false
    @State var showLyrics = false
    @State var showPlaylists = false

    var body: some View {
        let t = themes.current
        let accent = themes.dynamicAccent ?? t.accent
        let accent2 = themes.dynamicAccent2 ?? t.accent2
        ZStack {
            t.background.ignoresSafeArea()
            RadialGradient(colors: [accent.opacity(0.24), accent2.opacity(0.10), .clear],
                           center: .top, startRadius: 24, endRadius: 560)
                .ignoresSafeArea()
            RadialGradient(colors: [accent2.opacity(0.12), .clear],
                           center: .bottom, startRadius: 12, endRadius: 360)
                .ignoresSafeArea()
            ResonanceWave(colors: [accent2, accent],
                          level: player.isPlaying ? 0.85 : 0.25,
                          isActive: true,
                          live: player.isPlaying)
                .frame(height: 280)
                .opacity(0.35)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea()

            if let track = player.current {
                content(track, t, accent: accent)
            } else {
                Text("Ничего не играет").foregroundStyle(t.textSecondary)
            }
        }
        .onAppear { themes.updateFromArtwork(player.current?.artworkLocation) }
        .onChange(of: player.current?.id) { _, _ in
            themes.updateFromArtwork(player.current?.artworkLocation)
        }
        .sheet(isPresented: $showQueue) { QueueSheet() }
        .sheet(isPresented: $showLyrics) {
            if let tr = player.current { LyricsSheet(track: tr) }
        }
        .sheet(isPresented: $showPlaylists) {
            if let tr = player.current { AddToPlaylistSheet(track: tr) }
        }
    }

    @ViewBuilder
    private func content(_ track: Track, _ t: AppTheme, accent: Color) -> some View {
        let liked = store.isLiked(track)
        let maxTime = max(player.duration, 1)
        VStack(spacing: 18) {
            HStack {
                Button { dismiss() } label: {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(t.textPrimary)
                        .frame(width: 40, height: 40)
                }
                Spacer()
                Text("Сейчас играет")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(t.textPrimary)
                Spacer()
                Button { showQueue = true } label: {
                    Image(systemName: "list.bullet")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(t.textPrimary)
                        .frame(width: 40, height: 40)
                }
            }

            ArtworkView(url: track.artworkLocation, corner: 22)
                .aspectRatio(1, contentMode: .fit)
                .shadow(color: accent.opacity(0.25), radius: 24, y: 10)

            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title)
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(t.textPrimary)
                        .lineLimit(2)
                    Text(track.artist)
                        .font(.system(size: 17))
                        .foregroundStyle(t.textSecondary)
                        .lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Menu {
                    Button { showPlaylists = true } label: {
                        Label("Добавить в плейлист", systemImage: "text.badge.plus")
                    }
                    Button { showLyrics = true } label: {
                        Label("Текст песни", systemImage: "text.quote")
                    }
                    if let aid = track.artistID, track.source != .local {
                        let artist = Artist(source: track.source, sourceID: aid,
                                            name: track.artist, avatarURL: track.artworkURL)
                        Button { store.toggleFavorite(artist) } label: {
                            Label(store.isFavorite(artist) ? "Убрать автора из избранного" : "Автор в избранное",
                                  systemImage: store.isFavorite(artist) ? "star.slash" : "star")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(t.textSecondary)
                        .frame(width: 40, height: 40)
                }
            }

            VStack(spacing: 4) {
                Slider(
                    value: Binding<Double>(
                        get: { dragging ? dragValue : min(player.currentTime, maxTime) },
                        set: { dragValue = $0 }
                    ),
                    in: 0...maxTime,
                    onEditingChanged: { editing in
                        dragging = editing
                        if !editing { player.seek(to: dragValue) }
                    }
                )
                .tint(t.accent)
                HStack {
                    Text(timeString(dragging ? dragValue : player.currentTime))
                    Spacer()
                    Text(timeString(player.duration))
                }
                .font(.system(size: 12))
                .foregroundStyle(t.textSecondary)
            }

            if let e = player.errorText {
                Text(e).font(.system(size: 12)).foregroundStyle(Color.orange)
            }

            HStack {
                Button {
                    store.dislike(track)
                    player.next()
                } label: {
                    Image(systemName: "heart.slash")
                        .font(.system(size: 24))
                        .foregroundStyle(t.textSecondary)
                        .frame(width: 52, height: 52)
                }
                Spacer()
                Button { player.previous() } label: {
                    Image(systemName: "backward.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(t.textPrimary)
                        .frame(width: 52, height: 52)
                }
                Button { player.toggle() } label: {
                    ZStack {
                        Circle().fill(t.accent).frame(width: 76, height: 76)
                        if player.isLoading {
                            ProgressView().tint(t.onAccent)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 30))
                                .foregroundStyle(t.onAccent)
                        }
                    }
                }
                Button { player.next() } label: {
                    Image(systemName: "forward.fill")
                        .font(.system(size: 26))
                        .foregroundStyle(t.textPrimary)
                        .frame(width: 52, height: 52)
                }
                Spacer()
                Button { store.toggleLike(track) } label: {
                    Image(systemName: liked ? "heart.fill" : "heart")
                        .font(.system(size: 26))
                        .foregroundStyle(liked ? t.accent : t.textSecondary)
                        .frame(width: 52, height: 52)
                }
            }

            HStack(spacing: 12) {
                pill(icon: player.repeatMode == .one ? "repeat.1" : "repeat",
                     active: player.repeatMode != .off, t: t, accent: accent) { player.cycleRepeat() }
                pill(icon: "text.quote", active: false, t: t, accent: accent) { showLyrics = true }
                pill(icon: "shuffle", active: player.shuffle, t: t, accent: accent) { player.shuffle.toggle() }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 22)
        .padding(.top, 8)
        .padding(.bottom, 12)
    }

    private func pill(icon: String, active: Bool, t: AppTheme, accent: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(active ? t.onAccent : t.textSecondary)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(active ? t.accent : t.surface, in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func timeString(_ s: Double) -> String {
        guard s.isFinite, s >= 0 else { return "0:00" }
        let total = Int(s)
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}

struct QueueSheet: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var player: PlayerManager
    @Environment(\.dismiss) var dismiss

    var body: some View {
        let t = themes.current
        NavigationStack {
            List {
                ForEach(Array(player.queue.enumerated()), id: \.offset) { i, track in
                    Button { player.jump(to: i) } label: {
                        HStack(spacing: 12) {
                            ArtworkView(url: track.artworkLocation, corner: 8)
                                .frame(width: 44, height: 44)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title)
                                    .font(.system(size: 15, weight: .semibold))
                                    .foregroundStyle(i == player.index ? t.accent : t.textPrimary)
                                    .lineLimit(1)
                                Text(track.artist)
                                    .font(.system(size: 12))
                                    .foregroundStyle(t.textSecondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                        }
                    }
                    .listRowBackground(t.surface)
                }
                .onDelete { player.removeFromQueue(at: $0) }
                .onMove { player.moveInQueue(from: $0, to: $1) }
            }
            .scrollContentBackground(.hidden)
            .background(t.background)
            .navigationTitle("Очередь")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { EditButton() }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") { dismiss() }
                }
            }
        }
    }
}
