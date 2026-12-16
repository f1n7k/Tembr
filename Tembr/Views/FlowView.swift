import SwiftUI

/// Вкладка «Резонанс»: заголовок, волна и подборка.
struct FlowView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var resonance: ResonanceModel
    let isActive: Bool

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Резонанс")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(t.textPrimary)
                    Text("Подборка под твой вкус")
                        .font(.system(size: 15))
                        .foregroundStyle(t.textSecondary)

                    ResonanceWave(colors: [t.accent2, t.accent],
                                  level: player.isPlaying ? 0.9 : 0.55,
                                  isActive: isActive)
                        .frame(height: 170)
                        .padding(.vertical, 8)

                    if resonance.tracks.isEmpty {
                        Text(resonance.loading
                             ? "Собираю подборку…"
                             : "Лайкни несколько треков или добавь авторов в избранное. Резонанс соберёт подборку по последним 500 лайкам и любимым авторам.")
                            .font(.system(size: 15))
                            .foregroundStyle(t.textSecondary)
                    } else {
                        HStack(spacing: 10) {
                            Button {
                                player.play(resonance.tracks, startAt: 0)
                            } label: {
                                Label("Включить", systemImage: "play.fill")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(t.onAccent)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 12)
                                    .background(t.accent, in: Capsule())
                            }
                            Button {
                                resonance.refresh(store: store)
                            } label: {
                                Label("Обновить", systemImage: "arrow.clockwise")
                                    .font(.system(size: 16, weight: .semibold))
                                    .foregroundStyle(t.textPrimary)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 12)
                                    .background(t.surfaceHigh, in: Capsule())
                            }
                        }
                        .padding(.bottom, 10)

                        LazyVStack(spacing: 10) {
                            ForEach(resonance.tracks) { track in
                                TrackRow(track: track, queue: resonance.tracks, showSource: true)
                            }
                        }
                    }
                }
                .padding(16)
            }
            .scrollDismissesKeyboard(.immediately)
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Artist.self) { ArtistView(artist: $0) }
        }
        .task {
            if resonance.tracks.isEmpty { resonance.refresh(store: store) }
        }
        .onChange(of: store.liked.count) { _, _ in resonance.refresh(store: store) }
        .onChange(of: store.favoriteArtists.count) { _, _ in resonance.refresh(store: store) }
    }
}
