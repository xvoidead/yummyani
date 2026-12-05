import SwiftUI

// MARK: - Headers

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.app(18, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)

                if let subtitle {
                    Text(subtitle)
                        .font(.app(12, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(action: action) {
                    HStack(spacing: 4) {
                        Text(actionTitle)
                            .font(.app(12, weight: .semibold))
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(Theme.brand)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(Theme.brand.opacity(0.12)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.contentPadding)
    }
}

struct SiteSectionBar: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(spacing: 8) {
            Capsule()
                .fill(Theme.brand)
                .frame(width: 4, height: 16)

            Text(title)
                .font(.app(15, weight: .bold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.app(12, weight: .semibold))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
            }
        }
    }
}

// MARK: - Badges & Chips

struct RatingBadge: View {
    let value: String
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: compact ? 8.5 : 10, weight: .bold))
                .foregroundStyle(Color(hex: 0x261700))
            Text(value)
                .font(.app(compact ? 10.5 : 12, weight: .bold))
                .foregroundStyle(Color(hex: 0x1A1100))
        }
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 3 : 4)
        .background(
            Capsule()
                .fill(Theme.ratingGradient)
        )
    }
}

struct MetaChip: View {
    let text: String
    var icon: String? = nil
    var tint: Color = Theme.textSecondary

    var body: some View {
        HStack(spacing: 4) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
            }
            Text(text)
                .font(.app(11, weight: .semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule()
                .fill(Theme.surfaceRaised)
        )
        .overlay(
            Capsule()
                .stroke(Theme.stroke, lineWidth: 1)
        )
    }
}

struct FilterChip: View {
    let title: String
    var icon: String? = nil
    let isSelected: Bool
    var tone: Color = Theme.brand
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 10.5, weight: .semibold))
                }
                Text(title)
                    .font(.app(12, weight: .semibold))
                    .lineLimit(1)
            }
            .foregroundStyle(isSelected ? Color.white : Theme.textSecondary)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                Capsule()
                    .fill(isSelected ? tone : Theme.surfaceRaised)
            )
            .overlay(
                Capsule()
                    .stroke(isSelected ? Color.clear : Theme.stroke, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .shadow(color: isSelected ? tone.opacity(0.28) : Color.clear, radius: 8, y: 3)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Posters & Cards

struct PosterArtwork: View {
    let anime: Anime
    var showRating = true
    var listKind: AnimeListKind? = nil
    var isFavorite = false

    var body: some View {
        Color.clear
            .aspectRatio(2.0 / 3.0, contentMode: .fit)
            .overlay {
                RemoteImage(url: anime.poster?.cardURL)
            }
            .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                    .stroke(Theme.stroke, lineWidth: 1)
            }
            .overlay(alignment: .topLeading) {
                if let listKind {
                    Image(systemName: listKind.icon)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color.white)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.black.opacity(0.75)))
                        .overlay(Circle().stroke(Theme.brand.opacity(0.65), lineWidth: 1))
                        .padding(6)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isFavorite {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(Theme.brand)
                        .frame(width: 22, height: 22)
                        .background(Circle().fill(Color.black.opacity(0.75)))
                        .padding(6)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if showRating, let rating = anime.ratingText {
                    RatingBadge(value: rating, compact: true)
                        .padding(6)
                }
            }
    }
}

struct AnimePosterCard: View {
    let anime: Anime
    var width: CGFloat? = nil
    var listKind: AnimeListKind? = nil
    var isFavorite = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            PosterArtwork(
                anime: anime,
                listKind: listKind,
                isFavorite: isFavorite
            )

