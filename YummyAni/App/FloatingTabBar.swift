import SwiftUI

struct FloatingTabBar: View {
    @EnvironmentObject private var navigation: AppNavigation
    @Namespace private var activeNamespace

    private struct TabItem: Identifiable {
        let id: Int
        let title: String
        let icon: String
    }

    private let items: [TabItem] = [
        TabItem(id: 0, title: "Главная", icon: "house.fill"),
        TabItem(id: 1, title: "Каталог", icon: "square.grid.2x2.fill"),
        TabItem(id: 2, title: "Расписание", icon: "calendar"),
        TabItem(id: 3, title: "Моё", icon: "person.crop.circle.fill")
    ]

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items) { item in
                let isSelected = navigation.selectedTab == item.id

                Button {
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.spring(response: 0.32, dampingFraction: 0.8)) {
                        navigation.selectTab(item.id)
                    }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: item.icon)
                            .font(.system(size: 17, weight: isSelected ? .bold : .medium))
                            .symbolEffect(.bounce, value: isSelected)

                        Text(item.title)
                            .font(.app(9.5, weight: isSelected ? .bold : .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(isSelected ? Theme.brand : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background {
                        if isSelected {
                            Capsule()
                                .fill(Theme.brand.opacity(0.16))
                                .overlay(
                                    Capsule()
                                        .stroke(Theme.brand.opacity(0.32), lineWidth: 1)
                                )
                                .matchedGeometryEffect(id: "activeTabPill", in: activeNamespace)
                        }
                    }
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.title)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(5)
        .background(
            Capsule()
                .fill(.ultraThinMaterial)
                .overlay(
                    Capsule()
                        .fill(Color.black.opacity(0.42))
                )
        )
        .overlay(
            Capsule()
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.22), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        )
        .shadow(color: Color.black.opacity(0.65), radius: 22, y: 10)
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }
}
