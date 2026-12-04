import Foundation

extension URL {
    /// Постеры и аватары API приходят протокол-относительными (`//imgproxy...`)
    /// или абсолютными путями. Приводим их к нормальному HTTPS-адресу.
    static func remoteImage(_ raw: String?) -> URL? {
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else {
            return nil
        }
        if value.hasPrefix("//") {
            value = "https:" + value
        }
        if value.hasPrefix("/") {
            return AppConfiguration.siteBaseURL.appendingPathComponent(String(value.dropFirst()))
        }
        return URL(string: value)
    }
}