            VStack(alignment: .leading, spacing: 2) {
                Text(anime.title)
                    .font(.app(12, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit2Fixed()

                if !anime.listSubtitle.isEmpty {
                    Text(anime.listSubtitle)
                        .font(.app(10.5, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct AnimeListRowCard: View {
    let anime: Anime
    var listKind: AnimeListKind? = nil
    var isFavorite = false

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            RemoteImage(url: anime.poster?.cardURL)
                .frame(width: 78, height: 112)
                .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .overlay(alignment: .bottomLeading) {
                    if let rating = anime.ratingText {
                        RatingBadge(value: rating, compact: true)
                            .padding(5)
                    }
                }

            VStack(alignment: .leading, spacing: 5) {
                HStack(alignment: .top, spacing: 6) {
                    Text(anime.title)
                        .font(.app(14, weight: .bold))
                        .foregroundStyle(Theme.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 4)

                    if isFavorite {
                        Image(systemName: "heart.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(Theme.brand)
                            .padding(.top, 2)
                    }
                }

                HStack(spacing: 6) {
                    if !anime.listSubtitle.isEmpty {
                        Text(anime.listSubtitle)
                            .font(.app(11.5, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                    if let episodes = anime.episodesText {
                        Text("· \(episodes)")
                            .font(.app(11.5, weight: .medium))
                            .foregroundStyle(Theme.textTertiary)
                    }
                }
                .lineLimit(1)

                if let genres = anime.genres, !genres.isEmpty {
                    Text(genres.prefix(3).map(\.title).joined(separator: " · "))
                        .font(.app(11, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)
                }

                if let description = anime.description?.cleanedHTML.nilIfEmpty {
                    Text(description)
                        .font(.app(11.5, weight: .regular))
                        .foregroundStyle(Theme.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                if let listKind {
                    HStack(spacing: 4) {
                        Image(systemName: listKind.icon)
                            .font(.system(size: 10, weight: .semibold))
                        Text(listKind.title)
                            .font(.app(10.5, weight: .semibold))
                    }
                    .foregroundStyle(Theme.brand)
                    .padding(.top, 1)
                }
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .surfaceCard(cornerRadius: Theme.cardRadius)
    }
}

struct FeaturedCard: View {
    let anime: Anime
    var listKind: AnimeListKind? = nil
    var onAccentColor: ((Color) -> Void)? = nil

    @State private var accentColor: Color = Theme.brand

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: anime.poster?.largeURL) { extracted in
                accentColor = extracted
                onAccentColor?(extracted)
            }
            .frame(height: 430)

            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.45), location: 0.0),
                    .init(color: .clear, location: 0.25),
                    .init(color: accentColor.opacity(0.16), location: 0.52),
                    .init(color: Theme.background.opacity(0.84), location: 0.80),
                    .init(color: Theme.background.opacity(0.98), location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .center) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 10, weight: .bold))
                        Text("В тренде")
                            .font(.app(11, weight: .bold))
                    }
                    .foregroundStyle(Color.white)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 6)
                    .background(Capsule().fill(.ultraThinMaterial))
                    .overlay(Capsule().stroke(Color.white.opacity(0.22), lineWidth: 1))

                    Spacer()

                    if let rating = anime.ratingText {
                        RatingBadge(value: rating)
                    }
                }

                Spacer(minLength: 10)

                Text(anime.title)
                    .font(.app(24, weight: .heavy))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .shadow(color: .black.opacity(0.55), radius: 12, y: 4)

                HStack(spacing: 6) {
                    if let year = anime.yearText {
                        cinemaMetaPill(year)
                    }
                    if let type = anime.typeName {
                        cinemaMetaPill(type)
                    }
                    if let episodes = anime.episodesText {
                        cinemaMetaPill(episodes)
                    }
                }

                HStack(spacing: 10) {
                    HStack(spacing: 7) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 11, weight: .bold))
                        Text("Смотреть")
                            .font(.app(13.5, weight: .bold))
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 11)
                    .background(Capsule().fill(Theme.accentGradient))
                    .accentGlow(radius: 16, intensity: 0.35)

                    if let listKind {
                        HStack(spacing: 5) {
                            Image(systemName: listKind.icon)
                                .font(.system(size: 11, weight: .semibold))
                            Text(listKind.title)
                                .font(.app(12, weight: .semibold))
                        }
                        .foregroundStyle(Theme.textPrimary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(.ultraThinMaterial))
                        .overlay(Capsule().stroke(Color.white.opacity(0.18), lineWidth: 1))
                    } else if let genre = anime.genres?.first?.title {
                        Text(genre)
                            .font(.app(12, weight: .semibold))
                            .foregroundStyle(Theme.textSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .padding(18)
        }
        .frame(height: 430)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(
                    LinearGradient(
                        colors: [Color.white.opacity(0.24), Color.white.opacity(0.06)],
                        startPoint: .top,
                        endPoint: .bottom
                    ),
                    lineWidth: 1
                )
        }
        .shadow(color: accentColor.opacity(0.22), radius: 26, y: 10)
        .contentShape(Rectangle())
    }

    private func cinemaMetaPill(_ text: String) -> some View {
        Text(text)
            .font(.app(11, weight: .semibold))
            .foregroundStyle(Color.white.opacity(0.92))
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(Color.black.opacity(0.45)))
            .overlay(Capsule().stroke(Color.white.opacity(0.16), lineWidth: 1))
    }
}

/// Широкая карточка Apple TV+ для онгоингов на Главной.
struct CinemaWideCard: View {
    let anime: Anime
    var listKind: AnimeListKind? = nil
    var isFavorite = false

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: anime.poster?.largeURL ?? anime.poster?.cardURL)
                .frame(width: 236, height: 142)
                .blur(radius: 16)
                .scaleEffect(1.2)
                .overlay(Color.black.opacity(0.45))

            LinearGradient(
                colors: [Color.clear, Color.black.opacity(0.85)],
                startPoint: .top,
                endPoint: .bottom
            )

            HStack(alignment: .bottom, spacing: 11) {
                RemoteImage(url: anime.poster?.cardURL)
                    .frame(width: 68, height: 98)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(Color.white.opacity(0.18), lineWidth: 1)
                    )
                    .shadow(color: .black.opacity(0.4), radius: 8, y: 4)

                VStack(alignment: .leading, spacing: 4) {
                    if let episodes = anime.episodesText {
                        Text(episodes)
                            .font(.app(10.5, weight: .bold))
                            .foregroundStyle(Theme.brand)
                            .lineLimit(1)
                    }

                    Text(anime.title)
                        .font(.app(13, weight: .bold))
                        .foregroundStyle(Color.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    HStack(spacing: 6) {
                        if let rating = anime.ratingText {
                            HStack(spacing: 3) {
                                Image(systemName: "star.fill")
                                    .font(.system(size: 9))
                                    .foregroundStyle(Theme.gold)
                                Text(rating)
                                    .font(.app(10.5, weight: .bold))
                                    .foregroundStyle(Color.white.opacity(0.9))
                            }
                        }

                        if let listKind {
                            Image(systemName: listKind.icon)
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.brand)
                        }

                        if isFavorite {
                            Image(systemName: "heart.fill")
                                .font(.system(size: 10))
                                .foregroundStyle(Theme.brand)
                        }
                    }
                }
                Spacer(minLength: 0)
            }
            .padding(12)
        }
        .frame(width: 236, height: 142)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Theme.strokeStrong, lineWidth: 1)
        )
    }
}

