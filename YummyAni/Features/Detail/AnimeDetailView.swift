import Foundation
import SwiftUI
import UIKit

struct AnimeDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var account: AccountStore
    @EnvironmentObject private var navigation: AppNavigation
    @StateObject private var viewModel: AnimeDetailViewModel
    @State private var descriptionExpanded = false
    @State private var playbackRequest: PlaybackRequest?
    @State private var ambientColor: Color = Theme.brand

    init(anime: Anime) {
        _viewModel = StateObject(wrappedValue: AnimeDetailViewModel(anime: anime))
    }

    private var anime: Anime { viewModel.anime }

    private var isFavorite: Bool {
        library.isFavorite(anime.id)
    }

    private var currentList: AnimeListKind? {
        library.listKind(for: anime.id)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                hero

                VStack(spacing: 10) {
                    actionRow
                    listStatusBar
                }

                if let message = viewModel.errorMessage {
                    InlineErrorView(message: message) {
                        Task { await viewModel.refresh() }
                    }
                    .padding(.horizontal, Theme.contentPadding)
                }

                descriptionSection
                externalRatingsSection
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
        .toolbar(.visible, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Menu {
                        listMenuItems
                    } label: {
                        Label(
                            currentList.map { "Список: \($0.title)" } ?? "Добавить в список",
                            systemImage: currentList?.icon ?? "plus.square.on.square"
                        )
                    }

                    Button {
                        toggleFavorite()
                    } label: {
                        Label(
                            isFavorite ? "Убрать из любимых" : "В любимое",
                            systemImage: isFavorite ? "heart.slash" : "heart"
                        )
                    }

                    if let siteURL = anime.siteURL {
                        Link(destination: siteURL) {
                            Label("Открыть на сайте", systemImage: "safari")
                        }
                    }

                    Button {
                        UIPasteboard.general.string = "yummyani://anime/\(anime.id)"
                    } label: {
                        Label("Скопировать ссылку приложения", systemImage: "link")
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 17, weight: .semibold))
                }
            }
        }
        .task {
            await viewModel.loadIfNeeded(
                preferredVideoID: library.lastEpisode(for: anime.id)?.videoID
            )
        }
        .refreshable {
            await viewModel.refresh(
                preferredVideoID: library.lastEpisode(for: anime.id)?.videoID
            )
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
            RemoteImage(url: anime.poster?.largeURL) { extracted in
                withAnimation(.easeInOut(duration: 0.45)) {
                    ambientColor = extracted
                }
            }
            .frame(height: 456)
            .blur(radius: 34)
            .scaleEffect(1.28)
            .overlay(Color.black.opacity(0.38))

            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.50), location: 0.0),
                    .init(color: ambientColor.opacity(0.18), location: 0.34),
                    .init(color: Theme.background.opacity(0.58), location: 0.64),
                    .init(color: Theme.background.opacity(0.94), location: 0.88),
                    .init(color: Theme.background, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 16) {
                RemoteImage(url: anime.poster?.largeURL)
                    .frame(width: 118, height: 176)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.white.opacity(0.20), lineWidth: 1)
                    )
                    .shadow(color: ambientColor.opacity(0.45), radius: 22, y: 10)

                VStack(alignment: .leading, spacing: 7) {
                    if let status = anime.statusText, let alias = anime.animeStatus?.alias {
                        Text(alias == "ongoing" ? "Онгоинг" : status)
                            .font(.app(10.5, weight: .bold))
                            .foregroundStyle(alias == "ongoing" ? Color.white : Theme.textPrimary)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(alias == "ongoing" ? Theme.brand : Color.white.opacity(0.14))
                            )
                    }

                    Text(anime.title)
                        .font(.app(24, weight: .heavy))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(4)
                        .multilineTextAlignment(.leading)
                        .shadow(color: .black.opacity(0.35), radius: 10, y: 3)

                    if let original = anime.originalTitle {
                        Text(original)
                            .font(.app(11, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    if !metaLine.isEmpty {
                        Text(metaLine)
                            .font(.app(11, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }

                    if let rating = anime.ratingText {
                        HStack(spacing: 5) {
                            Image(systemName: "star.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Theme.gold)
                            Text(rating)
                                .font(.app(13, weight: .bold))
                                .foregroundStyle(Theme.textPrimary)

                            if let counters = anime.rating?.counters, counters > 0 {
                                Text("\(Formatters.groupedNumber(counters)) оценок")
                                    .font(.app(10, weight: .medium))
                                    .foregroundStyle(Theme.textTertiary)
                            }
                        }
                    }
                }
                .padding(.bottom, 2)

                Spacer(minLength: 0)
            }
            .padding(.horizontal, Theme.contentPadding)
            .padding(.bottom, 16)
        }
        .frame(height: 456)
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
                            .tint(Theme.onAccent)
                    } else {
                        Image(systemName: "play.fill")
                            .font(.system(size: 13, weight: .bold))
                        Text(watchButtonTitle)
                            .font(.app(14, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.72)
                    }
                }
                .foregroundStyle(Theme.onAccent)
                .frame(maxWidth: .infinity)
                .frame(height: 48)
                .background(Capsule().fill(Theme.accentGradient))
                .accentGlow(radius: 16, intensity: 0.34)
                .opacity(viewModel.videos.isEmpty && !viewModel.isLoadingVideos ? 0.55 : 1)
            }
            .buttonStyle(.plain)
            .disabled(viewModel.videos.isEmpty)

            Button(action: toggleFavorite) {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(isFavorite ? Theme.brand : Theme.textPrimary)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Theme.surface))
                    .overlay(
                        Circle()
                            .stroke(isFavorite ? Theme.brand.opacity(0.65) : Theme.stroke, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            if let siteURL = anime.siteURL {
                Link(destination: siteURL) {
                    Image(systemName: "safari")
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                        .frame(width: 48, height: 48)
                        .background(Circle().fill(Theme.surface))
                        .overlay(Circle().stroke(Theme.stroke, lineWidth: 1))
                }
            }
        }
        .padding(.horizontal, Theme.contentPadding)
    }

    private var listStatusBar: some View {
        Menu {
            listMenuItems
        } label: {
            HStack(spacing: 10) {
                Image(systemName: currentList?.icon ?? "plus.square.on.square")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(currentList != nil ? Theme.brand : Theme.textSecondary)
                    .frame(width: 24)

                VStack(alignment: .leading, spacing: 1) {
                    Text(currentList?.title ?? "Добавить в список")
                        .font(.app(13, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)

                    Text(currentList != nil ? "Список просмотра · нажмите, чтобы изменить" : "Смотрю, В планах, Просмотрено и другие")
                        .font(.app(10.5, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 10.5, weight: .bold))
                    .foregroundStyle(currentList != nil ? Theme.brand : Theme.textTertiary)
            }
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .fill(currentList != nil ? Theme.brand.opacity(0.10) : Theme.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous)
                    .stroke(currentList != nil ? Theme.brand.opacity(0.55) : Theme.stroke, lineWidth: 1)
            )
        }
        .padding(.horizontal, Theme.contentPadding)
    }

    @ViewBuilder
    private var listMenuItems: some View {
        ForEach(AnimeListKind.allCases) { kind in
            Button {
                selectList(kind)
            } label: {
                if currentList == kind {
                    Label(kind.title, systemImage: "checkmark")
                } else {
                    Label(kind.title, systemImage: kind.icon)
                }
            }
        }

        if currentList != nil {
            Divider()
            Button(role: .destructive) {
                selectList(nil)
            } label: {
                Label("Убрать из списка", systemImage: "trash")
            }
        }
    }

    private func toggleFavorite() {
        let newValue = library.toggleFavorite(anime)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard account.hasSession else { return }

        Task {
            await account.saveFavoriteChange(
                animeID: anime.id,
                isFavorite: newValue,
                library: library
            )
        }
    }

    private func selectList(_ list: AnimeListKind?) {
        let next = currentList == list ? nil : list
        library.setList(next, for: anime)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        guard account.hasSession else { return }

        Task {
            await account.saveListChange(
                animeID: anime.id,
                list: next,
                library: library
            )
        }
    }

    private var selectedGroupVideos: [Video] {
        viewModel.selectedGroup?.videos ?? viewModel.videos
    }

    private var watchButtonTitle: String {
        if let time = resumeTimeLabel {
            return "Продолжить с \(time)"
        }
        if nextVideoInSelectedGroup != nil {
            return "Следующая серия"
        }
        return "Смотреть"
    }

    private var resumeTimeLabel: String? {
        guard let entry = library.lastEpisode(for: anime.id),
              selectedGroupVideos.contains(where: { $0.videoID == entry.videoID }),
              let seconds = entry.resumeSeconds else {
            return nil
        }
        return Formatters.playbackTime(seconds)
    }

    private var nextVideoInSelectedGroup: Video? {
        guard let entry = library.lastEpisode(for: anime.id),
              entry.isFinished else {
            return nil
        }

        let groupVideos = selectedGroupVideos
        if let index = groupVideos.firstIndex(where: { $0.videoID == entry.videoID }),
           index + 1 < groupVideos.count {
            return groupVideos[index + 1]
        }

        return groupVideos.first(where: { ($0.episodeNumber ?? 0) > entry.episodeNumber })
    }

    private var playbackStartVideoID: Int? {
        if let next = nextVideoInSelectedGroup {
            return next.videoID
        }

        let groupVideos = selectedGroupVideos
        guard let entry = library.lastEpisode(for: anime.id) else {
            return groupVideos.first?.videoID
        }

        if groupVideos.contains(where: { $0.videoID == entry.videoID }) {
            return entry.videoID
        }

        return groupVideos.first(where: { $0.episodeNumber == entry.episodeNumber })?.videoID
            ?? groupVideos.first?.videoID
    }

    private func startWatching() {
        guard !viewModel.videos.isEmpty else { return }
        playbackRequest = PlaybackRequest(videoID: playbackStartVideoID)
    }

    // MARK: - Description

    @ViewBuilder
    private var descriptionSection: some View {
        let text = anime.description?.cleanedHTML ?? ""
        if !text.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Описание")

                Text(text)
                    .font(.app(13, weight: .regular))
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
                        Text(descriptionExpanded ? "СВЕРНУТЬ" : "ЧИТАТЬ ДАЛЬШЕ")
                            .font(.app(9, weight: .bold))
                            .tracking(0.5)
                            .foregroundStyle(Theme.brand)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    // MARK: - External Ratings

    private var externalRatings: [(title: String, value: String)] {
        guard let r = anime.rating else { return [] }
        var result: [(String, String)] = []
        if let val = Formatters.rating(r.shikimoriRating) { result.append(("Shikimori", val)) }
        if let val = Formatters.rating(r.myanimelistRating) { result.append(("MAL", val)) }
        if let val = Formatters.rating(r.kpRating) { result.append(("Кинопоиск", val)) }
        if let val = Formatters.rating(r.anidubRating) { result.append(("AniDub", val)) }
        if let val = Formatters.rating(r.worldartRating) { result.append(("WorldArt", val)) }
        return result
    }

    @ViewBuilder
    private var externalRatingsSection: some View {
        let items = externalRatings
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 10) {
                sectionTitle("Оценки на площадках")
                    .padding(.horizontal, Theme.contentPadding)

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(items, id: \.title) { item in
                            HStack(spacing: 6) {
                                Text(item.title)
                                    .font(.app(11.5, weight: .medium))
                                    .foregroundStyle(Theme.textSecondary)
                                Text(item.value)
                                    .font(.app(12.5, weight: .bold))
                                    .foregroundStyle(Theme.gold)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .surfaceCard(cornerRadius: 10)
                        }
                    }
                    .padding(.horizontal, Theme.contentPadding)
                }
            }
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
                                .font(.app(12, weight: .medium))
                                .foregroundStyle(Theme.textTertiary)

                            Spacer(minLength: 12)

                            Text(fact.value)
                                .font(.app(12, weight: .semibold))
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
                .padding(.horizontal, 12)
                .surfaceCard()
                .padding(.horizontal, Theme.contentPadding)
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
                        let param = genreQueryHref(for: genre)
                        Button {
                            guard let param else { return }
                            navigation.openCatalog(genreHref: param)
                            dismiss()
                        } label: {
                            HStack(spacing: 4) {
                                Text(genre.title)
                                    .font(.app(12, weight: .semibold))
                                if param != nil {
                                    Image(systemName: "chevron.right")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundStyle(Theme.textTertiary)
                                }
                            }
                            .foregroundStyle(Theme.textPrimary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(Theme.surface))
                            .overlay(Capsule().stroke(Theme.stroke, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .disabled(param == nil)
                    }
                }
            }
            .padding(.horizontal, Theme.contentPadding)
        }
    }

    private func genreQueryHref(for genre: Genre) -> String? {
        if let alias = genre.alias?.trimmed, !alias.isEmpty {
            return alias
        }
        if let last = genre.url?.split(separator: "/").last.map(String.init), !last.isEmpty {
            return last
        }
        if let id = genre.genreID {
            return String(id)
        }
        return nil
    }

    // MARK: - Episodes

    @ViewBuilder
    private var episodesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center, spacing: 8) {
                Text("Серии")
                    .font(.app(18, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

                if let count = viewModel.episodesCount, count > 0 {
                    Text("\(count)")
                        .font(.app(11.5, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Theme.brand.opacity(0.14)))
                }

                Spacer()

                if !viewModel.videos.isEmpty {
                    let variants = viewModel.groups.count
                    Text("\(variants) \(Formatters.plural(variants, one: "вариант", few: "варианта", many: "вариантов"))")
                        .font(.app(11.5, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            .padding(.horizontal, Theme.contentPadding)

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
                .padding(.horizontal, Theme.contentPadding)
            } else if viewModel.videos.isEmpty {
                HStack(spacing: 10) {
                    Image(systemName: "play.slash")
                        .foregroundStyle(Theme.textTertiary)
                    Text("Серии пока не добавлены. Попробуйте позже.")
                        .font(.app(12, weight: .medium))
                        .foregroundStyle(Theme.textSecondary)
                    Spacer()
                }
                .padding(12)
                .surfaceCard()
                .padding(.horizontal, Theme.contentPadding)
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
                                .font(.app(12.5, weight: .semibold))
                                .foregroundStyle(isSelected ? Color.white : Theme.textPrimary)
                                .lineLimit(1)

                            Text(group.player)
                                .font(.app(10, weight: .medium))
                                .foregroundStyle(isSelected ? Color.white.opacity(0.75) : Theme.textTertiary)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .fill(isSelected ? Theme.brand : Theme.surface)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .stroke(isSelected ? Color.clear : Theme.stroke, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Theme.contentPadding)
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
                            .font(.app(12, weight: .semibold))
                            .foregroundStyle(isLastWatched ? Theme.brand : Theme.textPrimary)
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
                            .fill(isLastWatched ? Theme.brand.opacity(0.14) : Theme.surface)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .stroke(isLastWatched ? Theme.brand.opacity(0.7) : Theme.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.contentPadding)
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
                    LazyHStack(alignment: .top, spacing: 10) {
                        ForEach(viewModel.recommendations.prefix(12)) { item in
                            NavigationLink(value: AppRoute.anime(item)) {
                                AnimePosterCard(
                                    anime: item,
                                    width: 126,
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

    // MARK: - Footer

    @ViewBuilder
    private var sourceFooter: some View {
        if let url = anime.siteURL {
            Link(destination: url) {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.up.right.square")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Открыть страницу на yummyani.me")
                        .font(.app(11.5, weight: .semibold))
                }
                .foregroundStyle(Theme.textTertiary)
                .frame(maxWidth: .infinity)
                .padding(.top, 8)
            }
        }
    }

    private func sectionTitle(_ title: String) -> some View {
        Text(title)
            .font(.app(17, weight: .bold))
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
