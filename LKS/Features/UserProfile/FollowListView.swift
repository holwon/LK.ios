import SwiftUI

struct FollowListView: View {
    let uid: Int
    let kind: FollowListKind
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var viewModel: FollowListViewModel

    init(uid: Int, kind: FollowListKind) {
        self.uid = uid
        self.kind = kind
        _viewModel = State(initialValue: FollowListViewModel(uid: uid, kind: kind))
    }

    var body: some View {
        Group {
            switch viewModel.phase {
            case .idle, .loading where viewModel.users.isEmpty:
                VStack(spacing: LKSSpacing.md) {
                    ProgressView()
                    Text("正在加载…")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityIdentifier("follow-list-loading")
            case .failed(let message) where viewModel.users.isEmpty:
                ErrorStateView(message: message) {
                    Task {
                        await viewModel.retry(api: environment.api, cache: environment.communityCache)
                    }
                }
            default:
                listContent
            }
        }
        .background(LKSColor.surface)
        .navigationTitle(viewModel.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("follow-list-screen")
        .refreshable {
            await viewModel.refresh(api: environment.api, cache: environment.communityCache)
        }
        .task {
            await viewModel.loadIfNeeded(api: environment.api, cache: environment.communityCache)
        }
        .sheet(isPresented: loginSheetBinding) {
            LoginView()
        }
        .onChange(of: sessionManager.state) { _, newState in
            guard case .authenticated = newState, viewModel.hasPendingFollow else {
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else { return }
                await viewModel.resumePendingActionAfterLogin(api: environment.api, cache: environment.communityCache)
            }
        }
        .alert(
            "提示",
            isPresented: Binding(
                get: { viewModel.feedbackMessage != nil },
                set: { if !$0 { viewModel.clearFeedback() } }
            )
        ) {
            Button("好", role: .cancel) {
                viewModel.clearFeedback()
            }
        } message: {
            Text(viewModel.feedbackMessage ?? "")
        }
    }

    private var loginSheetBinding: Binding<Bool> {
        Binding(
            get: { viewModel.showsLoginSheet },
            set: { isPresented in
                if !isPresented {
                    viewModel.dismissLogin(isAuthenticated: sessionManager.isAuthenticated)
                }
            }
        )
    }

    @ViewBuilder
    private var listContent: some View {
        if viewModel.users.isEmpty {
            ScrollView {
                VStack(spacing: LKSSpacing.sm) {
                    Text(kind == .following ? "还没有关注任何人" : "还没有粉丝")
                        .font(LKSFont.headline)
                        .foregroundStyle(LKSColor.onSurface)
                    Text(kind == .following ? "关注的作者会显示在这里" : "别人关注你后会显示在这里")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity, minHeight: 280)
                .accessibilityIdentifier("follow-list-empty")
            }
            .refreshable {
                await viewModel.refresh(api: environment.api, cache: environment.communityCache)
            }
        } else {
            ScrollView {
                LazyVStack(spacing: 0) {
                    ForEach(viewModel.users) { user in
                        FollowUserRow(
                            user: user,
                            isFollowInFlight: viewModel.inFlightFollowUIDs.contains(user.uid),
                            onToggleFollow: {
                                Task {
                                    await viewModel.toggleFollow(
                                        user: user,
                                        isGuest: environment.isGuest,
                                        api: environment.api,
                                        cache: environment.communityCache,
                                        onUnauthorized: { await sessionManager.handleSessionExpired() }
                                    )
                                }
                            }
                        )
                        .onAppear {
                            if user.uid == viewModel.users.last?.uid {
                                Task {
                                    await viewModel.loadMore(api: environment.api, cache: environment.communityCache)
                                }
                            }
                        }
                        Rectangle()
                            .fill(LKSColor.outlineVariant)
                            .frame(height: 0.5)
                    }
                }
                .padding(.horizontal, LKSSpacing.screenMargin)

                footer
            }
        }
    }

    @ViewBuilder
    private var footer: some View {
        if viewModel.isLoadingMore {
            ProgressView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, LKSSpacing.lg)
                .accessibilityIdentifier("follow-list-loading-more")
        } else if let error = viewModel.loadMoreErrorMessage {
            HStack(spacing: LKSSpacing.sm) {
                Text(error)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Button("重试") {
                    Task {
                        await viewModel.retryLoadMore(api: environment.api, cache: environment.communityCache)
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .accessibilityIdentifier("follow-list-load-more-retry")
            }
            .padding(.vertical, LKSSpacing.md)
        } else if viewModel.hasMore {
            Button("加载更多") {
                Task {
                    await viewModel.loadMore(api: environment.api, cache: environment.communityCache)
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("follow-list-load-more")
        }
    }
}

private struct FollowUserRow: View {
    let user: FollowUser
    let isFollowInFlight: Bool
    let onToggleFollow: () -> Void
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        HStack(spacing: LKSSpacing.md) {
            NavigationLink(value: AppRoute.userProfile(uid: user.uid)) {
                HStack(spacing: LKSSpacing.md) {
                    avatar
                    VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                        HStack(spacing: LKSSpacing.sm) {
                            Text(user.displayName)
                                .font(LKSFont.bodyMedium)
                                .foregroundStyle(LKSColor.onSurface)
                                .lineLimit(1)
                            if let level = user.levelText {
                                Text(level)
                                    .font(LKSFont.badge)
                                    .foregroundStyle(LKSColor.primary)
                            }
                        }
                        if !user.signature.isEmpty {
                            Text(user.signature)
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                                .lineLimit(2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("follow-user-row-\(user.uid)")

            Button(action: onToggleFollow) {
                Text(user.followed ? "已关注" : "关注")
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(user.followed ? LKSColor.onSurfaceVariant : LKSColor.primary)
                    .padding(.horizontal, LKSSpacing.md)
                    .frame(minWidth: 72, minHeight: LKSSize.touchTarget)
                    .background(
                        user.followed ? LKSColor.surfaceContainer : LKSColor.primaryContainer,
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .disabled(isFollowInFlight)
            .accessibilityLabel(user.followed ? "取消关注 \(user.displayName)" : "关注 \(user.displayName)")
            .accessibilityIdentifier("follow-user-follow-\(user.uid)")
        }
        .padding(.vertical, LKSSpacing.xs)
    }

    private var avatar: some View {
        ZStack {
            Circle().fill(LKSColor.surfaceContainer)
            if user.avatarURL != nil {
                CachedAsyncImage(url: user.avatarURL, cache: environment?.imageCache, contentMode: .fill)
                    .frame(width: 44, height: 44)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(width: 44, height: 44)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(user.displayName)的头像")
    }
}
