import SwiftUI
import WidgetKit

struct ContinueWatchingEntry: TimelineEntry {
    let date: Date
    let headerTitle: String
    let isTrendingFallback: Bool
    let items: [WidgetAnimeRow]
}

struct ContinueWatchingProvider: TimelineProvider {
    func placeholder(in context: Context) -> ContinueWatchingEntry {
        ContinueWatchingEntry(
            date: Date(),
            headerTitle: "ПРОДОЛЖИТЬ",
            isTrendingFallback: false,
            items: [
                WidgetAnimeRow(
                    id: 21747,
                    title: "Поднятие уровня в одиночку",
                    subtitle: "Серия 9 · с 12:34",
                    progressFraction: 0.54,
                    badgeText: nil,
                    poster: nil
                ),
                WidgetAnimeRow(
                    id: 21748,
                    title: "Провожающая в последний путь Фрирен",
                    subtitle: "Серия 14 · с 04:10",
                    progressFraction: 0.20,
                    badgeText: nil,
                    poster: nil
                ),
                WidgetAnimeRow(
                    id: 21749,
                    title: "Стальной алхимик: Братство",
                    subtitle: "Смотрю",
                    progressFraction: nil,
                    badgeText: "9,1",
                    poster: nil
                )
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ContinueWatchingEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            completion(await loadEntry())
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ContinueWatchingEntry>) -> Void) {
        Task {
            let entry = await loadEntry()
            let refreshDate = Date().addingTimeInterval(30 * 60)
            completion(Timeline(entries: [entry], policy: .after(refreshDate)))
        }
    }

    private func loadEntry() async -> ContinueWatchingEntry {
        if let snapshot = SharedAppGroup.loadSnapshot() {
            var combined: [WidgetAnimeItem] = snapshot.continueWatching
            let existingIDs = Set(combined.map(\.id))
            for item in snapshot.watching where !existingIDs.contains(item.id) {
                combined.append(item)
            }
            let selected = Array(combined.prefix(3))
            if !selected.isEmpty {
                let images = await WidgetAPI.fetchThumbnails(urls: selected.map(\.posterRemoteURL))
                let rows = selected.enumerated().map { index, item in
                    WidgetAnimeRow(
                        id: item.id,
                        title: item.title,
                        subtitle: item.subtitle,
                        progressFraction: item.progressFraction,
                        badgeText: item.ratingText,
                        poster: images[index]
                    )
                }
                let header = snapshot.continueWatching.isEmpty ? "СМОТРЮ" : "ПРОДОЛЖИТЬ"
                return ContinueWatchingEntry(
                    date: Date(),
                    headerTitle: header,
                    isTrendingFallback: false,
                    items: rows
                )
            }
        }

        // Если App Group недоступен (например, при подписи бесплатным Apple ID)
        // или список пуст, показываем актуальные тайтлы «В тренде».
        let trending = await WidgetAPI.fetchTrending(limit: 3)
        return ContinueWatchingEntry(
            date: Date(),
            headerTitle: "В ТРЕНДЕ",
            isTrendingFallback: true,
            items: trending
        )
    }
}

struct ContinueWatchingWidget: Widget {
    let kind = "ContinueWatchingWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ContinueWatchingProvider()) { entry in
            ContinueWatchingWidgetView(entry: entry)
        }
        .configurationDisplayName("Продолжить просмотр")
        .description("Недавние серии, список «Смотрю» или подборка в тренде.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

private struct ContinueWatchingWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ContinueWatchingEntry

    private let brand = Color(red: 1.0, green: 0.4, blue: 0.4)
    private let surface = Color(red: 0.043, green: 0.043, blue: 0.043)
    private let stroke = Color(red: 0.12, green: 0.12, blue: 0.12)
    private let textPrimary = Color(red: 0.96, green: 0.96, blue: 0.96)
    private let textSecondary = Color(red: 0.68, green: 0.68, blue: 0.68)
    private let textTertiary = Color(red: 0.46, green: 0.46, blue: 0.46)

    var body: some View {
        Group {
            if family == .systemSmall {
                smallView
            } else {
                mediumView
            }
        }
        .containerBackground(for: .widget) {
            Color.black
        }
    }

    @ViewBuilder
    private var smallView: some View {
        if let first = entry.items.first {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(brand)
                        .frame(width: 3, height: 13)
                    Text(entry.headerTitle)
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(textSecondary)
                        .lineLimit(1)
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(brand)
                }

                Spacer(minLength: 0)

                HStack(alignment: .bottom, spacing: 8) {
                    posterView(first.poster, width: 42, height: 60)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(first.title)
                            .font(.system(size: 12, weight: .bold))
                            .foregroundStyle(textPrimary)
                            .lineLimit(3)
                            .multilineTextAlignment(.leading)

                        Text(first.subtitle.uppercased())
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(brand)
                            .lineLimit(1)
                    }
                }

                if let progress = first.progressFraction, progress > 0 {
                    progressBar(progress)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(first.deepLinkURL)
        } else {
            emptyState
        }
    }

    @ViewBuilder
    private var mediumView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(brand)
                    .frame(width: 3, height: 14)
                Text(entry.headerTitle)
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(textPrimary)
                    .lineLimit(1)
                Spacer()
                Text("YUMMYANI")
                    .font(.system(size: 8.5, weight: .bold))
                    .tracking(0.5)
                    .foregroundStyle(textTertiary)
            }

            if entry.items.isEmpty {
                emptyState
            } else {
                VStack(spacing: 6) {
                    ForEach(entry.items.prefix(3)) { item in
                        Link(destination: item.deepLinkURL) {
                            HStack(spacing: 8) {
                                posterView(item.poster, width: 28, height: 38)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(textPrimary)
                                        .lineLimit(1)

                                    HStack(spacing: 6) {
                                        Text(item.subtitle.uppercased())
                                            .font(.system(size: 8.5, weight: .semibold))
                                            .foregroundStyle(brand)
                                            .lineLimit(1)

                                        if let progress = item.progressFraction, progress > 0 {
                                            progressBar(progress)
                                                .frame(maxWidth: 64)
                                        }
                                    }
                                }

                                Spacer(minLength: 4)

                                if let badge = item.badgeText {
                                    Text(badge)
                                        .font(.system(size: 10, weight: .bold))
                                        .foregroundStyle(Color(red: 0.11, green: 0.08, blue: 0.0))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(
                                            RoundedRectangle(cornerRadius: 3, style: .continuous)
                                                .fill(Color(red: 0.95, green: 0.72, blue: 0.0))
                                        )
                                } else {
                                    Image(systemName: "play.circle.fill")
                                        .font(.system(size: 16))
                                        .foregroundStyle(brand)
                                }
                            }
                        }
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var emptyState: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer()
            Text("Начните смотреть аниме в YummyAni")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(textSecondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressBar(_ fraction: Double) -> some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(stroke)
                Capsule()
                    .fill(brand)
                    .frame(width: proxy.size.width * min(1, max(0, fraction)))
            }
        }
        .frame(height: 3)
    }

    @ViewBuilder
    private func posterView(_ image: UIImage?, width: CGFloat, height: CGFloat) -> some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    surface
                    Image(systemName: "play.fill")
                        .font(.system(size: 10))
                        .foregroundStyle(textTertiary)
                }
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .stroke(stroke, lineWidth: 1)
        )
    }
}
