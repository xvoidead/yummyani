import Foundation
import SwiftUI
import UIKit

struct RemoteImage: View {
    let url: URL?
    var contentMode: ContentMode = .fill
    var placeholderIcon: String = "photo"
    var onColorExtracted: ((Color) -> Void)? = nil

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
                loader.load(url: url, extractColor: onColorExtracted != nil)
            }
        }
        .onChange(of: loader.dominantColor) { _, color in
            guard let color else { return }
            onColorExtracted?(color)
        }
        .onAppear {
            if let color = loader.dominantColor {
                onColorExtracted?(color)
            }
        }
    }
}

@MainActor
final class RemoteImageLoader: ObservableObject {
    @Published private(set) var image: UIImage?
    @Published private(set) var dominantColor: Color?
    @Published private(set) var isLoading = false

    private var task: Task<Void, Never>?
    private var requestedURL: URL?

    func load(url: URL?, extractColor: Bool = false) {
        guard let url else {
            task?.cancel()
            requestedURL = nil
            image = nil
            dominantColor = nil
            isLoading = false
            return
        }

        if requestedURL == url {
            if extractColor, dominantColor == nil, let image {
                computeDominantColorIfNeeded(image: image, url: url)
            }
            return
        }

        if let cached = ImageCache.shared.image(for: url) {
            task?.cancel()
            requestedURL = url
            image = cached
            if extractColor {
                computeDominantColorIfNeeded(image: cached, url: url)
            }
            isLoading = false
            return
        }

        task?.cancel()
        requestedURL = url
        image = nil
        dominantColor = nil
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
                if extractColor {
                    self?.computeDominantColorIfNeeded(image: decoded, url: url)
                }
                self?.isLoading = false
            } catch {
                guard !Task.isCancelled else { return }
                self?.isLoading = false
            }
        }
    }

    private func computeDominantColorIfNeeded(image: UIImage, url: URL) {
        if let cachedColor = ImageCache.shared.color(for: url) {
            dominantColor = cachedColor
            return
        }
        Task.detached(priority: .utility) {
            let extracted = Self.extractAmbientColor(from: image)
            await MainActor.run { [weak self] in
                guard self?.requestedURL == url else { return }
                if let extracted {
                    ImageCache.shared.insertColor(extracted, for: url)
                    self?.dominantColor = extracted
                }
            }
        }
    }

    nonisolated private static func extractAmbientColor(from image: UIImage) -> Color? {
        guard let cgImage = image.cgImage else { return nil }
        let width = 12
        let height = 12
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        var pixels = [UInt8](repeating: 0, count: width * height * 4)

        guard let context = CGContext(
            data: &pixels,
            width: width,
            height: height,
            bitsPerComponent: 8,
            bytesPerRow: width * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            return nil
        }

        context.interpolationQuality = .low
        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: width, height: height))

        var bestScore: Double = -1
        var bestR: Double = 0
        var bestG: Double = 0
        var bestB: Double = 0

        var sumR: Double = 0
        var sumG: Double = 0
        var sumB: Double = 0
        var count: Double = 0

        for i in stride(from: 0, to: pixels.count, by: 4) {
            let r = Double(pixels[i]) / 255.0
            let g = Double(pixels[i + 1]) / 255.0
            let b = Double(pixels[i + 2]) / 255.0
            let maxC = max(r, max(g, b))
            let minC = min(r, min(g, b))
            let sat = maxC > 0 ? (maxC - minC) / maxC : 0
            let lum = 0.299 * r + 0.587 * g + 0.114 * b

            if lum > 0.12 && lum < 0.88 {
                sumR += r
                sumG += g
                sumB += b
                count += 1
            }

            let score = sat * (1.0 - abs(lum - 0.5))
            if lum > 0.15 && lum < 0.85 && score > bestScore {
                bestScore = score
                bestR = r
                bestG = g
                bestB = b
            }
        }

        if bestScore > 0.18 {
            return Color(red: bestR, green: bestG, blue: bestB)
        }
        if count > 0 {
            return Color(red: sumR / count, green: sumG / count, blue: sumB / count)
        }
        return nil
    }
}

final class ImageCache {
    static let shared = ImageCache()

    private let cache = NSCache<NSURL, UIImage>()
    private var colors: [URL: Color] = [:]
    private let lock = NSLock()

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

    func color(for url: URL) -> Color? {
        lock.lock()
        defer { lock.unlock() }
        return colors[url]
    }

    func insertColor(_ color: Color, for url: URL) {
        lock.lock()
        defer { lock.unlock() }
        if colors.count > 200 {
            colors.removeAll()
        }
        colors[url] = color
    }
}
