import SwiftUI

struct AccountView: View {
    @Environment(SessionManager.self) private var sessionManager
    @State private var showsLogin = false
    @State private var showsLogoutConfirmation = false

    var body: some View {
        Group {
            switch sessionManager.state {
            case .guest:
                guestView
            case .restoring:
                ProgressView("正在恢复登录…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .authenticated(let session):
                profileView(session)
            }
        }
        .navigationTitle("我的")
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .alert("退出登录", isPresented: $showsLogoutConfirmation) {
            Button("取消", role: .cancel) {}
            Button("退出", role: .destructive) {
                Task {
                    await sessionManager.logout()
                }
            }
        } message: {
            Text("退出后将清除本机登录状态与私有缓存。")
        }
    }

    private var guestView: some View {
        ScrollView {
            VStack(spacing: 16) {
                Image(systemName: "person.crop.circle")
                    .font(.system(size: 64))
                    .foregroundStyle(.secondary)

                Text("登录浮页")
                    .font(.title2.bold())

                Text("登录后可同步书架、阅读历史与轻币余额。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                if let notice = sessionManager.notice {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                        .multilineTextAlignment(.center)
                }

                Button("登录") {
                    showsLogin = true
                }
                .buttonStyle(.borderedProminent)
                .tint(FuyueColor.accent)
                .accessibilityIdentifier("account.login")

                Text("游客状态下，书架与历史仅保存在本机。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .padding(32)
            .frame(maxWidth: .infinity)
        }
        .background(FuyueColor.background)
    }

    private func profileView(_ session: Session) -> some View {
        List {
            Section {
                HStack(spacing: 16) {
                    avatar(url: session.profile.avatarURL)

                    VStack(alignment: .leading, spacing: 4) {
                        Text(session.profile.nickname.isEmpty ? "读者" : session.profile.nickname)
                            .font(.title3.bold())
                        Text("UID \(session.uid)")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)
            }

            if let notice = sessionManager.notice {
                Section {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }

            Section("轻币") {
                HStack {
                    Text("轻币余额")
                    Spacer()
                    Text(session.profile.coinBalance.map(String.init) ?? "—")
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("account.coinBalance")
                }
            }

            Section {
                Button("退出登录", role: .destructive) {
                    showsLogoutConfirmation = true
                }
                .accessibilityIdentifier("account.logout")
            }
        }
        .listStyle(.insetGrouped)
    }

    private func avatar(url: URL?) -> some View {
        AsyncImage(url: url) { phase in
            if case .success(let image) = phase {
                image
                    .resizable()
                    .scaledToFill()
            } else {
                Image(systemName: "person.crop.circle.fill")
                    .resizable()
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(Circle())
        .accessibilityLabel("头像")
    }
}
