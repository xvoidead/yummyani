import Foundation

struct Anime: Decodable, Identifiable, Hashable {
    let animeID: Int
    let title: String
    let animeURL: String?
    let description: String?
    let poster: Poster?
    let rating: Rating?
    let genres: [Genre]?
    let year: Int?
    let season: Int?
    let minAge: AgeRating?
    let views: Int?
    let animeStatus: AnimeStatus?
    let type: AnimeType?
    let episodes: EpisodeCount?
    let translates: [Translation]?
    let studios: [Studio]?
    let creators: [Creator]?
    let original: String?
    let otherTitles: [String]?
    let duration: Int?
    let top: TopInfo?

    enum CodingKeys: String, CodingKey {
        case animeID = "anime_id"
        case animeURL = "anime_url"
        case title
        case description
        case poster
        case rating
        case genres
        case year
        case season
        case minAge = "min_age"
        case views
        case animeStatus = "anime_status"
        case type
        case episodes
        case translates
        case studios
        case creators
        case original
        case otherTitles = "other_titles"
        case duration
        case top
    }

    var id: Int { animeID }

    var originalTitle: String? {
        otherTitles?.first(where: { !$0.isEmpty && $0 != title })
    }

    var typeName: String? {
        type?.shortName ?? type?.name
    }

    var yearText: String? {
        guard let year, year > 0 else { return nil }
        return String(year)
    }

    var episodesCount: Int? {
        if let count = episodes?.count, count > 0 {
            return count
        }
        if let aired = episodes?.aired, aired > 0 {
            return aired
        }
        return nil
    }

    var episodesText: String? {
        guard let episodesCount else { return nil }
        return Formatters.episodes(episodesCount)
    }

    var ratingText: String? {
        Formatters.rating(rating?.average)
    }

    var viewsText: String? {
        Formatters.views(views)
    }

    var ageText: String? {
        minAge?.title
    }

    var statusText: String? {
        animeStatus?.title
    }

    var seasonText: String? {
        guard let season, let year, year > 0 else { return nil }
        let seasonName: String?
        switch season {
        case 1: seasonName = "Зима"
        case 2: seasonName = "Весна"
        case 3: seasonName = "Лето"
        case 4: seasonName = "Осень"
        default: seasonName = nil
        }
        guard let seasonName else { return yearText }
        return "\(seasonName) \(year)"
    }

    var listSubtitle: String {
        var parts: [String] = []
        if let yearText { parts.append(yearText) }
        if let typeName { parts.append(typeName) }
        return parts.joined(separator: " · ")
    }

    var siteURL: URL? {
        guard let animeURL else { return nil }
        return AppConfiguration.catalogURL(for: animeURL)
    }

    var durationText: String? {
        Formatters.duration(duration)
    }

    var perEpisodeDurationText: String? {
        guard let duration, duration > 0 else { return nil }
        let count = max(episodes?.count ?? episodes?.aired ?? 1, 1)
        let secondsPerEpisode = max(duration / count, 1)
        guard let text = Formatters.duration(secondsPerEpisode) else { return nil }
        return count > 1 ? "\(text) / серия" : text
    }
}

struct Poster: Decodable, Hashable {
    let fullsize: String?
    let big: String?
    let small: String?
    let medium: String?
    let huge: String?
    let mega: String?

    var cardURL: URL? {
        remoteURL(medium ?? big ?? small ?? fullsize)
    }

    var largeURL: URL? {
        remoteURL(fullsize ?? huge ?? mega ?? big ?? medium)
    }

    var thumbnailURL: URL? {
        remoteURL(small ?? medium ?? big)
    }

    private func remoteURL(_ raw: String?) -> URL? {
        guard var raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else {
            return nil
        }
        if raw.hasPrefix("//") {
            raw = "https:" + raw
        }
        if raw.hasPrefix("/") {
            return AppConfiguration.siteBaseURL.appendingPathComponent(String(raw.dropFirst()))
        }
        return URL(string: raw)
    }
}

struct Rating: Decodable, Hashable {
    let average: Double?
    let counters: Int?
    let kpRating: Double?
    let shikimoriRating: Double?
    let anidubRating: Double?
    let myanimelistRating: Double?
    let worldartRating: Double?

    enum CodingKeys: String, CodingKey {
        case average
        case counters
        case kpRating = "kp_rating"
        case shikimoriRating = "shikimori_rating"
        case anidubRating = "anidub_rating"
        case myanimelistRating = "myanimelist_rating"
        case worldartRating = "worldart_rating"
    }
}

struct Genre: Decodable, Identifiable, Hashable {
    let title: String
    let url: String?
    let genreID: Int?
    let alias: String?

    enum CodingKeys: String, CodingKey {
        case title
        case url
        case genreID = "id"
        case alias
    }

    var id: String { alias ?? url ?? title }
}

struct AnimeStatus: Decodable, Hashable {
    let value: Int?
    let title: String?
    let alias: String?
}

struct AnimeType: Decodable, Hashable {
    let name: String?
    let value: Int?
    let shortName: String?
    let alias: String?

    enum CodingKeys: String, CodingKey {
        case name
        case value
        case shortName = "shortname"
        case alias
    }
}

struct EpisodeCount: Decodable, Hashable {
    let count: Int?
    let aired: Int?
    let nextDate: Int?
    let prevDate: Int?

    enum CodingKeys: String, CodingKey {
        case count
        case aired
        case nextDate = "next_date"
        case prevDate = "prev_date"
    }
}

struct AgeRating: Decodable, Hashable {
    let value: Int?
    let titleLong: String?
    let title: String?

    enum CodingKeys: String, CodingKey {
        case value
        case titleLong = "title_long"
        case title
    }
}

struct Translation: Decodable, Hashable {
    let value: Int?
    let title: String?
    let href: String?
}

struct Studio: Decodable, Hashable {
    let id: Int?
    let title: String?
    let uri: String?
    let url: String?
}

struct Creator: Decodable, Hashable, Identifiable {
    let creatorID: Int?
    let title: String?
    let url: String?

    enum CodingKeys: String, CodingKey {
        case creatorID = "id"
        case title
        case url
    }

    var id: String { title ?? String(creatorID ?? 0) }
}

struct TopInfo: Decodable, Hashable {
    let global: Int?
    let category: Int?
}
