import SwiftUI

// MARK: - Headers

/// Компактный заголовок внутри контента: красная черта, капс, серый подзаголовок.
struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            Rectangle()
                .fill(Theme.brand)
                .frame(width: 3, height: subtitle == nil ? 18 : 32)
                .shadow(color: Theme.brand.opacity(0.55), radius: 7)

            VStack(alignment: .leading, spacing: 2) {
                Text(title.uppercased())
                    .font(.app(15, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.app(11, weight: .regular))
                        .foregroundStyle(Theme.textTertiary)
                }
            }

            Spacer(minLength: 8)

            if let actionTitle, let action {
                Button {
                    action()
                } label: {
                    Text(actionTitle.uppercased())
                        .font(.app(10, weight: .bold))
                        .tracking(0.6)
                        .foregroundStyle(Theme.textPrimary)
                        .underline()
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, Theme.contentPadding)
    }
}

/// Полноширинная полоса-заголовок, как блоки на сайте: тёмная панель и красная линия.
struct SiteSectionBar: View {
    let title: String
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        ZStack {
            Text(title.uppercased())
                .font(.app(13, weight: .bold))
                .tracking(1.0)
                .foregroundStyle(Theme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.78)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, action == nil ? 12 : 88)

            if let actionTitle, let action {
                HStack {
                    Spacer(minLength: 0)
                    Button {
                        action()
                    } label: {
                        Text(actionTitle.uppercased())
                            .font(.app(9, weight: .bold))
                            .tracking(0.4)
                            .foregroundStyle(Theme.textPrimary)
                            .underline()
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 12)
            }
        }
        .frame(height: 38)
        .frame(maxWidth: .infinity)
        .background(Theme.surface)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Theme.brand)
                .frame(height: 2)
                .shadow(color: Theme.brand.opacity(0.45), radius: 6)
        }
    }
}

// MARK: - Badges

struct RatingBadge: View {
    let value: String
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: compact ? 8 : 10, weight: .bold))
                .foregroundStyle(Color(hex: 0x2A1C00))
            Text(value)
                .font(.app(compact ? 11 : 12, weight: .bold))
                .foregroundStyle(Color(hex: 0x1C1400))
        }
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 3 : 4)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Theme.ratingGradient)
        )
    }
}

struct MetaChip: View {
    let text: String
    var icon: String? = nil
    var tint: Color = Theme.textSecondary

    var body: some View {
        HStack(spacing: 5) {
            if let icon {
                Image(systemName: icon)
                    .font(.system(size: 9, weight: .semibold))
            }
            Text(text.uppercased())
                .font(.app(10, weight: .semibold))
                .tracking(0.3)
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: 3, style: .continuous)
                .fill(Theme.surfaceRaised)
        )
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title.uppercased())
                .font(.app(10, weight: .bold))
                .tracking(0.4)
                .foregroundStyle(isSelected ? Color.white : Theme.textSecondary)
                .lineLimit(1)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(isSelected ? Theme.brand : Theme.surfaceRaised)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(isSelected ? Color.clear : Theme.stroke, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .shadow(color: isSelected ? Theme.brand.opacity(0.34) : Color.clear, radius: 10, y: 3)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Posters

struct PosterArtwork: View {
    let anime: Anime
    var showRating = true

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

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PosterArtwork(anime: anime)

            VStack(alignment: .leading, spacing: 4) {
                Text(anime.title.uppercased())
                    .font(.app(11, weight: .bold))
                    .tracking(0.2)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit2Fixed()

                Text(anime.listSubtitle)
                    .font(.app(9, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceRaised)
        }
        .frame(width: width, alignment: .leading)
        .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}

struct FeaturedCard: View {
    let anime: Anime

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: anime.poster?.largeURL)
                .frame(height: 372)

            LinearGradient(
                stops: [
                    .init(color: Color.black.opacity(0.46), location: 0.0),
                    .init(color: .clear, location: 0.24),
                    .init(color: Theme.background.opacity(0.10), location: 0.46),
                    .init(color: Theme.background.opacity(0.86), location: 0.82),
                    .init(color: Theme.background, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top) {
                    Text("В ТРЕНДЕ")
                        .font(.app(9, weight: .black))
                        .tracking(1.1)
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 5)
                        .background(
                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                .fill(Theme.brand)
                        )

                    Spacer()

                    if let rating = anime.ratingText {
                        RatingBadge(value: rating)
                    }
                }

                Spacer(minLength: 10)

                Text(anime.title.uppercased())
                    .font(.app(24, weight: .heavy))
                    .tracking(0.2)
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .shadow(color: .black.opacity(0.45), radius: 10, y: 3)

                HStack(spacing: 5) {
                    if let year = anime.yearText {
                        MetaChip(text: year)
                    }
                    if let type = anime.typeName {
                        MetaChip(text: type)
                    }
                    if let episodes = anime.episodesText {
                        MetaChip(text: episodes)
                    }
                }

                HStack(spacing: 10) {
                    HStack(spacing: 6) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 10, weight: .bold))
                        Text("СМОТРЕТЬ")
                            .font(.app(12, weight: .bold))
                            .tracking(0.8)
                    }
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.accentGradient)
                    )
                    .accentGlow(radius: 14, intensity: 0.34)

                    if let genre = anime.genres?.first?.title {
                        Text(genre.uppercased())
                            .font(.app(9, weight: .semibold))
                            .tracking(0.4)
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .padding(14)
        }
        .frame(height: 372)
        .clipShape(RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        }
        .contentShape(Rectangle())
    }
}

