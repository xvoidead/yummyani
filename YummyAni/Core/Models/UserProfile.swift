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
    let sex: Int?
    let bdate: Int?
    let privacy: ProfilePrivacy?
    let notifications: ProfileNotifications?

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
        case sex
        case bdate
        case privacy
        case notifications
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

    var sexText: String? {
        switch sex {
        case 1: return "Мужской"
        case 2: return "Женский"
        default: return nil
        }
    }

    var birthDate: Date? {
        guard let bdate, bdate > 0 else { return nil }
        return Date(timeIntervalSince1970: TimeInterval(bdate))
    }

    var birthDateText: String? {
        guard let birthDate else { return nil }
        return Formatters.fullDate(birthDate)
    }

    var hidesVK: Bool {
        privacy?.vkPublic == false
    }

    var hidesTelegram: Bool {
        privacy?.tgPublic == false
    }

    var hidesShikimori: Bool {
        privacy?.shikiPublic == false
    }

    var notifiesVK: Bool {
        notifications?.vk == true
    }

    var notifiesTelegram: Bool {
        notifications?.telegram == true
    }

    var listsPrivacyText: String {
        switch listsPrivacy {
        case "public", "all": return "Все"
        case "friends": return "Друзья"
        case "authed": return "Авторизованные"
        case "none", "nobody": return "Никто"
        default: return "По умолчанию"
        }
    }
}

struct AvatarSet: Decodable, Equatable {
    let big: String?
    let full: String?
    let small: String?
}

struct ProfilePrivacy: Decodable, Equatable {
    let vkPublic: Bool?
    let tgPublic: Bool?
    let shikiPublic: Bool?

    enum CodingKeys: String, CodingKey {
        case vkPublic = "vk_public"
        case tgPublic = "tg_public"
        case shikiPublic = "shiki_public"
    }
}

struct ProfileNotifications: Decodable, Equatable {
    let vk: Bool?
    let telegram: Bool?
}

/// Данные формы редактирования профиля. Набор полей повторяет настройки
/// yummyani.me (`PATCH /profile`) плюс отдельный никнейм (`PATCH /users/{id}`).
struct ProfileEditDraft {
    let nickname: String
    let about: String
    let sex: Int
    let birthDate: Date?
    let listsPrivacy: String
    let hideVK: Bool
    let hideTelegram: Bool
    let hideShikimori: Bool
    let notifyVK: Bool
    let notifyTelegram: Bool

    var settingsPayload: [String: Any] {
        var payload: [String: Any] = [
            "about": about,
            "sex": sex,
            "lists_privacy": listsPrivacy,
            "hide": [
                "vk": hideVK,
                "tg": hideTelegram,
                "shiki": hideShikimori
            ] as [String: Bool],
            "notifications": [
                "vk": notifyVK,
                "tg": notifyTelegram
            ] as [String: Bool]
        ]

        if let birthDate {
            payload["bdate"] = Self.dateFormatter.string(from: birthDate)
        } else {
            payload["bdate"] = ""
        }

        return payload
    }

    private static let dateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = .current
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
}
