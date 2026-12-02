import CoreImage
import Foundation
import UIKit

final class ImageCache {
    static let shared = ImageCache()

    private let cache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 80
        c.totalCostLimit = 64 * 1024 * 1024
        return c
    }()

    private let backdropCache: NSCache<NSString, UIImage> = {
        let c = NSCache<NSString, UIImage>()
        c.countLimit = 24
        c.totalCostLimit = 12 * 1024 * 1024
        return c
    }()

    private let ciContext = CIContext(options: [.useSoftwareRenderer: false])

    private let urlCache = URLCache(
        memoryCapacity: 20 * 1024 * 1024,
        diskCapacity: 80 * 1024 * 1024
    )

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.default
        config.urlCache = urlCache
        config.timeoutIntervalForRequest = 15
        return URLSession(configuration: config)
    }()

    func cachedImage(for url: URL) -> UIImage? {
        cache.object(forKey: url.absoluteString as NSString)
    }

    /// Only returns an immediate cache hit if the highest-priority HD URL is already cached
    /// so a stale low-res thumbnail never preempts an HD 720p/1080p upgrade.
    func cachedImage(for candidates: [URL]) -> UIImage? {
        guard let primary = candidates.first else { return nil }
        return cache.object(forKey: primary.absoluteString as NSString)
    }

    func cachedBackdrop(for candidates: [URL]) -> UIImage? {
        guard let primary = candidates.first else { return nil }
        return backdropCache.object(forKey: primary.absoluteString as NSString)
    }

    func loadImage(from url: URL) async -> UIImage? {
        await loadImage(from: [url])
    }

    /// Walks candidates strictly in priority order (highest resolution first),
    /// skipping HTTP 404s and low-res placeholders (< 400px) whenever higher-res fallbacks remain.
    func loadImage(from candidates: [URL]) async -> UIImage? {
        guard let primary = candidates.first else { return nil }
        if let existingPrimary = cache.object(forKey: primary.absoluteString as NSString) {
            return existingPrimary
        }

        for (index, url) in candidates.enumerated() {
            let key = url.absoluteString as NSString
            let isLast = index == candidates.count - 1

            if let existing = cache.object(forKey: key) {
                if isLast || existing.size.width >= 400 {
                    return existing
                }
                continue
            }

            if url.isFileURL {
                if let data = try? Data(contentsOf: url), let image = UIImage(data: data) {
                    cache.setObject(image, forKey: key, cost: data.count)
                    cache.setObject(image, forKey: primary.absoluteString as NSString, cost: data.count)
                    return image
                }
                continue
            }

            guard let (data, response) = try? await session.data(from: url),
                  let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode),
                  let image = UIImage(data: data) else {
                continue
            }

            // Skip YouTube's 120x90 gray placeholder or blurry tiny thumbnails when HD fallbacks remain
            if !isLast && image.size.width < 400 {
                continue
            }

            cache.setObject(image, forKey: key, cost: data.count)
            cache.setObject(image, forKey: primary.absoluteString as NSString, cost: data.count)
            return image
        }

        return nil
    }

    /// Pre-renders a rich, smooth Apple Music-style blurred ambient backdrop off the main thread
    /// once per track for 120fps zero-lag rendering.
    func loadAmbientBackdrop(from candidates: [URL]) async -> UIImage? {
        if let existing = cachedBackdrop(for: candidates) {
            return existing
        }
        guard let source = await loadImage(from: candidates) else { return nil }
        let rendered = await Task.detached(priority: .userInitiated) { [weak self] () -> UIImage? in
            guard let self else { return nil }
            return self.makeBlurredBackdrop(from: source)
        }.value

        if let rendered, let primaryKey = candidates.first?.absoluteString as NSString? {
            backdropCache.setObject(rendered, forKey: primaryKey, cost: 96 * 96 * 4)
        }
        return rendered
    }

    private func makeBlurredBackdrop(from image: UIImage) -> UIImage? {
        let thumbSize = CGSize(width: 96, height: 96)
        let renderer = UIGraphicsImageRenderer(size: thumbSize)
        let small = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: thumbSize))
        }
        guard let ciInput = CIImage(image: small) else { return small }
        let extent = ciInput.extent

        let clamped = ciInput.clampedToExtent()
        guard let blur = CIFilter(name: "CIGaussianBlur") else { return small }
        blur.setValue(clamped, forKey: kCIInputImageKey)
        blur.setValue(24.0, forKey: kCIInputRadiusKey)

        guard let blurred = blur.outputImage else { return small }
        guard let color = CIFilter(name: "CIColorControls") else {
            if let cg = ciContext.createCGImage(blurred, from: extent) {
                return UIImage(cgImage: cg)
            }
            return small
        }
        color.setValue(blurred, forKey: kCIInputImageKey)
        color.setValue(1.42, forKey: kCIInputSaturationKey)
        color.setValue(-0.02, forKey: kCIInputBrightnessKey)
        color.setValue(0.92, forKey: kCIInputContrastKey)

        guard let output = color.outputImage?.cropped(to: extent),
              let cgImage = ciContext.createCGImage(output, from: extent) else {
            return small
        }
        return UIImage(cgImage: cgImage)
    }

    func clear() {
        cache.removeAllObjects()
        backdropCache.removeAllObjects()
        urlCache.removeAllCachedResponses()
    }
}
