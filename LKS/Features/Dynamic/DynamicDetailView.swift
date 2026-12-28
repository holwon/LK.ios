import SwiftUI
import UIKit

struct DynamicDetailView: View {
    private enum ActiveSheet: Identifiable, Equatable {
        case login
        case composer
        case report(ReportTarget)

        var id: String {
            switch self {
            case .login: "login"
            case .composer: "composer"
            case .report(let target): "report-\(target.id)"
            }
        }
    }

    let dynamicID: Int
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var viewModel: DynamicDetailViewModel
    @State private var commentsViewModel: DynamicCommentsViewModel
    @State private var showsDetailLoginSheet = false
    @State private var pendingDetailReport = false
    @State private var detailReportTarget: ReportTarget?
    @State private var detailReportDraft: ReportDraftSnapshot?
    @State private var detailFeedback: String?
    @State private var showsDeleteConfirm = false
    @State private var activePoll: DynamicPoll?
    @State private var repostTarget: DynamicItem?

    init(dynamicID: Int, focusCommentID: Int? = nil) {
        self.dynamicID = dynamicID
        let detail = DynamicDetailViewModel(dynamicID: dynamicID)
        let comments = DynamicCommentsViewModel(dynamicID: dynamicID, focusCommentID: focusCommentID)
        comments.onCommentCountChanged = { [weak detail] count in
            detail?.updateCommentCount(count)
        }
        _viewModel = State(initialValue: detail)
        _commentsViewModel = State(initialValue: comments)
    }

