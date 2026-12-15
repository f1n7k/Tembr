import SwiftUI

@main
struct TembrApp: App {
    @StateObject private var themes = ThemeManager()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(themes)
                .preferredColorScheme(themes.current.isDark ? .dark : .light)
                .tint(themes.current.accent)
        }
    }
}
