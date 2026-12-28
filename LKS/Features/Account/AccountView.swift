import SwiftUI

struct AccountView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var model = AccountViewModel()
    @State private var showsLogin = false
    @State private var showsLogoutConfirmation = false
    @State private var showsLevelRules = false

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
                signInSection
                Section {
                    NavigationLink(value: AppRoute.userProfile(uid: profile.uid)) {
                        Text("我的主页")
                    }
                    .accessibilityIdentifier("account.myProfile")
                }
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
        .sheet(isPresented: $showsLevelRules) {
            LevelRulesView()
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
        .task(id: sessionManager.isAuthenticated) {
            guard sessionManager.isAuthenticated else {
                return
            }
            await sessionManager.refreshProfile(api: environment.api)
        }
        .refreshable {
            await refreshMessageUnread()
            guard sessionManager.isAuthenticated else {
                return
            }
            await sessionManager.refreshProfile(api: environment.api)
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
        if status.claimable {
            return "可签到"
        }
        return status.enabled ? "今日未签到" : "未开启"
    }

    private var signInSection: some View {
        let status = environment.dailySignInCoordinator.todayStatus
        let statusText = signInStatusText
        return Section {
            NavigationLink(value: AppRoute.signInWelfare) {
                HStack(spacing: LKSSpacing.sm) {
                    Label("签到福利", systemImage: "calendar")
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer()
                    Text(statusText)
                        .font(LKSFont.caption)
                        .foregroundStyle(
                            (status?.signed ?? false) ? LKSColor.primary : LKSColor.onSurfaceVariant
                        )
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
            VStack(alignment: .leading, spacing: LKSSpacing.md) {
                HStack(alignment: .center, spacing: LKSSpacing.md) {
                    avatar(url: profile.avatarURL)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(profile.nickname)
                            .font(.title3.bold())
                            .foregroundStyle(LKSColor.onSurface)
                        HStack(spacing: LKSSpacing.sm) {
                            Text(profile.uidText)
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                                .monospacedDigit()
                            if profile.isBrave {
                                Text("勇者")
                                    .font(LKSFont.badge)
                                    .foregroundStyle(LKSColor.star)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(LKSColor.star.opacity(0.16), in: Capsule())
                            }
                        }
                    }
                    Spacer(minLength: 0)
                }

                if let level = profile.accountLevel {
                    levelTrack(level)
                }

                HStack(spacing: LKSSpacing.lg) {
                    if let userGroup = profile.userGroupText {
                        HStack(spacing: 4) {
                            Text("用户组")
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                            Text(userGroup)
                                .foregroundStyle(LKSColor.onSurface)
                                .accessibilityIdentifier("account.levelName")
                        }
                        .font(LKSFont.caption)
                        .accessibilityElement(children: .contain)
                        .accessibilityIdentifier("account.userGroup")
                    }
                    HStack(spacing: 4) {
                        Image(systemName: "c.circle.fill")
                            .foregroundStyle(LKSColor.star)
                            .accessibilityHidden(true)
                        Text("轻币")
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Text(profile.coinBalance.map(String.init) ?? "—")
                            .foregroundStyle(LKSColor.onSurface)
                            .fontWeight(.semibold)
                            .monospacedDigit()
                            .accessibilityIdentifier("account.coinBalance")
                    }
                    .font(LKSFont.caption)
                    Spacer(minLength: 0)
                }
            }
            .padding(.vertical, 4)
        }
    }

    private func levelTrack(_ level: AccountLevel) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            HStack(alignment: .center, spacing: LKSSpacing.sm) {
                HStack(spacing: 4) {
                    Text("积分")
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Text("\(level.exp)")
                        .foregroundStyle(LKSColor.onSurface)
                        .fontWeight(.semibold)
                        .monospacedDigit()
                        .accessibilityIdentifier("account.exp")
                }
                .font(LKSFont.caption)

                if let hint = level.nextLevelHint {
                    Text(hint)
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 0)
                Button {
                    showsLevelRules = true
                } label: {
                    Image(systemName: "questionmark.circle")
                        .font(.footnote)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .frame(width: 28, height: 28)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("查看等级积分规则")
                .accessibilityIdentifier("account.levelRules")
            }

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(LKSColor.surfaceContainer)
                    Capsule()
                        .fill(LKSColor.primary)
                        .frame(width: max(4, geometry.size.width * level.progressFraction))
                }
            }
            .frame(height: 5)
            .accessibilityElement()
            .accessibilityLabel("等级积分进度")
            .accessibilityValue("\(level.exp) 积分 · \(level.currentName)")
            .accessibilityIdentifier("account.levelProgress")

            HStack(spacing: 0) {
                ForEach(Array(AccountLevel.names.enumerated()), id: \.offset) { index, name in
                    Text(name)
                        .font(.system(size: 10, weight: index == level.index ? .semibold : .regular))
                        .foregroundStyle(
                            index == level.index ? LKSColor.primary : LKSColor.onSurfaceVariant
                        )
                        .frame(maxWidth: .infinity)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
        }
    }

    private func avatar(url: URL?) -> some View {
        ZStack {
            Circle()
                .fill(LKSColor.surfaceContainer)
            Image(systemName: "person.crop.circle.fill")
                .resizable()
                .scaledToFit()
                .foregroundStyle(LKSColor.onSurfaceVariant.opacity(0.6))
            if url != nil {
                CachedAsyncImage(url: url, cache: environment.imageCache, contentMode: .fill)
            }
        }
        .frame(width: 64, height: 64)
        .clipShape(Circle())
        .accessibilityLabel("头像")
    }
}

private struct LevelRulesView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("等级积分规则") {
                    ForEach(Array(AccountLevel.names.enumerated()), id: \.offset) { index, name in
                        HStack {
                            Text(name)
                            Spacer()
                            Text("\(AccountLevel.thresholds[index]) 积分起")
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                                .monospacedDigit()
                        }
                    }
                }
                Section {
                    Text("获取积分（暂未开放）")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
            }
            .navigationTitle("等级积分规则")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .accessibilityIdentifier("level-rules-done")
                }
            }
        }
        .accessibilityIdentifier("level-rules-screen")
    }
}
