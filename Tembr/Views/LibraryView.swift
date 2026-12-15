import SwiftUI

struct LibraryView: View {
    @EnvironmentObject var themes: ThemeManager
    @State private var showSoon = false

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScreenTitle(text: "Моя музыка")

                    // «Мне нравится» на пол экрана
                    ZStack(alignment: .bottomLeading) {
                        LinearGradient(colors: [t.accent, t.accent2],
                                       startPoint: .topLeading,
                                       endPoint: .bottomTrailing)
                        Image(systemName: "heart.fill")
                            .font(.system(size: 120))
                            .foregroundStyle(t.onAccent.opacity(0.18))
                            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                            .padding(24)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Мне нравится")
                                .font(.system(size: 28, weight: .bold))
                            Text("0 треков")
                                .font(.system(size: 15))
                                .opacity(0.8)
                        }
                        .foregroundStyle(t.onAccent)
                        .padding(22)
                    }
                    .containerRelativeFrame(.vertical) { height, _ in height * 0.40 }
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                    Text("Плейлисты")
                        .font(.system(size: 22, weight: .bold))
                        .foregroundStyle(t.textPrimary)

                    // Пока плейлистов нет: кнопка создания первого
                    VStack(spacing: 14) {
                        Image(systemName: "music.note.list")
                            .font(.system(size: 34))
                            .foregroundStyle(t.textSecondary)
                        Text("У тебя пока нет плейлистов")
                            .font(.system(size: 15))
                            .foregroundStyle(t.textSecondary)
                        Button {
                            showSoon = true
                        } label: {
                            Text("Создать первый плейлист")
                                .font(.system(size: 16, weight: .semibold))
                                .foregroundStyle(t.onAccent)
                                .padding(.horizontal, 22)
                                .padding(.vertical, 12)
                                .background(t.accent, in: Capsule())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 28)
                    .background(t.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                }
                .padding(16)
            }
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
            .alert("Скоро", isPresented: $showSoon) {
                Button("Ок", role: .cancel) {}
            } message: {
                Text("Плейлисты появятся на этапе 4.")
            }
        }
    }
}
