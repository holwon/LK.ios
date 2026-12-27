import SwiftUI

struct BookCoverView: View {
    let url: URL?
    var onImageLoaded: ((UIImage) -> Void)? = nil
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: LKSRadius.cover, style: .continuous)
                .fill(LKSColor.coverPlaceholder)

            placeholder

            if let url {
                CachedAsyncImage(
                    url: url,
                    cache: environment?.imageCache,
                    contentMode: .fill,
                    onImageLoaded: onImageLoaded
                )
            }
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .frame(maxWidth: .infinity, alignment: .center)
        .clipShape(RoundedRectangle(cornerRadius: LKSRadius.cover, style: .continuous))
        .accessibilityLabel(url == nil ? "书籍封面，暂无图片" : "书籍封面")
    }

    private var placeholder: some View {
        Image(systemName: "book.closed.fill")
            .font(.title2)
            .foregroundStyle(LKSColor.onSurfaceVariant)
    }
}
