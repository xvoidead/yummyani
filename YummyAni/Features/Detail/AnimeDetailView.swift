import Foundation
import SwiftUI

struct AnimeDetailView: View {
    @EnvironmentObject private var library: LibraryStore
    @StateObject private var viewModel: AnimeDetailViewModel
    @State private var descriptionExpanded = false
    @State private var playbackRequest: PlaybackRequest?

    init(anime: Anime) {
        _viewModel = StateObject(wrappedValue: AnimeDetailViewModel(anime: anime))
    }

    private var anime: Anime { viewModel.anime }

    private var isFavorite: Bool {
        library.isFavorite(anime.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero
                actionRow

                if let message = viewModel.errorMessage {
                    InlineErrorView(message: message) {
                        Task { await viewModel.refresh() }
                    }
                    .padding(.horizontal, 20)
                }

                descriptionSection
                factsSection
                genresSection
                episodesSection
                recommendationsSection
                sourceFooter
            }
            .padding(.bottom, 32)
        }
        .background(Theme.background.ignoresSafeArea())
        .ignoresSafeArea(edges: .top)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        library.toggleFavorite(anime)
                    } label: {
                        Label(
                            isFavorite ? "Убрать из избранного" : "В избранное",
                            systemImage: isFavorite ? "heart.slash" : "heart"
                        )
                    }

                    if let siteURL = anime.siteURL {
                        Link(destination: siteURL) {
                            Label("Открыть на сайте", systemImage: "safari")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
        .task {
            await viewModel.loadIfNeeded()
        }
        .refreshable {
            await viewModel.refresh()
        }
        .fullScreenCover(item: $playbackRequest) { request in
            PlayerView(
                anime: viewModel.anime,
                videos: viewModel.videos,
                initialVideoID: request.videoID
            )
        }
    }

    // MARK: - Hero

    private var hero: some View {
        ZStack(alignment: .bottom) {
            RemoteImage(url: anime.poster?.largeURL)
                .frame(height: 440)
                .blur(radius: 28)
                .scaleEffect(1.25)
                .overlay(Color.black.opacity(0.42))

            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.55), location: 0.0),
                    .init(color: .clear, location: 0.28),
                    .init(color: Theme.background.opacity(0.55), location: 0.62),
                    .init(color: Theme.background.opacity(0.92), location: 0.86),
                    .init(color: Theme.background, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 16) {
                RemoteImage(url: anime.poster?.largeURL)
                    .frame(width: 116, height: 172)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.14), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.4), radius: 18, y: 8)

                VStack(alignment: .leading, spacing: 7) {
                    if let status = anime.statusText, let alias = anime.animeStatus?.alias {
                        Text(alias == "ongoing" ? "ОНГОИНГ" : status.uppercased())
                            .font(.system(size: 9, weight: .black, design: .rounded))
                            .tracking(1.1)
                            .foregroundStyle(alias == "ongoing" ? Theme.background : Theme.accentSecondary)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(alias == "ongoing" ? Theme.accentSecondary : Color.white.opacity(0.1))
                            )
                    }

                    Text(anime.title)
                        .font(.system(size: 24, weight: .heavy, design: .rounded))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(4)
                        .multilineTextAlignment(.leading)
                        .shadow(color: .black.opacity(0.35), radius: 10, y: 3)

                    if let original = anime.originalTitle {
                        Text(original)
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    if !metaLine.isEmpty {
                        Text(metaLine)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    if let rating = anime.ratingText {
                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Theme.gold)
                            Text(rating)
                                .font(.system(size: 13, weight: .bold, design: .rounded))
                                .foregroundStyle(Theme.textPrimary)

                            if let counters = anime.rating?.counters, counters > 0 {
                                Text("\(Formatters.groupedNumber(counters)) оценок")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                        }
                    }
                }
                .padding(.bottom, 2)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(height: 440)
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var metaLine: String {
        var parts: [String] = []
        if let year = anime.yearText { parts.append(year) }
        if let type = anime.typeName { parts.append(type) }
        if let episodes = anime.episodesText { parts.append(episodes) }
        if let age = anime.ageText { parts.append(age) }
        return parts.joined(separator: " · ")
    }

    // MARK: - Actions

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button(action: startWatching) {
                HStack(spacing: 8) {
                    if viewModel.isLoadingVideos && viewModel.videos.isEmpty {
                        ProgressView()
                            .tint(Theme.background)
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text(watchButtonTitle)
                            .font(.system(size: 15, weight: .bold, design: .rounded))
                    }
                }
                .foregroundStyle(Theme.background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 15, style: .continuous)
                        .fill(Theme.accentGradient)
                )
                .opacity(viewModel.videos.isEmpty && !viewModel.isLoadingVideos ? 0.55 : 1)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.videos.isEmpty)

            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.7)) {
                    library.toggleFavorite(anime)
                }
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isFavorite ? Theme.accent : Theme.textPrimary)
                    .frame(width: 50, height: 50)
                    .background(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .fill(Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 15, style: .continuous)
                            .stroke(Theme.stroke, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            if let siteURL = anime.siteURL {
                Link(destination: siteURL) {
                    Image(systemName: "safari")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 50, height: 50)
                        .background(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .fill(Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 15, style: .continuous)
                                .stroke(Theme.stroke, lineWidth: 1)
                        )
                }
            }
        }
        .padding(.horizontal, 20)
    }

    private var watchButtonTitle: String {
        if !viewModel.videos.isEmpty, library.lastEpisode(for: anime.id) != nil {
            return "Продолжить"
        }
        return "Смотреть"
    }

    private func startWatching() {
        guard !viewModel.videos.isEmpty else { return }
        playbackRequest = PlaybackRequest(videoID: library.lastEpisode(for: anime.id)?.videoID)
    }

    // MARK: - Description

    @ViewBuilder
    private var descriptionSection: some View {
        let text = anime.description?.cleanedHTML ?? ""
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Описание")

                Text(text)
                    .font(.system(size: 13, weight: .regular))
                    .foregroundStyle(Theme.textSecondary)
                    .lineSpacing(4)
                    .lineLimit(descriptionExpanded ? nil : 6)
                    .fixedSize(horizontal: false, vertical: true)

                if text.count > 320 {
                    Button {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            descriptionExpanded.toggle()
                        }
                    } label: {
                        Text(descriptionExpanded ? "Свернуть" : "Читать дальше")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(Theme.accent)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Facts

    private var facts: [DetailFact] {
        var items: [DetailFact] = []

        if let year = anime.yearText {
            items.append(DetailFact(title: "Год", value: year))
        }
        if let season = seasonName {
            items.append(DetailFact(title: "Сезон", value: season))
        }
        if let status = anime.statusText {
            items.append(DetailFact(title: "Статус", value: status))
        }
        if let type = anime.typeName {
            items.append(DetailFact(title: "Тип", value: type))
        }
        if let episodes = anime.episodesText {
            items.append(DetailFact(title: "Эпизоды", value: episodes))
        }
        if let duration = anime.perEpisodeDurationText {
            items.append(DetailFact(title: "Длительность", value: duration))
        }
        if let studio = anime.studios?.first?.title, !studio.isEmpty {
            items.append(DetailFact(title: "Студия", value: studio))
        }
        if let age = anime.ageText {
            items.append(DetailFact(title: "Возраст", value: age))
        }
        if let views = anime.viewsText {
            items.append(DetailFact(title: "Просмотры", value: views))
        }
        if let translation = anime.translates?.compactMap(\.title).first, !translation.isEmpty {
            items.append(DetailFact(title: "Озвучка", value: translation))
        }

        return items
    }

    private var seasonName: String? {
        switch anime.season {
        case 1: return "Зима"
        case 2: return "Весна"
        case 3: return "Лето"
        case 4: return "Осень"
        default: return nil
        }
    }

    @ViewBuilder
    private var factsSection: some View {
        if !facts.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Характеристики")

                VStack(spacing: 0) {
                    ForEach(facts) { fact in
                        HStack(alignment: .top, spacing: 12) {
                            Text(fact.title)
                                .font(.system(size: 12, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)

                            Spacer(minLength: 12)

                            Text(fact.value)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(Theme.textPrimary)
                                .multilineTextAlignment(.trailing)
                        }
                        .padding(.vertical, 10)

                        if fact.id != facts.last?.id {
                            Rectangle()
                                .fill(Theme.stroke)
                                .frame(height: 1)
                        }
                    }
                }
                .padding(.horizontal, 14)
                .surfaceCard(cornerRadius: 16)
                .padding(.horizontal, 20)
            }
        }
    }

    // MARK: - Genres

    @ViewBuilder
    private var genresSection: some View {
        let genres = anime.genres ?? []
        if !genres.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Жанры")

                FlowLayout(spacing: 8, lineSpacing: 8) {
                    ForEach(genres) { genre in
                        Text(genre.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 7)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Theme.surface)
                            )
                            .overlay(
                                Capsule(style: .continuous)
                                    .stroke(Theme.stroke, lineWidth: 1)
                            )
                    }
                }
            }
            .padding(.horizontal, 20)
        }
    }

    // MARK: - Episodes

    @ViewBuilder
    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text("Серии")
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)

                if let count = viewModel.episodesCount, count > 0 {
                    Text("\(count)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Theme.textTertiary)
                }

                Spacer()

                if !viewModel.videos.isEmpty {
                    let variants = viewModel.groups.count
                    Text("\(variants) \(Formatters.plural(variants, one: "вариант", few: "варианта", many: "вариантов"))")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .padding(.horizontal, 20)

            if viewModel.isLoadingVideos && viewModel.videos.isEmpty {
                HStack {
                    Spacer()
                    ProgressView()
                        .tint(Theme.accent)
                    Spacer()
                }
                .padding(.vertical, 24)
            } else if let message = viewModel.videosError, viewModel.videos.isEmpty {
                InlineErrorView(message: message) {
                    Task { await viewModel.retryVideos() }
                }
                .padding(.horizontal, 20)
            } else if viewModel.videos.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "play.slash")
                        .foregroundStyle(Theme.textTertiary)
                    Text("Серии пока не добавлены. Попробуйте позже.")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
                .padding(14)
                .surfaceCard(cornerRadius: 14)
                .padding(.horizontal, 20)
            } else {
                if viewModel.groups.count > 1 {
                    translationSelector
                }

                if let group = viewModel.selectedGroup {
                    episodeGrid(for: group)
                }
            }
        }
    }

    private var translationSelector: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(viewModel.groups) { group in
                    let isSelected = viewModel.selectedGroup?.id == group.id

                    Button {
                        viewModel.selectGroup(group)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(group.dubbing)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(isSelected ? Theme.background : Theme.textPrimary)
                                .lineLimit(1)

                            Text(group.player)
                                .font(.system(size: 9, weight: .medium))
                                .foregroundStyle(isSelected ? Theme.background.opacity(0.65) : Theme.textTertiary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(isSelected ? Theme.accent : Theme.surface)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func episodeGrid(for group: VideoGroup) -> some View {
        let lastVideoID = library.lastEpisode(for: anime.id)?.videoID

        return LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5),
            spacing: 8
        ) {
            ForEach(group.videos) { video in
                let isWatched = library.isEpisodeWatched(
                    animeID: anime.id,
                    episodeNumber: video.episodeNumber ?? 0
                )
                let isLastWatched = video.videoID == lastVideoID

                Button {
                    playbackRequest = PlaybackRequest(videoID: video.videoID)
                } label: {
                    ZStack(alignment: .topTrailing) {
                        Text(episodeLabel(for: video))
                            .font(.system(size: 13, weight: .semibold, design: .rounded))
                            .foregroundStyle(isLastWatched ? Theme.accent : Theme.textPrimary)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)

                        if isWatched {
                            Image(systemName: "checkmark")
                                .font(.system(size: 7, weight: .black))
                                .foregroundStyle(Theme.background)
                                .frame(width: 13, height: 13)
                                .background(Circle().fill(Theme.success))
                                .padding(4)
                        }
                    }
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isLastWatched ? Theme.accent.opacity(0.12) : Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isLastWatched ? Theme.accent.opacity(0.7) : Theme.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 20)
    }

    private func episodeLabel(for video: Video) -> String {
        if let number = video.episodeNumber {
            return String(number)
        }
        if let number = video.number?.trimmed, !number.isEmpty {
            return number
        }
        return "•"
    }

    // MARK: - Recommendations

    @ViewBuilder
    private var recommendationsSection: some View {
        if !viewModel.recommendations.isEmpty {
            VStack(alignment: .leading, spacing: 12) {
                SectionHeader(title: "Похожее", subtitle: "Вам может понравиться")

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 12) {
                        ForEach(viewModel.recommendations.prefix(12)) { item in
                            NavigationLink {
                                AnimeDetailView(anime: item)
                            } label: {
                                AnimePosterCard(anime: item, width: 128)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 20)
                }
            }
        }
    }

    // MARK: - Footer

    @ViewBuilder
    private var sourceFooter: some View {
        if let url = anime.siteURL {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Открыть страницу на yummyani.me")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 21, weight: .bold, design: .rounded))
            .foregroundStyle(Theme.textPrimary)
    }
}

private struct DetailFact: Identifiable {
    let title: String
    let value: String

    var id: String { title }
}

private struct PlaybackRequest: Identifiable {
    let id = UUID()
    let videoID: Int?
}
