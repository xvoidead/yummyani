import Foundation
import UIKit

enum WidgetTheme {
    static let background = UIColor.black
    static let brandHex: UInt32 = 0xFF6666
}

struct WidgetScheduleItem: Identifiable {
    let id: Int
    let title: String
    let episodeText: String
    let timeText: String
    let airDate: Date
    let poster: UIImage?

    var deepLinkURL: URL {
        URL(string: "yummyani://anime/\(id)")!
    }
}

struct WidgetAnimeRow: Identifiable {
    let id: Int
    let title: String
    let subtitle: String
    let progressFraction: Double?
    let badgeText: String?
    let poster: UIImage?

    var deepLinkURL: URL {
        URL(string: "yummyani://anime/\(id)")!
    }
}

enum WidgetAPI {
    private static let baseURL = URL(string: "https://api.yani.tv")!
    private static let userAgent = "YummyAni/1.0 (iPhone; iOS 17)"

    private static var applicationToken: String {
        let value = Bundle.main.object(forInfoDictionaryKey: "YANIApplicationToken") as? String ?? ""
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func fetchSchedule(limit: Int = 6) async -> (dayTitle: String, items: [WidgetScheduleItem]) {
        guard let url = URL(string: "https://api.yani.tv/anime/schedule") else {
            return ("Расписание", [])
        }

        do {
            let data = try await get(url: url)
            let decoded = try JSONDecoder().decode(WidgetEnvelope<[RemoteScheduleDTO]>.self, from: data)
            let now = Date()
            let calendar = Calendar.current
            let startOfToday = calendar.startOfDay(for: now)

            let dated: [(date: Date, dto: RemoteScheduleDTO)] = decoded.response.compactMap { item in
                guard let ts = item.episodes?.nextDate, ts > 0 else { return nil }
                let date = Date(timeIntervalSince1970: TimeInterval(ts))
                guard date >= startOfToday else { return nil }
                return (date, item)
            }
            .sorted { $0.date < $1.date }

            guard !dated.isEmpty else {
                return ("Сегодня", [])
            }

            // Берём ближайший день с релизами (сегодня, если ещё есть серии, иначе ближайший день).
            let upcomingToday = dated.filter { calendar.isDateInToday($0.date) && $0.date >= now.addingTimeInterval(-1800) }
            let targetDate: Date
            let dayEntries: [(date: Date, dto: RemoteScheduleDTO)]
            if !upcomingToday.isEmpty {
                targetDate = startOfToday
                dayEntries = upcomingToday
            } else {
                let firstDay = calendar.startOfDay(for: dated[0].date)
                targetDate = firstDay
                dayEntries = dated.filter { calendar.isDate($0.date, inSameDayAs: firstDay) }
            }

            let selected = Array(dayEntries.prefix(limit))
            let images = await fetchThumbnails(urls: selected.map { $0.dto.poster?.thumbnailURL })

            let items = selected.enumerated().map { index, pair in
                let dto = pair.dto
                return WidgetScheduleItem(
                    id: dto.animeID,
                    title: dto.title,
                    episodeText: dto.upcomingEpisodeText,
                    timeText: timeString(from: pair.date),
                    airDate: pair.date,
                    poster: images[index]
                )
            }

            return (relativeDayTitle(for: targetDate, calendar: calendar), items)
        } catch {
            return ("Расписание", [])
        }
    }

    static func fetchTrending(limit: Int = 3) async -> [WidgetAnimeRow] {
        guard var components = URLComponents(url: baseURL.appendingPathComponent("anime"), resolvingAgainstBaseURL: false) else {
            return []
        }
        components.queryItems = [
            URLQueryItem(name: "sort", value: "rating"),
            URLQueryItem(name: "sort_forward", value: "false"),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: "0")
        ]
        guard let url = components.url else { return [] }

        do {
            let data = try await get(url: url)
            let decoded = try JSONDecoder().decode(WidgetEnvelope<[RemoteAnimeDTO]>.self, from: data)
            let list = Array(decoded.response.prefix(limit))
            let images = await fetchThumbnails(urls: list.map { $0.poster?.thumbnailURL })

            return list.enumerated().map { index, item in
                var parts: [String] = []
                if let year = item.year, year > 0 { parts.append(String(year)) }
                if let type = item.type?.shortName ?? item.type?.name { parts.append(type) }
                let ratingText = item.rating?.average.flatMap { value -> String? in
                    guard value > 0 else { return nil }
                    return String(format: "%.1f", value).replacingOccurrences(of: ".", with: ",")
                }
                return WidgetAnimeRow(
                    id: item.animeID,
                    title: item.title,
                    subtitle: parts.isEmpty ? "В тренде" : parts.joined(separator: " · "),
                    progressFraction: nil,
                    badgeText: ratingText,
                    poster: images[index]
                )
            }
        } catch {
            return []
        }
    }

