import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

enum APIError: LocalizedError {
    case invalidURL
    case network
    case server(status: Int, message: String?)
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
            case 401: return "Для этого действия нужна авторизация."
            case 404: return "Аниме не найдено."
            case 429: return "Слишком много запросов. Попробуйте позже."
            default: return "Сервер вернул ошибку \(status). Попробуйте ещё раз."
            }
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

    private func get<T: Decodable>(path: String, queryItems: [URLQueryItem] = []) async throws -> T {
        guard var components = URLComponents(url: AppConfiguration.apiBaseURL, resolvingAgainstBaseURL: false) else {
            throw APIError.invalidURL
        }
        components.path = path.hasPrefix("/") ? path : "/" + path
        components.queryItems = queryItems.isEmpty ? nil : queryItems

        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("ru", forHTTPHeaderField: "Lang")
        request.setValue("ru-RU,ru;q=0.9", forHTTPHeaderField: "Accept-Language")
        request.setValue(AppConfiguration.userAgent, forHTTPHeaderField: "User-Agent")
        if !AppConfiguration.applicationToken.isEmpty {
            request.setValue(AppConfiguration.applicationToken, forHTTPHeaderField: "X-Application")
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
            throw APIError.server(
                status: httpResponse.statusCode,
                message: Self.errorMessage(from: data)
            )
        }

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
