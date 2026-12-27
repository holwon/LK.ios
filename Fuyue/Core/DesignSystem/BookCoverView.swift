import SwiftUI

struct BookCoverView: View {
    let url: URL?
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: FuyueRadius.cover, style: .continuous)
                .fill(FuyueColor.coverPlaceholder)

            placeholder

            if let url {
                CachedAsyncImage(url: url, cache: environment?.imageCache, contentMode: .fill)
            }
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .frame(maxWidth: .infinity, alignment: .center)
        .clipShape(RoundedRectangle(cornerRadius: FuyueRadius.cover, style: .continuous))
        .accessibilityLabel(url == nil ? "书籍封面，暂无图片" : "书籍封面")
    }

    private var placeholder: some View {
        Image(systemName: "book.closed.fill")
            .font(.title2)
            .foregroundStyle(FuyueColor.onSurfaceVariant)
    }
}
