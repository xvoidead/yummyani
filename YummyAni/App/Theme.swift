import SwiftUI
import UIKit

/// Палитра и типографика, повторяющие оформление yummyani.me:
/// тёмно-серые панели, белый текст, зелёные действия и красные акценты.
enum Theme {
    static let background = Color(hex: 0x222222)
    static let backgroundElevated = Color(hex: 0x292929)
    static let surface = Color(hex: 0x2C2C2C)
    static let surfaceRaised = Color(hex: 0x333333)

    static let textPrimary = Color(hex: 0xEEEEEE)
    static let textSecondary = Color(hex: 0xBBBBBB)
    static let textTertiary = Color(hex: 0x8E8E8E)

    /// Основное действие: зелёная кнопка «Войти», «Смотреть», «Применить».
    static let accent = Color(hex: 0x3CCE7B)
    /// Фирменный красный сайта: линии, активные пункты, ссылки, даты.
    static let accentSecondary = Color(hex: 0xFF6666)
    static let brand = Color(hex: 0xFF6666)

    static let onAccent = Color(hex: 0x10251A)
    static let gold = Color(hex: 0xF2B800)
    static let goldSecondary = Color(hex: 0xFF8F00)
    static let danger = Color(hex: 0xFF6666)
    static let success = Color(hex: 0x3CCE7B)

    static let stroke = Color(hex: 0x444444)
    static let strokeStrong = Color(hex: 0x555555)

    static let cornerRadius: CGFloat = 6
    static let posterRadius: CGFloat = 4
    static let contentPadding: CGFloat = 12

    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0x43D786), Color(hex: 0x2FB968)],
        startPoint: .top,
        endPoint: .bottom
    )

    static let ratingGradient = LinearGradient(
        colors: [gold, goldSecondary],
        startPoint: .leading,
        endPoint: .trailing
    )

    static let backgroundGradient = LinearGradient(
        colors: [backgroundElevated, background],
        startPoint: .top,
        endPoint: .bottom
    )

    static let heroFade = LinearGradient(
        stops: [
            .init(color: .clear, location: 0.0),
            .init(color: background.opacity(0.12), location: 0.40),
            .init(color: background.opacity(0.80), location: 0.76),
            .init(color: background, location: 1.0)
        ],
        startPoint: .top,
        endPoint: .bottom
    )
}

extension Color {
    init(hex: UInt32, alpha: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, opacity: alpha)
    }
}

extension Font {
    /// Open Sans из ресурсов приложения. Размеры масштабируются вместе с Dynamic Type.
    static func app(
        _ size: CGFloat,
        weight: Font.Weight = .regular,
        relativeTo style: Font.TextStyle = .body
    ) -> Font {
        let name = fontName(for: weight)
        guard UIFont(name: name, size: size) != nil else {
            return .system(size: size, weight: weight)
        }
        return .custom(name, size: size, relativeTo: style)
    }

    /// Фиксированный размер — для иконок и декоративных подписей.
    static func appFixed(_ size: CGFloat, weight: Font.Weight = .regular) -> Font {
        let name = fontName(for: weight)
        guard UIFont(name: name, size: size) != nil else {
            return .system(size: size, weight: weight)
        }
        return .custom(name, fixedSize: size)
    }

    static func fontName(for weight: Font.Weight) -> String {
        switch weight {
        case .semibold:
            return "OpenSans-SemiBold"
        case .bold:
            return "OpenSans-Bold"
        case .heavy, .black:
            return "OpenSans-ExtraBold"
        default:
            return "OpenSans-Regular"
        }
    }
}

extension UIFont {
    /// Open Sans для UIKit-настроек (навигация, таббар), с системным фолбэком.
    static func app(_ size: CGFloat, weight: UIFont.Weight = .regular) -> UIFont {
        let name: String
        switch weight {
        case .semibold:
            name = "OpenSans-SemiBold"
        case .bold:
            name = "OpenSans-Bold"
        case .heavy, .black:
            name = "OpenSans-ExtraBold"
        default:
            name = "OpenSans-Regular"
        }
        return UIFont(name: name, size: size) ?? .systemFont(ofSize: size, weight: weight)
    }
}

extension View {
    func appBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }

    func surfaceCard(cornerRadius: CGFloat = Theme.cornerRadius) -> some View {
        background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }

    func lineLimit2Fixed() -> some View {
        lineLimit(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }
}