struct ContinueWatchingCard: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 9) {
            RemoteImage(url: entry.posterRemoteURL)
                .frame(width: 56, height: 78)
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous))

            VStack(alignment: .leading, spacing: 4) {
                Text(entry.title.uppercased())
                    .font(.app(11, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                Text(progressLabel)
                    .font(.app(8.5, weight: .bold))
                    .tracking(0.3)
                    .foregroundStyle(entry.isFinished ? Theme.textTertiary : Theme.brand)
                    .lineLimit(1)

                if entry.progressFraction > 0 {
                    PlaybackProgressBar(progress: entry.progressFraction)
                        .padding(.top, 1)
                }

                Text(Formatters.relativeDayTitle(for: entry.updatedAt).uppercased())
                    .font(.app(8, weight: .regular))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(8)
        .frame(width: 252, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(Theme.surfaceRaised)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(Theme.stroke, lineWidth: 1)
        )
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

struct PlaybackProgressBar: View {
    let progress: Double

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Theme.stroke)

                Capsule()
                    .fill(Theme.brand)
                    .frame(width: proxy.size.width * min(1, max(0, progress)))
            }
        }
        .frame(height: 3)
        .accessibilityHidden(true)
    }
}

// MARK: - States

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Theme.brand)

            Text("НЕ УДАЛОСЬ ЗАГРУЗИТЬ")
                .font(.app(15, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Theme.textPrimary)

            Text(message)
                .font(.app(12, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)

            Button(action: retry) {
                Text("ПОВТОРИТЬ")
                    .font(.app(11, weight: .bold))
                    .tracking(0.7)
                    .foregroundStyle(Theme.onAccent)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 9)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Theme.accent)
                    )
                    .accentGlow(radius: 10, intensity: 0.26)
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
                .font(.system(size: 30, weight: .medium))
                .foregroundStyle(Theme.textTertiary)

            Text(title.uppercased())
                .font(.app(15, weight: .bold))
                .tracking(0.7)
                .foregroundStyle(Theme.textPrimary)

            Text(message)
                .font(.app(12, weight: .regular))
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
        VStack(alignment: .leading, spacing: 0) {
            RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                .fill(Theme.surface)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)

            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.surface)
                    .frame(height: 10)
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(Theme.surface)
                    .frame(width: 62, height: 8)
            }
            .padding(7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surfaceRaised)
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous))
        .opacity(pulsing ? 0.55 : 1.0)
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
        HStack(alignment: .top, spacing: 9) {
            Rectangle()
                .fill(Theme.brand)
                .frame(width: 2)

            Text(message)
                .font(.app(11, weight: .regular))
                .foregroundStyle(Theme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 4)

            if let retry {
                Button {
                    retry()
                } label: {
                    Text("ПОВТОРИТЬ")
                        .font(.app(9, weight: .bold))
                        .tracking(0.4)
                        .foregroundStyle(Theme.brand)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .background(Theme.surfaceRaised)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
    }
}

// MARK: - Site chrome

struct SiteLogo: View {
    var body: some View {
        Image("SiteLogo")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(height: 34)
            .accessibilityLabel("Yummy Anime")
    }
}

/// Верхняя панель главной: логотип, вход/аватар и поиск — как в шапке сайта.
struct SiteTopBar: View {
    @EnvironmentObject private var account: AccountStore

    let onAccountTap: () -> Void
    let onSearchTap: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 10) {
                SiteLogo()

                Spacer(minLength: 8)

                Button(action: onAccountTap) {
                    accountButton
                }
                .buttonStyle(.plain)
                .accessibilityLabel(account.profile == nil ? "Войти в аккаунт" : "Открыть профиль")
            }
            .padding(.horizontal, Theme.contentPadding)
            .padding(.top, 4)
            .padding(.bottom, 9)

            Button(action: onSearchTap) {
                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Theme.brand)

                    Text("НАЙТИ АНИМЕ ПО НАЗВАНИЮ")
                        .font(.app(10, weight: .regular))
                        .tracking(0.7)
                        .foregroundStyle(Theme.textTertiary)
                        .lineLimit(1)

                    Spacer(minLength: 4)

                    Text("КАТАЛОГ")
                        .font(.app(9, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(Theme.brand)
                }
                .padding(.horizontal, 11)
                .frame(height: 38)
                .background(Theme.surface)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .stroke(Theme.stroke, lineWidth: 1)
                )
                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.horizontal, Theme.contentPadding)
            .padding(.bottom, 10)

            Rectangle()
                .fill(Theme.brand)
                .frame(height: 2)
                .shadow(color: Theme.brand.opacity(0.5), radius: 7)
        }
        .background(Theme.background)
    }

    @ViewBuilder
    private var accountButton: some View {
        if let profile = account.profile {
            if let avatar = account.avatarDisplayURL {
                RemoteImage(url: avatar)
                    .frame(width: 32, height: 32)
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(Theme.brand, lineWidth: 1.5)
                    )
            } else {
                Text(profile.initials)
                    .font(.app(12, weight: .bold))
                    .foregroundStyle(Theme.textPrimary)
                    .frame(width: 32, height: 32)
                    .background(Theme.surfaceRaised)
                    .overlay(
                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                            .stroke(Theme.brand, lineWidth: 1.5)
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
            }
        } else if account.isRestoring {
            ProgressView()
                .tint(Theme.accent)
                .frame(width: 64, height: 32)
        } else {
            Text("ВХОД")
                .font(.app(11, weight: .bold))
                .tracking(0.8)
                .foregroundStyle(Theme.onAccent)
                .padding(.horizontal, 14)
                .frame(height: 32)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Theme.accentGradient)
                )
                .accentGlow(radius: 10, intensity: 0.3)
        }
    }
}
