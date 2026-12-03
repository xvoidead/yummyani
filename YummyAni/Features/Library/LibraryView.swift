import Foundation
import SwiftUI

private enum LibraryTab: String, CaseIterable, Identifiable {
    case favorites
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .favorites: return "Избранное"
        case .history: return "История"
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @State private var selectedTab: LibraryTab = .favorites
    @State private var showClearConfirmation = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    segmentedControl
                    tabContent
                    aboutSection
                }
                .padding(.top, 8)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Моё")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        if selectedTab == .history {
                            Button(role: .destructive) {
                                showClearConfirmation = true
                            } label: {
                                Label("Очистить историю", systemImage: "trash")
                            }
                            .disabled(library.history.isEmpty)
                        } else {
                            Button(role: .destructive) {
                                showClearConfirmation = true
                            } label: {
                                Label("Очистить избранное", systemImage: "trash")
                            }
                            .disabled(library.favorites.isEmpty)
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 17, weight: .medium))
                    }
                }
            }
            .confirmationDialog(
                "Очистить данные?",
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                if selectedTab == .history {
                    Button("Очистить историю", role: .destructive) {
                        library.clearHistory()
                    }
                } else {
                    Button("Очистить избранное", role: .destructive) {
                        library.clearFavorites()
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
    }

    private var segmentedControl: some View {
        HStack(spacing: 4) {
            ForEach(LibraryTab.allCases) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(tab.title)
                            .font(.system(size: 13, weight: .semibold))
                        Text("\(count(for: tab))")
                            .font(.system(size: 10, weight: .bold, design: .rounded))
                            .foregroundStyle(selectedTab == tab ? Theme.background.opacity(0.65) : Theme.textTertiary)
                    }
                    .foregroundStyle(selectedTab == tab ? Theme.background : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(selectedTab == tab ? Theme.accent : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Theme.surface)
        )
        .padding(.horizontal, 20)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .favorites:
            if library.favorites.isEmpty {
                EmptyStateView(
                    icon: "heart",
                    title: "Пока пусто",
                    message: "Открывайте аниме и добавляйте их в избранное — они появятся здесь."
                )
                .padding(.top, 12)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                    ForEach(library.favorites) { item in
                        NavigationLink {
                            AnimeDetailLoaderView(animeID: item.id, title: item.title)
                        } label: {
                            StoredAnimeCard(item: item)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                library.removeFavorite(id: item.id)
                            } label: {
                                Label("Убрать из избранного", systemImage: "heart.slash")
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }

        case .history:
            if library.history.isEmpty {
                EmptyStateView(
                    icon: "clock.arrow.circlepath",
                    title: "История пуста",
                    message: "Здесь появится то, что вы смотрели, чтобы можно было быстро продолжить."
                )
                .padding(.top, 12)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(library.history) { entry in
                        NavigationLink {
                            AnimeDetailLoaderView(animeID: entry.animeID, title: entry.title)
                        } label: {
                            HistoryRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                library.removeHistory(animeID: entry.animeID)
                            } label: {
                                Label("Удалить из истории", systemImage: "trash")
                            }
                        }
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: "О приложении", subtitle: "YummyAni для iPhone")

            VStack(spacing: 0) {
                Link(destination: AppConfiguration.siteBaseURL) {
                    HStack {
                        Label("Открыть yummyani.me", systemImage: "safari")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(14)
                }

                Divider()
                    .overlay(Theme.stroke)

                HStack {
                    Text("Версия")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(appVersion)
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                }
                .padding(14)

                Divider()
                    .overlay(Theme.stroke)

                Text("Неофициальный клиент для личного использования. Данные, постеры и видео принадлежат их правообладателям и проекту yummyani.me.")
                    .font(.system(size: 11, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineSpacing(3)
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .surfaceCard(cornerRadius: 16)
            .padding(.horizontal, 20)
        }
    }

    private var appVersion: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
        return "\(version) (\(build))"
    }

    private func count(for tab: LibraryTab) -> Int {
        switch tab {
        case .favorites: return library.favorites.count
        case .history: return library.history.count
        }
    }
}

private struct StoredAnimeCard: View {
    let item: StoredAnime

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Color.clear
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .overlay {
                    RemoteImage(url: item.posterRemoteURL)
                }
                .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                }

            Text(item.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit2Fixed()

            Text(subtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }
    }

    private var subtitle: String {
        var parts: [String] = []
        if let year = item.year, year > 0 {
            parts.append(String(year))
        }
        if let type = item.typeName, !type.isEmpty {
            parts.append(type)
        }
        return parts.isEmpty ? "Аниме" : parts.joined(separator: " · ")
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 12) {
            RemoteImage(url: entry.posterRemoteURL)
                .frame(width: 54, height: 76)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                Text("Серия \(entry.episodeNumber)")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)

                Text(Formatters.relativeDayTitle(for: entry.updatedAt) + ", " + Formatters.time(entry.updatedAt))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Image(systemName: "play.circle")
                .font(.system(size: 24, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(10)
        .surfaceCard(cornerRadius: 16)
    }
}
