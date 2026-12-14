import CryptoKit
import Foundation
import ImageIO
import SwiftUI
import UIKit

final class ImageMemoryCache: @unchecked Sendable {
    private let cache = NSCache<NSString, UIImage>()

    init() {
        cache.countLimit = 700
        cache.totalCostLimit = 90 * 1024 * 1024
    }

    func object(forKey key: String) -> UIImage? {
        cache.object(forKey: key as NSString)
    }

    func setObject(_ image: UIImage, forKey key: String) {
        let cost: Int
        if let cg = image.cgImage {
            cost = cg.bytesPerRow * cg.height
        } else {
            cost = max(1, Int(image.size.width * image.size.height * 4))
        }
        cache.setObject(image, forKey: key as NSString, cost: cost)
    }

    func removeAll() {
        cache.removeAllObjects()
    }
}

actor ImageCacheManager {
    static let shared = ImageCacheManager()

    private nonisolated let memoryCache = ImageMemoryCache()
    private let diskDirectory: URL
    private let session: URLSession
    private var inFlight: [String: Task<UIImage?, Never>] = [:]

    init() {
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        diskDirectory = caches.appendingPathComponent("goroIPTVImages", isDirectory: true)
        try? FileManager.default.createDirectory(at: diskDirectory, withIntermediateDirectories: true)

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 15
        config.httpMaximumConnectionsPerHost = 8
        config.requestCachePolicy = .returnCacheDataElseLoad
        config.urlCache = URLCache(memoryCapacity: 16 * 1024 * 1024, diskCapacity: 150 * 1024 * 1024)
        config.httpAdditionalHeaders = [
            "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Mobile/15E148"
        ]
        session = URLSession(configuration: config)
    }

    nonisolated static func normalizeURLString(_ raw: String?) -> String {
        (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    nonisolated static func makeURL(from normalized: String) -> URL? {
        guard !normalized.isEmpty else { return nil }
        if let direct = URL(string: normalized) {
            return direct
        }
        if let encoded = normalized.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) {
            return URL(string: encoded)
        }
        return nil
    }

    nonisolated func cachedMemoryImage(for urlString: String, maxPixelSize: Int = 480) -> UIImage? {
        let normalized = Self.normalizeURLString(urlString)
        guard !normalized.isEmpty else { return nil }
        return memoryCache.object(forKey: Self.cacheKey(normalized: normalized, maxPixelSize: maxPixelSize))
    }

    func image(for urlString: String, maxPixelSize: Int = 480) async -> UIImage? {
        let normalized = Self.normalizeURLString(urlString)
        guard !normalized.isEmpty, let url = Self.makeURL(from: normalized) else { return nil }

        let key = Self.cacheKey(normalized: normalized, maxPixelSize: maxPixelSize)
        if let cached = memoryCache.object(forKey: key) {
            return cached
        }

        if let existingTask = inFlight[key] {
            return await existingTask.value
        }

        let fileURL = diskURL(for: normalized)
        let session = self.session
        let memoryCache = self.memoryCache

        let task = Task.detached(priority: .userInitiated) { () -> UIImage? in
            if let data = try? Data(contentsOf: fileURL),
               let downsampled = Self.downsampleImage(data: data, maxPixelSize: maxPixelSize) {
                memoryCache.setObject(downsampled, forKey: key)
                return downsampled
            }

            do {
                var request = URLRequest(url: url)
                request.timeoutInterval = 15
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      !data.isEmpty,
                      let downsampled = Self.downsampleImage(data: data, maxPixelSize: maxPixelSize) else {
                    return nil
                }
                memoryCache.setObject(downsampled, forKey: key)
                try? data.write(to: fileURL, options: .atomic)
                return downsampled
            } catch {
                return nil
            }
        }

        inFlight[key] = task
        let result = await task.value
        inFlight.removeValue(forKey: key)
        return result
    }

    func clearDiskCache() {
        memoryCache.removeAll()
        inFlight.removeAll()
        try? FileManager.default.removeItem(at: diskDirectory)
        try? FileManager.default.createDirectory(at: diskDirectory, withIntermediateDirectories: true)
    }

    nonisolated static func downsampleImage(data: Data, maxPixelSize: Int) -> UIImage? {
        let sourceOptions: [CFString: Any] = [kCGImageSourceShouldCache: false]
        if let source = CGImageSourceCreateWithData(data as CFData, sourceOptions as CFDictionary) {
            let downsampleOptions: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
            ]
            if let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, downsampleOptions as CFDictionary) {
                return UIImage(cgImage: cgImage)
            }
        }
        return UIImage(data: data)
    }

    private nonisolated static func cacheKey(normalized: String, maxPixelSize: Int) -> String {
        "\(maxPixelSize)|\(normalized)"
    }

    private func diskURL(for urlString: String) -> URL {
        let digest = SHA256.hash(data: Data(urlString.utf8))
        let name = digest.map { String(format: "%02x", $0) }.joined()
        return diskDirectory.appendingPathComponent(name)
    }
}

struct CachedAsyncImage<Placeholder: View>: View {
    let urlString: String?
    var contentMode: ContentMode = .fill
    var maxPixelSize: Int = 480
    @ViewBuilder let placeholder: () -> Placeholder

    @State private var loadedImage: UIImage?
    @State private var loadedKey: String = ""

    var body: some View {
        let normalized = ImageCacheManager.normalizeURLString(urlString)
        let cacheKey = "\(maxPixelSize)|\(normalized)"
        let displayImage: UIImage? = {
            if loadedKey == cacheKey, let loadedImage {
                return loadedImage
            }
            if !normalized.isEmpty {
                return ImageCacheManager.shared.cachedMemoryImage(for: normalized, maxPixelSize: maxPixelSize)
            }
            return nil
        }()

        Group {
            if let displayImage {
                Image(uiImage: displayImage)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else {
                placeholder()
            }
        }
        .task(id: cacheKey) {
            guard !normalized.isEmpty else {
                loadedImage = nil
                loadedKey = cacheKey
                return
            }

            if let mem = ImageCacheManager.shared.cachedMemoryImage(for: normalized, maxPixelSize: maxPixelSize) {
                loadedImage = mem
                loadedKey = cacheKey
                return
            }

            if loadedKey != cacheKey {
                loadedImage = nil
                loadedKey = cacheKey
            }

            let fetched = await ImageCacheManager.shared.image(for: normalized, maxPixelSize: maxPixelSize)
            if !Task.isCancelled {
                loadedImage = fetched
                loadedKey = cacheKey
            }
        }
    }
}
