import SwiftUI

struct BookCardView: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BookCoverView(url: book.coverURL)

            Text(book.title.isEmpty ? "未命名书籍" : book.title)
                .font(FuyueFont.bookTitle)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)

            Text(book.authorName.isEmpty ? "未知作者" : book.authorName)
                .font(FuyueFont.author)
                .foregroundStyle(FuyueColor.secondaryInk)
                .lineLimit(1)
        }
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
