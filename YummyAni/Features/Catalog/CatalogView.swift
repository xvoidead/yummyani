import SwiftUI

struct CatalogView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var navigation: AppNavigation
    @StateObject private var viewModel = CatalogViewModel()
    @State private var showFilters = false
    @State private var isSearchActive = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 3)

    private var displayedItems: [Anime] {
        guard viewModel.filters.excludeUserLists else { return viewModel.items }
        let hiddenIDs = Set(library.items.filter { $0.list != nil }.map(\.id))
        guard !hiddenIDs.isEmpty else { return viewModel.items }
        return viewModel.items.filter { !hiddenIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack(path: $navigation.catalogPath) {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if isSearchActive && viewModel.searchText.isEmpty && !viewModel.recentSearches.isEmpty {
                        recentSearchesStrip
                    }

                    quickActionStrip

                    if viewModel.filters.hasActiveFilters {
                        activeFiltersStrip
                    }

                    content
                }
                .padding(.top, 6)
                .padding(.bottom, Theme.tabBarClearance)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Каталог")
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
            .searchable(
                text: $viewModel.searchText,
                isPresented: $isSearchActive,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Поиск по названию"
            )
            .onChange(of: viewModel.searchText) { _, _ in
                viewModel.searchTextChanged()
            }
            .onSubmit(of: .search) {
                viewModel.searchNow()
            }
            .onChange(of: navigation.catalogSearchTrigger) { _, _ in
                isSearchActive = true
            }
            .onChange(of: navigation.pendingGenreHref) { _, href in
                guard let href else { return }
                navigation.pendingGenreHref = nil
                viewModel.openWithGenre(href)
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    HStack(spacing: 8) {
                        Button {
                            withAnimation(.easeInOut(duration: 0.16)) {
                                viewModel.viewMode = viewModel.viewMode == .grid ? .list : .grid
                            }
                        } label: {
                            Image(systemName: viewModel.viewMode == .grid ? "list.bullet" : "square.grid.2x2")
                                .font(.system(size: 14, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .frame(width: 34, height: 34)
                                .background(Circle().fill(Theme.surfaceRaised))
                        }
                        .accessibilityLabel(viewModel.viewMode == .grid ? "Показать списком" : "Показать сеткой")

                        Button {
                            showFilters = true
                        } label: {
                            ZStack(alignment: .topTrailing) {
                                Image(systemName: "slider.horizontal.3")
                                    .font(.system(size: 14, weight: .semibold))
                                    .foregroundStyle(viewModel.filters.hasActiveFilters ? Theme.brand : Theme.textPrimary)

                                if viewModel.filters.activeCount > 0 {
                                    Text("\(viewModel.filters.activeCount)")
                                        .font(.app(9, weight: .bold))
                                        .foregroundStyle(Theme.onAccent)
                                        .frame(minWidth: 16, minHeight: 16)
                                        .background(Circle().fill(Theme.brand))
                                        .offset(x: 8, y: -7)
                                }
                            }
                            .frame(width: 34, height: 34)
                            .background(Circle().fill(Theme.surfaceRaised))
                        }
                        .accessibilityLabel("Фильтры")
                    }
                }
            }
            .sheet(isPresented: $showFilters) {
                CatalogFiltersView(
                    filters: viewModel.filters,
                    genreCatalog: viewModel.genreCatalog
                ) { filters in
                    viewModel.filters = filters
                    viewModel.applyFilters()
                }
            }
            .task {
                if let href = navigation.pendingGenreHref {
                    navigation.pendingGenreHref = nil
                    viewModel.openWithGenre(href)
                }
                await viewModel.loadIfNeeded()
            }
            .refreshable {
                await viewModel.reload()
            }
        }
    }

    // MARK: - Quick Strips

    private var recentSearchesStrip: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Недавние запросы")
                    .font(.app(12, weight: .bold))
                    .foregroundStyle(Theme.textSecondary)
                Spacer()
                Button("Очистить") {
                    viewModel.clearRecentSearches()
                }
                .font(.app(11.5, weight: .semibold))
                .foregroundStyle(Theme.brand)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.contentPadding)

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(viewModel.recentSearches, id: \.self) { query in
                        FilterChip(title: query, icon: "clock", isSelected: false) {
                            viewModel.searchText = query
                            viewModel.searchNow()
                        }
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }
        }
    }

    private var quickActionStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(
                    title: "Случайно",
                    icon: "dice.fill",
                    isSelected: viewModel.filters.sort == .random
                ) {
                    viewModel.rollRandom()
                }

                Menu {
                    ForEach(AnimeSort.allCases) { sort in
                        Button {
                            viewModel.filters.sort = sort
                            viewModel.filters.sortForward = sort.isAscendingByDefault
                            viewModel.applyFilters()
                        } label: {
                            if viewModel.filters.sort == sort {
                                Label(sort.title, systemImage: "checkmark")
                            } else {
                                Text(sort.title)
                            }
                        }
                    }

                    if viewModel.filters.sort != .random {
                        Divider()
                        Button {
                            viewModel.filters.sortForward.toggle()
                            viewModel.applyFilters()
                        } label: {
                            Label(
                                viewModel.filters.sortForward ? "По возрастанию" : "По убыванию",
                                systemImage: viewModel.filters.sortForward ? "arrow.up" : "arrow.down"
                            )
                        }
                    }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.filters.sortForward ? "arrow.up" : "arrow.down")
                            .font(.system(size: 10.5, weight: .bold))
                        Text(viewModel.filters.sort.title)
                            .font(.app(12, weight: .semibold))
                            .lineLimit(1)
                    }
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Theme.surfaceRaised))
                    .overlay(Capsule().stroke(Theme.strokeStrong, lineWidth: 1))
                }

                ForEach(CatalogPreset.allCases) { preset in
                    FilterChip(
                        title: preset.title,
                        icon: preset.icon,
                        isSelected: viewModel.filters.matches(preset)
                    ) {
                        viewModel.applyPreset(preset)
                    }
                }
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    private var activeFiltersStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                if let status = viewModel.filters.status {
                    activeChip(status.title) {
                        viewModel.filters.status = nil
                        viewModel.applyFilters()
                    }
                }

                ForEach(Array(viewModel.filters.types).sorted(by: { $0.rawValue < $1.rawValue })) { type in
                    activeChip(type.title) {
                        viewModel.filters.types.remove(type)
                        viewModel.applyFilters()
                    }
                }

                if let season = viewModel.filters.season {
                    activeChip(season.title) {
                        viewModel.filters.season = nil
                        viewModel.applyFilters()
                    }
                }

                if viewModel.filters.fromYear != nil || viewModel.filters.toYear != nil {
                    let from = viewModel.filters.fromYear.map(String.init) ?? "…"
                    let to = viewModel.filters.toYear.map(String.init) ?? "…"
                    activeChip("\(from)–\(to)") {
                        viewModel.filters.fromYear = nil
                        viewModel.filters.toYear = nil
                        viewModel.applyFilters()
                    }
                }

                if viewModel.filters.epFrom != nil || viewModel.filters.epTo != nil {
                    let from = viewModel.filters.epFrom.map(String.init) ?? "1"
                    let to = viewModel.filters.epTo.map(String.init) ?? "∞"
                    activeChip("\(from)–\(to) эп.") {
                        viewModel.filters.epFrom = nil
                        viewModel.filters.epTo = nil
                        viewModel.applyFilters()
                    }
                }

                if let minRating = viewModel.filters.minRating {
                    activeChip("от \(Formatters.decimal(minRating))★") {
                        viewModel.filters.minRating = nil
                        viewModel.applyFilters()
                    }
                }

                if let age = viewModel.filters.minAge {
                    activeChip(age.title) {
                        viewModel.filters.minAge = nil
                        viewModel.applyFilters()
                    }
                }

                if viewModel.filters.maxRatingCounters != nil {
                    activeChip("Мало оценок") {
                        viewModel.filters.maxRatingCounters = nil
                        viewModel.applyFilters()
                    }
                }

                if viewModel.filters.excludeUserLists {
                    activeChip("Без моих списков") {
                        viewModel.filters.excludeUserLists = false
                        viewModel.applyFilters()
                    }
                }

                ForEach(viewModel.filters.genres.sorted(), id: \.self) { href in
                    activeChip(viewModel.genreTitle(for: href)) {
                        viewModel.filters.genres.remove(href)
                        viewModel.applyFilters()
                    }
                }

                ForEach(viewModel.filters.excludeGenres.sorted(), id: \.self) { href in
                    activeChip("− \(viewModel.genreTitle(for: href))", tone: Theme.danger) {
                        viewModel.filters.excludeGenres.remove(href)
                        viewModel.applyFilters()
                    }
                }

                Button("Сбросить") {
                    viewModel.resetFilters()
                }
                .font(.app(11.5, weight: .bold))
                .foregroundStyle(Theme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .buttonStyle(.plain)
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    private func activeChip(_ title: String, tone: Color = Theme.brand, remove: @escaping () -> Void) -> some View {
        Button(action: remove) {
            HStack(spacing: 5) {
                Text(title)
                    .font(.app(11.5, weight: .semibold))
                    .lineLimit(1)
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
            }
            .foregroundStyle(tone)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(tone.opacity(0.14)))
            .overlay(Capsule().stroke(tone.opacity(0.35), lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        let items = displayedItems

        if viewModel.isLoading && items.isEmpty {
            skeletonGrid
        } else if let message = viewModel.errorMessage, items.isEmpty {
            ErrorStateView(message: message) {
                Task { await viewModel.reload() }
            }
            .padding(.top, 24)
        } else if items.isEmpty {
            EmptyStateView(
                icon: viewModel.isSearching ? "magnifyingglass" : "square.grid.2x2",
                title: viewModel.isSearching ? "Ничего не найдено" : "Подборка пуста",
                message: viewModel.isSearching || viewModel.filters.hasActiveFilters
                    ? "Попробуйте изменить запрос или ослабить фильтры."
                    : "Не удалось получить список аниме. Потяните вниз, чтобы обновить."
            )
            .padding(.top, 24)
        } else {
            if let message = viewModel.errorMessage {
                InlineErrorView(message: message) {
                    Task { await viewModel.reload() }
                }
                .padding(.horizontal, Theme.contentPadding)
            }

            if viewModel.viewMode == .grid {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                    ForEach(items) { anime in
                        NavigationLink(value: AppRoute.anime(anime)) {
                            AnimePosterCard(
                                anime: anime,
                                listKind: library.listKind(for: anime.id),
                                isFavorite: library.isFavorite(anime.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            AnimeLibraryContextMenu(anime: anime)
                        }
                        .onAppear {
                            guard anime.id == items.last?.id else { return }
                            Task { await viewModel.loadMore() }
                        }
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(items) { anime in
                        NavigationLink(value: AppRoute.anime(anime)) {
                            AnimeListRowCard(
                                anime: anime,
                                listKind: library.listKind(for: anime.id),
                                isFavorite: library.isFavorite(anime.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            AnimeLibraryContextMenu(anime: anime)
                        }
                        .onAppear {
                            guard anime.id == items.last?.id else { return }
                            Task { await viewModel.loadMore() }
                        }
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }

            if viewModel.isLoadingMore {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.accent)
                    Spacer()
                }
                .padding(.vertical, 12)
            } else if viewModel.filters.sort == .random && !items.isEmpty {
                Button {
                    viewModel.rollRandom()
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: "dice.fill")
                        Text("Ещё случайную подборку")
                    }
                    .font(.app(13, weight: .bold))
                    .foregroundStyle(Theme.brand)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.brand.opacity(0.14)))
                }
                .buttonStyle(.plain)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            } else if !viewModel.hasMore && !items.isEmpty {
                Text("Это все результаты")
                    .font(.app(11.5, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
        }
    }

    private var skeletonGrid: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
            ForEach(0..<12, id: \.self) { _ in
                PosterSkeleton()
            }
        }
        .padding(.horizontal, Theme.contentPadding)
        .padding(.top, 4)
    }
}
