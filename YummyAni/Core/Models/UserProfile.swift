import Foundation

struct UserProfile: Decodable, Identifiable, Equatable {
    let id: Int
    let nickname: String
    let about: String?
    let banned: Bool?
    let avatars: AvatarSet?
    let registerDate: Int?
    let lastOnline: Int?
    let listsPrivacy: String?
    let roles: [String]?

    enum CodingKeys: String, CodingKey {
        case id
        case nickname
        case about
        case banned
        case avatars
        case registerDate = "register_date"
        case lastOnline = "last_online"
        case listsPrivacy = "lists_privacy"
        case roles
    }

    var avatarURL: URL? {
        URL.remoteImage(avatars?.big ?? avatars?.small ?? avatars?.full)
    }

    var initials: String {
        let letters = nickname
            .split(whereSeparator: { $0 == " " || $0 == "_" || $0 == "-" })
            .prefix(2)
            .compactMap(\.first)
        let result = String(letters).uppercased()
        return result.isEmpty ? "YA" : result
    }

    var registeredText: String? {
        guard let registerDate, registerDate > 0 else { return nil }
        return Formatters.monthYear(registerDate)
    }

    var roleText: String? {
        guard let role = roles?.first else { return nil }
        switch role {
        case "root", "admin", "moderatorHead", "moderatorDeputy", "moderatorPlus", "moderator":
            return "Модератор"
        case "editor", "editorHead", "editorDeputy", "editorPlus", "supereditor":
            return "Редактор"
        case "reviewer", "reviewerHead", "reviewerDeputy", "reviewerPlus":
            return "Рецензент"
        case "newser", "newserHead", "newserDeputy", "newserPlus", "newsroom":
            return "Новостник"
        case "videoblogger":
            return "Видеоблогер"
        case "coder", "coderHead":
            return "Разработчик"
        case "tester", "testerHead", "testerDeputy", "testerPlus":
            return "Тестировщик"
        case "chatadmin":
            return "Администратор чата"
        default:
            return nil
        }
    }
}

struct AvatarSet: Decodable, Equatable {
    let big: String?
    let full: String?
    let small: String?
}
