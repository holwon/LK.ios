import SwiftUI

struct SignInWelfareView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var model: SignInViewModel?
    @State private var showsLogin = false
    @State private var toastMessage: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let model {
                content(model)
            } else {
                Section {
                    HStack {
                        Spacer()
                        ProgressView("正在加载签到状态…")
                        Spacer()
                    }
                    .padding(.vertical, 24)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("签到福利")
        .navigationBarTitleDisplayMode(.inline)
        .overlay(alignment: .bottom) {
            if let toastMessage {
                LKSToast(message: toastMessage)
                    .accessibilityIdentifier("sign-in-toast")
                    .task(id: toastMessage) {
                        try? await Task.sleep(for: .seconds(1.6))
                        guard !Task.isCancelled else {
                            return
                        }
                        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                            self.toastMessage = nil
                        }
                    }
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: toastMessage)
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .onAppear {
            guard model == nil else {
                return
            }
            guard let uid = sessionManager.session?.uid else {
                return
            }
            model = SignInViewModel(uid: uid, coordinator: environment.dailySignInCoordinator)
            Task {
                await model?.refresh(api: environment.api)
            }
        }
    }

    @ViewBuilder
    private func content(_ model: SignInViewModel) -> some View {
        switch model.phase {
        case .idle, .loading where model.detail == nil:
            Section {
                HStack {
                    Spacer()
                    ProgressView("正在加载签到状态…")
                    Spacer()
                }
                .padding(.vertical, 24)
            }
        case .failed(let message):
            failedSection(message: message, model: model)
        case .loading, .loaded:
            loadedSections(model)
        }
    }

    @ViewBuilder
    private func failedSection(message: String, model: SignInViewModel) -> some View {
        Section {
            EmptyStateView(
                title: "签到状态加载失败",
                message: message,
                systemImage: "calendar.badge.exclamationmark"
            )
            Button {
                Task {
                    await model.refresh(api: environment.api)
                }
            } label: {
                Text("重试")
                    .fontWeight(.semibold)
                    .frame(maxWidth: .infinity)
                    .frame(minHeight: LKSSize.touchTarget)
            }
            .accessibilityIdentifier("sign-in.retry")
        }
    }

    @ViewBuilder
    private func loadedSections(_ model: SignInViewModel) -> some View {
        if let detail = model.detail {
            Section {
                VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                    Text(detail.displayTitle)
                        .font(LKSFont.sectionTitle)
                    if !detail.subtitle.isEmpty {
                        Text(detail.subtitle)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 4)
            }

            if !detail.rewards.isEmpty {
                Section("七日奖励") {
                    rewardGrid(detail: detail)
                        .padding(.vertical, 4)
                }
            }

            Section {
                progressRows(detail: detail)
            }

            if let errorMessage = model.errorMessage {
                Section {
                    Text(errorMessage)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.error)
                        .accessibilityIdentifier("sign-in.error")
                }
            }

            if let successMessage = model.successMessage {
                Section {
                    Text(successMessage)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.primary)
                        .accessibilityIdentifier("sign-in.success")
                }
            }

            Section {
                Button {
                    Task {
                        _ = await model.claim(api: environment.api)
                        if let balance = environment.dailySignInCoordinator.takeLatestCoinBalance() {
                            sessionManager.updateCoinBalance(balance)
                        }
                    }
                } label: {
                    HStack {
                        Spacer()
                        if model.isSubmitting {
                            ProgressView()
                                .tint(.white)
                        } else {
                            Text(model.buttonTitle)
                                .font(LKSFont.button)
                        }
                        Spacer()
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(LKSColor.primary)
                .disabled(!model.canSubmit || model.isSubmitting)
                .frame(minHeight: LKSSize.buttonHeight)
                .listRowBackground(Color.clear)
                .accessibilityIdentifier("sign-in.submit")
            }
        } else {
            Section {
                EmptyStateView(
                    title: "暂无签到活动",
                    message: "签到福利当前不可用。",
                    systemImage: "calendar"
                )
            }
        }
    }

    private func rewardGrid(detail: SignInDetail) -> some View {
        let columns = Array(
            repeating: GridItem(.flexible(), spacing: LKSSpacing.sm),
            count: 7
        )
        return LazyVGrid(columns: columns, spacing: LKSSpacing.sm) {
            ForEach(detail.rewards, id: \.day) { day in
                rewardCell(day: day, isCurrent: day.day == detail.currentDay)
            }
        }
    }

    private func rewardCell(day: SignInDay, isCurrent: Bool) -> some View {
        let state = Self.cellState(day: day)
        return VStack(spacing: LKSSpacing.xs) {
            Text("第 \(day.day) 天")
                .font(LKSFont.badge)
                .foregroundStyle(isCurrent ? LKSColor.primary : LKSColor.onSurfaceVariant)
            Image(systemName: "c.circle.fill")
                .foregroundStyle(LKSColor.star)
                .accessibilityHidden(true)
            Text("\(day.rewardAmount)")
                .font(LKSFont.captionMedium)
                .monospacedDigit()
                .foregroundStyle(LKSColor.onSurface)
            statusCapsule(state)
        }
        .padding(.vertical, LKSSpacing.sm)
        .frame(maxWidth: .infinity)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
        .overlay(
            RoundedRectangle(cornerRadius: LKSRadius.card)
                .stroke(isCurrent ? LKSColor.primary : Color.clear, lineWidth: 2)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("第 \(day.day) 天，\(day.rewardAmount) 轻币，\(state.accessibilityText)")
        .accessibilityIdentifier("sign-in.day.\(day.day)")
    }

    private func statusCapsule(_ state: CellState) -> some View {
        Group {
            switch state {
            case .claimed:
                HStack(spacing: 2) {
                    Image(systemName: "checkmark")
                    Text("已领")
                }
                .font(LKSFont.badge)
                .foregroundStyle(LKSColor.primary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(LKSColor.primaryContainer, in: Capsule())
            case .claimable:
                Text("可领")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onPrimary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(LKSColor.primary, in: Capsule())
            case .locked:
                Text("未到")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(LKSColor.surface, in: Capsule())
            }
        }
    }

    @ViewBuilder
    private func progressRows(detail: SignInDetail) -> some View {
        HStack {
            Text("当前进度")
            Spacer()
            Text("\(detail.progress) / \(max(detail.totalProgress, detail.rewards.count))")
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .monospacedDigit()
                .accessibilityIdentifier("sign-in.progress")
        }
        HStack {
            Text("今日状态")
            Spacer()
            Text(model?.statusText ?? "")
                .foregroundStyle(detail.isSignedToday ? LKSColor.primary : LKSColor.onSurfaceVariant)
                .accessibilityIdentifier("sign-in.status")
        }
    }

    private enum CellState {
        case claimed
        case claimable
        case locked

        var accessibilityText: String {
            switch self {
            case .claimed: "已领取"
            case .claimable: "可领取"
            case .locked: "未到"
            }
        }
    }

    private static func cellState(day: SignInDay) -> CellState {
        if day.claimed {
            return .claimed
        }
        if day.claimable {
            return .claimable
        }
        return .locked
    }
}
