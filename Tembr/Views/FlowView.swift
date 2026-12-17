import SwiftUI
import UIKit

/// Вкладка «Резонанс»: заголовок, волна посередине экрана и подборка.
struct FlowView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var resonance: ResonanceModel
    @Environment(\.scenePhase) private var scenePhase
    let isActive: Bool
    let miniPlayerNamespace: Namespace.ID
    let onPlayerTap: () -> Void
    let onMiniPlayerSwipeStateChange: (Bool) -> Void
    @State var showInfo = false
    @State private var pendingShakeRefresh = false
    @StateObject private var shakeDetector = ShakeDetector()

    var body: some View {
        let t = themes.current
        NavigationStack {
            GeometryReader { geo in
                ScrollView {
                    VStack(spacing: 10) {
                        hero(t)
                            .frame(minHeight: max(geo.size.height * 0.92, 520))

                        LazyVStack(spacing: 10) {
                            ForEach(resonance.tracks) { track in
                                TrackRow(track: track, queue: resonance.tracks, showSource: true)
                            }
                        }
                        if resonance.hasMore {
                            Button {
                                resonance.loadMore()
                            } label: {
                                if resonance.loadingMore {
                                    ProgressView().tint(t.accent)
                                } else {
                                    Label("Ещё рекомендации", systemImage: "plus.circle")
                                        .font(.system(size: 14, weight: .semibold))
                                        .foregroundStyle(t.textPrimary)
                                }
                            }
                            .disabled(resonance.loadingMore || resonance.loading)
                            .padding(.vertical, 14)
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
        .onAppear {
            if isActive && scenePhase == .active { startShakeDetection() }
            themes.updateFromArtwork(player.current?.artworkLocation)
        }
        .onChange(of: player.current?.id) { _, _ in
            themes.updateFromArtwork(player.current?.artworkLocation)
        }
        .onDisappear { shakeDetector.stop() }
        .onChange(of: isActive) { _, active in
            if active && scenePhase == .active { startShakeDetection() } else { shakeDetector.stop() }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active && isActive { startShakeDetection() } else { shakeDetector.stop() }
        }
        .onChange(of: store.liked.map(\.id)) { _, _ in resonance.refresh(store: store) }
        .onChange(of: store.favoriteArtists.map(\.id)) { _, _ in resonance.refresh(store: store) }
        .onChange(of: resonance.tracks.map(\.id)) { _, _ in
            finishShakeRefreshIfNeeded()
        }
        .onChange(of: resonance.loading) { _, loading in
            if !loading { finishShakeRefreshIfNeeded() }
        }
    }

    private func finishShakeRefreshIfNeeded() {
        guard pendingShakeRefresh, !resonance.loading else { return }
        pendingShakeRefresh = false
        if !resonance.tracks.isEmpty { player.playCrossfaded(resonance.tracks) }
    }

    private func startShakeDetection() {
        guard UserDefaults.standard.object(forKey: "resonance.shakeEnabled") as? Bool ?? true else { return }
        shakeDetector.start {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            pendingShakeRefresh = true
            resonance.refresh(store: store)
        }
    }

    private func hero(_ t: AppTheme) -> some View {
        let accent = themes.dynamicAccent ?? t.accent
        let accent2 = themes.dynamicAccent2 ?? t.accent2
        return ZStack {
            VStack {
                Spacer(minLength: 45)
                ResonanceWave(colors: [accent2, accent],
                              level: player.isPlaying ? 0.25 : 0.04,
                              isActive: isActive,
                              live: player.isPlaying)
                    .frame(height: 270)
                Spacer()
            }
            .allowsHitTesting(false)

            VStack(spacing: 16) {
                VStack(spacing: 3) {
                    Text("Тембр")
                        .font(.system(size: 17, weight: .semibold, design: .rounded))
                        .tracking(3)
                        .foregroundStyle(t.textSecondary)
                    Text("Резонанс")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(t.textPrimary)
                    Text("Музыка, которая совпадает с тобой")
                        .font(.system(size: 14))
                        .foregroundStyle(t.textSecondary)
                }
                .padding(.top, 14)

                Spacer(minLength: 4)

                Button {
                    if player.current != nil { player.toggle() }
                    else if !resonance.tracks.isEmpty { player.play(resonance.tracks) }
                } label: {
                    ZStack {
                        Circle().fill(LinearGradient(colors: [accent, accent2], startPoint: .topLeading, endPoint: .bottomTrailing))
                            .frame(width: 112, height: 112)
                            .shadow(color: accent.opacity(0.35), radius: 24, y: 8)
                        if player.isLoading {
                            ProgressView().tint(t.onAccent).scaleEffect(1.3)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 38, weight: .bold)).foregroundStyle(t.onAccent)
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(player.isPlaying ? "Пауза" : "Воспроизвести")

                if player.current != nil && isActive {
                    MiniPlayerView(onTap: onPlayerTap, namespace: miniPlayerNamespace,
                                   onHorizontalSwipeStateChange: onMiniPlayerSwipeStateChange)
                        .padding(.horizontal, 2)
                        .transition(.asymmetric(insertion: .scale.combined(with: .opacity), removal: .opacity))
                } else if resonance.loading {
                    ProgressView("Собираю подборку…").tint(accent).foregroundStyle(t.textSecondary)
                } else if !resonance.tracks.isEmpty {
                    Text("Подборка готова · \(resonance.tracks.count) треков")
                        .font(.system(size: 13)).foregroundStyle(t.textSecondary)
                } else {
                    Text("Добавь несколько лайков — и я подберу музыку")
                        .font(.system(size: 13)).foregroundStyle(t.textSecondary)
                        .multilineTextAlignment(.center)
                }

                VStack(alignment: .leading, spacing: 7) {
                    Label("Твой музыкальный профиль", systemImage: "sparkles")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(t.textPrimary)
                    Text(insightText)
                        .font(.system(size: 13)).foregroundStyle(t.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
                .background(t.surface.opacity(0.82), in: RoundedRectangle(cornerRadius: 18))

                if !resonance.tracks.isEmpty { buttons(t) }
                if let message = resonance.errorMessage {
                    Text(message).font(.system(size: 12)).foregroundStyle(t.textSecondary)
                        .multilineTextAlignment(.center)
                }
                Spacer(minLength: 12)
            }
            .padding(.horizontal, 8)
        }
        .frame(maxWidth: .infinity)
    }

    private var insightText: String {
        let liked = store.liked
        if liked.isEmpty && store.favoriteArtists.isEmpty {
            return "Резонанс пока изучает твой вкус. Лайкай понравившиеся треки или добавляй исполнителей в избранное."
        }
        let favoriteNames = Array(store.favoriteArtists.prefix(3).map(\.name))
        let genres = Dictionary(grouping: liked, by: \.genre).filter { $0.key != GenreMapper.other }
            .sorted { $0.value.count > $1.value.count }.prefix(2).map(\.key)
        var parts: [String] = []
        if !favoriteNames.isEmpty { parts.append("избранные исполнители: \(favoriteNames.joined(separator: ", "))") }
        if !genres.isEmpty { parts.append("частые жанры: \(genres.joined(separator: ", "))") }
        return "Подборка строится по твоим лайкам и любимым исполнителям (\(liked.count) лайков). Учитываются \(parts.joined(separator: "; "))."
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
                    .background(themes.dynamicAccent ?? t.accent, in: Capsule())
            }
            Button {
                resonance.refresh(store: store)
            } label: {
                Label(resonance.loading ? "Обновляю…" : "Обновить", systemImage: "arrow.clockwise")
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
                    Text("В подборку попадают треки любимых исполнителей, похожие по жанрам рекомендации и доступные новинки источников. Подборку можно обновлять и пополнять следующими порциями.")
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
