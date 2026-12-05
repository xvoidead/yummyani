import Foundation
import SwiftUI

private enum LibraryTab: String, CaseIterable, Identifiable {
    case lists
    case history

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lists: return "Списки"
        case .history: return "История"
        }
    }
}

private enum LibraryFilter: Identifiable, Hashable {
    case all
    case favorites
    case list(AnimeListKind)

    static var allCases: [LibraryFilter] {
        [.all, .favorites] + AnimeListKind.allCases.map { .list($0) }
    }

    var id: String {
        switch self {
        case .all: return "all"
        case .favorites: return "favorites"
        case .list(let kind): return "list-\(kind.rawValue)"
        }
    }

    var title: String {
        switch self {
        case .all: return "Все"
        case .favorites: return "Любимое"
        case .list(let kind): return kind.title
        }
    }
}

private enum LibrarySort: String, CaseIterable, Identifiable {
    case added
    case rating
    case year
    case title

    var id: String { rawValue }

    var title: String {
        switch self {
        case .added: return "По умолчанию"
        case .rating: return "По рейтингу"
        case .year: return "По году"
        case .title: return "По названию"
        }
    }
}

struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var navigation: AppNavigation
    @State private var selectedTab: LibraryTab = .lists
    @State private var selectedFilter: LibraryFilter = .all
    @State private var selectedSort: LibrarySort = .added
    @State private var searchText = ""
    @State private var showClearConfirmation = false
    @State private var isSyncingNow = false

    let onAccountTap: () -> Void

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 8), count: 3)

    var body: some View {
        NavigationStack(path: $navigation.libraryPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    profileHubCard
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
                .padding(.bottom, Theme.tabBarClearance)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Моё")
            .navigationBarTitleDisplayMode(.large)
            .toolbar(.hidden, for: .tabBar)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .anime(let anime):
                    AnimeDetailView(anime: anime)
                case .animeID(let id, let title):
                    AnimeDetailLoaderView(animeID: id, title: title)
                }
            }
            .refreshable {
                await refresh()
            }
            .task {
                if account.hasSession, account.profile != nil,
                   library.favoritesDirty || !library.pendingWatchUpdates.isEmpty {
                    await account.synchronizeLibrary(with: library)
                }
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
                                Label(clearListsButtonTitle, systemImage: "trash")
                            }
                            .disabled(itemsForSelectedFilter.isEmpty)
                        }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Theme.surfaceRaised))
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
                    Button(clearListsButtonTitle, role: .destructive) {
                        clearCurrentFilter()
                    }
                }
                Button("Отмена", role: .cancel) {}
            }
        }
    }

    // MARK: - Profile Hub

    private var totalWatchedEpisodesCount: Int {
        library.watchedEpisodes.values.reduce(0) { $0 + $1.count }
    }

    private var profileHubCard: some View {
        VStack(spacing: 14) {
            HStack(spacing: 12) {
                if let profile = account.profile {
                    Group {
                        if let avatar = account.avatarDisplayURL {
                            RemoteImage(url: avatar)
                        } else {
                            ZStack {
                                Theme.surfaceRaised
                                Text(profile.initials)
                                    .font(.app(18, weight: .bold))
                                    .foregroundStyle(Theme.textPrimary)
                            }
                        }
                    }
                    .frame(width: 56, height: 56)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.brand, lineWidth: 2))
                } else {
                    Image(systemName: "person.crop.circle.fill")
                        .font(.system(size: 32))
                        .foregroundStyle(Theme.textTertiary)
                        .frame(width: 56, height: 56)
                        .background(Circle().fill(Theme.surfaceRaised))
                }

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(account.profile?.nickname ?? (account.isRestoring ? "Восстановление…" : "Гость"))
                            .font(.app(17, weight: .bold))
                            .foregroundStyle(Theme.textPrimary)
                            .lineLimit(1)

                        if let role = account.profile?.roleText {
                            Text(role)
                                .font(.app(9.5, weight: .bold))
                                .foregroundStyle(Color.white)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 2)
                                .background(Capsule().fill(Theme.brand))
                        }
                    }

                    if let profile = account.profile {
                        Text(profile.registeredText.map { "На сайте с \($0)" } ?? "ID \(profile.id)")
                            .font(.app(11.5, weight: .regular))
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(1)
                    } else {
                        Text("Войдите, чтобы синхронизировать списки и серии")
                            .font(.app(11.5, weight: .regular))
                            .foregroundStyle(Theme.textTertiary)
                            .lineLimit(2)
                    }
                }

                Spacer(minLength: 4)

                HStack(spacing: 8) {
                    if account.profile != nil {
                        Button {
                            Task {
                                isSyncingNow = true
                                await refresh()
                                isSyncingNow = false
                            }
                        } label: {
                            Group {
                                if isSyncingNow {
                                    ProgressView()
                                        .tint(Theme.brand)
                                        .scaleEffect(0.8)
                                } else {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.system(size: 13, weight: .bold))
                                }
                            }
                            .foregroundStyle(library.pendingSyncCount > 0 ? Theme.brand : Theme.textPrimary)
                            .frame(width: 36, height: 36)
                            .background(Circle().fill(Theme.surfaceRaised))
                            .overlay(Circle().stroke(Theme.stroke, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Синхронизировать")
                    }

                    Button(action: onAccountTap) {
                        HStack(spacing: 5) {
                            if account.isRestoring && account.profile == nil {
                                ProgressView()
                                    .tint(Theme.onAccent)
                            }
                            Text(account.profile == nil ? "Войти" : "Профиль")
                                .font(.app(12, weight: .bold))
                        }
                        .foregroundStyle(account.profile == nil ? Theme.onAccent : Theme.textPrimary)
                        .padding(.horizontal, 14)
                        .frame(height: 36)
                        .background(
                            Capsule()
                                .fill(
                                    account.profile == nil
                                        ? Theme.accentGradient
                                        : LinearGradient(colors: [Theme.surfaceRaised, Theme.surfaceRaised], startPoint: .top, endPoint: .bottom)
                                )
                        )
                        .overlay(
                            Capsule()
                                .stroke(account.profile == nil ? Color.clear : Theme.strokeStrong, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }

            HStack(spacing: 0) {
                hubStat(value: "\(library.items.count)", title: "В списках")
                dividerLine
                hubStat(value: "\(totalWatchedEpisodesCount)", title: "Серий")
                dividerLine
                hubStat(value: "\(library.favorites.count)", title: "Любимое")
                dividerLine
                hubStat(value: "\(library.history.count)", title: "История")
            }
            .padding(.vertical, 10)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.black.opacity(0.32))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Theme.surface)
                LinearGradient(
                    colors: [Theme.brand.opacity(0.14), Color.clear],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Theme.strokeStrong, lineWidth: 1)
        )
    }

    private var dividerLine: some View {
        Rectangle()
            .fill(Theme.stroke)
            .frame(width: 1, height: 28)
    }

    private func hubStat(value: String, title: String) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.app(16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
            Text(title)
                .font(.app(10, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Segmented control

    private var segmentedControl: some View {
        HStack(spacing: 4) {
            ForEach(LibraryTab.allCases) { tab in
                let isSelected = selectedTab == tab

                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        selectedTab = tab
                    }
                } label: {
                    HStack(spacing: 6) {
                        Text(tab.title)
                            .font(.app(13, weight: isSelected ? .bold : .semibold))
                        Text("\(count(for: tab))")
                            .font(.app(11, weight: .bold))
                            .foregroundStyle(isSelected ? Color.white.opacity(0.9) : Theme.textTertiary)
                    }
                    .foregroundStyle(isSelected ? Color.white : Theme.textSecondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 36)
                    .background(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .fill(isSelected ? Theme.brand : Color.clear)
                    )
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }

    // MARK: - Content

    @ViewBuilder
    private var tabContent: some View {
        switch selectedTab {
        case .lists:
            listsContent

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
                        NavigationLink(value: AppRoute.animeID(id: entry.animeID, title: entry.title)) {
                            HistoryRow(entry: entry)
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            Button(role: .destructive) {
                                library.removeHistory(animeID: entry.animeID)
                                Task {
                                    await account.deleteWatch(videoID: entry.videoID)
                                }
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

    @ViewBuilder
    private var listsContent: some View {
        listFilterStrip

        if !library.items.isEmpty {
            listSearchAndSortBar
                .padding(.horizontal, Theme.contentPadding)
        }

        let displayed = displayedLibraryItems
        if library.items.isEmpty {
            EmptyStateView(
                icon: "bookmark",
                title: "Пока пусто",
                message: "Открывайте аниме и добавляйте их в списки («Смотрю», «В планах», «Просмотрено») или в «Любимое»."
            )
            .padding(.top, 10)
        } else if displayed.isEmpty {
            EmptyStateView(
                icon: searchText.trimmed.isEmpty ? "tray" : "magnifyingglass",
                title: searchText.trimmed.isEmpty ? "В списке пусто" : "Ничего не найдено",
                message: searchText.trimmed.isEmpty
                    ? "В разделе «\(selectedFilter.title)» пока нет аниме."
                    : "Попробуйте изменить поисковый запрос или выбрать вкладку «Все»."
            )
            .padding(.top, 10)
        } else {
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(displayed) { item in
                    NavigationLink(value: AppRoute.animeID(id: item.id, title: item.title)) {
                        StoredAnimeCard(
                            item: item,
                            showListBadge: selectedFilter == .all || selectedFilter == .favorites
                        )
                    }
                    .buttonStyle(.plain)
                    .contextMenu {
                        Menu {
                            ForEach(AnimeListKind.allCases) { kind in
                                Button {
                                    setList(kind, for: item)
                                } label: {
                                    if item.list == kind {
                                        Label(kind.title, systemImage: "checkmark")
                                    } else {
                                        Label(kind.title, systemImage: kind.icon)
                                    }
                                }
                            }

                            if item.list != nil {
                                Divider()
                                Button(role: .destructive) {
                                    setList(nil, for: item)
                                } label: {
                                    Label("Убрать из списка", systemImage: "minus.circle")
                                }
                            }
                        } label: {
                            Label(
                                item.list.map { "Список: \($0.title)" } ?? "Добавить в список",
                                systemImage: item.list?.icon ?? "plus.square.on.square"
                            )
                        }

                        Button {
                            toggleFavorite(item)
                        } label: {
                            Label(
                                item.isFavorite ? "Убрать из любимых" : "В любимое",
                                systemImage: item.isFavorite ? "heart.slash" : "heart"
                            )
                        }

                        Divider()

                        Button(role: .destructive) {
                            removeFromLibrary(item)
                        } label: {
                            Label("Удалить из «Моё»", systemImage: "trash")
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    private var listFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(LibraryFilter.allCases) { filter in
                    let total = count(for: filter)
                    let label = total > 0 ? "\(filter.title) · \(total)" : filter.title
                    FilterChip(
                        title: label,
                        isSelected: selectedFilter == filter
                    ) {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            selectedFilter = filter
                        }
                    }
                }
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    private var listSearchAndSortBar: some View {
        HStack(spacing: 8) {
            HStack(spacing: 7) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.textTertiary)

                TextField("Поиск в списках", text: $searchText)
                    .font(.app(12, weight: .regular))
                    .foregroundStyle(Theme.textPrimary)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Theme.textTertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
            .background(Theme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            )
            .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))

            Menu {
                ForEach(LibrarySort.allCases) { sort in
                    Button {
                        selectedSort = sort
                    } label: {
                        if selectedSort == sort {
                            Label(sort.title, systemImage: "checkmark")
                        } else {
                            Text(sort.title)
                        }
                    }
                }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "arrow.up.arrow.down")
                        .font(.system(size: 11, weight: .semibold))
                    Text(selectedSort == .added ? "Сорт" : selectedSort.title)
                        .font(.app(10, weight: .bold))
                        .lineLimit(1)
                }
                .foregroundStyle(selectedSort == .added ? Theme.textSecondary : Theme.brand)
                .padding(.horizontal, 10)
                .frame(height: 36)
                .background(Theme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(selectedSort == .added ? Theme.stroke : Theme.brand.opacity(0.55), lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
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

    private var itemsForSelectedFilter: [StoredAnime] {
        switch selectedFilter {
        case .all:
            return library.items
        case .favorites:
            return library.favorites
        case .list(let kind):
            return library.items(in: kind)
        }
    }

    private var displayedLibraryItems: [StoredAnime] {
        let query = searchText.trimmed.lowercased()
        let filtered: [StoredAnime]
        if query.isEmpty {
            filtered = itemsForSelectedFilter
        } else {
            filtered = itemsForSelectedFilter.filter {
                $0.title.lowercased().contains(query)
            }
        }

        switch selectedSort {
        case .added:
            return filtered
        case .rating:
            return filtered.sorted { ($0.rating ?? 0) > ($1.rating ?? 0) }
        case .year:
            return filtered.sorted { ($0.year ?? 0) > ($1.year ?? 0) }
        case .title:
            return filtered.sorted {
                $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending
            }
        }
    }

    private var clearListsButtonTitle: String {
        switch selectedFilter {
        case .all: return "Очистить все списки"
        case .favorites: return "Очистить любимое"
        case .list(let kind): return "Очистить «\(kind.title)»"
        }
    }

    private func count(for filter: LibraryFilter) -> Int {
        switch filter {
        case .all: return library.items.count
        case .favorites: return library.favorites.count
        case .list(let kind): return library.items(in: kind).count
        }
    }

    private func count(for tab: LibraryTab) -> Int {
        switch tab {
        case .lists: return library.items.count
        case .history: return library.history.count
        }
    }

    private func refresh() async {
        guard account.hasSession else { return }
        await account.refreshProfile()
        await account.synchronizeLibrary(with: library)
    }

    private func toggleFavorite(_ item: StoredAnime) {
        let newValue = library.toggleFavorite(id: item.id)
        guard account.hasSession else { return }

        Task {
            await account.saveFavoriteChange(
                animeID: item.id,
                isFavorite: newValue,
                library: library
            )
        }
    }

    private func setList(_ list: AnimeListKind?, for item: StoredAnime) {
        let next = item.list == list ? nil : list
        library.setList(next, forItemID: item.id)
        guard account.hasSession else { return }

        Task {
            await account.saveListChange(
                animeID: item.id,
                list: next,
                library: library
            )
        }
    }

    private func removeFromLibrary(_ item: StoredAnime) {
        let hadFavorite = item.isFavorite
        let hadList = item.list != nil
        library.removeFromLibrary(id: item.id)
        guard account.hasSession else { return }

        Task {
            if hadFavorite {
                await account.saveFavoriteChange(
                    animeID: item.id,
                    isFavorite: false,
                    library: library
                )
            }
            if hadList {
                await account.saveListChange(
                    animeID: item.id,
                    list: nil,
                    library: library
                )
            }
        }
    }

    private func clearCurrentFilter() {
        switch selectedFilter {
        case .all:
            let favIDs = library.favorites.map(\.id)
            let listIDs = library.items.filter { $0.list != nil }.map(\.id)
            library.clearAllLibrary()
            guard account.hasSession else { return }
            Task {
                if !favIDs.isEmpty, await account.removeFavorites(ids: favIDs) {
                    for id in favIDs where library.pendingFavoriteChanges[id] == false {
                        library.markFavoriteSynced(id: id)
                    }
                }
                if !listIDs.isEmpty, await account.removeFromLists(ids: listIDs) {
                    for id in listIDs where library.pendingListChanges[id] == .remove {
                        library.markListSynced(id: id)
                    }
                }
            }

        case .favorites:
            let ids = library.favorites.map(\.id)
            library.clearFavorites()
            guard account.hasSession, !ids.isEmpty else { return }
            Task {
                if await account.removeFavorites(ids: ids) {
                    for id in ids where library.pendingFavoriteChanges[id] == false {
                        library.markFavoriteSynced(id: id)
                    }
                }
            }

        case .list(let kind):
            let ids = library.items(in: kind).map(\.id)
            library.clearList(kind)
            guard account.hasSession, !ids.isEmpty else { return }
            Task {
                if await account.removeFromLists(ids: ids) {
                    for id in ids where library.pendingListChanges[id] == .remove {
                        library.markListSynced(id: id)
                    }
                }
            }
        }
    }
}

private struct StoredAnimeCard: View {
    let item: StoredAnime
    var showListBadge = true

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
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
                .overlay(alignment: .topLeading) {
                    if showListBadge, let list = item.list {
                        Text(list.shortTitle)
                            .font(.app(9.5, weight: .bold))
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 3)
                            .background(Capsule().fill(Color.black.opacity(0.78)))
                            .padding(5)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if item.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 22, height: 22)
                            .background(Circle().fill(Color.black.opacity(0.76)))
                            .padding(5)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if let ratingText = Formatters.rating(item.rating) {
                        RatingBadge(value: ratingText, compact: true)
                            .padding(5)
                    }
                }

            VStack(alignment: .leading, spacing: 2) {
                Text(item.title)
                    .font(.app(11.5, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit2Fixed()

                Text(subtitle)
                    .font(.app(10, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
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
                .frame(width: 56, height: 80)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title)
                    .font(.app(13.5, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(progressLabel)
                    .font(.app(11, weight: .semibold))
                    .foregroundStyle(entry.isFinished ? Theme.textTertiary : Theme.brand)
                    .lineLimit(1)

                if entry.progressFraction > 0 {
                    PlaybackProgressBar(progress: entry.progressFraction)
                }

                Text(Formatters.relativeDayTitle(for: entry.updatedAt) + ", " + Formatters.time(entry.updatedAt))
                    .font(.app(10.5, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(Theme.brand)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard()
    }

    private var progressLabel: String {
        if let seconds = entry.resumeSeconds, let time = Formatters.playbackTime(seconds) {
            return "Продолжить с \(time)"
        }
        if entry.isFinished {
            return "Серия \(entry.episodeNumber) · просмотрено"
        }
        return "Серия \(entry.episodeNumber)"
    }
}
