import SwiftUI

struct BookCardView: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BookCoverView(url: book.coverURL)

            Text(displayTitle)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(2, reservesSpace: true)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, LKSSpacing.sm)

            Text(displayAuthor)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .lineLimit(1)
                .padding(.top, LKSSpacing.xs)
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
