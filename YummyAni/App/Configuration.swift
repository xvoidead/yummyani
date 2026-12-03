import Foundation

enum AppConfiguration {
    static let apiBaseURL = URL(string: "https://api.yani.tv")!
    static let siteBaseURL = URL(string: "https://yummyani.me")!
    static let userAgent = "YummyAni/1.0 (iPhone; iOS 17)"

    /// Публичный токен приложения YummyAnime.
    /// Не обязателен для чтения каталога, но рекомендуется для стабильной работы API.
    /// Токен задаётся в Info.plist (`YANIApplicationToken`) или через build setting
    /// `YANI_APP_TOKEN` в CI. Подробности — в README.
    static var applicationToken: String {
        let value = Bundle.main.object(forInfoDictionaryKey: "YANIApplicationToken") as? String ?? ""
        return value.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func catalogURL(for slug: String) -> URL? {
        guard var components = URLComponents(url: siteBaseURL, resolvingAgainstBaseURL: false) else {
            return nil
        }
        components.path = "/catalog/item/\(slug)"
        return components.url
    }
}
