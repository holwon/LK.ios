import SwiftUI

struct AccountView: View {
    var body: some View {
        EmptyStateView(title: "我的", message: "个人中心即将上线", systemImage: "person.crop.circle")
            .navigationTitle("我的")
    }
}
