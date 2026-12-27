import Foundation
import Observation

@MainActor
@Observable
final class ParagraphCommentsViewModel: CommentRowViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    enum SheetRoute: Identifiable, Equatable {
        case login
        case report(ReportTarget)

        var id: String {
            switch self {
            case .login: "login"
            case .report(let target): "report-\(target.id)"
            }
        }
    }

    enum PendingAction: Equatable {
        case compose
        case reply(ReplyTarget)
        case like(comment: Comment, rootCommentID: Int)
        case delete(comment: Comment, rootCommentID: Int)
        case report(ReportTarget)
    }

    struct ComposerState: Identifiable, Equatable {
        enum Mode: Equatable {
            case newComment
            case reply(ReplyTarget)
        }

        let id = UUID()
        var mode: Mode
        var text: String = ""
        var mentionUIDs: [Int] = []
        var isSending = false
        var errorMessage: String?
    }

    struct DeleteRequest: Identifiable, Equatable {
        let id = UUID()
        let comment: Comment
        let rootCommentID: Int
    }

    let bookID: Int
    let chapterID: Int
    let volumeID: Int
    let pageSize: Int
    private(set) var locator: ParagraphCommentLocator
    private(set) var excerpt: String
    private(set) var phase: Phase = .idle
    private(set) var items: [Comment] = []
    private(set) var commentCount: Int?
    private(set) var hasMore = false
    private(set) var isLoadingMore = false
    private(set) var isRefreshing = false
    private(set) var loadMoreErrorMessage: String?
    private(set) var refreshErrorMessage: String?
    private(set) var emojiCatalog: [String: CommentEmoji] = [:]
    private(set) var expandedReplyIDs: Set<Int> = []
    private(set) var loadedReplies: [Int: [Comment]] = [:]
    private(set) var loadingReplyIDs: Set<Int> = []
    private(set) var replyErrors: [Int: String] = [:]
    private(set) var sheetRoute: SheetRoute?
    private(set) var pendingAction: PendingAction?
    private(set) var composer: ComposerState?
    private(set) var deleteRequest: DeleteRequest?
    private(set) var feedbackMessage: String?
    private(set) var reportDraftSnapshot: ReportDraftSnapshot?
    private(set) var inFlightLikeIDs: Set<Int> = []
    private(set) var isDeleting = false

    @ObservationIgnored var onCountChanged: ((Int) -> Void)?
    @ObservationIgnored var onLocatorUpdated: ((ParagraphCommentLocator) -> Void)?

    private var currentPage = 0
    private var hasLoaded = false
    private var generation = 0

    init(target: ParagraphCommentTarget, pageSize: Int = 20) {
        bookID = target.locator.bookID
        chapterID = target.locator.chapterID
        volumeID = target.volumeID
        locator = target.locator
        excerpt = target.excerpt
        commentCount = target.initialCount
        self.pageSize = pageSize
    }

    var isEmpty: Bool {
        phase == .loaded && items.isEmpty
    }

    var hasPendingAction: Bool {
        pendingAction != nil
    }

    var replyTarget: ReplyTarget? {
        guard case .reply(let target) = composer?.mode else {
            return nil
        }
        return target
    }

    var isReplyMode: Bool {
        replyTarget != nil
    }

    func openComposer(isGuest: Bool) {
        if isGuest {
            pendingAction = .compose
            sheetRoute = .login
            return
        }
        if composer == nil {
            composer = ComposerState(mode: .newComment)
        } else {
            composer?.errorMessage = nil
        }
    }

    func openReply(to comment: Comment, rootCommentID: Int, isGuest: Bool) {
        let resolvedRoot = rootCommentID > 0
            ? rootCommentID
            : (comment.rootCommentID > 0 ? comment.rootCommentID : comment.id)
        let isReplyTarget = resolvedRoot != comment.id
        let target = ReplyTarget(
            rootCommentID: resolvedRoot,
            replyToCommentID: isReplyTarget ? comment.id : 0,
            replyToNickname: isReplyTarget ? comment.author.nickname : nil
        )
        if isGuest {
            pendingAction = .reply(target)
            sheetRoute = .login
            return
        }
        composer = ComposerState(mode: .reply(target))
    }

    func cancelReply() {
        guard case .reply = composer?.mode else {
            return
        }
        composer?.mode = .newComment
        composer?.errorMessage = nil
    }

    func requestDelete(comment: Comment, rootCommentID: Int, isGuest: Bool) {
        if isGuest {
            pendingAction = .delete(comment: comment, rootCommentID: rootCommentID)
            sheetRoute = .login
            return
        }
        deleteRequest = DeleteRequest(comment: comment, rootCommentID: rootCommentID)
    }

    func openReport(comment: Comment, rootCommentID: Int, isGuest: Bool) {
        openReport(target: reportTarget(for: comment, rootCommentID: rootCommentID), isGuest: isGuest)
    }

    func openReport(target: ReportTarget, isGuest: Bool) {
        if isGuest {
            pendingAction = .report(target)
            sheetRoute = .login
            return
        }
        sheetRoute = .report(target)
    }

    func updateReportDraftSnapshot(_ snapshot: ReportDraftSnapshot) {
        reportDraftSnapshot = snapshot
    }

    func handleReportUnauthorized(target: ReportTarget, snapshot: ReportDraftSnapshot? = nil) {
        if let snapshot {
            reportDraftSnapshot = snapshot
        }
        pendingAction = .report(target)
        sheetRoute = .login
    }

    func reportTarget(for comment: Comment, rootCommentID: Int) -> ReportTarget {
        let resolvedRoot: Int
        if rootCommentID > 0 {
            resolvedRoot = rootCommentID
        } else if comment.rootCommentID > 0 {
            resolvedRoot = comment.rootCommentID
        } else {
            resolvedRoot = comment.id
        }
        let parentID = resolvedRoot == comment.id ? 0 : resolvedRoot
        return .paragraphComment(
            bookID: bookID,
            chapterID: chapterID,
            volumeID: volumeID,
            commentID: comment.id,
            parentID: parentID,
            contentSnapshot: comment.content
        )
    }

    func dismissDeleteRequest() {
        deleteRequest = nil
    }

    func setSheetRoute(_ route: SheetRoute?, isAuthenticated: Bool) {
        let previous = sheetRoute
        if previous == .login, route == nil, !isAuthenticated {
            pendingAction = nil
        }
        if case .report = previous, route == nil {
            reportDraftSnapshot = nil
        }
        sheetRoute = route
    }

    func updateComposerText(_ text: String) {
        guard composer != nil else {
            return
        }
        composer?.text = text
        composer?.errorMessage = nil
    }

    func showFeedback(_ message: String) {
        feedbackMessage = message
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    func resumePendingAction(
        api: any APIClient,
        cache: CommunityCache,
        author: CommentAuthor,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard let action = pendingAction else {
            return
        }
        pendingAction = nil
        if sheetRoute == .login {
            sheetRoute = nil
        }
        switch action {
        case .compose:
            if composer == nil {
                composer = ComposerState(mode: .newComment)
            } else {
                composer?.errorMessage = nil
            }
        case .reply(let target):
            composer = ComposerState(mode: .reply(target))
        case .like(let comment, let rootCommentID):
            await toggleLike(
                comment: comment,
                rootCommentID: rootCommentID,
                isGuest: false,
                api: api,
                cache: cache,
                onUnauthorized: onUnauthorized
            )
        case .delete(let comment, let rootCommentID):
            deleteRequest = DeleteRequest(comment: comment, rootCommentID: rootCommentID)
        case .report(let target):
            sheetRoute = .report(target)
        }
    }

    func sendComposer(
        api: any APIClient,
        cache: CommunityCache,
        author: CommentAuthor,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard var state = composer, !state.isSending else {
            return
        }
        let content = state.text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty else {
            state.errorMessage = "请输入段评内容"
            composer = state
            return
        }
        guard content.count <= CommentComposerLimits.maxLength else {
            state.errorMessage = "段评最多 \(CommentComposerLimits.maxLength) 字"
            composer = state
            return
        }
        state.isSending = true
        state.errorMessage = nil
        composer = state
        feedbackMessage = nil

        let mode = state.mode
        do {
            let published: PublishedComment
            switch mode {
            case .newComment:
                let draft = ParagraphCommentDraft(
                    locator: locator,
                    excerpt: excerpt,
                    content: content,
                    mentionUIDs: state.mentionUIDs
                )
                published = try await publishNewCommentWithRetry(draft, api: api)
            case .reply(let target):
                let draft = ParagraphCommentReplyDraft(
                    locator: locator,
                    rootCommentID: target.rootCommentID,
                    replyToCommentID: target.replyToCommentID,
                    content: content,
                    mentionUIDs: state.mentionUIDs
                )
                published = try await publishReplyWithRetry(draft, api: api)
            }
            let applied = applyPublished(published, mode: mode, content: content, author: author)
            if composer?.id == state.id {
                composer = nil
            }
            await cache.invalidateParagraphCommentPages()
            if !applied {
                await load(api: api, cache: cache, forceRefresh: true)
            }
        } catch APIError.cancelled {
            if composer?.id == state.id {
                composer?.isSending = false
            }
        } catch APIError.unauthorized {
            if composer?.id == state.id {
                composer?.isSending = false
                composer?.errorMessage = APIError.unauthorized.userMessage
            }
            pendingAction = pendingAction(for: mode)
            sheetRoute = .login
            await onUnauthorized()
        } catch let error as APIError {
            if composer?.id == state.id {
                composer?.isSending = false
                composer?.errorMessage = error.userMessage
            }
        } catch {
            if composer?.id == state.id {
                composer?.isSending = false
                composer?.errorMessage = "发送失败，请稍后重试"
            }
        }
    }

    func toggleLike(
        comment: Comment,
        rootCommentID: Int,
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        if isGuest {
            pendingAction = .like(comment: comment, rootCommentID: rootCommentID)
            sheetRoute = .login
            return
        }
        let current = self.comment(withID: comment.id) ?? comment
        guard !inFlightLikeIDs.contains(current.id) else {
            return
        }
        inFlightLikeIDs.insert(current.id)
        feedbackMessage = nil
        let previous = current
        let targetLiked = !current.liked
        let optimisticCount = max(0, current.likeCount + (targetLiked ? 1 : -1))
        applyCommentUpdate(id: current.id) {
            $0.copy(likeCount: optimisticCount, liked: targetLiked)
        }

        do {
            let result = try await api.toggleParagraphCommentVote(
                ParagraphCommentVote(locator: locator, commentID: current.id, like: targetLiked)
            )
            applyCommentUpdate(id: current.id) {
                $0.copy(likeCount: result.likeCount ?? optimisticCount, liked: result.liked)
            }
            inFlightLikeIDs.remove(current.id)
            await cache.invalidateParagraphCommentPages()
        } catch APIError.cancelled {
            rollbackLike(previous)
        } catch APIError.unauthorized {
            rollbackLike(previous)
            pendingAction = .like(comment: previous, rootCommentID: rootCommentID)
            sheetRoute = .login
            feedbackMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            rollbackLike(previous)
            feedbackMessage = error.userMessage
        } catch {
            rollbackLike(previous)
            feedbackMessage = "点赞失败，请稍后重试"
        }
    }

    func delete(
        _ request: DeleteRequest,
        api: any APIClient,
        cache: CommunityCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard !isDeleting else {
            return
        }
        isDeleting = true
        deleteRequest = nil
        feedbackMessage = nil
        defer {
            isDeleting = false
        }
        let isRoot = request.rootCommentID == 0 || request.rootCommentID == request.comment.id
        let rootID = isRoot ? 0 : request.rootCommentID
        do {
            try await api.deleteParagraphComment(
                ParagraphCommentDeleteRequest(
                    locator: locator,
                    commentID: request.comment.id,
                    replyToCommentID: rootID
                )
            )
            removeComment(id: request.comment.id, rootCommentID: rootID)
            await cache.invalidateParagraphCommentPages()
        } catch APIError.cancelled {
            return
        } catch APIError.unauthorized {
            pendingAction = .delete(comment: request.comment, rootCommentID: request.rootCommentID)
            sheetRoute = .login
            feedbackMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            feedbackMessage = error.userMessage
        } catch {
            feedbackMessage = "删除失败，请稍后重试"
        }
    }

    func displayedReplies(for comment: Comment) -> [Comment] {
        if expandedReplyIDs.contains(comment.id), let loaded = loadedReplies[comment.id] {
            return loaded
        }
        return Array(comment.replies.prefix(2))
    }

    func canExpandReplies(for comment: Comment) -> Bool {
        !expandedReplyIDs.contains(comment.id) && (comment.replyCount > 0 || comment.replies.count > 2)
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        guard !hasLoaded else {
            return
        }
        await load(api: api, cache: cache, forceRefresh: false)
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await load(api: api, cache: cache, forceRefresh: false)
    }

    func load(api: any APIClient, cache: CommunityCache, forceRefresh: Bool = false) async {
        generation += 1
        let current = generation
        phase = .loading
        refreshErrorMessage = nil
        loadMoreErrorMessage = nil
        isLoadingMore = false
        items = []
        currentPage = 0
        hasMore = false
        expandedReplyIDs = []
        loadedReplies = [:]
        loadingReplyIDs = []
        replyErrors = [:]

        await loadEmojiCatalog(api: api, cache: cache)
        do {
            let page = try await fetchPage(page: 1, api: api, cache: cache, forceRefresh: forceRefresh)
            guard current == generation else {
                return
            }
            applyFirstPage(page)
            hasLoaded = true
            phase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == generation else {
                return
            }
            phase = .failed(error.userMessage)
        } catch {
            guard current == generation else {
                return
            }
            phase = .failed("段评加载失败，请稍后重试")
        }
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        guard hasLoaded else {
            await load(api: api, cache: cache, forceRefresh: true)
            return
        }
        generation += 1
        let current = generation
        isRefreshing = true
        refreshErrorMessage = nil
        isLoadingMore = false
        defer {
            if current == generation {
                isRefreshing = false
            }
        }

        await loadEmojiCatalog(api: api, cache: cache)
        do {
            let page = try await fetchPage(page: 1, api: api, cache: cache, forceRefresh: true)
            guard current == generation else {
                return
            }
            applyFirstPage(page)
            phase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == generation else {
                return
            }
            if items.isEmpty {
                phase = .failed(error.userMessage)
            } else {
                refreshErrorMessage = error.userMessage
            }
        } catch {
            guard current == generation else {
                return
            }
            if items.isEmpty {
                phase = .failed("段评加载失败，请稍后重试")
            } else {
                refreshErrorMessage = "段评刷新失败，请重试"
            }
        }
    }

    func loadMore(api: any APIClient, cache: CommunityCache) async {
        guard phase == .loaded, hasMore, !isLoadingMore else {
            return
        }
        let nextPage = currentPage + 1
        isLoadingMore = true
        loadMoreErrorMessage = nil
        let current = generation
        do {
            let page = try await fetchPage(page: nextPage, api: api, cache: cache, forceRefresh: false)
            guard current == generation else {
                return
            }
            items = Self.mergeComments(primary: items, secondary: page.items)
            currentPage = max(page.page, nextPage)
            hasMore = page.hasMore
            if let count = page.commentCount {
                updateCount(count)
            }
            isLoadingMore = false
        } catch APIError.cancelled {
            if current == generation {
                isLoadingMore = false
            }
        } catch let error as APIError {
            guard current == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = error.userMessage
        } catch {
            guard current == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = "加载更多段评失败，请重试"
        }
    }

    func retryLoadMore(api: any APIClient, cache: CommunityCache) async {
        await loadMore(api: api, cache: cache)
    }

    func expandReplies(for comment: Comment, api: any APIClient, cache: CommunityCache) async {
        guard !loadingReplyIDs.contains(comment.id), loadedReplies[comment.id] == nil else {
            return
        }
        expandedReplyIDs.insert(comment.id)
        replyErrors[comment.id] = nil
        await loadAllReplies(for: comment.id, api: api, cache: cache)
    }

    func retryReplies(for comment: Comment, api: any APIClient, cache: CommunityCache) async {
        guard !loadingReplyIDs.contains(comment.id) else {
            return
        }
        expandedReplyIDs.insert(comment.id)
        replyErrors[comment.id] = nil
        await loadAllReplies(for: comment.id, api: api, cache: cache)
    }

    private func loadAllReplies(for commentID: Int, api: any APIClient, cache: CommunityCache) async {
        loadingReplyIDs.insert(commentID)
        let current = generation
        var all: [Comment] = []
        var pageNumber = 1
        do {
            while pageNumber <= 10 {
                let page = try await fetchReplyPage(
                    commentID: commentID,
                    page: pageNumber,
                    api: api,
                    cache: cache,
                    forceRefresh: false
                )
                guard current == generation else {
                    return
                }
                all = Self.mergeComments(primary: all, secondary: page.items)
                if !page.hasMore {
                    break
                }
                pageNumber += 1
            }
            guard current == generation else {
                return
            }
            loadedReplies[commentID] = all
            loadingReplyIDs.remove(commentID)
            replyErrors[commentID] = nil
        } catch APIError.cancelled {
            if current == generation {
                loadingReplyIDs.remove(commentID)
            }
        } catch let error as APIError {
            guard current == generation else {
                return
            }
            loadingReplyIDs.remove(commentID)
            replyErrors[commentID] = error.userMessage
        } catch {
            guard current == generation else {
                return
            }
            loadingReplyIDs.remove(commentID)
            replyErrors[commentID] = "回复加载失败，请重试"
        }
    }

    private func applyFirstPage(_ page: ParagraphCommentPage) {
        items = page.items
        currentPage = page.page
        hasMore = page.hasMore
        if let count = page.commentCount {
            updateCount(count)
        }
        expandedReplyIDs = []
        loadedReplies = [:]
        loadingReplyIDs = []
        replyErrors = [:]
    }

    private func updateCount(_ count: Int) {
        let clamped = max(0, count)
        guard commentCount != clamped else {
            return
        }
        commentCount = clamped
        onCountChanged?(clamped)
    }

    private func publishNewCommentWithRetry(
        _ draft: ParagraphCommentDraft,
        api: any APIClient
    ) async throws -> PublishedComment {
        do {
            return try await api.publishParagraphComment(draft)
        } catch let error as APIError where error.isParagraphHashMismatch {
            let updatedLocator = try await refreshParagraphMetadata(api: api)
            var retry = draft
            retry.locator = updatedLocator
            retry.excerpt = excerpt
            return try await api.publishParagraphComment(retry)
        }
    }

    private func publishReplyWithRetry(
        _ draft: ParagraphCommentReplyDraft,
        api: any APIClient
    ) async throws -> PublishedComment {
        do {
            return try await api.publishParagraphCommentReply(draft)
        } catch let error as APIError where error.isParagraphHashMismatch {
            let updatedLocator = try await refreshParagraphMetadata(api: api)
            var retry = draft
            retry.locator = updatedLocator
            return try await api.publishParagraphCommentReply(retry)
        }
    }

    private func refreshParagraphMetadata(api: any APIClient) async throws -> ParagraphCommentLocator {
        let document = try await api.chapterParagraphs(bookID: locator.bookID, chapterID: locator.chapterID)
        guard let paragraph = Self.paragraphBlock(number: locator.paragraphNo, in: document),
              let hash = paragraph.paragraphHash,
              !hash.isEmpty
        else {
            throw APIError.decoding("段落信息已更新，请重试")
        }
        let updated = ParagraphCommentLocator(
            bookID: locator.bookID,
            chapterID: locator.chapterID,
            bodyVersion: document.selectionBodyVersion,
            paragraphNo: locator.paragraphNo,
            paragraphHash: hash
        )
        locator = updated
        excerpt = paragraph.text
        onLocatorUpdated?(updated)
        if paragraph.commentCount != commentCount {
            updateCount(paragraph.commentCount)
        }
        return updated
    }

    static func paragraphBlock(number: Int, in document: ChapterDocument) -> ParagraphBlock? {
        for block in document.blocks {
            if case .paragraph(let paragraph) = block, paragraph.number == number {
                return paragraph
            }
        }
        return nil
    }

    private func pendingAction(for mode: ComposerState.Mode) -> PendingAction {
        switch mode {
        case .newComment:
            return .compose
        case .reply(let target):
            return .reply(target)
        }
    }

    private func applyPublished(
        _ published: PublishedComment,
        mode: ComposerState.Mode,
        content: String,
        author: CommentAuthor
    ) -> Bool {
        let replyTarget: ReplyTarget? = {
            if case .reply(let target) = mode {
                return target
            }
            return nil
        }()
        guard let comment = makeComment(
            from: published,
            content: content,
            replyTarget: replyTarget,
            author: author
        ) else {
            return false
        }
        if let replyTarget {
            let rootID = replyTarget.rootCommentID
            if let index = items.firstIndex(where: { $0.id == rootID }) {
                var root = items[index]
                root = root.copy(replyCount: root.replyCount + 1)
                if expandedReplyIDs.contains(rootID), var loaded = loadedReplies[rootID] {
                    loaded.append(comment)
                    loadedReplies[rootID] = loaded
                } else if root.replies.count < 2 {
                    root = root.copy(replies: root.replies + [comment])
                }
                items[index] = root
            }
        } else {
            items.insert(comment, at: 0)
            updateCount((commentCount ?? 0) + 1)
            if phase != .loaded {
                phase = .loaded
            }
        }
        return true
    }

    private func makeComment(
        from published: PublishedComment,
        content: String,
        replyTarget: ReplyTarget?,
        author: CommentAuthor
    ) -> Comment? {
        let rootID = replyTarget?.rootCommentID ?? 0
        let replyToID = replyTarget.map { $0.replyToCommentID > 0 ? $0.replyToCommentID : nil } ?? nil
        if let remote = published.comment {
            let id = remote.id > 0 ? remote.id : (published.commentID ?? 0)
            guard id > 0 else {
                return nil
            }
            let resolvedAuthor = remote.author.nickname.isEmpty ? author : remote.author
            return Comment(
                id: id,
                rootCommentID: rootID,
                replyToCommentID: remote.replyToCommentID ?? replyToID,
                replyToNickname: remote.replyToNickname ?? replyTarget?.replyToNickname,
                author: resolvedAuthor,
                content: remote.content.isEmpty ? content : remote.content,
                media: remote.media,
                publishedAt: remote.publishedAt ?? Date(),
                likeCount: remote.likeCount,
                liked: remote.liked,
                replyCount: remote.replyCount,
                replies: remote.replies,
                isMine: true,
                ratingStars: nil,
                commentType: .topic
            )
        }
        guard let id = published.commentID, id > 0 else {
            return nil
        }
        return Comment(
            id: id,
            rootCommentID: rootID,
            replyToCommentID: replyToID,
            replyToNickname: replyTarget?.replyToNickname,
            author: author,
            content: content,
            media: [],
            publishedAt: Date(),
            likeCount: 0,
            liked: false,
            replyCount: 0,
            replies: [],
            isMine: true,
            ratingStars: nil,
            commentType: .topic
        )
    }

    private func removeComment(id: Int, rootCommentID: Int) {
        if rootCommentID == 0 {
            items.removeAll { $0.id == id }
            updateCount(max(0, (commentCount ?? 0) - 1))
            expandedReplyIDs.remove(id)
            loadedReplies[id] = nil
            replyErrors[id] = nil
            loadingReplyIDs.remove(id)
        } else if let index = items.firstIndex(where: { $0.id == rootCommentID }) {
            var root = items[index]
            root = root.copy(
                replyCount: max(0, root.replyCount - 1),
                replies: root.replies.filter { $0.id != id }
            )
            items[index] = root
            if var loaded = loadedReplies[rootCommentID] {
                loaded.removeAll { $0.id == id }
                loadedReplies[rootCommentID] = loaded
            }
        }
    }

    private func comment(withID id: Int) -> Comment? {
        for root in items {
            if root.id == id {
                return root
            }
            if let reply = root.replies.first(where: { $0.id == id }) {
                return reply
            }
        }
        for replies in loadedReplies.values {
            if let reply = replies.first(where: { $0.id == id }) {
                return reply
            }
        }
        return nil
    }

    private func applyCommentUpdate(id: Int, _ transform: (Comment) -> Comment) {
        items = items.map { root in
            if root.id == id {
                return transform(root)
            }
            if root.replies.contains(where: { $0.id == id }) {
                return root.copy(replies: root.replies.map { $0.id == id ? transform($0) : $0 })
            }
            return root
        }
        for key in Array(loadedReplies.keys) {
            guard var replies = loadedReplies[key],
                  let index = replies.firstIndex(where: { $0.id == id }) else {
                continue
            }
            replies[index] = transform(replies[index])
            loadedReplies[key] = replies
        }
    }

    private func rollbackLike(_ previous: Comment) {
        applyCommentUpdate(id: previous.id) {
            $0.copy(likeCount: previous.likeCount, liked: previous.liked)
        }
        inFlightLikeIDs.remove(previous.id)
    }

    private func fetchPage(
        page: Int,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async throws -> ParagraphCommentPage {
        let query = ParagraphCommentQuery(locator: locator, page: page, pageSize: pageSize)
        if !forceRefresh, let cached = await cache.paragraphCommentPage(for: query) {
            return cached
        }
        let response = try await api.paragraphComments(query)
        await cache.storeParagraphCommentPage(response, for: query)
        return response
    }

    private func fetchReplyPage(
        commentID: Int,
        page: Int,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async throws -> ParagraphCommentPage {
        let query = ParagraphCommentReplyQuery(
            locator: locator,
            commentID: commentID,
            page: page,
            pageSize: 50
        )
        if !forceRefresh, let cached = await cache.paragraphCommentReplyPage(for: query) {
            return cached
        }
        let response = try await api.paragraphCommentReplies(query)
        await cache.storeParagraphCommentReplyPage(response, for: query)
        return response
    }

    private func loadEmojiCatalog(api: any APIClient, cache: CommunityCache) async {
        if !emojiCatalog.isEmpty {
            return
        }
        if let cached = await cache.emojiCatalog() {
            emojiCatalog = Self.emojiDictionary(cached)
            return
        }
        guard let list = try? await api.commentEmojiList() else {
            return
        }
        await cache.storeEmojiCatalog(list)
        emojiCatalog = Self.emojiDictionary(list)
    }

    private static func emojiDictionary(_ emojis: [CommentEmoji]) -> [String: CommentEmoji] {
        Dictionary(emojis.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
    }

    static func mergeComments(primary: [Comment], secondary: [Comment]) -> [Comment] {
        var seen = Set(primary.map(\.id))
        var merged = primary
        for comment in secondary where seen.insert(comment.id).inserted {
            merged.append(comment)
        }
        return merged
    }
}
