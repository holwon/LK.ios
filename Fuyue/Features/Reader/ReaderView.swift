import SwiftUI

struct ReaderView: View {
    let bookID: Int
    let chapterID: Int

    var body: some View {
        EmptyStateView(title: "阅读器", message: "阅读功能即将上线（第 \(chapterID) 章）", systemImage: "book")
            .navigationTitle("阅读")
    }
}
