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
    @State private var selectedTab: LibraryTab = .lists
    @State private var selectedFilter: LibraryFilter = .all
    @State private var selectedSort: LibrarySort = .added
    @State private var searchText = ""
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
            .task {
                if account.hasSession, account.profile != nil, library.favoritesDirty {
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
                    Button(clearListsButtonTitle, role: .destructive) {
                        clearCurrentFilter()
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
            LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                ForEach(displayed) { item in
                    NavigationLink {
                        AnimeDetailLoaderView(animeID: item.id, title: item.title)
                    } label: {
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
                .overlay(alignment: .topLeading) {
                    if showListBadge, let list = item.list {
                        Text(list.shortTitle.uppercased())
                            .font(.app(7.5, weight: .bold))
                            .tracking(0.3)
                            .foregroundStyle(Color.white)
                            .lineLimit(1)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 3)
                            .background(
                                RoundedRectangle(cornerRadius: 3, style: .continuous)
                                    .fill(Color.black.opacity(0.78))
                            )
                            .padding(5)
                    }
                }
                .overlay(alignment: .topTrailing) {
                    if item.isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .frame(width: 20, height: 20)
                            .background(
                                Circle()
                                    .fill(Color.black.opacity(0.76))
                            )
                            .padding(5)
                    }
                }
                .overlay(alignment: .bottomLeading) {
                    if let ratingText = Formatters.rating(item.rating) {
                        RatingBadge(value: ratingText, compact: true)
                            .padding(5)
                    }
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
