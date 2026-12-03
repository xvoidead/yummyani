import Foundation

struct GenreCatalog: Decodable {
    let genres: [GenreFilter]
    let groups: [GenreGroup]
}

struct GenreFilter: Decodable, Identifiable, Hashable {
    let title: String
    let href: String
    let value: Int?
    let groupID: Int?

    enum CodingKeys: String, CodingKey {
        case title
        case href
        case value
        case groupID = "group_id"
    }

    var id: String { href }
}

struct GenreGroup: Decodable, Identifiable, Hashable {
    let title: String
    let id: Int
}

struct ScheduleItem: Decodable, Identifiable {
    let description: String?
    let poster: Poster?
    let title: String
    let animeURL: String?
    let animeID: Int
    let episodes: EpisodeCount?

    enum CodingKeys: String, CodingKey {
        case description
        case poster
        case title
        case animeURL = "anime_url"
        case animeID = "anime_id"
        case episodes
    }

    var id: Int { animeID }

    var nextEpisodeDate: Date? {
        guard let timestamp = episodes?.nextDate, timestamp > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(timestamp))
    }

    var episodesText: String? {
        guard let episodes else { return nil }
        if let next = episodes.aired, next > 0 {
            return "Серия \(next)"
        }
        if let count = episodes.count, count > 0 {
            return Formatters.episodes(count)
        }
        return nil
    }

    var upcomingEpisodeText: String? {
        guard let episodes else { return nil }
        let aired = max(episodes.aired ?? 0, 0)
        let count = episodes.count ?? 0
        if count > 0, aired >= count {
            return Formatters.episodes(count)
        }
        return "Серия \(aired + 1)"
    }

    var airTimeText: String? {
        guard let date = nextEpisodeDate else { return nil }
        return Formatters.time(date)
    }

    var siteURL: URL? {
        guard let animeURL else { return nil }
        return AppConfiguration.catalogURL(for: animeURL)
    }
}
