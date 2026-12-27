import UIKit

@MainActor
enum ImageLoader {
    static func loadImage(for url: URL, cache: ImageCache?) async -> UIImage? {
        if let cached = ImageMemoryCache.shared.image(for: url) {
            return cached
        }
        if let cache, let data = try? await cache.data(for: url), let image = UIImage(data: data) {
            ImageMemoryCache.shared.store(image, for: url)
            return image
        }
        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let image = UIImage(data: data),
              !Task.isCancelled else {
            return nil
        }
        if let cache {
            try? await cache.store(data, for: url)
        }
        ImageMemoryCache.shared.store(image, for: url)
        return image
    }
}
