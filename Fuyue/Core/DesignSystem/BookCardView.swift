import SwiftUI

struct BookCardView: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BookCoverView(url: book.coverURL)

            Text(displayTitle)
                .font(FuyueFont.body)
                .foregroundStyle(FuyueColor.onSurface)
                .lineLimit(2, reservesSpace: true)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, FuyueSpacing.sm)

            Text(displayAuthor)
                .font(FuyueFont.caption)
                .foregroundStyle(FuyueColor.onSurfaceVariant)
                .lineLimit(1)
                .padding(.top, FuyueSpacing.xs)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(displayTitle)，\(displayAuthor)")
        .accessibilityHint("打开书籍详情")
    }

    private var displayTitle: String {
        book.title.isEmpty ? "未命名书籍" : book.title
    }

    private var displayAuthor: String {
        book.authorName.isEmpty ? "未知作者" : book.authorName
    }
}