struct ContinueWatchingCard: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 10) {
            RemoteImage(url: entry.posterRemoteURL)
                .frame(width: 58, height: 82)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )

            VStack(alignment: .leading, spacing: 5) {
                Text(entry.title)
                    .font(.app(12.5, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text(progressLabel)
                    .font(.app(10.5, weight: .semibold))
                    .foregroundStyle(entry.isFinished ? Theme.textTertiary : Theme.brand)
                    .lineLimit(1)

                if entry.progressFraction > 0 {
                    PlaybackProgressBar(progress: entry.progressFraction)
                }

                Text(Formatters.relativeDayTitle(for: entry.updatedAt))
                    .font(.app(10, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundStyle(Theme.brand)
        }
        .padding(10)
        .frame(width: 272, alignment: .leading)
        .surfaceCard(cornerRadius: Theme.cardRadius)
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

struct PlaybackProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.strokeStrong)

                Capsule()
                    .fill(Theme.brand)
                    .frame(width: proxy.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 3.5)
        .accessibilityHidden(true)
    }
}

// MARK: - States

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(Theme.brand)

            Text("Не удалось загрузить")
                .font(.app(16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)

            Text(message)
                .font(.app(13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)

            Button(action: retry) {
                Text("Повторить")
                    .font(.app(13, weight: .bold))
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Capsule().fill(Theme.accentGradient))
                    .accentGlow(radius: 12, intensity: 0.28)
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .padding(24)
        .frame(maxWidth: .infinity)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(Theme.textTertiary)

            Text(title)
                .font(.app(16, weight: .bold))
                .foregroundStyle(Theme.textPrimary)

            Text(message)
                .font(.app(13, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

struct PosterSkeleton: View {
    @State private var pulsing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                .fill(Theme.surface)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)

            VStack(alignment: .leading, spacing: 5) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Theme.surface)
                    .frame(height: 11)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(Theme.surface)
                    .frame(width: 66, height: 9)
            }
        }
        .opacity(pulsing ? 0.5 : 1.0)
        .onAppear {
            withAnimation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true)) {
                pulsing = true
            }
        }
    }
}

