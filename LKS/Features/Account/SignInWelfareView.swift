import SwiftUI

struct SignInWelfareView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @State private var model: SignInViewModel?
    @State private var showsLogin = false

    var body: some View {
        Group {
            if sessionManager.isAuthenticated {
                authenticatedContent
            } else if case .restoring = sessionManager.state {
                loadingView
            } else {
                guestContent
            }
        }
        .background(LKSColor.surface)
        .navigationTitle("签到福利")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .task(id: sessionManager.session?.uid) {
            guard let uid = sessionManager.session?.uid else {
                model = nil
                return
            }
            if model?.uid != uid {
                model = SignInViewModel(uid: uid, coordinator: environment.dailySignInCoordinator)
            }
            await model?.refresh(api: environment.signInAPI)
        }
    }

    @ViewBuilder
    private var authenticatedContent: some View {
        if let model {
            if let detail = model.detail {
                loadedView(detail: detail, model: model)
            } else {
                switch model.phase {
                case .idle, .loading:
                    loadingView
                case .failed(let message):
                    loadFailureView(message: message, model: model)
                case .loaded:
                    emptyView(model: model)
                }
            }
        } else {
            loadingView
        }
    }

    private var loadingView: some View {
        ScrollView {
            SignInSkeletonView()
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.top, LKSSpacing.sm)
                .padding(.bottom, LKSSpacing.lg)
                .frame(maxWidth: 820)
                .frame(maxWidth: .infinity)
        }
    }

    private func loadFailureView(message: String, model: SignInViewModel) -> some View {
        ScrollView {
            SignInErrorStateView(message: message) {
                Task {
                    await model.refresh(api: environment.signInAPI)
                }
            }
            .padding(.top, 48)
        }
    }

    private func emptyView(model: SignInViewModel) -> some View {
        ScrollView {
            SignInEmptyStateView {
                Task {
                    await model.refresh(api: environment.signInAPI)
                }
            }
            .padding(.top, 48)
        }
    }

    private var guestContent: some View {
        ScrollView {
            VStack(spacing: LKSSpacing.lg) {
                ZStack {
                    Circle()
                        .fill(LKSColor.primaryContainer)
                    Image(systemName: "calendar")
                        .font(.system(size: 32, weight: .medium))
                        .foregroundStyle(LKSColor.primary)
                }
                .frame(width: 84, height: 84)
                .accessibilityHidden(true)

                VStack(spacing: 6) {
                    Text("登录后查看签到福利")
                        .font(.title3.bold())
                        .foregroundStyle(LKSColor.onSurface)
                        .multilineTextAlignment(.center)
                    Text("每日签到可领取轻币奖励，连续签到 7 天奖励更丰厚。")
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Button {
                    showsLogin = true
                } label: {
                    Text("登录")
                        .font(LKSFont.button)
                        .foregroundStyle(LKSColor.onPrimary)
                        .frame(maxWidth: .infinity)
                        .frame(minHeight: LKSSize.buttonHeight)
                        .background(LKSColor.primary, in: Capsule())
                }
                .buttonStyle(.plain)
                .frame(maxWidth: 320)
                .accessibilityIdentifier("sign-in.login")
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.vertical, 48)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sign-in.guest")
    }

    private func loadedView(detail: SignInDetail, model: SignInViewModel) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LKSSpacing.lg) {
                header(detail)
                if let loadErrorMessage = model.loadErrorMessage {
                    inlineLoadError(message: loadErrorMessage, model: model)
                }
                heroCard(detail: detail, model: model)
                if !detail.rewards.isEmpty {
                    rewardSection(detail: detail)
                }
                SignInRulesDisclosure()
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.top, LKSSpacing.sm)
            .padding(.bottom, LKSSpacing.lg)
            .frame(maxWidth: 820)
            .frame(maxWidth: .infinity)
        }
        .refreshable {
            await model.refresh(api: environment.signInAPI)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            bottomBar(detail: detail, model: model)
        }
    }

    private func header(_ detail: SignInDetail) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            Text(detail.displayTitle)
                .font(LKSFont.sectionTitle)
                .foregroundStyle(LKSColor.onSurface)
                .fixedSize(horizontal: false, vertical: true)
            if !detail.subtitle.isEmpty {
                Text(detail.subtitle)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func inlineLoadError(message: String, model: SignInViewModel) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.footnote)
                .foregroundStyle(LKSColor.error)
                .accessibilityHidden(true)
            Text(message)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.error)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 8)
            Button("重试") {
                Task {
                    await model.refresh(api: environment.signInAPI)
                }
            }
            .font(LKSFont.captionMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .buttonStyle(.plain)
            .accessibilityIdentifier("sign-in.retry")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 2)
        .background(LKSColor.surface, in: RoundedRectangle(cornerRadius: LKSRadius.card))
        .overlay(
            RoundedRectangle(cornerRadius: LKSRadius.card)
                .strokeBorder(LKSColor.outlineVariant, lineWidth: 1)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("sign-in.load-error")
    }

    private func heroCard(detail: SignInDetail, model: SignInViewModel) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) {
                    heroText(detail: detail, model: model)
                    progressBlock(detail: detail, model: model)
                }
            } else {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .center, spacing: LKSSpacing.md) {
                        heroText(detail: detail, model: model)
                        Spacer(minLength: LKSSpacing.sm)
                        SignInStamp(signed: detail.isSignedToday, day: detail.currentDay)
                    }
                    progressBlock(detail: detail, model: model)
                }
            }
        }
        .padding(LKSSpacing.lg)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
    }

    private func heroText(detail: SignInDetail, model: SignInViewModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(model.statusText)
                .font(.title3.bold())
                .foregroundStyle(LKSColor.onSurface)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("sign-in.status")

            if let today = detail.todayReward {
                HStack(alignment: .center, spacing: 5) {
                    SignInCoinMark(size: 16)
                    rewardSummaryText(detail: detail, today: today, model: model)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(
                    detail.isSignedToday || detail.isClaimableToday
                        ? LKSColor.onSurface
                        : LKSColor.onSurfaceVariant
                )
            } else if !model.buttonTitle.isEmpty {
                Text(model.buttonTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }

            if let hint = nextHint(detail: detail, model: model) {
                Text(hint)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let balance = sessionManager.session?.profile.coinBalance {
                Text("轻币余额 \(balance)")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .monospacedDigit()
                    .accessibilityIdentifier("sign-in.balance")
            }
        }
    }

    private func rewardSummaryText(detail: SignInDetail, today: SignInDay, model: SignInViewModel) -> Text {
        if detail.isSignedToday {
            return Text(today.rewardAmount > 0 ? "已领 \(today.rewardAmount) 轻币" : "今日已签到")
        }
        if detail.isClaimableToday {
            return Text(today.rewardAmount > 0 ? "今日可领 \(today.rewardAmount) 轻币" : "今日可签到")
        }
        return Text(today.rewardAmount > 0 ? "今日奖励 \(today.rewardAmount) 轻币" : model.buttonTitle)
    }

    private func nextHint(detail: SignInDetail, model: SignInViewModel) -> String? {
        if detail.isSignedToday {
            if let next = detail.nextReward {
                return "明日第 \(next.day) 天可领 \(next.rewardAmount) 轻币"
            }
            if detail.isCycleComplete {
                return "本轮 \(model.progressTotal) 天已完成，明日开启新一轮"
            }
            return nil
        }
        if detail.isClaimableToday {
            return "签到后奖励自动发放至轻币余额"
        }
        if !detail.enabled {
            return "活动暂未开放，请稍后再来"
        }
        return "当前暂不可签到，请稍后再来"
    }

    private func progressBlock(detail: SignInDetail, model: SignInViewModel) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    progressLabel
                    Spacer(minLength: LKSSpacing.sm)
                    progressValue(model: model)
                }
                VStack(alignment: .leading, spacing: 2) {
                    progressLabel
                    progressValue(model: model)
                }
            }
            if model.progressTotal > 0 {
                SignInProgressSegments(progress: detail.progress, total: model.progressTotal)
            }
            if let last = detail.lastSuccessDate {
                Text("最近签到 \(Formatting.dateKey(last))")
                    .font(.system(.caption2))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .monospacedDigit()
                    .accessibilityIdentifier("sign-in.lastSuccess")
            }
        }
    }

    private var progressLabel: some View {
        Text("本轮进度")
            .font(LKSFont.caption)
            .foregroundStyle(LKSColor.onSurfaceVariant)
    }

    private func progressValue(model: SignInViewModel) -> some View {
        Text(model.progressText)
            .font(.system(.footnote, design: .rounded, weight: .semibold))
            .monospacedDigit()
            .foregroundStyle(LKSColor.onSurface)
            .accessibilityIdentifier("sign-in.progress")
    }

    private func rewardSection(detail: SignInDetail) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("七日奖励")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            LazyVGrid(
                columns: SignInLayout.rewardColumns(
                    dynamicTypeSize: dynamicTypeSize,
                    horizontalSizeClass: horizontalSizeClass
                ),
                spacing: LKSSpacing.sm
            ) {
                ForEach(detail.rewards.sorted { $0.day < $1.day }, id: \.day) { day in
                    SignInRewardTile(
                        day: day,
                        isCurrent: day.day == detail.currentDay,
                        isClaimableToday: detail.isClaimableToday
                    )
                }
            }
        }
    }

    private func bottomBar(detail: SignInDetail, model: SignInViewModel) -> some View {
        let active = model.isSubmitting || model.canSubmit
        return VStack(spacing: 0) {
            Divider()
                .overlay(LKSColor.outlineVariant)
            VStack(spacing: 8) {
                if let errorMessage = model.errorMessage {
                    feedbackRow(
                        message: errorMessage,
                        systemImage: "exclamationmark.circle.fill",
                        tint: LKSColor.error,
                        identifier: "sign-in.error"
                    )
                } else if let successMessage = model.successMessage {
                    feedbackRow(
                        message: successMessage,
                        systemImage: "checkmark.circle.fill",
                        tint: LKSColor.primary,
                        identifier: "sign-in.success"
                    )
                }

                Button {
                    Task {
                        let outcome = await model.claim(api: environment.signInAPI)
                        if outcome != nil,
                           let balance = environment.dailySignInCoordinator.takeLatestCoinBalance() {
                            sessionManager.updateCoinBalance(balance)
                        }
                    }
                } label: {
                    HStack(spacing: 8) {
                        if model.isSubmitting {
                            ProgressView()
                                .tint(active ? LKSColor.onPrimary : LKSColor.onSurfaceVariant)
                        } else if detail.isSignedToday {
                            Image(systemName: "checkmark")
                                .font(.headline.weight(.semibold))
                                .accessibilityHidden(true)
                        }
                        Text(model.isSubmitting ? "签到中…" : model.buttonTitle)
                            .font(LKSFont.button)
                    }
                    .foregroundStyle(active ? LKSColor.onPrimary : LKSColor.onSurfaceVariant)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: LKSSize.buttonHeight)
                    .background(active ? LKSColor.primary : LKSColor.surfaceContainer, in: Capsule())
                }
                .buttonStyle(SignInCTAButtonStyle())
                .disabled(!model.canSubmit || model.isSubmitting)
                .accessibilityIdentifier("sign-in.submit")
                .accessibilityHint(buttonHint(detail: detail, model: model))
            }
            .frame(maxWidth: 820)
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.top, 10)
            .padding(.bottom, 8)
            .frame(maxWidth: .infinity)
        }
        .background(LKSColor.surface)
    }

    private func feedbackRow(
        message: String,
        systemImage: String,
        tint: Color,
        identifier: String
    ) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: systemImage)
                .font(.footnote)
                .foregroundStyle(tint)
                .accessibilityHidden(true)
            Text(message)
                .font(LKSFont.caption)
                .foregroundStyle(tint)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier(identifier)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func buttonHint(detail: SignInDetail, model: SignInViewModel) -> String {
        if model.isSubmitting {
            return "正在签到"
        }
        if detail.isSignedToday {
            return "今日已签到，明天再来"
        }
        if !detail.enabled {
            return "活动暂未开放"
        }
        if !detail.isClaimableToday {
            return "当前暂不可签到"
        }
        if let today = detail.todayReward, today.rewardAmount > 0 {
            return "领取今日 \(today.rewardAmount) 轻币"
        }
        return "领取今日签到奖励"
    }
}
