import SwiftUI
import WidgetKit

struct ScheduleEntry: TimelineEntry {
    let date: Date
    let dayTitle: String
    let items: [WidgetScheduleItem]
}

struct ScheduleProvider: TimelineProvider {
    func placeholder(in context: Context) -> ScheduleEntry {
        ScheduleEntry(
            date: Date(),
            dayTitle: "Сегодня",
            items: [
                WidgetScheduleItem(
                    id: 21747,
                    title: "Поднятие уровня в одиночку",
                    episodeText: "Серия 9",
                    timeText: "19:30",
                    airDate: Date(),
                    poster: nil
                ),
                WidgetScheduleItem(
                    id: 21748,
                    title: "Провожающая в последний путь Фрирен",
                    episodeText: "Серия 14",
                    timeText: "21:00",
                    airDate: Date(),
                    poster: nil
                ),
                WidgetScheduleItem(
                    id: 21749,
                    title: "Магическая битва",
                    episodeText: "Серия 22",
                    timeText: "22:30",
                    airDate: Date(),
                    poster: nil
                )
            ]
        )
    }

    func getSnapshot(in context: Context, completion: @escaping (ScheduleEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
            return
        }
        Task {
            let result = await WidgetAPI.fetchSchedule(limit: 5)
            completion(ScheduleEntry(date: Date(), dayTitle: result.dayTitle, items: result.items))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ScheduleEntry>) -> Void) {
        Task {
            let now = Date()
            let result = await WidgetAPI.fetchSchedule(limit: 5)
            let entry = ScheduleEntry(date: now, dayTitle: result.dayTitle, items: result.items)

            let defaultRefresh = now.addingTimeInterval(30 * 60)
            let nextAirRefresh = result.items.first?.airDate.addingTimeInterval(120)
            let refreshDate: Date
            if let nextAirRefresh, nextAirRefresh > now.addingTimeInterval(10 * 60) {
                refreshDate = min(defaultRefresh, nextAirRefresh)
            } else {
                refreshDate = defaultRefresh
            }

            completion(Timeline(entries: [entry], policy: .after(refreshDate)))
        }
    }
}

struct ScheduleWidget: Widget {
    let kind = "ScheduleWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: ScheduleProvider()) { entry in
            ScheduleWidgetView(entry: entry)
        }
        .configurationDisplayName("Расписание серий")
        .description("Ближайшие онгоинги и время выхода новых серий.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular])
    }
}

private struct ScheduleWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: ScheduleEntry

    private let brand = Color(red: 1.0, green: 0.4, blue: 0.4)
    private let surface = Color(red: 0.043, green: 0.043, blue: 0.043)
    private let stroke = Color(red: 0.12, green: 0.12, blue: 0.12)
    private let textPrimary = Color(red: 0.96, green: 0.96, blue: 0.96)
    private let textSecondary = Color(red: 0.68, green: 0.68, blue: 0.68)
    private let textTertiary = Color(red: 0.46, green: 0.46, blue: 0.46)

    var body: some View {
        Group {
            switch family {
            case .accessoryRectangular:
                lockScreenView
            case .systemSmall:
                smallView
            case .systemLarge:
                listView(limit: 5)
            default:
                listView(limit: 3)
            }
        }
        .containerBackground(for: .widget) {
            if family == .accessoryRectangular {
                Color.clear
            } else {
                Color.black
            }
        }
    }

    @ViewBuilder
    private var lockScreenView: some View {
        if let first = entry.items.first {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 4) {
                    Image(systemName: "play.tv.fill")
                        .font(.system(size: 10, weight: .bold))
                    Text("\(entry.dayTitle.uppercased()) · \(first.timeText)")
                        .font(.system(size: 10, weight: .bold))
                        .lineLimit(1)
                }
                Text(first.title)
                    .font(.system(size: 13, weight: .bold))
                    .lineLimit(1)
                Text(first.episodeText)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .widgetURL(first.deepLinkURL)
        } else {
            VStack(alignment: .leading, spacing: 2) {
                Text("YUMMYANI")
                    .font(.system(size: 10, weight: .bold))
                Text("Нет серий по расписанию")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder
    private var smallView: some View {
        if let first = entry.items.first {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Rectangle()
                        .fill(brand)
                        .frame(width: 3, height: 14)
                    Text(entry.dayTitle.uppercased())
                        .font(.system(size: 10, weight: .bold))
                        .tracking(0.5)
                        .foregroundStyle(textSecondary)
                        .lineLimit(1)
                    Spacer()
                    Text(first.timeText)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(Color.white)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(RoundedRectangle(cornerRadius: 4).fill(brand))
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

                        Text(first.episodeText.uppercased())
                            .font(.system(size: 9, weight: .bold))
                            .foregroundStyle(brand)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .widgetURL(first.deepLinkURL)
        } else {
            emptyState
        }
    }

    @ViewBuilder
    private func listView(limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 7) {
                Rectangle()
                    .fill(brand)
                    .frame(width: 3, height: 14)
                Text("РАСПИСАНИЕ · \(entry.dayTitle.uppercased())")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(textPrimary)
                    .lineLimit(1)
                Spacer()
                if !entry.items.isEmpty {
                    Text("\(entry.items.count)")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(textTertiary)
                }
            }

            if entry.items.isEmpty {
                emptyState
            } else {
                VStack(spacing: 6) {
                    ForEach(entry.items.prefix(limit)) { item in
                        Link(destination: item.deepLinkURL) {
                            HStack(spacing: 8) {
                                posterView(item.poster, width: 28, height: 38)

                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.title)
                                        .font(.system(size: 11, weight: .bold))
                                        .foregroundStyle(textPrimary)
                                        .lineLimit(1)
                                    Text(item.episodeText.uppercased())
                                        .font(.system(size: 8.5, weight: .semibold))
                                        .foregroundStyle(brand)
                                        .lineLimit(1)
                                }

                                Spacer(minLength: 4)

                                Text(item.timeText)
                                    .font(.system(size: 10.5, weight: .bold))
                                    .foregroundStyle(textPrimary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .fill(surface)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 4, style: .continuous)
                                            .stroke(stroke, lineWidth: 1)
                                    )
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
            Image(systemName: "calendar")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(textTertiary)
            Text("Серии не запланированы")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(textSecondary)
            Spacer()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