    private var isGuest: Bool {
        !sessionManager.isAuthenticated
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                if let item = viewModel.item {
                    detailContent(item)
                } else {
                    statusContent
                }
            }
            .confirmationDialog(
                "删除动态",
                isPresented: $showsDeleteConfirm,
                titleVisibility: .visible
            ) {
                Button("删除", role: .destructive) {
                    Task {
                        let deleted = await viewModel.delete(
                            viewerUID: sessionManager.session?.uid,
                            api: environment.api,
                            cache: environment.communityCache
                        )
                        if deleted {
                            dismiss()
                        }
                    }
                }
                .accessibilityIdentifier("dynamic-detail-delete-confirm")
                Button("取消", role: .cancel) {}
            } message: {
                Text("删除后该动态无法恢复。")
            }
            .onChange(of: commentsViewModel.highlightedCommentID) { _, commentID in
                guard let commentID else {
                    return
                }
                proxy.scrollTo("dynamic-comment-\(commentID)", anchor: .center)
            }
        }
        .background(LKSColor.surface)
        .navigationTitle("动态详情")
        .navigationBarTitleDisplayMode(.inline)
        .accessibilityIdentifier("dynamic-detail-screen")
        .overlay(alignment: .bottom) {
            feedbackToast
        }
        .refreshable {
            await viewModel.refresh(api: environment.api, cache: environment.communityCache)
            await commentsViewModel.refresh(api: environment.api, cache: environment.communityCache)
        }
        .task {
            applyViewer()
            await viewModel.loadIfNeeded(api: environment.api, cache: environment.communityCache)
            commentsViewModel.setInitialCommentCount(viewModel.item?.commentCount)
            await commentsViewModel.loadIfNeeded(api: environment.api, cache: environment.communityCache)
        }
        .toolbar {
            if viewModel.item != nil {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        if viewModel.item?.isOwned(by: sessionManager.session?.uid) == true {
                            Button(role: .destructive) {
                                showsDeleteConfirm = true
                            } label: {
                                Label("删除动态", systemImage: "trash")
                            }
                            .accessibilityIdentifier("dynamic-detail-delete")
                        }
                        Button {
                            copyDynamicLink()
                        } label: {
                            Label("复制链接", systemImage: "link")
                        }
                        .accessibilityIdentifier("dynamic-detail-copy-link")
                        Button {
                            openDynamicInWeb()
                        } label: {
                            Label("在网页打开", systemImage: "safari")
                        }
                        .accessibilityIdentifier("dynamic-detail-open-web")
                        Button(role: .destructive) {
                            requestDynamicReport()
                        } label: {
                            Label("举报", systemImage: "exclamationmark.bubble")
                        }
                        .accessibilityIdentifier("dynamic-detail-report")
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("动态操作")
                    .accessibilityIdentifier("dynamic-detail-menu")
                }
            }
        }
        .sheet(item: $repostTarget) { item in
            DynamicRepostSheet(
                item: item,
                api: environment.api,
                onSubmitted: { result in
                    guard !result.noop else { return }
                    viewModel.applyRepostCount(result.quoteDynamicID ?? result.item?.quoteDynamic.flatMap { Int($0.id) } ?? item.id)
                    await environment.communityCache.invalidateDynamic(dynamicID: item.id)
                },
                onRequiresLogin: {
                    showsDetailLoginSheet = true
                }
            )
        }
        .sheet(item: $activePoll) { poll in
            DynamicPollSheet(
                poll: poll,
                authorName: itemAuthorName,
                isGuest: isGuest
            ) { selection in
                await submitPoll(dynamicID: dynamicID, selection: selection, fallback: poll)
            }
        }
        .sheet(item: activeSheetBinding) { sheet in
            sheetContent(sheet)
        }
        .confirmationDialog(
            "删除评论",
            isPresented: Binding(
                get: { commentsViewModel.deleteRequest != nil },
                set: { if !$0 { commentsViewModel.dismissDeleteRequest() } }
            ),
            presenting: commentsViewModel.deleteRequest
        ) { request in
            Button("删除", role: .destructive) {
                Task {
                    await commentsViewModel.delete(
                        request,
                        api: environment.api,
                        cache: environment.communityCache
                    )
                }
            }
            Button("取消", role: .cancel) {}
        } message: { request in
            Text(
                request.rootCommentID > 0 && request.rootCommentID != request.comment.id
                    ? "删除后该回复将无法恢复。"
                    : "删除后该评论及回复将无法恢复。"
            )
        }
        .onChange(of: sessionManager.state) { _, state in
            applyViewer()
            guard case .authenticated = state else {
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(350))
                guard !Task.isCancelled else {
                    return
                }
                if pendingDetailReport, let target = viewModel.reportTarget() {
                    pendingDetailReport = false
                    detailReportTarget = target
                }
                await commentsViewModel.resumePendingAction(
                    api: environment.api,
                    cache: environment.communityCache,
                    author: commentAuthor
                )
                await viewModel.resumePendingInteraction(
                    isGuest: false,
                    api: environment.api,
                    cache: environment.communityCache
                )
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

    private func applyViewer() {
        commentsViewModel.applyViewerUID(sessionManager.session?.uid)
    }

    @ViewBuilder
    private var statusContent: some View {
        switch viewModel.phase {
        case .idle, .loading:
            VStack(spacing: LKSSpacing.md) {
                ProgressView()
                Text("正在加载动态…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity, minHeight: 320)
            .accessibilityIdentifier("dynamic-detail-loading")
        case .failed(let message):
            ErrorStateView(message: message) {
                Task {
                    await viewModel.retry(
                        api: environment.api,
                        cache: environment.communityCache
                    )
                }
            }
            .frame(minHeight: 420)
            .accessibilityIdentifier("dynamic-detail-error")
        case .loaded:
            EmptyStateView(
                title: "暂无动态",
                message: "这条动态可能已被删除",
                systemImage: "bubble.left.and.bubble.right"
            )
            .frame(minHeight: 420)
            .accessibilityIdentifier("dynamic-detail-empty")
        }
    }

    private func detailContent(_ item: DynamicItem) -> some View {
        let prefix = "dynamic-detail-\(item.id)"
        return VStack(alignment: .leading, spacing: LKSSpacing.lg) {
            DynamicAuthorHeader(item: item, identifierPrefix: prefix, avatarSize: 48)
            if let refreshError = viewModel.refreshError {
                Text("刷新失败：\(refreshError)")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .accessibilityIdentifier("dynamic-detail-refresh-error")
            }
            if !item.title.isEmpty, item.title != item.content {
                Text(item.title)
                    .font(LKSFont.sectionTitle)
                    .foregroundStyle(LKSColor.onSurface)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("dynamic-detail-title")
            }
            if !item.content.isEmpty {
                CommentTextView(
                    content: item.content,
                    emojis: viewModel.emojiCatalog,
                    imageCache: environment.imageCache
                )
                .accessibilityIdentifier("dynamic-detail-body")
            }
            if !item.media.isEmpty {
                DynamicImageGrid(
                    media: item.media,
                    imageCache: environment.imageCache,
                    identifierPrefix: "\(prefix)-image"
                )
            }
            if !item.topics.isEmpty {
                DynamicTopicTagsView(topics: item.topics)
            }
            if let book = item.bookReference {
                DynamicBookCard(book: book, identifierPrefix: "dynamic-detail-book")
            }
            if let poll = item.poll {
                DynamicPollEntryRow(poll: poll) {
                    activePoll = poll
                }
            }
            if let quote = item.quoteDynamic {
                DynamicQuoteCard(quote: quote) {
                    guard !quote.unavailable else { return }
                }
            }
            Divider()
                .overlay(LKSColor.outlineVariant)
            DynamicInteractionBar(
                item: item,
                identifierPrefix: prefix,
                onLike: {
                    Task {
                        await viewModel.toggleLike(
                            isGuest: isGuest,
                            api: environment.api,
                            cache: environment.communityCache
                        )
                    }
                },
                onFavorite: {
                    Task {
                        await viewModel.toggleFavorite(
                            isGuest: isGuest,
                            api: environment.api,
                            cache: environment.communityCache
                        )
                    }
                },
                onComment: {
                    commentsViewModel.openComposer(isGuest: isGuest)
                },
                repostCount: item.repostCount,
                onRepost: item.isOwned(by: sessionManager.session?.uid) ? nil : {
                    if isGuest {
                        showsDetailLoginSheet = true
                    } else {
                        repostTarget = item
                    }
                }
            )
            DynamicCommentsSectionView(
                viewModel: commentsViewModel,
                api: environment.api,
                cache: environment.communityCache,
                imageCache: environment.imageCache,
                isGuest: isGuest
            )
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.top, LKSSpacing.md)
        .padding(.bottom, 96)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var itemAuthorName: String {
        viewModel.item?.author.displayName ?? ""
    }

    private func submitPoll(
        dynamicID: Int,
        selection: Set<String>,
        fallback: DynamicPoll
    ) async -> Result<DynamicPoll, Error> {
        if isGuest {
            showsDetailLoginSheet = true
            return .failure(APIError.unauthorized)
        }
        let requestID = "poll-vote-\(dynamicID)-\(Int(Date().timeIntervalSince1970 * 1000))"
        do {
            let response = try await environment.api.submitPollVote(
                dynamicID: dynamicID,
                optionIDs: selection.sorted(),
                requestID: requestID
            )
            let updated = response.poll ?? fallback.applyingSubmittedSelection(selection)
            viewModel.applyPoll(updated, cache: environment.communityCache)
            return .success(updated)
        } catch {
            return .failure(error)
        }
    }

    private var activeSheet: ActiveSheet? {
        if let route = commentsViewModel.sheetRoute {
            switch route {
            case .login:
                return .login
            case .composer:
                return .composer
            case .report(let target):
                return .report(target)
            }
        }
        if viewModel.interactions.showsLoginSheet || showsDetailLoginSheet {
            return .login
        }
        if let detailReportTarget {
            return .report(detailReportTarget)
        }
        return nil
    }

    private var activeSheetBinding: Binding<ActiveSheet?> {
        Binding(
            get: { activeSheet },
            set: { newValue in
                if newValue == nil {
                    dismissActiveSheet()
                }
            }
        )
    }

    private func dismissActiveSheet() {
        let authenticated = sessionManager.isAuthenticated
        commentsViewModel.setSheetRoute(nil, isAuthenticated: authenticated)
        viewModel.interactions.dismissLogin(isAuthenticated: authenticated)
        let hadDetailReport = detailReportTarget != nil
        let wasLoginSheet = showsDetailLoginSheet
        showsDetailLoginSheet = false
        detailReportTarget = nil
        if !authenticated {
            pendingDetailReport = false
            detailReportDraft = nil
        } else if hadDetailReport, !wasLoginSheet {
            detailReportDraft = nil
        }
    }

    @ViewBuilder
    private func sheetContent(_ sheet: ActiveSheet) -> some View {
        switch sheet {
        case .login:
            LoginView()
        case .composer:
            CommentComposerView(
                viewModel: commentsViewModel,
                api: environment.api,
                cache: environment.communityCache,
                author: commentAuthor,
                imageCache: environment.imageCache
            )
        case .report(let target):
            ReportSheet(
                target: target,
                api: environment.api,
                initialSnapshot: reportDraftSnapshot(for: target),
                onSubmitted: { message in
                    if case .dynamic = target {
                        detailFeedback = message
                        detailReportDraft = nil
                    } else {
                        commentsViewModel.showFeedback(message)
                    }
                },
                onDraftSnapshot: { snapshot in
                    if case .dynamic = target {
                        detailReportDraft = snapshot
                    } else {
                        commentsViewModel.updateReportDraftSnapshot(snapshot)
                    }
                },
                onRequiresLogin: {
                    if case .dynamic = target {
                        pendingDetailReport = true
                        showsDetailLoginSheet = true
                    } else {
                        commentsViewModel.handleReportUnauthorized(target: target)
                    }
                }
            )
        }
    }

    private func reportDraftSnapshot(for target: ReportTarget) -> ReportDraftSnapshot? {
        if case .dynamic = target {
            return detailReportDraft
        }
        return commentsViewModel.reportDraftSnapshot
    }

    private func copyDynamicLink() {
        guard let url = CommentLink.dynamicURL(dynamicID: dynamicID) else {
            return
        }
        UIPasteboard.general.string = url.absoluteString
        detailFeedback = "已复制动态链接"
    }

    private func openDynamicInWeb() {
        guard let url = CommentLink.dynamicURL(dynamicID: dynamicID) else {
            return
        }
        openURL(url)
    }

    private func requestDynamicReport() {
        guard let target = viewModel.reportTarget() else {
            return
        }
        if sessionManager.isAuthenticated {
            detailReportTarget = target
        } else {
            pendingDetailReport = true
            showsDetailLoginSheet = true
        }
    }

    @ViewBuilder
    private var feedbackToast: some View {
        if let message = viewModel.interactions.feedbackMessage
            ?? commentsViewModel.feedbackMessage
            ?? detailFeedback
            ?? viewModel.deleteError {
            LKSToast(message: message)
                .accessibilityIdentifier("dynamic-detail-feedback")
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(2.2))
                    guard !Task.isCancelled else {
                        return
                    }
                    viewModel.interactions.clearFeedback()
                    commentsViewModel.clearFeedback()
                    detailFeedback = nil
                    viewModel.clearDeleteError()
                }
        }
    }
}
