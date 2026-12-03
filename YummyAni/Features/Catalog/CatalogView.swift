import SwiftUI

struct CatalogView: View {
    @StateObject private var viewModel = CatalogViewModel()
    @State private var showFilters = false

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 3)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    if !popularGenres.isEmpty {
                        quickGenres
                    }

                    content
                }
                .padding(.top, 4)
                .padding(.bottom, 28)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Каталог")
            .searchable(
                text: $viewModel.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Поиск аниме"
            )
            .onChange(of: viewModel.searchText) { _, _ in
                viewModel.searchTextChanged()
            }
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showFilters = true
                    } label: {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: "slider.horizontal.3")
                                .font(.system(size: 16, weight: .semibold))

                            if viewModel.filters.activeCount > 0 {
                                Text("\(viewModel.filters.activeCount)")
                                    .font(.system(size: 9, weight: .bold, design: .rounded))
                                    .foregroundStyle(Theme.background)
                                    .frame(minWidth: 15, minHeight: 15)
                                    .background(Circle().fill(Theme.accentSecondary))
                                    .offset(x: 9, y: -8)
                            }
                        }
                        .frame(width: 30, height: 30)
                    }
                    .accessibilityLabel("Фильтры")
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
                await viewModel.loadIfNeeded()
            }
            .refreshable {
                await viewModel.reload()
            }
        }
    }

    private var popularGenres: [GenreFilter] {
        Array((viewModel.genreCatalog?.genres ?? []).prefix(16))
    }

    private var quickGenres: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                FilterChip(title: "Все", isSelected: viewModel.filters.genres.isEmpty) {
                    guard !viewModel.filters.genres.isEmpty else { return }
                    viewModel.filters.genres = []
                    viewModel.applyFilters()
                }

                ForEach(popularGenres) { genre in
                    FilterChip(
                        title: genre.title,
                        isSelected: viewModel.filters.genres.contains(genre.href)
                    ) {
                        if viewModel.filters.genres.contains(genre.href) {
                            viewModel.filters.genres.remove(genre.href)
                        } else {
                            viewModel.filters.genres.insert(genre.href)
                        }
                        viewModel.applyFilters()
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    @ViewBuilder
    private var content: some View {
        if viewModel.isLoading && viewModel.items.isEmpty {
            skeletonGrid
        } else if let message = viewModel.errorMessage, viewModel.items.isEmpty {
            ErrorStateView(message: message) {
                Task { await viewModel.reload() }
            }
            .padding(.top, 24)
        } else if viewModel.items.isEmpty {
            EmptyStateView(
                icon: viewModel.isSearching ? "magnifyingglass" : "square.grid.2x2",
                title: viewModel.isSearching ? "Ничего не найдено" : "Каталог пуст",
                message: viewModel.isSearching
                    ? "Попробуйте изменить запрос или сбросить фильтры."
                    : "Не удалось получить список аниме. Потяните вниз, чтобы обновить."
            )
            .padding(.top, 24)
        } else {
            resultSummary

            if let message = viewModel.errorMessage {
                InlineErrorView(message: message) {
                    Task { await viewModel.reload() }
                }
                .padding(.horizontal, 20)
            }

            LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
                ForEach(viewModel.items) { anime in
                    NavigationLink {
                        AnimeDetailView(anime: anime)
                    } label: {
                        AnimePosterCard(anime: anime)
                    }
                    .buttonStyle(.plain)
                    .onAppear {
                        guard anime.id == viewModel.items.last?.id else { return }
                        Task { await viewModel.loadMore() }
                    }
                }
            }
            .padding(.horizontal, 20)

            if viewModel.isLoadingMore {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.accent)
                    Spacer()
                }
                .padding(.vertical, 12)
            } else if !viewModel.hasMore && !viewModel.items.isEmpty {
                Text("Это все результаты")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 8)
            }
        }
    }

    private var resultSummary: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text(viewModel.isSearching ? "Результаты поиска" : "Подборка")
                .font(.system(size: 17, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)

            if viewModel.filters.hasActiveFilters {
                Text("· фильтры")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }

            Spacer()
        }
        .padding(.horizontal, 20)
    }

    private var skeletonGrid: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: 20) {
            ForEach(0..<12, id: \.self) { _ in
                PosterSkeleton()
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }
}
