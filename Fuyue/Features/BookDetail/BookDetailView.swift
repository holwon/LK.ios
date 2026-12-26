import SwiftUI

struct BookDetailView: View {
    let bookID: Int

    var body: some View {
        EmptyStateView(title: "书籍详情", message: "详情页建设中（书籍 \(bookID)）")
            .navigationTitle("书籍详情")
    }
}
