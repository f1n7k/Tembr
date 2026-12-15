import SwiftUI

/// Вкладка «Поток»: здесь будет подборка Резонанса.
struct FlowView: View {
    @EnvironmentObject var themes: ThemeManager
    let isActive: Bool

    var body: some View {
        let t = themes.current
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScreenTitle(text: "Поток")

                    ZStack(alignment: .bottomLeading) {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(t.surface)
                        ResonanceWave(colors: [t.accent2, t.accent],
                                      level: 0.55,
                                      isActive: isActive)
                            .padding(.horizontal, 4)
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Резонанс")
                                .font(.system(size: 24, weight: .bold))
                                .foregroundStyle(t.textPrimary)
                            Text("Подборка под твой вкус")
                                .font(.system(size: 14))
                                .foregroundStyle(t.textSecondary)
                        }
                        .padding(20)
                    }
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))

                    Text("Лайкни несколько треков, и здесь появится подборка на основе последних 500 лайков и любимых авторов.")
                        .font(.system(size: 15))
                        .foregroundStyle(t.textSecondary)
                }
                .padding(16)
            }
            .background(t.background)
            .toolbar(.hidden, for: .navigationBar)
        }
    }
}
