import Foundation
import SwiftUI
import UIKit

struct RemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    var placeholderIcon: String = "photo"

    @StateObject private var loader = RemoteImageLoader()

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Theme.surface)

            if let image = loader.image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                Image(systemName: placeholderIcon)
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Theme.textTertiary)
                    .opacity(loader.isLoading ? 0.5 : 1)
            }
        }
        .clipped()
        .task(id: url) {
            await MainActor.run {
                loader.load(url: url)
            }
        }
    }
}

@MainActor
final class RemoteImageLoader: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var isLoading = false

    private var task: Task<Void, Never>?
    private var requestedURL: URL?

    func load(url: URL?) {
        guard let url else {
            task?.cancel()
            requestedURL = nil
            image = nil
            isLoading = false
            return
        }

        if requestedURL == url {
            return
        }

        if let cached = ImageCache.shared.image(for: url) {
            task?.cancel()
            requestedURL = url
            image = cached
            isLoading = false
            return
        }

        task?.cancel()
        requestedURL = url
        image = nil
        isLoading = true

        task = Task { [weak self] in
            do {
                var request = URLRequest(url: url)
                request.setValue(AppConfiguration.userAgent, forHTTPHeaderField: "User-Agent")
                request.setValue("image/avif,image/webp,image/*,*/*;q=0.8", forHTTPHeaderField: "Accept")

                let (data, response) = try await URLSession.shared.data(for: request)
                guard !Task.isCancelled else { return }
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    self?.isLoading = false
                    return
                }
                guard let decoded = UIImage(data: data) else {
                    self?.isLoading = false
                    return
                }

                ImageCache.shared.insert(decoded, for: url, dataSize: data.count)
                self?.image = decoded
                self?.isLoading = false
            } catch {
                guard !Task.isCancelled else { return }
                self?.isLoading = false
            }
        }
    }

}

final class ImageCache {
    static let shared = ImageCache()

    private let cache = NSCache<NSURL, UIImage>()

    private init() {
        cache.countLimit = 300
        cache.totalCostLimit = 120 * 1024 * 1024
    }

    func image(for url: URL) -> UIImage? {
        cache.object(forKey: url as NSURL)
    }

    func insert(_ image: UIImage, for url: URL, dataSize: Int) {
        cache.setObject(image, forKey: url as NSURL, cost: max(dataSize, 1))
    }
}
