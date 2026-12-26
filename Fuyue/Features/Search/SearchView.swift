import SwiftUI

struct SearchView: View {
    var body: some View {
        EmptyStateView(title: "搜索", message: "搜索功能即将上线", systemImage: "magnifyingglass")
            .navigationTitle("搜索")
    }
}
