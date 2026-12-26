import SwiftUI

struct LibraryView: View {
    var body: some View {
        EmptyStateView(title: "书架", message: "书架功能即将上线", systemImage: "books.vertical")
            .navigationTitle("书架")
    }
}
