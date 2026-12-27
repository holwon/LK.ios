import SwiftUI
import UIKit

struct CachedAsyncImage: View {
    let url: URL?
    let cache: ImageCache?
    var contentMode: ContentMode = .fit
    var onImageLoaded: ((UIImage) -> Void)? = nil

    @State private var image: UIImage?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: contentMode)
            } else if isLoading {
                ProgressView()
            } else {
                Color.clear
            }
        }
        .onAppear {
            Task { await load() }
        }
        .onChange(of: url) { _, _ in
            Task { await load() }
        }
    }

    @MainActor
    private func load() async {
        guard let url else {
            image = nil
            return
        }
        if let cached = ImageMemoryCache.shared.image(for: url) {
            image = cached
            onImageLoaded?(cached)
            return
        }
        image = nil
        isLoading = true
        defer { isLoading = false }
        guard let loaded = await ImageLoader.loadImage(for: url, cache: cache),
              !Task.isCancelled else {
            return
        }
        image = loaded
        onImageLoaded?(loaded)
    }
}
