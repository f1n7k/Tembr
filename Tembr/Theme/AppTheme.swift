import SwiftUI
import UIKit

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

struct AppTheme: Identifiable, Equatable {
    let id: String
    let name: String
    let isDark: Bool
    let background: Color
    let surface: Color
    let surfaceHigh: Color
    let textPrimary: Color
    let textSecondary: Color
    /// Основной акцент: сердечко, активная вкладка, кнопки
    let accent: Color
    /// Второй цвет для градиентов и волны Резонанса
    let accent2: Color
    let onAccent: Color

    static func == (lhs: AppTheme, rhs: AppTheme) -> Bool { lhs.id == rhs.id }

    private init(_ id: String, _ name: String, dark: Bool,
                 bg: UInt32, surface: UInt32, high: UInt32,
                 text: UInt32, secondary: UInt32,
                 accent: UInt32, accent2: UInt32, onAccent: UInt32 = 0xFFFFFF) {
        self.id = id
        self.name = name
        self.isDark = dark
        self.background = Color(hex: bg)
        self.surface = Color(hex: surface)
        self.surfaceHigh = Color(hex: high)
        self.textPrimary = Color(hex: text)
        self.textSecondary = Color(hex: secondary)
        self.accent = Color(hex: accent)
        self.accent2 = Color(hex: accent2)
        self.onAccent = Color(hex: onAccent)
    }

    static let all: [AppTheme] = [
        AppTheme("dark", "Тёмная", dark: true,
                 bg: 0x0F0F10, surface: 0x1C1C1E, high: 0x2A2A2D,
                 text: 0xFFFFFF, secondary: 0x9A9AA0,
                 accent: 0xFF6A1F, accent2: 0xFFC23D),
        AppTheme("light", "Светлая", dark: false,
                 bg: 0xF4F4F7, surface: 0xFFFFFF, high: 0xE8E8ED,
                 text: 0x111114, secondary: 0x6B6B73,
                 accent: 0xFF5500, accent2: 0xFF9A3D),
        AppTheme("darkBlue", "Тёмно-синяя", dark: true,
                 bg: 0x0A1220, surface: 0x121D33, high: 0x1B2A47,
                 text: 0xEAF1FF, secondary: 0x8FA3C7,
                 accent: 0x3D8BFF, accent2: 0x22D3EE),
        AppTheme("darkGreen", "Тёмно-зелёная", dark: true,
                 bg: 0x08130E, surface: 0x102019, high: 0x182F25,
                 text: 0xE8F7EE, secondary: 0x86A898,
                 accent: 0x2EE07A, accent2: 0xB6F04A, onAccent: 0x08130E),
        AppTheme("lightBlue", "Голубая", dark: false,
                 bg: 0xEAF4FF, surface: 0xFFFFFF, high: 0xD6E9FB,
                 text: 0x0D2238, secondary: 0x56708C,
                 accent: 0x1E88E5, accent2: 0x26C6DA),
        AppTheme("mint", "Салатовая", dark: false,
                 bg: 0xF0F9E8, surface: 0xFFFFFF, high: 0xDDF0CE,
                 text: 0x1A2B14, secondary: 0x667A5C,
                 accent: 0x6BBF2A, accent2: 0xB5E04A),
        AppTheme("sakura", "Сакура", dark: false,
                 bg: 0xFFF1F5, surface: 0xFFFFFF, high: 0xFFDDE7,
                 text: 0x3A1824, secondary: 0x8F6573,
                 accent: 0xF06292, accent2: 0xFFB3C9)
    ]
}

@MainActor
final class ThemeManager: ObservableObject {
    private let storageKey = "themeID"
    @Published var dynamicAccent: Color?
    @Published var dynamicAccent2: Color?
    private var artworkTask: Task<Void, Never>?

    @Published var current: AppTheme {
        didSet {
            UserDefaults.standard.set(current.id, forKey: storageKey)
            clearArtworkColors()
        }
    }

    init() {
        let saved = UserDefaults.standard.string(forKey: "themeID")
        current = AppTheme.all.first(where: { $0.id == saved }) ?? AppTheme.all[0]
    }

    func updateFromArtwork(_ url: URL?) {
        artworkTask?.cancel()
        guard let url else { clearArtworkColors(); return }
        artworkTask = Task { [weak self] in
            guard let (data, _) = try? await URLSession.shared.data(from: url),
                  !Task.isCancelled, let image = UIImage(data: data),
                  let color = image.tembrAverageColor() else { return }
            let base = UIColor(color)
            var hue: CGFloat = 0, saturation: CGFloat = 0, brightness: CGFloat = 0, alpha: CGFloat = 0
            base.getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
            saturation = min(max(saturation, 0.38), 0.78)
            brightness = min(max(brightness, 0.48), 0.78)
            let primary = Color(hue: Double(hue), saturation: Double(saturation), brightness: Double(brightness))
            let secondary = Color(hue: Double((hue + 0.12).truncatingRemainder(dividingBy: 1)), saturation: Double(min(saturation * 0.82, 0.7)), brightness: Double(min(brightness + 0.12, 0.86)))
            await MainActor.run {
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.8)) {
                    self?.dynamicAccent = primary
                    self?.dynamicAccent2 = secondary
                }
            }
        }
    }

    func clearArtworkColors() {
        artworkTask?.cancel()
        withAnimation(.easeInOut(duration: 0.5)) {
            dynamicAccent = nil
            dynamicAccent2 = nil
        }
    }
}

private extension UIImage {
    func tembrAverageColor() -> UIColor? {
        guard let cgImage else { return nil }
        let width = 1, height = 1
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var pixel = [UInt8](repeating: 0, count: 4)
        let rendered = pixel.withUnsafeMutableBytes { bytes -> Bool in
            guard let context = CGContext(data: bytes.baseAddress, width: width, height: height,
                                          bitsPerComponent: 8, bytesPerRow: 4, space: colorSpace,
                                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.interpolationQuality = .high
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return true
        }
        guard rendered else { return nil }
        return UIColor(red: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255,
                       blue: CGFloat(pixel[2]) / 255, alpha: 1)
    }
}
