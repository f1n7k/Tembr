import SwiftUI

enum AppTab: Int, CaseIterable, Identifiable {
    case flow, search, library, profile, settings

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .flow: return "Поток"
        case .search: return "Поиск"
        case .library: return "Моя музыка"
        case .profile: return "Профиль"
        case .settings: return "Настройки"
        }
    }

    var icon: String {
        switch self {
        case .flow: return "waveform"
        case .search: return "magnifyingglass"
        case .library: return "books.vertical.fill"
        case .profile: return "person.crop.circle.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

struct RootView: View {
    @EnvironmentObject var themes: ThemeManager
    @State private var tab: AppTab = .flow

    var body: some View {
        let t = themes.current
        ZStack {
            ForEach(AppTab.allCases) { item in
                screen(for: item)
                    .opacity(tab == item ? 1 : 0)
                    .allowsHitTesting(tab == item)
            }
        }
        .background(t.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom, spacing: 0) {
            TabBarView(selection: $tab)
        }
    }

    @ViewBuilder
    private func screen(for item: AppTab) -> some View {
        switch item {
        case .flow: FlowView(isActive: tab == .flow)
        case .search: SearchView()
        case .library: LibraryView()
        case .profile: ProfileView()
        case .settings: SettingsView()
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
                .foregroundStyle(selected ? t.accent : t.textSecondary)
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

/// Общий заголовок экрана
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
