import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

struct AnimeQuery {
    var search: String?
    var genres: [String] = []
    var excludeGenres: [String] = []
    var statuses: [String] = []
    var types: [String] = []
    var season: Int?
    var minAge: Int?
    var fromYear: Int?
    var toYear: Int?
    var minRating: Double?
    var maxRatingCounters: Int?
    var epFrom: Int?
    var epTo: Int?
    var excludeListIDs: [Int] = []
    var sort: AnimeSort = .rating
    var sortForward = false
    var limit = 24
    var offset = 0

    var queryItems: [URLQueryItem] {
        var items: [URLQueryItem] = []

        if let search = search?.trimmingCharacters(in: .whitespacesAndNewlines), !search.isEmpty {
            items.append(URLQueryItem(name: "q", value: search))
        }
        if !genres.isEmpty {
            items.append(URLQueryItem(name: "genres", value: genres.joined(separator: ",")))
        }
        if !excludeGenres.isEmpty {
            items.append(URLQueryItem(name: "exclude_genres", value: excludeGenres.joined(separator: ",")))
        }
        if !statuses.isEmpty {
            items.append(URLQueryItem(name: "status", value: statuses.joined(separator: ",")))
        }
        if !types.isEmpty {
            items.append(URLQueryItem(name: "types", value: types.joined(separator: ",")))
        }
        if let season {
            items.append(URLQueryItem(name: "season", value: String(season)))
        }
        if let minAge {
            items.append(URLQueryItem(name: "min_age", value: String(minAge)))
        }
        if let fromYear {
            items.append(URLQueryItem(name: "from_year", value: String(fromYear)))
        }
        if let toYear {
            items.append(URLQueryItem(name: "to_year", value: String(toYear)))
        }
        if let minRating {
            items.append(URLQueryItem(name: "min_rating", value: String(minRating)))
        }
        if let maxRatingCounters {
            items.append(URLQueryItem(name: "max_rating_counters", value: String(maxRatingCounters)))
        }
        if let epFrom {
            items.append(URLQueryItem(name: "ep_from", value: String(epFrom)))
        }
        if let epTo {
            items.append(URLQueryItem(name: "ep_to", value: String(epTo)))
        }
        if !excludeListIDs.isEmpty {
            items.append(URLQueryItem(name: "exclude_list", value: excludeListIDs.map(String.init).joined(separator: ",")))
        }

        items.append(URLQueryItem(name: "sort", value: sort.rawValue))
        items.append(URLQueryItem(name: "sort_forward", value: sortForward ? "true" : "false"))
        items.append(URLQueryItem(name: "limit", value: String(limit)))
        items.append(URLQueryItem(name: "offset", value: String(offset)))
        return items
    }
}

enum AnimeSort: String, CaseIterable, Identifiable, Hashable {
    case rating
    case top
    case ratingCounters = "rating_counters"
    case views
    case year
    case id
    case title
    case random

    var id: String { rawValue }

    var title: String {
        switch self {
        case .rating: return "По рейтингу"
        case .top: return "Топ сайта"
        case .ratingCounters: return "По числу оценок"
        case .views: return "По популярности"
        case .year: return "По году"
        case .id: return "По дате добавления"
        case .title: return "По названию"
        case .random: return "Случайно"
        }
    }

    var isAscendingByDefault: Bool {
        self == .title
    }
}
