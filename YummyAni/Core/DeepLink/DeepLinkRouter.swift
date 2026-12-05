import Foundation
import Combine
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// Разбирает ссылки вида `yummyani://anime/21747`,
/// `https://yummyani.me/catalog/item/{slug}` и `https://yani.tv/a21747`.
/// Для slug-ссылок ID достаётся из meta-тега страницы.
@MainActor
final class DeepLinkRouter: ObservableObject {
    struct Target: Identifiable, Equatable {
        let id: Int
    }

    @Published var target: Target?
    @Published private(set) var isResolving = false
    @Published var errorMessage: String?

    private var resolveTask: Task<Void, Never>?

    func handle(_ url: URL) {
        resolveTask?.cancel()
        errorMessage = nil

        if let id = Self.directAnimeID(from: url) {
            target = Target(id: id)
            return
        }

        guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
            errorMessage = "Ссылка не похожа на страницу аниме."
            return
        }

        isResolving = true
        resolveTask = Task { @MainActor in
            defer { isResolving = false }
            do {
                let id = try await Self.resolveAnimeID(from: url)
                guard !Task.isCancelled else { return }
                target = Target(id: id)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                errorMessage = (error as? LocalizedError)?.errorDescription
                    ?? "Не удалось открыть ссылку. Попробуйте ещё раз."
            }
        }
    }

    private static func directAnimeID(from url: URL) -> Int? {
        let scheme = url.scheme?.lowercased() ?? ""
        let host = url.host?.lowercased() ?? ""
        let path = url.pathComponents.filter { $0 != "/" }

        if let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
           let items = components.queryItems {
            for name in ["anime", "anime_id", "id"] {
                if let value = items.first(where: { $0.name == name })?.value,
                   let id = Int(value),
                   id > 0 {
                    return id
                }
            }
        }

        if scheme == "yummyani" {
            if let last = path.last, let id = Int(last), id > 0 {
                return id
            }
            if let id = Int(host), id > 0 {
                return id
            }
            return nil
        }

        let isSite = host == "yani.tv" || host.hasSuffix(".yani.tv")
            || host == "yummyani.me" || host.hasSuffix(".yummyani.me")
        guard isSite else { return nil }

        if let last = path.last {
            if let id = Int(last), id > 0 {
                return id
            }
            if last.hasPrefix("a"), let id = Int(last.dropFirst()), id > 0 {
                return id
            }
        }

        return nil
    }

    private static func resolveAnimeID(from url: URL) async throws -> Int {
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        request.setValue(
            "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
            forHTTPHeaderField: "User-Agent"
        )
        request.setValue("ru-RU,ru;q=0.9", forHTTPHeaderField: "Accept-Language")

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse,
              (200..<300).contains(httpResponse.statusCode) else {
            throw DeepLinkError.notFound
        }

        guard let html = String(data: data, encoding: .utf8),
              let id = pageID(from: html) else {
            throw DeepLinkError.notFound
        }
        return id
    }

    private static func pageID(from html: String) -> Int? {
        let patterns = [
            #"<meta[^>]*id=["']page_id["'][^>]*content=["'](\d+)["']"#,
            #"page_id[^>]{0,160}content=["'](\d+)["']"#
        ]
        let range = NSRange(html.startIndex..<html.endIndex, in: html)

        for pattern in patterns {
            guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
                continue
            }
            guard let match = regex.firstMatch(in: html, options: [], range: range),
                  match.numberOfRanges > 1,
                  let valueRange = Range(match.range(at: 1), in: html),
                  let id = Int(html[valueRange]),
                  id > 0 else {
                continue
            }
            return id
        }

        return nil
    }
}

enum DeepLinkError: LocalizedError {
    case notFound

    var errorDescription: String? {
        switch self {
        case .notFound:
            return "Не удалось найти аниме по этой ссылке."
        }
    }
}
