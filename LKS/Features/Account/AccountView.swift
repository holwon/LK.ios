import SwiftUI

struct AccountView: View {
    @Environment(SessionManager.self) private var sessionManager
    @State private var model = AccountViewModel()
    @State private var showsLogin = false
    @State private var showsLogoutConfirmation = false

    var body: some View {
        List {
            switch model.state {
            case .guest:
                guestSection
            case .restoring:
                Section {
                    HStack {
                        Spacer()
                        ProgressView("正在恢复登录…")
                        Spacer()
                    }
                    .padding(.vertical, 24)
                }
            case .authenticated(let profile):
                profileSection(profile)
                Section {
                    NavigationLink(value: AppRoute.userProfile(uid: profile.uid)) {
                        Text("我的主页")
                    }
                    .accessibilityIdentifier("account.myProfile")
                }
                coinSection(profile)
            }

            if let notice = sessionManager.notice {
                Section {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(.orange)
                }
            }

            Section("更多") {
                NavigationLink(value: AppRoute.cacheManagement) {
                    Text("缓存管理")
                }
                .accessibilityIdentifier("account.cache")

                NavigationLink(value: AppRoute.about) {
                    Text("关于 LKS")
                }
                .accessibilityIdentifier("account.about")
            }

            if case .authenticated = model.state {
                Section {
                    Button("退出登录", role: .destructive) {
                        showsLogoutConfirmation = true
                    }
                    .accessibilityIdentifier("account.logout")
                }
            }
        }
        .listStyle(.insetGrouped)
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
        .onChange(of: sessionManager.state, initial: true) { _, state in
            model.apply(state)
        }
    }

    private var guestSection: some View {
        Section {
            VStack(spacing: 12) {
                Image(systemName: "person.crop.circle")
                    .font(.largeTitle)
                    .imageScale(.large)
                    .foregroundStyle(.secondary)

                Text("登录 LKS")
                    .font(.title2.bold())

                Text("登录后可同步书架、阅读历史与轻币余额。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                Button("登录") {
                    showsLogin = true
                }
                .buttonStyle(.borderedProminent)
                .tint(LKSColor.primary)
                .accessibilityIdentifier("account.login")

                Text("游客状态下，书架与历史仅保存在本机。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
        }
    }

    private func profileSection(_ profile: AccountViewModel.Profile) -> some View {
        Section {
            HStack(spacing: 16) {
                avatar(url: profile.avatarURL)

                VStack(alignment: .leading, spacing: 4) {
                    Text(profile.nickname)
                        .font(.title3.bold())
                    Text("UID \(profile.uid)")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func coinSection(_ profile: AccountViewModel.Profile) -> some View {
        Section("轻币") {
            HStack {
                Text("轻币余额")
                Spacer()
                Text(profile.coinBalance.map(String.init) ?? "—")
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("account.coinBalance")
            }
        }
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
