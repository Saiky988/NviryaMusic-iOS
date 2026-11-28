import Foundation
import UIKit

final class ImageCache {
    static let shared = ImageCache()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 80
        c.totalCostLimit = 40 * 1024 * 1024 // 40 MB cap
        return c
    }()

    private let urlCache = URLCache(
        memoryCapacity: 15 * 1024 * 1024,
        diskCapacity: 60 * 1024 * 1024
    )

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = urlCache
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    private var trackedMemoryBytes: Int = 0
    private let lock = NSLock()

    func cachedImage(for url: URL) -> UIImage? {
        cache.object(forKey: url.absoluteString as NSString)
    }

    func loadImage(from url: URL) async -> UIImage? {
        let key = url.absoluteString as NSString
        if let existing = cache.object(forKey: key) {
            return existing
        }
        guard let (data, response) = try? await session.data(from: url),
              let http = response as? HTTPURLResponse,
              (200...299).contains(http.statusCode),
              let image = UIImage(data: data) else {
            return nil
        }
        let cost = data.count
        cache.setObject(image, forKey: key, cost: cost)
        lock.lock()
        trackedMemoryBytes = min(trackedMemoryBytes + cost, 40 * 1024 * 1024)
        lock.unlock()
        return image
    }

    var diskUsageBytes: Int {
        urlCache.currentDiskUsage
    }

    var memoryUsageBytes: Int {
        lock.lock()
        let mem = trackedMemoryBytes + urlCache.currentMemoryUsage
        lock.unlock()
        return mem
    }

    var totalUsageBytes: Int {
        diskUsageBytes + memoryUsageBytes
    }

    func clear() {
        cache.removeAllObjects()
        urlCache.removeAllCachedResponses()
        lock.lock()
        trackedMemoryBytes = 0
        lock.unlock()
    }
}
