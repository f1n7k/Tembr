import SwiftUI

struct SearchView: View {
    @EnvironmentObject var themes: ThemeManager
    @State private var query = ""

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    ScreenTitle(text: "Поиск")

                    HStack(spacing: 10) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(t.textSecondary)
                        TextField("Треки, авторы, жанры", text: $query)
                            .foregroundStyle(t.textPrimary)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                    }
                    .padding(14)
                    .background(t.surface, in: Capsule())

                    VStack(spacing: 8) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 36))
                        Text("Здесь будут результаты из всех источников")
                            .font(.system(size: 15))
                            .multilineTextAlignment(.center)
                    }
                    .foregroundStyle(t.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 60)
                }
                .padding(16)
            }
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
