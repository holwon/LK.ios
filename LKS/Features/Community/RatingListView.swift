import SwiftUI

struct RatingListView: View {
    let viewModel: RatingViewModel
    let isGuest: Bool
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    var showsNavigationChrome = true
    var onClose: (() -> Void)?

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @State private var router = AppRouter()

    private var guest: Bool {
        !sessionManager.isAuthenticated && isGuest
    }

    var body: some View {
        @Bindable var router = router
        return Group {
            if showsNavigationChrome {
                NavigationStack(path: $router.path) {
                    content
                        .appRoutes(environment: environment)
                        .navigationTitle("评分")
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("关闭") {
                                    onClose?()
                                }
                                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                                .accessibilityIdentifier("rating-list-close")
                            }
                        }
                }
                .environment(router)
            } else {
                content
            }
        }
    }

    private var content: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.md) {
                    header
                    sortTabs
                    listContent
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.lg)
            }
            .onChange(of: viewModel.comments.scrollTargetCommentID) { _, commentID in
                guard let commentID else {
                    return
                }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(180))
                    guard !Task.isCancelled else {
                        return
                    }
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo("comment-\(commentID)", anchor: .top)
                    }
                }
            }
        }
        .background(LKSColor.surface)
        .refreshable {
            await viewModel.refresh(api: api, cache: cache)
        }
        .task {
            await viewModel.loadIfNeeded(api: api, cache: cache)
        }
        .sheet(item: Binding(
            get: { viewModel.comments.sheetRoute },
            set: { viewModel.comments.setSheetRoute($0, isAuthenticated: sessionManager.isAuthenticated) }
        )) { route in
            switch route {
            case .login:
                LoginView()
            case .composer:
                CommentComposerView(
                    viewModel: viewModel.comments,
                    api: api,
                    cache: cache,
                    author: commentAuthor,
                    imageCache: imageCache
                )
            case .report(let target):
                ReportSheet(
                    target: target,
                    api: api,
                    initialSnapshot: viewModel.comments.reportDraftSnapshot,
                    onSubmitted: { message in
                        viewModel.comments.showFeedback(message)
                    },
                    onDraftSnapshot: { snapshot in
                        viewModel.comments.updateReportDraftSnapshot(snapshot)
                    },
                    onRequiresLogin: {
                        viewModel.comments.handleReportUnauthorized(target: target)
                    }
                )
            }
        }
        .confirmationDialog(
            "删除评分",
            isPresented: Binding(
                get: { viewModel.comments.deleteRequest != nil },
                set: { if !$0 { viewModel.comments.dismissDeleteRequest() } }
            ),
            presenting: viewModel.comments.deleteRequest
        ) { request in
            Button("删除", role: .destructive) {
                Task {
                    await viewModel.delete(
                        request,
                        api: api,
                        cache: cache
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: { request in
            Text(request.rootCommentID > 0 ? "删除后该回复将无法恢复。" : "删除后该评分及回复将无法恢复，可重新评分。")
        }
        .overlay(alignment: .bottom) {
            feedbackToast
        }
        .onChange(of: sessionManager.state) { _, state in
            if case .authenticated = state, viewModel.comments.hasPendingAction {
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(350))
                    guard !Task.isCancelled else { return }
                    await viewModel.comments.resumePendingAction(
                        api: api,
                        cache: cache,
                        author: commentAuthor
                    )
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            RatingSummaryView(
                summary: viewModel.summary,
                accessibilityIdentifier: "rating-list-summary"
            )
            if viewModel.hasRated, let stars = viewModel.myStars {
                HStack(spacing: LKSSpacing.sm) {
                    Label("已评分 · \(stars) 星", systemImage: "checkmark.circle.fill")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                    Spacer(minLength: 0)
                }
                .accessibilityIdentifier("rating-list-already-rated")
            }
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(height: 0.5)
        }
    }

    private var sortTabs: some View {
        HStack(spacing: LKSSpacing.xl) {
            UnderlineTab(
                title: CommentSort.hot.displayName,
                isSelected: viewModel.sort == .hot,
                accessibilityIdentifier: "rating-sort-hot"
            ) {
                Task {
                    await viewModel.selectSort(.hot, api: api, cache: cache)
                }
            }
            UnderlineTab(
                title: CommentSort.latest.displayName,
                isSelected: viewModel.sort == .latest,
                accessibilityIdentifier: "rating-sort-latest"
            ) {
                Task {
                    await viewModel.selectSort(.latest, api: api, cache: cache)
                }
            }
        }
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
    }

    @ViewBuilder
    private var listContent: some View {
        switch viewModel.phase {
        case .idle, .loading:
            if viewModel.items.isEmpty {
                VStack(spacing: LKSSpacing.md) {
                    ProgressView()
                    Text("正在加载评分…")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, LKSSpacing.xl)
                .accessibilityIdentifier("rating-loading")
            } else {
                rows
            }
        case .failed(let message):
            VStack(spacing: LKSSpacing.md) {
                Text(message)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                Button("重试") {
                    Task {
                        await viewModel.retry(api: api, cache: cache)
                    }
                }
                .buttonStyle(LKSSecondaryButtonStyle())
                .fixedSize()
                .accessibilityIdentifier("rating-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.lg)
            .accessibilityIdentifier("rating-error")
        case .loaded:
            if viewModel.isEmpty {
                emptyState
            } else {
                rows
            }
        }
    }

    private var rows: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let refreshError = viewModel.refreshErrorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(refreshError)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await viewModel.refresh(api: api, cache: cache)
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("rating-refresh-retry")
                }
                .padding(.vertical, LKSSpacing.xs)
            }

            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, comment in
                    CommentRowView(
                        comment: comment,
                        viewModel: viewModel.comments,
                        api: api,
                        cache: cache,
                        imageCache: imageCache,
                        isGuest: guest,
                        linkContext: .rating(bookID: viewModel.bookID),
                        onReport: { targetComment, rootCommentID in
                            viewModel.comments.openReport(
                                comment: targetComment,
                                rootCommentID: rootCommentID,
                                isGuest: guest
                            )
                        },
                    )
                    .accessibilityIdentifier("rating-row-\(comment.id)")
                    .onAppear {
                        guard index == viewModel.items.count - 1 else { return }
                        Task {
                            await viewModel.loadMore(api: api, cache: cache)
                        }
                    }
                    Rectangle()
                        .fill(LKSColor.outlineVariant)
                        .frame(height: 0.5)
                }
            }

            footer
        }
    }

    @ViewBuilder
    private var footer: some View {
        if viewModel.isLoadingMore {
            HStack(spacing: LKSSpacing.sm) {
                ProgressView()
                Text("正在加载更多评分…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.md)
            .accessibilityIdentifier("rating-loading-more")
        } else if let error = viewModel.loadMoreErrorMessage {
            HStack(spacing: LKSSpacing.sm) {
                Text(error)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Button("重试") {
                    Task {
                        await viewModel.retryLoadMore(api: api, cache: cache)
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("rating-load-more-retry")
            }
            .padding(.vertical, LKSSpacing.sm)
        } else if viewModel.hasMore {
            Button("加载更多评分") {
                Task {
                    await viewModel.loadMore(api: api, cache: cache)
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("rating-load-more")
        }
    }

    private var emptyState: some View {
        VStack(spacing: LKSSpacing.sm) {
            Image(systemName: "star")
                .font(.system(size: 32, weight: .regular))
                .foregroundStyle(LKSColor.star)
            Text("暂无评分")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("邀请好友读完这本书后来评分吧")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LKSSpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("rating-empty")
    }

    @ViewBuilder
    private var feedbackToast: some View {
        if let message = viewModel.comments.feedbackMessage {
            LKSToast(message: message)
                .accessibilityIdentifier("rating-feedback")
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    guard !Task.isCancelled else { return }
                    viewModel.comments.clearFeedback()
                }
        }
    }

    private var commentAuthor: CommentAuthor {
        let profile = sessionManager.session?.profile
        return CommentAuthor(
            uid: profile?.uid ?? 0,
            nickname: profile?.nickname ?? "",
            avatarURL: profile?.avatarURL,
            levelName: nil,
            level: nil,
            medals: [],
            followed: false,
            canDM: false,
            dmDisabledReason: nil
        )
    }
}
