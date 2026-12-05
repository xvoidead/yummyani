import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum APIError: LocalizedError {
    case invalidURL
    case network
    case server(status: Int, message: String?)
    case unauthorized(message: String?)
    case decoding
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Некорректный адрес запроса."
        case .network:
            return "Нет связи с сервером. Проверьте подключение к интернету."
        case .server(let status, let message):
            if let message, !message.isEmpty {
                return message
            }
            switch status {
            case 403: return "Недостаточно прав для этого действия."
            case 404: return "Аниме не найдено."
            case 429: return "Слишком много запросов. Попробуйте позже."
            default: return "Сервер вернул ошибку \(status). Попробуйте ещё раз."
            }
        case .unauthorized(let message):
            if let message, !message.isEmpty {
                return message
            }
            return "Сессия истекла. Войдите в аккаунт заново."
        case .decoding:
            return "Не удалось обработать ответ сервера."
        case .cancelled:
            return "Запрос отменён."
        }
    }
}

struct APIClient {
    static let shared = APIClient()

    private let session: URLSession

    private init() {
        let configuration = URLSessionConfiguration.default
        configuration.timeoutIntervalForRequest = 25
        configuration.timeoutIntervalForResource = 60
        #if os(iOS)
        configuration.waitsForConnectivity = true
        #endif
        configuration.httpMaximumConnectionsPerHost = 6
        configuration.urlCache = URLCache(
            memoryCapacity: 40 * 1024 * 1024,
            diskCapacity: 200 * 1024 * 1024,
            diskPath: "yummyani-api"
        )
        session = URLSession(configuration: configuration)
    }

    // MARK: - Catalog

    func anime(query: AnimeQuery) async throws -> [Anime] {
        try await get(path: "/anime", queryItems: query.queryItems)
    }

    func anime(id: Int) async throws -> Anime {
        try await get(path: "/anime/\(id)")
    }

    func genres() async throws -> GenreCatalog {
        try await get(path: "/anime/genres")
    }

    func videos(animeID: Int) async throws -> [Video] {
        try await get(path: "/anime/\(animeID)/videos")
    }

    func recommendations(animeID: Int) async throws -> [Anime] {
        try await get(path: "/anime/\(animeID)/recommendations")
    }

    func schedule() async throws -> [ScheduleItem] {
        try await get(path: "/anime/schedule")
    }

    // MARK: - Account

    func login(login: String, password: String) async throws -> String {
        let response: LoginResponse = try await request(
            path: "/profile/login",
            method: "POST",
            jsonBody: [
                "login": login,
                "password": password,
                "need_json": true
            ],
            requiresAuth: false
        )

        if response.success == false {
            throw APIError.unauthorized(message: "Неверный логин или пароль.")
        }

        guard let token = response.token?.trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty else {
            throw APIError.unauthorized(message: "Не удалось войти. Проверьте логин и пароль.")
        }
        return token
    }

    func profile() async throws -> UserProfile {
        try await request(path: "/profile", requiresAuth: true)
    }

    func refreshToken() async throws -> String {
        let response: TokenResponse = try await request(
            path: "/profile/token",
            requiresAuth: true
        )
        guard let token = response.token?.trimmingCharacters(in: .whitespacesAndNewlines),
              !token.isEmpty else {
            throw APIError.decoding
        }
        return token
    }

    func logout() async throws {
        try await requestVoid(path: "/profile/logout", method: "POST", requiresAuth: true)
    }

    /// Все списки пользователя (статусы + избранное).
    func accountLists(userID: Int) async throws -> [RemoteUserListEntry] {
        let entries: [RemoteUserListEntry] = try await request(
            path: "/users/\(userID)/lists",
            requiresAuth: true
        )
        return entries.filter { $0.isFavorite || $0.listKind != nil }
    }

    /// Статистика просмотров пользователя по жанрам.
    func userGenreStats(userID: Int) async throws -> [UserGenreStat] {
        try await request(
            path: "/users/\(userID)/stats/genres",
            requiresAuth: true
        )
    }

    func setList(animeID: Int, list: AnimeListKind?) async throws {
        if let list {
            try await requestVoid(
                path: "/anime/\(animeID)/list",
                method: "PUT",
                jsonBody: [
                    "list": list.rawValue,
                    "date": Int(Date().timeIntervalSince1970)
                ],
                requiresAuth: true
            )
        } else {
            try await requestVoid(
                path: "/anime/\(animeID)/list",
                method: "DELETE",
                requiresAuth: true
            )
        }
    }

    func setFavorite(animeID: Int, isFavorite: Bool) async throws {
        if isFavorite {
            try await requestVoid(
                path: "/anime/\(animeID)/list/fav",
                method: "PUT",
                jsonBody: ["date": Int(Date().timeIntervalSince1970)],
                requiresAuth: true
            )
        } else {
            try await requestVoid(
                path: "/anime/\(animeID)/list/fav",
                method: "DELETE",
                requiresAuth: true
            )
        }
    }

    /// Настройки профиля: «О себе», пол, дата рождения, приватность и уведомления.
    func updateProfileSettings(_ payload: [String: Any]) async throws {
        try await requestVoid(
            path: "/profile",
            method: "PATCH",
            jsonBody: payload,
            requiresAuth: true
        )
    }

    /// Смена никнейма выполняется отдельным запросом к пользователю.
    func updateNickname(userID: Int, nickname: String) async throws {
        try await requestVoid(
            path: "/users/\(userID)",
            method: "PATCH",
            jsonBody: ["nickname": nickname],
            requiresAuth: true
        )
    }

    /// Сайт отправляет аватар как сырые байты изображения с Content-Type: data/raw.
    func uploadAvatar(userID: Int, data: Data) async throws {
        try await requestVoid(
            path: "/users/\(userID)/avatar",
            method: "PUT",
            rawBody: data,
            contentType: "data/raw",
            requiresAuth: true
        )
    }

