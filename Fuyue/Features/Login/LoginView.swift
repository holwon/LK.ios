import SwiftUI

struct LoginView: View {
    var body: some View {
        EmptyStateView(title: "登录", message: "登录功能即将上线", systemImage: "person.badge.key")
            .navigationTitle("登录")
    }
}