    static func fetchThumbnails(urls: [URL?]) async -> [UIImage?] {
        await withTaskGroup(of: (Int, UIImage?).self) { group in
            for (index, url) in urls.enumerated() {
                group.addTask {
                    let image = await fetchThumbnail(url: url)
                    return (index, image)
                }
            }
            var result = Array<UIImage?>(repeating: nil, count: urls.count)
            for await (index, image) in group {
                result[index] = image
            }
            return result
        }
    }

    static func fetchThumbnail(url: URL?, maxDimension: CGFloat = 180) async -> UIImage? {
        guard let url else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("image/avif,image/webp,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode),
                  let image = UIImage(data: data) else {
                return nil
            }
            return downscaled(image, maxDimension: maxDimension)
        } catch {
            return nil
        }
    }

    private static func downscaled(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        guard size.width > 0, size.height > 0 else { return image }
        let longest = max(size.width, size.height)
        guard longest > maxDimension else { return image }

        let scale = maxDimension / longest
        let target = CGSize(width: floor(size.width * scale), height: floor(size.height * scale))
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: target, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    private static func get(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 15
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("ru", forHTTPHeaderField: "Lang")
        request.setValue("ru-RU,ru;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        if !applicationToken.isEmpty {
            request.setValue(applicationToken, forHTTPHeaderField: "X-Application")
        }
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }

    private static func timeString(from date: Date) -> String {
        timeFormatter.string(from: date)
    }

    private static func relativeDayTitle(for date: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(date) { return "Сегодня" }
        if calendar.isDateInTomorrow(date) { return "Завтра" }
        return dayMonthFormatter.string(from: date)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    private static let dayMonthFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = "d MMM"
        return formatter
    }()
}

// MARK: - Lightweight DTOs

private struct WidgetEnvelope<T: Decodable>: Decodable {
    let response: T
}

private struct RemoteScheduleDTO: Decodable {
    let animeID: Int
    let title: String
    let poster: RemotePosterDTO?
    let episodes: RemoteEpisodesDTO?

    enum CodingKeys: String, CodingKey {
        case animeID = "anime_id"
        case title
        case poster
        case episodes
    }

    var upcomingEpisodeText: String {
        guard let episodes else { return "Новая серия" }
        let aired = max(episodes.aired ?? 0, 0)
        let count = episodes.count ?? 0
        if count > 0, aired >= count {
            return "Серия \(count)"
        }
        return "Серия \(aired + 1)"
    }
}

private struct RemoteAnimeDTO: Decodable {
    let animeID: Int
    let title: String
    let year: Int?
    let poster: RemotePosterDTO?
    let type: RemoteTypeDTO?
    let rating: RemoteRatingDTO?

    enum CodingKeys: String, CodingKey {
        case animeID = "anime_id"
        case title
        case year
        case poster
        case type
        case rating
    }
}

private struct RemotePosterDTO: Decodable {
    let small: String?
    let medium: String?
    let big: String?

    var thumbnailURL: URL? {
        let raw = small ?? medium ?? big
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        if value.hasPrefix("//") {
            value = "https:" + value
        }
        if value.hasPrefix("/") {
            return URL(string: "https://yummyani.me")!.appendingPathComponent(String(value.dropFirst()))
        }
        return URL(string: value)
    }
}

private struct RemoteEpisodesDTO: Decodable {
    let count: Int?
    let aired: Int?
    let nextDate: Int?

    enum CodingKeys: String, CodingKey {
        case count
        case aired
        case nextDate = "next_date"
    }
}

private struct RemoteTypeDTO: Decodable {
    let name: String?
    let shortName: String?

    enum CodingKeys: String, CodingKey {
        case name
        case shortName = "shortname"
    }
}

private struct RemoteRatingDTO: Decodable {
    let average: Double?
}
