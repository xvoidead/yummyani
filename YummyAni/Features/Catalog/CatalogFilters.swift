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

struct CatalogFilters: Equatable {
    var genres: Set<String> = []
    var types: Set<CatalogType> = []
    var status: CatalogStatus?
    var fromYear: Int?
    var toYear: Int?
    var sort: AnimeSort = .rating

    var activeCount: Int {
        genres.count + types.count + (status == nil ? 0 : 1) + ((fromYear != nil || toYear != nil) ? 1 : 0)
    }

    var hasActiveFilters: Bool {
        activeCount > 0
    }

    var sortForward: Bool {
        sort.isAscendingByDefault
    }
}
