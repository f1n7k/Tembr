import SwiftUI

@main
struct TembrApp: App {
    @StateObject private var themes = ThemeManager()
    @StateObject private var store = LibraryStore()
    @StateObject private var player = PlayerManager()
    @StateObject private var resonance = ResonanceModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(themes)
                .environmentObject(store)
                .environmentObject(player)
                .environmentObject(resonance)
                .preferredColorScheme(themes.current.isDark ? .dark : .light)
                .tint(themes.current.accent)
        }
    }
}