struct InlineErrorView: View {
    let message: String
    var retry: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(Theme.brand)

            Text(message)
                .font(.app(12, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            if let retry {
                Button(action: retry) {
                    Text("Повторить")
                        .font(.app(11.5, weight: .bold))
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .surfaceCard(cornerRadius: 10)
    }
}

// MARK: - Site chrome

struct SiteLogo: View {
    var body: some View {
        HStack(spacing: 10) {
            Image("BrandMark")
                .resizable()
                .aspectRatio(contentMode: .fill)
                .frame(width: 34, height: 34)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .stroke(Color.white.opacity(0.18), lineWidth: 1)
                )
                .shadow(color: Theme.brand.opacity(0.28), radius: 8, y: 2)

            HStack(spacing: 0) {
                Text("Yummy")
                    .foregroundStyle(Theme.textPrimary)
                Text("Anime")
                    .foregroundStyle(Theme.brand)
            }
            .font(.app(20, weight: .bold))
            .tracking(-0.4)
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("YummyAnime")
    }
}

struct SiteTopBar: View {
    @EnvironmentObject private var account: AccountStore

    let onAccountTap: () -> Void
    let onSearchTap: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            SiteLogo()

            Spacer(minLength: 8)

            Button(action: onSearchTap) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.textPrimary)
                    Text("Поиск")
                        .font(.app(13, weight: .semibold))
                        .foregroundStyle(Theme.textSecondary)
                }
                .padding(.horizontal, 13)
                .frame(height: 36)
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.white.opacity(0.12), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Поиск в каталоге")

            Button(action: onAccountTap) {
                accountButton
            }
            .buttonStyle(.plain)
            .accessibilityLabel(account.profile == nil ? "Войти в аккаунт" : "Открыть профиль")
        }
        .padding(.horizontal, Theme.contentPadding)
        .padding(.vertical, 10)
        .background(
            ZStack(alignment: .bottom) {
                Rectangle()
                    .fill(.ultraThinMaterial)
                    .overlay(
                        LinearGradient(
                            colors: [Color.black.opacity(0.62), Color.black.opacity(0.28)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .ignoresSafeArea(edges: .top)

                Rectangle()
                    .fill(Color.white.opacity(0.06))
                    .frame(height: 0.5)
            }
        )
    }

    @ViewBuilder
    private var accountButton: some View {
        if let profile = account.profile {
            if let avatar = account.avatarDisplayURL {
                RemoteImage(url: avatar)
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(Theme.brand.opacity(0.85), lineWidth: 1.5))
            } else {
                Text(profile.initials)
                    .font(.app(12.5, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
                    .overlay(Circle().stroke(Theme.brand.opacity(0.85), lineWidth: 1.5))
            }
        } else if account.isRestoring {
            ProgressView()
                .tint(Theme.accent)
                .frame(width: 56, height: 36)
        } else {
            Text("Войти")
                .font(.app(12.5, weight: .bold))
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(Capsule().fill(Theme.accentGradient))
                .accentGlow(radius: 10, intensity: 0.25)
        }
    }
}

/// Переиспользуемое контекстное меню для быстрого добавления в списки с любой карточки.
struct AnimeLibraryContextMenu: View {
    let anime: Anime
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var account: AccountStore

    var body: some View {
        let currentList = library.listKind(for: anime.id)
        let isFav = library.isFavorite(anime.id)

        Menu {
            ForEach(AnimeListKind.allCases) { kind in
                Button {
                    setList(currentList == kind ? nil : kind)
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
                    setList(nil)
                } label: {
                    Label("Убрать из списка", systemImage: "minus.circle")
                }
            }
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
                isFav ? "Убрать из любимых" : "В любимое",
                systemImage: isFav ? "heart.slash" : "heart"
            )
        }
    }

    private func setList(_ list: AnimeListKind?) {
        library.setList(list, for: anime)
        guard account.hasSession else { return }
        Task {
            await account.saveListChange(animeID: anime.id, list: list, library: library)
        }
    }

    private func toggleFavorite() {
        let newValue = library.toggleFavorite(anime)
        guard account.hasSession else { return }
        Task {
            await account.saveFavoriteChange(animeID: anime.id, isFavorite: newValue, library: library)
        }
    }
}
