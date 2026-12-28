import SwiftUI

struct AccountView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var model = AccountViewModel()
    @State private var showsLogin = false
    @State private var showsLogoutConfirmation = false

    var body: some View {
        List {
            switch model.state {
            case .guest:
                guestSection
                guestSignInSection
                guestMessageSection
                guestMedalSection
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
                messageSection
                signInSection(profile: profile)
                Section {
                    NavigationLink(value: AppRoute.userProfile(uid: profile.uid)) {
                        Text("我的主页")
                    }
                    .accessibilityIdentifier("account.myProfile")
                }
                coinSection(profile)
                profileActionsSection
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

            readingStatsSection

            if let notice = sessionManager.notice {
                Section {
                    Text(notice)
                        .font(.footnote)
                        .foregroundStyle(LKSColor.star)
                }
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
        .onAppear {
            Task {
                await refreshMessageUnread()
            }
        }
        .onChange(of: sessionManager.state, initial: true) { _, state in
            model.apply(state)
            Task {
                await refreshMessageUnread()
            }
        }
    }

    private var messageSection: some View {
        Section {
            NavigationLink(value: AppRoute.messageCenter) {
                HStack(spacing: LKSSpacing.sm) {
                    Label("消息", systemImage: "bell.badge")
                    Spacer()
                    if environment.messageStore.totalUnread > 0 {
                        Text("\(environment.messageStore.totalUnread)")
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.surface)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(LKSColor.error, in: Capsule())
                            .accessibilityIdentifier("account.messagesUnread")
                    }
                }
            }
            .accessibilityIdentifier("account.messages")
        }
    }

    private var guestMedalSection: some View {
        Section {
            NavigationLink(value: AppRoute.medalCenter) {
                Label("勋章", systemImage: "rosette")
                    .foregroundStyle(LKSColor.onSurface)
            }
            .accessibilityIdentifier("account.medalCenter")
        }
    }

    private var profileActionsSection: some View {
        Section {
            NavigationLink(value: AppRoute.medalCenter) {
                HStack(spacing: LKSSpacing.sm) {
                    Label("勋章", systemImage: "rosette")
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer()
                    MedalBadgeStrip(
                        badges: sessionManager.session?.profile.medalBadges ?? [],
                        imageCache: environment.imageCache
                    )
                }
            }
            .accessibilityIdentifier("account.medalCenter")

            NavigationLink(value: AppRoute.profileEdit) {
                Label("编辑资料", systemImage: "square.and.pencil")
                    .foregroundStyle(LKSColor.onSurface)
            }
            .accessibilityIdentifier("account.profileEdit")
        }
    }

    private var readingStatsSection: some View {
        Section {
            NavigationLink(value: AppRoute.readingStats) {
                Label("阅读统计", systemImage: "chart.bar")
                    .foregroundStyle(LKSColor.onSurface)
            }
            .accessibilityIdentifier("account.readingStats")

            NavigationLink(value: AppRoute.annotations()) {
                Label("笔记与书摘", systemImage: "highlighter")
                    .foregroundStyle(LKSColor.onSurface)
            }
            .accessibilityIdentifier("account.annotations")
        }
    }

    private var guestSignInSection: some View {
        Section {
            Button {
                showsLogin = true
            } label: {
                HStack(spacing: LKSSpacing.sm) {
                    Label("签到福利", systemImage: "calendar")
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer()
                    Text("登录后签到")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("account.signInLoginPrompt")
        }
    }

    private var signInStatusText: String {
        guard let status = environment.dailySignInCoordinator.todayStatus else {
            return "今日未签到"
        }
        if status.signed {
            return "今日已签到"
        }
        return status.claimable ? "可签到" : "今日未签到"
    }

    private func signInSection(profile: AccountViewModel.Profile) -> some View {
        let status = environment.dailySignInCoordinator.todayStatus
        let statusText = signInStatusText
        return Section {
            NavigationLink(value: AppRoute.signInWelfare) {
                HStack(spacing: LKSSpacing.sm) {
                    Label("签到福利", systemImage: "calendar")
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(statusText)
                            .font(LKSFont.caption)
                            .foregroundStyle(
                                (status?.signed ?? false) ? LKSColor.primary : LKSColor.onSurfaceVariant
                            )
                        if let balance = profile.coinBalance {
                            Text("轻币 \(balance)")
                                .font(LKSFont.badge)
                                .foregroundStyle(LKSColor.star)
                        }
                    }
                }
            }
            .accessibilityIdentifier("account.signIn")
            .accessibilityLabel("签到福利")
            .accessibilityValue(statusText)
        }
    }

    private var guestMessageSection: some View {
        Section {
            Button {
                showsLogin = true
            } label: {
                HStack(spacing: LKSSpacing.sm) {
                    Label("消息", systemImage: "bell.badge")
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer()
                    Text("登录后查看")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
            }
            .accessibilityIdentifier("account.messagesLoginPrompt")
        }
    }

    private func refreshMessageUnread() async {
        await environment.messageStore.refresh(
            api: environment.api,
            isLoggedIn: sessionManager.isAuthenticated
        )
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
