import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case flow, search, library, profile

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .flow: return "Резонанс"
        case .search: return "Поиск"
        case .library: return "Моя музыка"
        case .profile: return "Профиль"
        }
    }

    var icon: String {
        switch self {
        case .flow: return "waveform"
        case .search: return "magnifyingglass"
        case .library: return "books.vertical.fill"
        case .profile: return "person.crop.circle.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var themes: ThemeManager
    @EnvironmentObject var player: PlayerManager
    @EnvironmentObject var store: LibraryStore
    @EnvironmentObject var downloads: DownloadManager
    @State var tab: AppTab = .flow
    @State var showPlayer = false
    @State private var miniPlayerSwipeActive = false
    @Namespace private var miniPlayerNamespace
    @AppStorage("navigation.swipeEnabled") private var swipeNavigation = true

    var body: some View {
        let t = themes.current
        ZStack {
            ForEach(AppTab.allCases) { item in
                screen(for: item)
                    .opacity(tab == item ? 1 : 0)
                    .allowsHitTesting(tab == item)
            }
        }
        .simultaneousGesture(DragGesture(minimumDistance: 35)
            .onEnded { value in
                guard swipeNavigation, !miniPlayerSwipeActive,
                      abs(value.translation.width) > 75,
                      abs(value.translation.width) > abs(value.translation.height) * 1.6 else { return }
                let next = value.translation.width < 0 ? tab.rawValue + 1 : tab.rawValue - 1
                guard let destination = AppTab(rawValue: next) else { return }
                withAnimation(.interactiveSpring(response: 0.34, dampingFraction: 0.88)) { tab = destination }
            })
        .background(t.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 0) {
                if player.current != nil && tab != .flow {
                    MiniPlayerView(onTap: { showPlayer = true }, namespace: miniPlayerNamespace,
                                   onHorizontalSwipeStateChange: { miniPlayerSwipeActive = $0 })
                        .padding(.horizontal, 10)
                        .padding(.bottom, 6)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                TabBarView(selection: $tab)
            }
        }
        .sheet(isPresented: $showPlayer) { PlayerView() }
        .onChange(of: tab) { _, _ in KeyboardDismisser.hide() }
        .onChange(of: store.liked.map { $0.id }) { old, new in
            let added = Set(new).subtracting(old)
            downloads.autoDownload(store.liked.filter { added.contains($0.id) })
        }
        .onAppear {
            downloads.autoDownload(store.liked)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) {
                KeyboardDismisser.shared.install()
            }
        }
    }

    @ViewBuilder
    private func screen(for item: AppTab) -> some View {
        switch item {
        case .flow: FlowView(isActive: tab == .flow, miniPlayerNamespace: miniPlayerNamespace,
                          onPlayerTap: { showPlayer = true },
                          onMiniPlayerSwipeStateChange: { miniPlayerSwipeActive = $0 })
        case .search: SearchView()
        case .library: LibraryView()
        case .profile: ProfileView()
        }
    }
}

struct TabBarView: View {
    @EnvironmentObject var themes: ThemeManager
    @Binding var selection: AppTab

    var body: some View {
        let t = themes.current
        HStack(spacing: 0) {
            ForEach(AppTab.allCases) { item in
                let selected = selection == item
                VStack(spacing: 3) {
                    Image(systemName: item.icon)
                        .font(.system(size: 20, weight: .semibold))
                    Text(item.title)
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .foregroundStyle(selected ? (themes.dynamicAccent ?? t.accent) : t.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
                .padding(.bottom, 4)
                .contentShape(Rectangle())
                .onTapGesture { selection = item }
            }
        }
        .background(t.surface.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(t.surfaceHigh).frame(height: 0.5)
        }
    }
}

struct ScreenTitle: View {
    @EnvironmentObject var themes: ThemeManager
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 30, weight: .bold))
            .foregroundStyle(themes.current.textPrimary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
