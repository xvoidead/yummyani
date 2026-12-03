import SwiftUI

enum Theme {
    static let background = Color(hex: 0x0B0D12)
    static let backgroundElevated = Color(hex: 0x11141B)
    static let surface = Color(hex: 0x181C25)
    static let surfaceRaised = Color(hex: 0x202633)
    static let textPrimary = Color(hex: 0xF4F1EC)
    static let textSecondary = Color(hex: 0x9AA3B5)
    static let textTertiary = Color(hex: 0x6E7787)
    static let accent = Color(hex: 0xFF6A3D)
    static let accentSecondary = Color(hex: 0xFFB057)
    static let gold = Color(hex: 0xFFC857)
    static let danger = Color(hex: 0xFF5C7A)
    static let success = Color(hex: 0x63D29A)
    static let stroke = Color.white.opacity(0.08)
    static let strokeStrong = Color.white.opacity(0.14)
    static let cornerRadius: CGFloat = 18
    static let posterRadius: CGFloat = 14

    static let accentGradient = LinearGradient(
        colors: [accent, accentSecondary],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let backgroundGradient = LinearGradient(
        colors: [background, backgroundElevated],
        startPoint: .top,
        endPoint: .bottom
    )

    static let heroFade = LinearGradient(
        stops: [
            .init(color: .clear, location: 0.0),
            .init(color: background.opacity(0.15), location: 0.42),
            .init(color: background.opacity(0.82), location: 0.78),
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
