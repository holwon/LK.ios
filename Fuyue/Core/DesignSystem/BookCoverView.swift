import SwiftUI

struct BookCoverView: View {
    let url: URL?
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(FuyueColor.coverPlaceholder)

            placeholder

            if let url {
                CachedAsyncImage(url: url, cache: environment?.imageCache, contentMode: .fill)
            }
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .stroke(FuyueColor.hairline, lineWidth: 0.5)
        }
        .accessibilityLabel(url == nil ? "书籍封面，暂无图片" : "书籍封面")
    }

    private var placeholder: some View {
        Image(systemName: "book.closed.fill")
            .font(.title2)
            .foregroundStyle(.secondary)
    }
}
