import SwiftUI

struct SectionHeader: View {
    let title: String
    var subtitle: String? = nil
    var actionTitle: String? = nil
    var action: (() -> Void)? = nil

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 21, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Theme.textTertiary)
                }
            }
            Spacer(minLength: 8)
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(.horizontal, 20)
    }
}

struct RatingBadge: View {
    let value: String
    var compact = false

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "star.fill")
                .font(.system(size: compact ? 9 : 11, weight: .bold))
                .foregroundStyle(Theme.gold)
            Text(value)
                .font(.system(size: compact ? 11 : 12, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)
        }
        .padding(.horizontal, compact ? 6 : 8)
        .padding(.vertical, compact ? 3 : 5)
        .background(
            Capsule(style: .continuous)
                .fill(Color.black.opacity(0.62))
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
                    .font(.system(size: 10, weight: .semibold))
            }
            Text(text)
                .font(.system(size: 12, weight: .semibold))
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(
            Capsule(style: .continuous)
                .fill(Color.white.opacity(0.07))
        )
    }
}

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isSelected ? Theme.background : Theme.textSecondary)
                .padding(.horizontal, 13)
                .padding(.vertical, 8)
                .background(
                    Capsule(style: .continuous)
                        .fill(isSelected ? Theme.accent : Theme.surface)
                )
                .overlay(
                    Capsule(style: .continuous)
                        .stroke(isSelected ? Color.clear : Theme.stroke, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}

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
                        .padding(8)
                }
            }
    }
}

struct AnimePosterCard: View {
    let anime: Anime
    var width: CGFloat? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            PosterArtwork(anime: anime)

            Text(anime.title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Theme.textPrimary)
                .lineLimit2Fixed()

            Text(anime.listSubtitle)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(Theme.textTertiary)
                .lineLimit(1)
        }
        .frame(width: width, alignment: .leading)
        .contentShape(Rectangle())
    }
}

struct FeaturedCard: View {
    let anime: Anime

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            RemoteImage(url: anime.poster?.largeURL)

            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.15),
                    .init(color: Theme.background.opacity(0.25), location: 0.45),
                    .init(color: Theme.background.opacity(0.88), location: 0.78),
                    .init(color: Theme.background, location: 1.0)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            LinearGradient(
                colors: [Color.black.opacity(0.55), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 140)
            .frame(maxHeight: .infinity, alignment: .top)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("В ТРЕНДЕ")
                        .font(.system(size: 10, weight: .black, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(Theme.background)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 5)
                        .background(Capsule().fill(Theme.accent))

                    Spacer()

                    if let rating = anime.ratingText {
                        RatingBadge(value: rating)
                    }
                }

                Spacer(minLength: 12)

                Text(anime.title)
                    .font(.system(size: 29, weight: .heavy, design: .rounded))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .shadow(color: .black.opacity(0.35), radius: 12, y: 4)

                HStack(spacing: 6) {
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
                    HStack(spacing: 7) {
                        Image(systemName: "play.fill")
                            .font(.system(size: 12, weight: .bold))
                        Text("Смотреть")
                            .font(.system(size: 14, weight: .bold, design: .rounded))
                    }
                    .foregroundStyle(Theme.textPrimary)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 11)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Theme.accentGradient)
                    )

                    if let genre = anime.genres?.first?.title {
                        Text(genre)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(Theme.textSecondary)
                    }
                }
            }
            .padding(20)
        }
        .frame(height: 470)
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Theme.strokeStrong, lineWidth: 1)
        }
        .contentShape(Rectangle())
    }
}

struct ContinueWatchingCard: View {
    let entry: HistoryEntry

    var body: some View {
        HStack(spacing: 12) {
            RemoteImage(url: entry.posterRemoteURL)
                .frame(width: 62, height: 86)
                .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))

            VStack(alignment: .leading, spacing: 5) {
                Text(entry.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(Theme.textPrimary)
                    .lineLimit(2)

                Text("Серия \(entry.episodeNumber)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Theme.accent)

                Text(Formatters.relativeDayTitle(for: entry.updatedAt))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(width: 268, alignment: .leading)
        .surfaceCard(cornerRadius: 16)
    }
}

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(Theme.accent)

            Text("Не удалось загрузить")
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)

            Button("Повторить", action: retry)
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(Theme.background)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
                .background(Capsule().fill(Theme.accent))
                .padding(.top, 4)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
    }
}

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 34, weight: .medium))
                .foregroundStyle(Theme.textTertiary)

            Text(title)
                .font(.system(size: 19, weight: .bold, design: .rounded))
                .foregroundStyle(Theme.textPrimary)

            Text(message)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
        }
        .padding(32)
        .frame(maxWidth: .infinity)
    }
}

struct PosterSkeleton: View {
    @State private var pulsing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            RoundedRectangle(cornerRadius: Theme.posterRadius, style: .continuous)
                .fill(Theme.surface)
                .aspectRatio(2.0 / 3.0, contentMode: .fit)

            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Theme.surface)
                .frame(height: 12)

            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Theme.surface)
                .frame(width: 62, height: 9)
        }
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
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.accent)
            Text(message)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.textSecondary)
            Spacer(minLength: 4)
            if let retry {
                Button("Повторить", action: retry)
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(Theme.accent)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Theme.surface)
        )
    }
}
