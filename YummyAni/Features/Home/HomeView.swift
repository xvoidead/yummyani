import Foundation
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var navigation: AppNavigation
    @StateObject private var viewModel = HomeViewModel()
    @State private var heroIndex = 0
    @State private var heroColors: [Int: Color] = [:]

    let onAccountTap: () -> Void
    let onSearchTap: () -> Void

    private var activeHeroAccent: Color {
        guard heroItems.indices.contains(heroIndex) else { return Theme.brand }
        return heroColors[heroItems[heroIndex].id] ?? Theme.brand
    }

    var body: some View {
        NavigationStack(path: $navigation.homePath) {
            ScrollView {
                ZStack(alignment: .top) {
                    RadialGradient(
                        colors: [activeHeroAccent.opacity(0.28), Color.clear],
                        center: .top,
                        startRadius: 20,
                        endRadius: 420
                    )
                    .frame(height: 460)
                    .allowsHitTesting(false)
                    .animation(.easeInOut(duration: 0.45), value: activeHeroAccent)

                    LazyVStack(alignment: .leading, spacing: 26) {
                        if viewModel.isLoading && viewModel.trending.isEmpty {
                            HomeSkeleton()
                        } else if let message = viewModel.errorMessage, viewModel.trending.isEmpty {
                            ErrorStateView(message: message) {
                                Task { await viewModel.refresh() }
                            }
                            .padding(.top, 40)
                        } else {
                            if !heroItems.isEmpty {
                                heroCarousel
                            }

                            if !library.continueWatching.isEmpty {
                                VStack(alignment: .leading, spacing: 12) {
                                    SectionHeader(
                                        title: "Продолжить просмотр",
                                        subtitle: "Вы остановились здесь",
                                        actionTitle: "Все"
                                    ) {
                                        navigation.selectedTab = 3
                                    }

                                    ScrollView(.horizontal, showsIndicators: false) {
                                        LazyHStack(spacing: 10) {
                                            ForEach(library.continueWatching) { entry in
                                                NavigationLink(value: AppRoute.animeID(id: entry.animeID, title: entry.title)) {
                                                    ContinueWatchingCard(entry: entry)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(.horizontal, Theme.contentPadding)
                                    }
                                }
                            }

                            if !viewModel.favoriteGenres.isEmpty && (!viewModel.genreRecommendations.isEmpty || viewModel.isLoadingRecommendations) {
                                personalGenreSection
                            }

                            if !viewModel.trending.isEmpty {
                                AnimeHorizontalRow(
                                    title: "В тренде",
                                    subtitle: "Лучшие оценки пользователей",
                                    actionTitle: "Каталог",
                                    action: { navigation.selectedTab = 1 },
                                    anime: viewModel.trending
                                )
                            }

                            if !viewModel.ongoing.isEmpty {
                                OngoingWideRow(
                                    title: "Сейчас выходят",
                                    subtitle: "Свежие онгоинги",
                                    actionTitle: "График",
                                    action: { navigation.selectedTab = 2 },
                                    anime: viewModel.ongoing
                                )
                            }

                            if !viewModel.fresh.isEmpty {
                                AnimeHorizontalRow(
                                    title: "Новинки \(Calendar.current.component(.year, from: Date()))",
                                    subtitle: "Свежие релизы",
                                    anime: viewModel.fresh
                                )
                            }
                        }

                        HomeFooter()
                    }
                    .padding(.bottom, Theme.tabBarClearance)
                }
            }
            .background(Theme.background.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                SiteTopBar(
                    onAccountTap: onAccountTap,
                    onSearchTap: onSearchTap
                )
            }
            .toolbar(.hidden, for: .navigationBar)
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
                async let main: Void = viewModel.refresh()
                async let personal: Void = viewModel.loadPersonalRecommendations(
                    library: library,
                    userID: account.profile?.id,
                    force: true
                )
                _ = await (main, personal)
            }
            .task {
                async let main: Void = viewModel.loadIfNeeded()
                async let personal: Void = viewModel.loadPersonalRecommendations(
                    library: library,
                    userID: account.profile?.id
                )
                _ = await (main, personal)
            }
            .onChange(of: account.profile?.id) { _, newID in
                Task {
                    await viewModel.loadPersonalRecommendations(
                        library: library,
                        userID: newID,
                        force: true
                    )
                }
            }
            .onChange(of: library.items.count) { _, _ in
                Task {
                    await viewModel.loadPersonalRecommendations(
                        library: library,
                        userID: account.profile?.id
                    )
                }
            }
            .onChange(of: library.cachedGenresByAnimeID.count) { _, _ in
                Task {
                    await viewModel.loadPersonalRecommendations(
                        library: library,
                        userID: account.profile?.id
                    )
                }
            }
        }
    }

    @ViewBuilder
    private var personalGenreSection: some View {
        let selected = viewModel.selectedGenre
        let selectedSlug = selected?.genreSlug

        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Для вас",
                subtitle: selected.map { "Основной жанр: \($0.title)" },
                actionTitle: selectedSlug != nil ? "Все" : nil
            ) {
                if let slug = selectedSlug {
                    navigation.openCatalog(genreHref: slug)
                }
            }

            if viewModel.favoriteGenres.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(viewModel.favoriteGenres) { stat in
                            let isSelected = selected?.id == stat.id
                            Button {
                                Task {
                                    await viewModel.selectRecommendedGenre(
                                        stat,
                                        knownIDs: library.knownAnimeIDs
                                    )
                                }
                            } label: {
                                HStack(spacing: 6) {
                                    Text(stat.title)
                                        .font(.app(12.5, weight: isSelected ? .bold : .semibold))
                                        .foregroundStyle(isSelected ? Color.white : Theme.textPrimary)

                                    Text("\(stat.count)")
                                        .font(.app(10.5, weight: .bold))
                                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : Theme.textTertiary)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 1.5)
                                        .background(
                                            Capsule()
                                                .fill(isSelected ? Color.white.opacity(0.20) : Color.white.opacity(0.08))
                                        )
                                }
                                .padding(.horizontal, 12)
                                .frame(height: 32)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? AnyShapeStyle(Theme.brand) : AnyShapeStyle(Material.ultraThinMaterial))
                                )
                                .overlay(
                                    Capsule()
                                        .stroke(
                                            isSelected ? Color.white.opacity(0.25) : Color.white.opacity(0.10),
                                            lineWidth: 1
                                        )
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, Theme.contentPadding)
                }
            }

            if viewModel.isLoadingRecommendations && viewModel.genreRecommendations.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 11) {
                        ForEach(0..<4, id: \.self) { _ in
                            RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                                .fill(Theme.surface)
                                .frame(width: 128, height: 184)
                        }
                    }
                    .padding(.horizontal, Theme.contentPadding)
                }
            } else if !viewModel.genreRecommendations.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 11) {
                        ForEach(viewModel.genreRecommendations) { item in
                            NavigationLink(value: AppRoute.anime(item)) {
                                AnimePosterCard(
                                    anime: item,
                                    width: 128,
                                    listKind: library.listKind(for: item.id),
                                    isFavorite: library.isFavorite(item.id)
                                )
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                AnimeLibraryContextMenu(anime: item)
                            }
                        }
                    }
                    .padding(.horizontal, Theme.contentPadding)
                }
            }
        }
    }

    private var heroItems: [Anime] {
        let top = Array(viewModel.trending.prefix(5))
        if !top.isEmpty { return top }
        if let featured = viewModel.featured { return [featured] }
        return []
    }

    private var heroCarousel: some View {
        TabView(selection: $heroIndex) {
            ForEach(Array(heroItems.enumerated()), id: \.element.id) { index, item in
                NavigationLink(value: AppRoute.anime(item)) {
                    FeaturedCard(
                        anime: item,
                        listKind: library.listKind(for: item.id),
                        onAccentColor: { color in
                            heroColors[item.id] = color
                        }
                    )
                    .padding(.horizontal, Theme.contentPadding)
                }
                .buttonStyle(.plain)
                .contextMenu {
                    AnimeLibraryContextMenu(anime: item)
                }
                .tag(index)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: heroItems.count > 1 ? .automatic : .never))
        .frame(height: 454)
        .padding(.top, 10)
    }
}

