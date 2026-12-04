import Foundation

/// Элемент пользовательского списка `/users/{id}/lists`.
struct RemoteUserListEntry: Decodable {
    let animeID: Int
    let title: String
    let animeURL: String?
    let poster: Poster?
    let year: Int?
    let type: AnimeType?
    let rating: Double?
    let user: RemoteUserListMark?

    enum CodingKeys: String, CodingKey {
        case animeID = "anime_id"
        case title
        case animeURL = "anime_url"
        case poster
        case year
        case type
        case rating
        case user
    }

    var isFavorite: Bool {
        user?.list?.isFavorite == true
    }

    var storedAnime: StoredAnime {
        StoredAnime(
            id: animeID,
            title: title,
            animeURL: animeURL,
            posterURL: poster?.cardURL?.absoluteString,
            year: year,
            typeName: type?.shortName ?? type?.name,
            rating: rating
        )
    }
}

struct RemoteUserListMark: Decodable {
    let list: RemoteUserListState?
}

struct RemoteUserListState: Decodable {
    let isFavorite: Bool?

    enum CodingKeys: String, CodingKey {
        case isFavorite = "is_fav"
    }
}
