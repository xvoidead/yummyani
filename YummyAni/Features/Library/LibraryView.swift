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
    @EnvironmentObject private var account: AccountStore
    @State private var selectedTab: LibraryTab = .favorites
    @State private var showClearConfirmation = false

    let onAccountTap: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    accountHeader
                        .padding(.horizontal, Theme.contentPadding)

                    segmentedControl
                        .padding(.horizontal, Theme.contentPadding)

                    if let message = account.syncError {
                        InlineErrorView(message: message) {
                            Task { await refresh() }
                        }
                        .padding(.horizontal, Theme.contentPadding)
                    }

                    tabContent

                    aboutSection
                }
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("МОЁ")
            .navigationBarTitleDisplayMode(.inline)
            .refreshable {
                await refresh()
            }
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
                        Image(systemName: "ellipsis")
                            .font(.system(size: 16, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 30, height: 30)
                            .background(Theme.surfaceRaised)
                            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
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
                        clearFavorites()
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
    }

    // MARK: - Account header

    private var accountHeader: some View {
        HStack(spacing: 10) {
            if let profile = account.profile {
                Group {
                    if let avatar = account.avatarDisplayURL {
                        RemoteImage(url: avatar)
                    } else {
                        ZStack {
                            Theme.surfaceRaised
                            Text(profile.initials)
                                .font(.app(15, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)
                        }
                    }
                }
                .frame(width: 46, height: 46)
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Theme.brand, lineWidth: 1.5)
                )
            } else {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 26, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(width: 46, height: 46)
                    .background(Theme.surfaceRaised)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(account.profile?.nickname.uppercased() ?? (account.isRestoring ? "ВОССТАНОВЛЕНИЕ…" : "ГОСТЬ"))
                    .font(.app(13, weight: .bold))
                    .tracking(0.3)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(1)

                if let profile = account.profile {
                    Text(profile.roleText?.uppercased() ?? "АККАУНТ YUMMYANI.ME")
                        .font(.app(8, weight: .semibold))
                        .tracking(0.5)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                } else {
                    Text("Войдите, чтобы синхронизировать избранное с сайтом")
                        .font(.app(9, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(2)
                }
            }

            Spacer(minLength: 4)

            Button(action: onAccountTap) {
                HStack(spacing: 5) {
                    if account.isRestoring && account.profile == nil {
                        ProgressView()
                            .tint(Theme.accent)
                    }
                    Text(account.profile == nil ? "ВХОД" : "ПРОФИЛЬ")
                        .font(.app(9, weight: .bold))
                        .tracking(0.6)
                }
                .foregroundStyle(account.profile == nil ? Theme.onAccent : Theme.textPrimary)
                .padding(.horizontal, 11)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(account.profile == nil ? Theme.accent : Theme.surfaceRaised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .stroke(account.profile == nil ? Color.clear : Theme.brand.opacity(0.5), lineWidth: 1)
                )
                .shadow(color: account.profile == nil ? Theme.brand.opacity(0.28) : Color.clear, radius: 10, y: 3)
            }
            .buttonStyle(.plain)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Theme.backgroundElevated)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.brand)
                .frame(height: 2)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
    }

    // MARK: - Segmented control

    private var segmentedControl: some View {
        HStack(spacing: 0) {
            ForEach(LibraryTab.allCases) { tab in
                let isSelected = selectedTab == tab

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedTab = tab
                    }
                } label: {
                    VStack(spacing: 7) {
                        HStack(spacing: 5) {
                            Text(tab.title.uppercased())
                                .font(.app(11, weight: isSelected ? .bold : .semibold))
                                .tracking(0.5)
                            Text("\(count(for: tab))")
                                .font(.app(9, weight: .bold))
                                .foregroundStyle(isSelected ? Theme.brand : Theme.textTertiary)
                        }
                        .foregroundStyle(isSelected ? Theme.textPrimary : Theme.textSecondary)

                        Rectangle()
                            .fill(isSelected ? Theme.brand : Color.clear)
                            .frame(height: 2)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 9)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .background(Theme.surface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.stroke)
                .frame(height: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
    }

    // MARK: - Content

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
                .padding(.top, 10)
            } else {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                    ForEach(library.favorites) { item in
                        NavigationLink {
                            AnimeDetailLoaderView(animeID: item.id, title: item.title)
                        } label: {
                            StoredAnimeCard(item: item)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                removeFavorite(item)
                            } label: {
                                Label("Убрать из избранного", systemImage: "heart.slash")
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }

        case .history:
            if library.history.isEmpty {
                EmptyStateView(
                    icon: "clock.arrow.circlepath",
                    title: "История пуста",
                    message: "Здесь появится то, что вы смотрели, чтобы можно было быстро продолжить."
                )
                .padding(.top, 10)
            } else {
                LazyVStack(spacing: 8) {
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
                .padding(.horizontal, Theme.contentPadding)
            }
        }
    }

    // MARK: - About

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: "О приложении", subtitle: "YummyAni для iPhone")

            VStack(spacing: 0) {
                Link(destination: AppConfiguration.siteBaseURL) {
                    HStack {
                        Label("Открыть yummyani.me", systemImage: "safari")
                            .font(.app(12, weight: .semibold))
                            .foregroundStyle(Theme.textPrimary)
                        Spacer()
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .padding(12)
                }

                Rectangle()
                    .fill(Theme.stroke)
                    .frame(height: 1)

                HStack {
                    Text("Версия")
                        .font(.app(11, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                    Text(appVersion)
                        .font(.app(11, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                }
                .padding(12)

                Rectangle()
                    .fill(Theme.stroke)
                    .frame(height: 1)

                Text("Неофициальный клиент для личного использования. Данные, постеры и видео принадлежат их правообладателям и проекту yummyani.me.")
                    .font(.app(10, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineSpacing(3)
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .surfaceCard()
            .padding(.horizontal, Theme.contentPadding)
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

    private func refresh() async {
        guard account.hasSession else { return }
        await account.refreshProfile()
        await account.synchronizeFavorites(with: library)
    }

    private func removeFavorite(_ item: StoredAnime) {
        guard account.hasSession else {
            library.removeFavorite(id: item.id)
            return
        }

        Task {
            if await account.setFavorite(animeID: item.id, isFavorite: false) {
                library.removeFavorite(id: item.id)
                library.markFavoriteSynced(id: item.id)
            }
        }
    }

    private func clearFavorites() {
        guard account.hasSession else {
            library.clearFavorites()
            return
        }

        let ids = library.favorites.map(\.id)
        Task {
            if await account.removeFavorites(ids: ids) {
                library.clearFavorites()
                library.markFavoritesSynced()
            }
        }
    }
}

private struct StoredAnimeCard: View {
    let item: StoredAnime

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Color.clear
                .aspectRatio(2.0 / 3.0, contentMode: .fit)
                .overlay {
                    RemoteImage(url: item.posterRemoteURL)
                }
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.title.uppercased())
                    .font(.app(9, weight: .bold))
                    .tracking(0.1)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit2Fixed()

                Text(subtitle)
                    .font(.app(8, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceRaised)
        }
        .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
    }

    private var subtitle: String {
        var parts: [String] = []
        if let year = item.year, year > 0 {
            parts.append(String(year))
        }
        if let type = item.typeName, !type.isEmpty {
            parts.append(type)
        }
        return parts.isEmpty ? "Аниме" : parts.joined(separator: " · ").uppercased()
    }
}

private struct HistoryRow: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 10) {
            RemoteImage(url: entry.posterRemoteURL)
                .frame(width: 52, height: 74)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title.uppercased())
                    .font(.app(11, weight: .bold))
                    .tracking(0.1)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                Text(progressLabel)
                    .font(.app(8.5, weight: .bold))
                    .tracking(0.3)
                    .foregroundStyle(entry.isFinished ? Theme.textTertiary : Theme.brand)
                    .lineLimit(1)

                if entry.progressFraction > 0 {
                    PlaybackProgressBar(progress: entry.progressFraction)
                }

                Text((Formatters.relativeDayTitle(for: entry.updatedAt) + ", " + Formatters.time(entry.updatedAt)).uppercased())
                    .font(.app(8, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Image(systemName: "play.circle")
                .font(.system(size: 22, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }

    private var progressLabel: String {
        if let seconds = entry.resumeSeconds, let time = Formatters.playbackTime(seconds) {
            return "ПРОДОЛЖИТЬ С \(time)"
        }
        if entry.isFinished {
            return "СЕРИЯ \(entry.episodeNumber) · ПРОСМОТРЕНО"
        }
        return "СЕРИЯ \(entry.episodeNumber)"
    }
}