private struct AnimeHorizontalRow: View {
    @EnvironmentObject private var library: LibraryStore

    let title: String
    let subtitle: String?
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    let anime: [Anime]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: title,
                subtitle: subtitle,
                actionTitle: actionTitle,
                action: action
            )

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 11) {
                    ForEach(anime) { item in
                        NavigationLink(value: AppRoute.anime(item)) {
                            AnimePosterCard(
                                anime: item,
                                width: 128,
                                listKind: library.listKind(for: item.id),
                                isFavorite: library.isFavorite(item.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            AnimeLibraryContextMenu(anime: item)
                        }
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }
        }
    }
}

private struct OngoingWideRow: View {
    @EnvironmentObject private var library: LibraryStore

    let title: String
    let subtitle: String?
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil
    let anime: [Anime]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: title,
                subtitle: subtitle,
                actionTitle: actionTitle,
                action: action
            )

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(anime) { item in
                        NavigationLink(value: AppRoute.anime(item)) {
                            CinemaWideCard(
                                anime: item,
                                listKind: library.listKind(for: item.id),
                                isFavorite: library.isFavorite(item.id)
                            )
                        }
                        .buttonStyle(.plain)
                        .contextMenu {
                            AnimeLibraryContextMenu(anime: item)
                        }
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }
        }
    }
}

private struct HomeSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 26) {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Theme.surface)
                .frame(height: 430)
                .padding(.horizontal, Theme.contentPadding)
                .padding(.top, 10)

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 150, height: 20)
                        .padding(.horizontal, Theme.contentPadding)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 11) {
                            ForEach(0..<4, id: \.self) { _ in
                                PosterSkeleton()
                                    .frame(width: 128)
                            }
                        }
                        .padding(.horizontal, Theme.contentPadding)
                    }
                }
            }
        }
    }
}

private struct HomeFooter: View {
    var body: some View {
        VStack(spacing: 4) {
            Text("Данные и видео предоставлены yummyani.me")
                .font(.app(11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Text("Неофициальный клиент для личного использования")
                .font(.app(10, weight: .regular))
                .foregroundStyle(Theme.textTertiary.opacity(0.75))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
