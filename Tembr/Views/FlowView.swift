import SwiftUI

/// Вкладка «Резонанс»: заголовок, волна посередине экрана и подборка.
struct FlowView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var resonance: ResonanceModel
    let isActive: Bool
    @State var showInfo = false

    var body: some View {
        let t = themes.current
        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 10) {
                        hero(t)
                            .frame(height: max(geo.size.height * (resonance.tracks.isEmpty ? 1.0 : 0.86), 420))

                        LazyVStack(spacing: 10) {
                            ForEach(resonance.tracks) { track in
                                TrackRow(track: track, queue: resonance.tracks, showSource: true)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.bottom, resonance.tracks.isEmpty ? 0 : 16)
                    .frame(maxWidth: .infinity)
                }
            }
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: Artist.self) { ArtistView(artist: $0) }
        }
        .sheet(isPresented: $showInfo) { ResonanceInfoSheet() }
        .task {
            if resonance.tracks.isEmpty { resonance.refresh(store: store) }
        }
        .onChange(of: store.liked.count) { _, _ in resonance.refresh(store: store) }
        .onChange(of: store.favoriteArtists.count) { _, _ in resonance.refresh(store: store) }
    }

    private func hero(_ t: AppTheme) -> some View {
        ZStack {
            ResonanceWave(colors: [t.accent2, t.accent],
                          level: player.isPlaying ? 0.9 : 0.55,
                          isActive: isActive,
                          live: player.isPlaying)
                .frame(height: 190)

            VStack(spacing: 6) {
                Button { showInfo = true } label: {
                    Text("Резонанс")
                        .font(.system(size: 30, weight: .bold))
                        .foregroundStyle(t.textPrimary)
                }
                .buttonStyle(.plain)
                Text("Подборка под твой вкус")
                    .font(.system(size: 15))
                    .foregroundStyle(t.textSecondary)

                Spacer()

                if !resonance.tracks.isEmpty {
                    buttons(t)
                } else if resonance.loading {
                    Text("Собираю подборку…")
                        .font(.system(size: 15))
                        .foregroundStyle(t.textSecondary)
                }
            }
            .padding(.vertical, 16)
        }
        .frame(maxWidth: .infinity)
    }

    private func buttons(_ t: AppTheme) -> some View {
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
    }
}

struct ResonanceInfoSheet: View {
    @EnvironmentObject var themes: ThemeManager

    var body: some View {
        let t = themes.current
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Как работает Резонанс")
                    .font(.system(size: 22, weight: .bold))
                    .foregroundStyle(t.textPrimary)
                Group {
                    Text("Резонанс собирает подборку под твой вкус. Чтобы он заработал, лайкни несколько треков или добавь авторов в избранное (звёздочка на странице автора).")
                    Text("Он смотрит на последние 500 лайков и на любимых авторов. Избранные авторы весят больше, чем отдельные лайки.")
                    Text("В подборку попадают треки самых близких тебе авторов и популярное на Audius в твоём главном жанре, до 40 треков.")
                    Text("Уже лайкнутое и отмеченное «не нравится» не предлагается. Подборка обновляется, когда меняются лайки или избранное, и по кнопке «Обновить».")
                }
                .font(.system(size: 15))
                .foregroundStyle(t.textSecondary)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(t.background)
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
