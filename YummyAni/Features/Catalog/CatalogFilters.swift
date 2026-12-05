import Foundation
import Combine

enum CatalogStatus: String, CaseIterable, Identifiable, Hashable {
    case ongoing
    case released
    case announcement

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ongoing: return "Онгоинги"
        case .released: return "Вышедшие"
        case .announcement: return "Анонсы"
        }
    }
}

enum CatalogType: String, CaseIterable, Identifiable, Hashable {
    case tv
    case movie
    case ova
    case ona
    case special

    var id: String { rawValue }

    var title: String {
        switch self {
        case .tv: return "Сериалы"
        case .movie: return "Фильмы"
        case .ova: return "OVA"
        case .ona: return "ONA"
        case .special: return "Спешлы"
        }
    }
}

enum CatalogSeason: Int, CaseIterable, Identifiable, Hashable {
    case winter = 1
    case spring = 2
    case summer = 3
    case autumn = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .winter: return "Зима"
        case .spring: return "Весна"
        case .summer: return "Лето"
        case .autumn: return "Осень"
        }
    }
}

enum CatalogAgeRating: Int, CaseIterable, Identifiable, Hashable {
    case pg = 1
    case pg13 = 2
    case r17 = 3
    case rPlus = 4

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .pg: return "PG"
        case .pg13: return "PG-13"
        case .r17: return "R-17+"
        case .rPlus: return "R+"
        }
    }
}

enum CatalogPreset: String, CaseIterable, Identifiable {
    case ongoingSeason
    case hiddenGems
    case shortSeries
    case topMovies

    var id: String { rawValue }

    var title: String {
        switch self {
        case .ongoingSeason: return "Онгоинги"
        case .hiddenGems: return "Скрытые жемчужины"
        case .shortSeries: return "До 12 серий"
        case .topMovies: return "Топ фильмов"
        }
    }

    var icon: String {
        switch self {
        case .ongoingSeason: return "flame.fill"
        case .hiddenGems: return "sparkles"
        case .shortSeries: return "bolt.fill"
        case .topMovies: return "film.fill"
        }
    }

    func makeFilters() -> CatalogFilters {
        var filters = CatalogFilters()
        switch self {
        case .ongoingSeason:
            filters.status = .ongoing
            filters.sort = .views
        case .hiddenGems:
            filters.minRating = 8.0
            filters.maxRatingCounters = 1500
            filters.sort = .rating
        case .shortSeries:
            filters.types = [.tv]
            filters.status = .released
            filters.epFrom = 1
            filters.epTo = 12
            filters.sort = .rating
        case .topMovies:
            filters.types = [.movie]
            filters.sort = .rating
        }
        return filters
    }
}

struct CatalogFilters: Equatable {
    var genres: Set<String> = []
    var excludeGenres: Set<String> = []
    var types: Set<CatalogType> = []
    var status: CatalogStatus?
    var season: CatalogSeason?
    var minAge: CatalogAgeRating?
    var fromYear: Int?
    var toYear: Int?
    var minRating: Double?
    var epFrom: Int?
    var epTo: Int?
    var maxRatingCounters: Int?
    var excludeUserLists = false
    var sort: AnimeSort = .rating
    var sortForward = false

    var activeCount: Int {
        genres.count
            + excludeGenres.count
            + types.count
            + (status == nil ? 0 : 1)
            + (season == nil ? 0 : 1)
            + (minAge == nil ? 0 : 1)
            + ((fromYear != nil || toYear != nil) ? 1 : 0)
            + (minRating == nil ? 0 : 1)
            + ((epFrom != nil || epTo != nil) ? 1 : 0)
            + (maxRatingCounters == nil ? 0 : 1)
            + (excludeUserLists ? 1 : 0)
    }

    var hasActiveFilters: Bool {
        activeCount > 0
    }

    func matches(_ preset: CatalogPreset) -> Bool {
        self == preset.makeFilters()
    }
}
