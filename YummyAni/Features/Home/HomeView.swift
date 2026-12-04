import Foundation
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var library: LibraryStore
    @StateObject private var viewModel = HomeViewModel()

    let onAccountTap: () -> Void
    let onSearchTap: () -> Void

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 22) {
                    if viewModel.isLoading && viewModel.trending.isEmpty {
                        HomeSkeleton()
                    } else if let message = viewModel.errorMessage, viewModel.trending.isEmpty {
                        ErrorStateView(message: message) {
                            Task { await viewModel.refresh() }
                        }
                        .padding(.top, 40)
                    } else {
                        if let featured = viewModel.featured {
                            NavigationLink {
                                AnimeDetailView(anime: featured)
                            } label: {
                                FeaturedCard(anime: featured)
                            }
                            .buttonStyle(.plain)
                            .padding(.horizontal, Theme.contentPadding)
                            .padding(.top, 10)
                        }

                        if !library.continueWatching.isEmpty {
                            VStack(alignment: .leading, spacing: 10) {
                                SectionHeader(
                                    title: "Продолжить",
                                    subtitle: "Вы остановились здесь"
                                )

                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 8) {
                                        ForEach(library.continueWatching) { entry in
                                            NavigationLink {
                                                AnimeDetailLoaderView(
                                                    animeID: entry.animeID,
                                                    title: entry.title
                                                )
                                            } label: {
                                                ContinueWatchingCard(entry: entry)
                                            }
                                            .buttonStyle(.plain)
                                        }
                                    }
                                    .padding(.horizontal, Theme.contentPadding)
                                }
                            }
                        }

                        if !viewModel.trending.isEmpty {
                            AnimeHorizontalRow(
                                title: "В тренде",
                                subtitle: "Лучшие оценки",
                                anime: viewModel.trending
                            )
                        }

                        if !viewModel.ongoing.isEmpty {
                            AnimeHorizontalRow(
                                title: "Онгоинги",
                                subtitle: "Сейчас выходят",
                                anime: viewModel.ongoing
                            )
                        }

                        if !viewModel.fresh.isEmpty {
                            AnimeHorizontalRow(
                                title: "Новинки \(Calendar.current.component(.year, from: Date()))",
                                subtitle: "Свежее на сайте",
                                anime: viewModel.fresh
                            )
                        }
                    }

                    HomeFooter()
                }
                .padding(.bottom, 20)
            }
            .background(Theme.background.ignoresSafeArea())
            .safeAreaInset(edge: .top, spacing: 0) {
                SiteTopBar(
                    onAccountTap: onAccountTap,
                    onSearchTap: onSearchTap
                )
            }
            .toolbar(.hidden, for: .navigationBar)
            .refreshable {
                await viewModel.refresh()
            }
            .task {
                await viewModel.loadIfNeeded()
            }
        }
    }
}

private struct AnimeHorizontalRow: View {
    let title: String
    let subtitle: String?
    let anime: [Anime]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(title: title, subtitle: subtitle)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 8) {
                    ForEach(anime) { item in
                        NavigationLink {
                            AnimeDetailView(anime: item)
                        } label: {
                            AnimePosterCard(anime: item, width: 122)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, Theme.contentPadding)
            }
        }
    }
}

private struct HomeSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .fill(Theme.surface)
                .frame(height: 372)
                .padding(.horizontal, Theme.contentPadding)
                .padding(.top, 10)

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 10) {
                    RoundedRectangle(cornerRadius: 3, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 150, height: 19)
                        .padding(.horizontal, Theme.contentPadding)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(0..<4, id: \.self) { _ in
                                PosterSkeleton()
                                    .frame(width: 122)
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
            Text("ДАННЫЕ И ВИДЕО ПРЕДОСТАВЛЕНЫ YUMMYANI.ME")
                .font(.app(9, weight: .semibold))
                .tracking(0.5)
                .foregroundStyle(Theme.textTertiary)
            Text("Неофициальный клиент для личного использования")
                .font(.app(9, weight: .regular))
                .foregroundStyle(Theme.textTertiary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }
}
