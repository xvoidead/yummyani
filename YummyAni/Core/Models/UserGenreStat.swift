import Foundation

/// Элемент статистики жанров пользователя (`/users/{id}/stats/genres`) или локального расчёта.
struct UserGenreStat: Decodable, Identifiable, Hashable {
    let genreID: Int?
    let title: String
    let alias: String?
    let url: String?
    let count: Int

    enum CodingKeys: String, CodingKey {
        case genreID = "id"
        case title
        case alias
        case url
        case count
    }

    init(
        genreID: Int? = nil,
        title: String,
        alias: String? = nil,
        url: String? = nil,
        count: Int
    ) {
        self.genreID = genreID
        self.title = title
        self.alias = alias
        self.url = url
        self.count = count
    }

    var id: String { genreSlug ?? title.lowercased() }

    /// Идентификатор жанра для фильтра `AnimeQuery.genres`.
    var genreSlug: String? {
        if let alias = alias?.trimmingCharacters(in: .whitespacesAndNewlines), !alias.isEmpty {
            return alias
        }
        if let url = url?.trimmingCharacters(in: .whitespacesAndNewlines), !url.isEmpty {
            let last = url.split(separator: "/").last.map(String.init)
            if let last, !last.isEmpty {
                return last
            }
        }
        return nil
    }
}
