import SwiftUI

struct ParagraphCommentsSheet: View {
    let target: ParagraphCommentTarget
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    let onCountChanged: (Int) -> Void
    let onLocatorUpdated: (ParagraphCommentLocator) -> Void

    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ParagraphCommentsViewModel
    @State private var navigationPath: [AppRoute] = []
    @FocusState private var isInputFocused: Bool

    init(
        target: ParagraphCommentTarget,
        api: any APIClient,
        cache: CommunityCache,
        imageCache: ImageCache? = nil,
        onCountChanged: @escaping (Int) -> Void,
        onLocatorUpdated: @escaping (ParagraphCommentLocator) -> Void
    ) {
        self.target = target
        self.api = api
        self.cache = cache
        self.imageCache = imageCache
        self.onCountChanged = onCountChanged
        self.onLocatorUpdated = onLocatorUpdated
        let model = ParagraphCommentsViewModel(target: target)
        model.onCountChanged = onCountChanged
        model.onLocatorUpdated = onLocatorUpdated
        _viewModel = State(initialValue: model)
    }

    private var guest: Bool {
        !sessionManager.isAuthenticated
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

    var body: some View {
        let _ = viewModel.sheetRoute
        let _ = viewModel.deleteRequest
        let _ = viewModel.feedbackMessage
        NavigationStack(path: $navigationPath) {
            VStack(spacing: 0) {
                excerptHeader
                Divider()
                content
            }
            .background(LKSColor.surface)
            .appRoutes(environment: environment)
            .navigationTitle("段评")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("paragraph-comments-done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("paragraph-comments-sheet")
        .sheet(item: sheetRouteBinding) { route in
            switch route {
            case .login:
                LoginView()
            case .report(let reportTarget):
                ReportSheet(
                    target: reportTarget,
                    api: api,
                    initialSnapshot: viewModel.reportDraftSnapshot,
                    onSubmitted: { message in
                        viewModel.showFeedback(message)
                    },
                    onDraftSnapshot: { snapshot in
                        viewModel.updateReportDraftSnapshot(snapshot)
                    },
                    onUnauthorized: {
                        viewModel.handleReportUnauthorized(target: reportTarget)
                        await sessionManager.handleSessionExpired()
                    }
                )
            }
        }
        .confirmationDialog(
            "删除段评",
            isPresented: Binding(
                get: { viewModel.deleteRequest != nil },
                set: { if !$0 { viewModel.dismissDeleteRequest() } }
            ),
            presenting: viewModel.deleteRequest
        ) { request in
            Button("删除", role: .destructive) {
                Task {
                    await viewModel.delete(
                        request,
                        api: api,
                        cache: cache,
                        onUnauthorized: { await sessionManager.handleSessionExpired() }
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: { request in
            Text(request.rootCommentID > 0 && request.rootCommentID != request.comment.id ? "删除后该回复将无法恢复。" : "删除后该段评及回复将无法恢复。")
        }
        .task {
            await viewModel.loadIfNeeded(api: api, cache: cache)
            if sessionManager.isAuthenticated, viewModel.composer == nil {
                viewModel.openComposer(isGuest: false)
            }
        }
        .onChange(of: sessionManager.state) { _, state in
            guard case .authenticated = state else {
                return
            }
            if viewModel.composer == nil {
                viewModel.openComposer(isGuest: false)
            }
            guard viewModel.hasPendingAction else {
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else {
                    return
                }
                await viewModel.resumePendingAction(
                    api: api,
                    cache: cache,
                    author: commentAuthor,
                    onUnauthorized: { await sessionManager.handleSessionExpired() }
                )
            }
        }
        .onChange(of: viewModel.composer?.mode) { _, mode in
            if mode != nil {
                isInputFocused = true
            }
        }
    }

    private var excerptHeader: some View {
        HStack(alignment: .top, spacing: LKSSpacing.sm) {
            RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                .fill(LKSColor.primary)
                .frame(width: 3, height: 20)
            VStack(alignment: .leading, spacing: 4) {
                Text(target.excerpt)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(4)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("段落摘录：\(target.excerpt)")
                    .accessibilityIdentifier("paragraph-comments-excerpt")
                if let count = viewModel.commentCount {
                    Text("\(count) 条段评")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .monospacedDigit()
                        .accessibilityIdentifier("paragraph-comments-count")
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
        .background(LKSColor.surface)
    }

    @ViewBuilder
    private var content: some View {
        Group {
            switch viewModel.phase {
            case .idle, .loading:
                if viewModel.items.isEmpty {
                    loadingState
                } else {
                    list
                }
            case .failed(let message):
                failedState(message)
            case .loaded:
                if viewModel.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            composerBar
        }
    }

    private var loadingState: some View {
        VStack(spacing: LKSSpacing.md) {
            ProgressView()
            Text("正在加载段评…")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .accessibilityIdentifier("paragraph-comments-loading")
    }

    private func failedState(_ message: String) -> some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "exclamationmark.bubble")
                .font(.system(size: 36, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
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
            .accessibilityIdentifier("paragraph-comments-retry")
        }
        .padding(LKSSpacing.xl)
    }

    private var emptyState: some View {
        VStack(spacing: LKSSpacing.sm) {
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 32, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
            Text("还没有段评")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text("写下你读到这段的想法")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .padding(LKSSpacing.xl)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("paragraph-comments-empty")
    }

    private var list: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                if let feedback = viewModel.feedbackMessage {
                    Text(feedback)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .padding(.horizontal, LKSSpacing.screenMargin)
                        .padding(.vertical, LKSSpacing.xs)
                        .accessibilityIdentifier("paragraph-comments-feedback")
                }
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
                        .accessibilityIdentifier("paragraph-comments-refresh-retry")
                    }
                    .padding(.horizontal, LKSSpacing.screenMargin)
                }
                ForEach(Array(viewModel.items.enumerated()), id: \.element.id) { index, comment in
                    CommentRowView(
                        comment: comment,
                        viewModel: viewModel,
                        api: api,
                        cache: cache,
                        imageCache: imageCache,
                        isGuest: guest,
                        showsWebActions: false,
                        onReport: { targetComment, rootCommentID in
                            viewModel.openReport(
                                comment: targetComment,
                                rootCommentID: rootCommentID,
                                isGuest: guest
                            )
                        },
                        onAuthorTap: { author in
                            guard author.uid > 0 else { return }
                            navigationPath.append(.userProfile(uid: author.uid))
                        },
                        onUnauthorized: { await sessionManager.handleSessionExpired() }
                    )
                    .padding(.horizontal, LKSSpacing.screenMargin)
                    .onAppear {
                        guard index == viewModel.items.count - 1 else {
                            return
                        }
                        Task {
                            await viewModel.loadMore(api: api, cache: cache)
                        }
                    }
                    Rectangle()
                        .fill(LKSColor.outlineVariant)
                        .frame(height: 0.5)
                        .padding(.horizontal, LKSSpacing.screenMargin)
                }
                footer
            }
            .padding(.bottom, LKSSpacing.sm)
        }
        .refreshable {
            await viewModel.refresh(api: api, cache: cache)
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("paragraph-comments-list")
    }

    @ViewBuilder
    private var footer: some View {
        if viewModel.isLoadingMore {
            HStack(spacing: LKSSpacing.sm) {
                ProgressView()
                Text("正在加载更多…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.md)
            .accessibilityIdentifier("paragraph-comments-loading-more")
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
                .accessibilityIdentifier("paragraph-comments-load-more-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, LKSSpacing.sm)
        } else if viewModel.hasMore {
            Button("加载更多段评") {
                Task {
                    await viewModel.loadMore(api: api, cache: cache)
                }
            }
            .font(LKSFont.bodyMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .buttonStyle(.plain)
            .accessibilityIdentifier("paragraph-comments-load-more")
        }
    }

    private var composerBar: some View {
        VStack(spacing: 0) {
            Divider()
            if let reply = viewModel.replyTarget {
                HStack(spacing: LKSSpacing.sm) {
                    Text(reply.replyToNickname.map { "回复 @\($0)" } ?? "回复评论")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                    Spacer(minLength: 0)
                    Button("取消") {
                        viewModel.cancelReply()
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("paragraph-comments-reply-cancel")
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.top, LKSSpacing.xs)
            }
            if let error = viewModel.composer?.errorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Image(systemName: "exclamationmark.circle")
                        .foregroundStyle(LKSColor.error)
                    Text(error)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.error)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("重试") {
                        send()
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("paragraph-comments-composer-retry")
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.top, LKSSpacing.xs)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier("paragraph-comments-composer-error")
            }
            if guest {
                Button {
                    viewModel.openComposer(isGuest: true)
                } label: {
                    HStack(spacing: LKSSpacing.sm) {
                        Image(systemName: "person.crop.circle")
                            .foregroundStyle(LKSColor.primary)
                        Text("登录 / 注册 后发表段评")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, LKSSpacing.md)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .background(
                        LKSColor.surfaceContainer,
                        in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    )
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.sm)
                .accessibilityIdentifier("paragraph-comments-guest-prompt")
            } else {
                HStack(alignment: .bottom, spacing: LKSSpacing.sm) {
                    TextField(placeholder, text: textBinding, axis: .vertical)
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurface)
                        .lineLimit(1...4)
                        .padding(.horizontal, LKSSpacing.md)
                        .padding(.vertical, 10)
                        .background(
                            LKSColor.surfaceContainer,
                            in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                        )
                        .focused($isInputFocused)
                        .disabled(isSending)
                        .accessibilityIdentifier("paragraph-comments-input")
                    Button {
                        send()
                    } label: {
                        Group {
                            if isSending {
                                ProgressView()
                                    .tint(LKSColor.onPrimary)
                            } else {
                                Image(systemName: "arrow.up")
                                    .font(.body.weight(.semibold))
                                    .foregroundStyle(LKSColor.onPrimary)
                            }
                        }
                        .frame(width: 44, height: 44)
                        .background(
                            LKSColor.primary.opacity(canSend ? 1 : 0.4),
                            in: Circle()
                        )
                    }
                    .disabled(!canSend)
                    .accessibilityLabel("发送段评")
                    .accessibilityIdentifier("paragraph-comments-send")
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.sm)
            }
        }
        .background(LKSColor.surface)
    }

    private var sheetRouteBinding: Binding<ParagraphCommentsViewModel.SheetRoute?> {
        Binding(
            get: { viewModel.sheetRoute },
            set: { viewModel.setSheetRoute($0, isAuthenticated: sessionManager.isAuthenticated) }
        )
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { viewModel.composer?.text ?? "" },
            set: { newValue in
                if viewModel.composer == nil {
                    viewModel.openComposer(isGuest: false)
                }
                viewModel.updateComposerText(newValue)
            }
        )
    }

    private var text: String {
        viewModel.composer?.text ?? ""
    }

    private var isSending: Bool {
        viewModel.composer?.isSending ?? false
    }

    private var canSend: Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty
            && text.count <= CommentComposerLimits.maxLength
            && !isSending
    }

    private var placeholder: String {
        if let reply = viewModel.replyTarget,
           let nickname = reply.replyToNickname,
           !nickname.isEmpty {
            return "回复 @\(nickname)…"
        }
        if viewModel.isReplyMode {
            return "写下你的回复…"
        }
        return "写下你的段评…"
    }

    private func send() {
        guard !guest else {
            viewModel.openComposer(isGuest: true)
            return
        }
        guard canSend else {
            return
        }
        isInputFocused = false
        Task {
            await viewModel.sendComposer(
                api: api,
                cache: cache,
                author: commentAuthor,
                onUnauthorized: { await sessionManager.handleSessionExpired() }
            )
        }
    }
}