    func deleteAvatar(userID: Int) async throws {
        try await requestVoid(
            path: "/users/\(userID)/avatar",
            method: "DELETE",
            requiresAuth: true
        )
    }

    // MARK: - Video Watches

    func lastWatches(localWatches: [String] = []) async throws -> [RemoteWatchEntry] {
        let queryItems = localWatches.map { URLQueryItem(name: "watches", value: $0) }
        return try await request(
            path: "/video/last-watches",
            queryItems: queryItems,
            requiresAuth: true
        )
    }

    func watchHistory(limit: Int = 100, offset: Int = 0) async throws -> [RemoteWatchEntry] {
        try await request(
            path: "/video/watch-history",
            queryItems: [
                URLQueryItem(name: "limit", value: String(limit)),
                URLQueryItem(name: "offset", value: String(offset))
            ],
            requiresAuth: true
        )
    }

    func markVideoWatched(videoID: Int, time: Int, duration: Int?, date: Int) async throws {
        let safeTime = max(0, time)
        var body: [String: Any] = [
            "time": safeTime,
            "date": date
        ]
        if let duration, duration > 0 {
            body["duration"] = max(duration, safeTime)
        }
        try await requestVoid(
            path: "/video/\(videoID)",
            method: "PUT",
            jsonBody: body,
            requiresAuth: true
        )
    }

    func deleteVideoWatch(videoID: Int) async throws {
        try await requestVoid(
            path: "/video/\(videoID)",
            method: "DELETE",
            requiresAuth: true
        )
    }

    // MARK: - Transport

    private func get<T: Decodable>(path: String, queryItems: [URLQueryItem] = []) async throws -> T {
        try await request(path: path, queryItems: queryItems, requiresAuth: false)
    }

    private func request<T: Decodable>(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem] = [],
        jsonBody: [String: Any]? = nil,
        requiresAuth: Bool = false
    ) async throws -> T {
        let data = try await perform(
            path: path,
            method: method,
            queryItems: queryItems,
            jsonBody: jsonBody,
            requiresAuth: requiresAuth
        )

        do {
            let envelope = try JSONDecoder().decode(APIEnvelope<T>.self, from: data)
            return envelope.response
        } catch {
            #if DEBUG
            let raw = String(data: data, encoding: .utf8)?.prefix(500) ?? ""
            print("YummyAni decoding error for \(path): \(error)\n\(raw)")
            #endif
            throw APIError.decoding
        }
    }

    private func requestVoid(
        path: String,
        method: String = "GET",
        queryItems: [URLQueryItem] = [],
        jsonBody: [String: Any]? = nil,
        rawBody: Data? = nil,
        contentType: String? = nil,
        requiresAuth: Bool = false
    ) async throws {
        _ = try await perform(
            path: path,
            method: method,
            queryItems: queryItems,
            jsonBody: jsonBody,
            rawBody: rawBody,
            contentType: contentType,
            requiresAuth: requiresAuth
        )
    }

    private func perform(
        path: String,
        method: String,
        queryItems: [URLQueryItem],
        jsonBody: [String: Any]?,
        rawBody: Data? = nil,
        contentType: String? = nil,
        requiresAuth: Bool
    ) async throws -> Data {
        guard var components = URLComponents(url: AppConfiguration.apiBaseURL, resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        components.path = path.hasPrefix("/") ? path : "/" + path
        components.queryItems = queryItems.isEmpty ? nil : queryItems

        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("ru", forHTTPHeaderField: "Lang")
        request.setValue("ru-RU,ru;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue(AppConfiguration.userAgent, forHTTPHeaderField: "User-Agent")

        if !AppConfiguration.applicationToken.isEmpty {
            request.setValue(AppConfiguration.applicationToken, forHTTPHeaderField: "X-Application")
        }

        if requiresAuth, let token = AuthTokenStore.token {
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        }

        if let rawBody {
            request.setValue(contentType ?? "application/octet-stream", forHTTPHeaderField: "Content-Type")
            request.httpBody = rawBody
        } else if let jsonBody {
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: jsonBody)
        }

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch let error as URLError where error.code == .cancelled {
            throw APIError.cancelled
        } catch is CancellationError {
            throw APIError.cancelled
        } catch {
            throw APIError.network
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.network
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let message = Self.errorMessage(from: data)
            if httpResponse.statusCode == 401 {
                throw APIError.unauthorized(message: message)
            }
            throw APIError.server(status: httpResponse.statusCode, message: message)
        }

        return data
    }

    private static func errorMessage(from data: Data) -> String? {
        guard !data.isEmpty else { return nil }
        if let envelope = try? JSONDecoder().decode(APIErrorEnvelope.self, from: data) {
            if let error = envelope.error?.trimmingCharacters(in: .whitespacesAndNewlines), !error.isEmpty {
                return error
            }
            if let message = envelope.message?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
                return message
            }
            if let warning = envelope.warnings?.first?.message, !warning.isEmpty {
                return warning
            }
        }
        if let text = String(data: data, encoding: .utf8) {
            let cleaned = text
                .replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            if !cleaned.isEmpty {
                return String(cleaned.prefix(180))
            }
        }
        return nil
    }
}

private struct APIEnvelope<T: Decodable>: Decodable {
    let response: T
}

private struct APIErrorEnvelope: Decodable {
    let error: String?
    let message: String?
    let warnings: [APIWarning]?
}

private struct APIWarning: Decodable {
    let code: String?
    let message: String?
}

private struct LoginResponse: Decodable {
    let success: Bool?
    let token: String?
}

private struct TokenResponse: Decodable {
    let token: String?
}
