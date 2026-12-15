import SwiftUI

struct ProfileView: View {
    @EnvironmentObject var themes: ThemeManager

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScreenTitle(text: "Профиль")

                    HStack(spacing: 14) {
                        Circle()
                            .fill(LinearGradient(colors: [t.accent, t.accent2],
                                                 startPoint: .topLeading,
                                                 endPoint: .bottomTrailing))
                            .frame(width: 64, height: 64)
                            .overlay(
                                Image(systemName: "person.fill")
                                    .font(.system(size: 28))
                                    .foregroundStyle(t.onAccent)
                            )
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Мой аккаунт")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(t.textPrimary)
                            Text("Всё хранится только на этом телефоне")
                                .font(.system(size: 13))
                                .foregroundStyle(t.textSecondary)
                        }
                    }

                    VStack(spacing: 0) {
                        ProfileRow(icon: "star.fill", title: "Избранные авторы", note: "этап 3")
                        ProfileRow(icon: "clock.arrow.circlepath", title: "История поиска", note: "этап 3")
                        ProfileRow(icon: "sparkles", title: "Чат с нейросетью", note: "этап 6")
                    }
                    .background(t.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                }
                .padding(16)
            }
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}

struct ProfileRow: View {
    @EnvironmentObject var themes: ThemeManager
    let icon: String
    let title: String
    let note: String

    var body: some View {
        let t = themes.current
        HStack(spacing: 14) {
            Image(systemName: icon)
                .frame(width: 26)
                .foregroundStyle(t.accent)
            Text(title)
                .foregroundStyle(t.textPrimary)
            Spacer()
            Text(note)
                .font(.system(size: 12))
                .foregroundStyle(t.textSecondary)
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(t.textSecondary)
        }
        .font(.system(size: 16))
        .padding(.horizontal, 16)
        .padding(.vertical, 16)
    }
}
