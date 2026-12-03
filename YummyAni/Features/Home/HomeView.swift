import Foundation
import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var library: LibraryStore
    @StateObject private var viewModel = HomeViewModel()

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 28) {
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
                            .padding(.top, 4)
                        }

                        if !library.continueWatching.isEmpty {
                            VStack(alignment: .leading, spacing: 12) {
                                SectionHeader(
                                    title: "Продолжить",
                                    subtitle: "Вы остановились здесь"
                                )

                                ScrollView(.horizontal, showsIndicators: false) {
                                    LazyHStack(spacing: 12) {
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
                                    .padding(.horizontal, 20)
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
                .padding(.bottom, 24)
            }
            .background(Theme.background.ignoresSafeArea())
            .navigationTitle("Yummy Anime")
            .navigationBarTitleDisplayMode(.large)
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
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(title: title, subtitle: subtitle)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 12) {
                    ForEach(anime) { item in
                        NavigationLink {
                            AnimeDetailView(anime: item)
                        } label: {
                            AnimePosterCard(anime: item, width: 134)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            }
        }
    }
}

private struct HomeSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 28) {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Theme.surface)
                .frame(height: 470)
                .padding(.horizontal, 20)
                .padding(.top, 4)

            ForEach(0..<2, id: \.self) { _ in
                VStack(alignment: .leading, spacing: 12) {
                    RoundedRectangle(cornerRadius: 5, style: .continuous)
                        .fill(Theme.surface)
                        .frame(width: 170, height: 21)
                        .padding(.horizontal, 20)

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 12) {
                            ForEach(0..<4, id: \.self) { _ in
                                PosterSkeleton()
                                    .frame(width: 134)
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                }
            }
        }
    }
}

private struct HomeFooter: View {
    var body: some View {
        VStack(spacing: 6) {
            Text("Данные и видео предоставлены yummyani.me")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
            Text("Неофициальный клиент для личного использования")
                .font(.system(size: 10, weight: .regular))
                .foregroundStyle(Theme.textTertiary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 10)
    }
}
