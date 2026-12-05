import Foundation

/// Пользовательские списки аниме на yummyani.me.
/// Значения совпадают с идентификаторами `list` в `api.yani.tv` (`0, 1, 2, 3, 5`).
/// «Любимое» (`id = 4`, `is_fav`) хранится отдельно и может сочетаться с любым списком.
enum AnimeListKind: Int, Codable, CaseIterable, Identifiable, Hashable {
    case watching = 0
    case planned = 1
    case watched = 2
    case postponed = 5
    case dropped = 3

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .watching: return "Смотрю"
        case .planned: return "В планах"
        case .watched: return "Просмотрено"
        case .postponed: return "Отложено"
        case .dropped: return "Брошено"
        }
    }

    var shortTitle: String {
        switch self {
        case .watching: return "Смотрю"
        case .planned: return "В планах"
        case .watched: return "Просмотрено"
        case .postponed: return "Отложено"
        case .dropped: return "Брошено"
        }
    }

    var icon: String {
        switch self {
        case .watching: return "play.circle.fill"
        case .planned: return "bookmark.fill"
        case .watched: return "checkmark.circle.fill"
        case .postponed: return "pause.circle.fill"
        case .dropped: return "xmark.circle.fill"
        }
    }
}
