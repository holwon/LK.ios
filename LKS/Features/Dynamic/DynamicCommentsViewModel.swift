import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class DynamicCommentsViewModel: CommentRowViewModel, CommentComposerModel {
    typealias ComposerState = CommentComposerState

    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    enum SheetRoute: Identifiable, Equatable {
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

    enum PendingAction: Equatable {
        case compose
        case reply(ReplyTarget)
        case like(comment: Comment, rootCommentID: Int)
        case delete(comment: Comment, rootCommentID: Int)
        case report(ReportTarget)
    }

    struct DeleteRequest: Identifiable, Equatable {
        let id = UUID()
        let comment: Comment
        let rootCommentID: Int
    }

    let dynamicID: Int
    let pageSize: Int
    private(set) var phase: Phase = .idle
    private(set) var sort: CommentSort = .latest
    private(set) var items: [Comment] = []
    private(set) var commentCount: Int?
    private(set) var hasMore = false
    private(set) var nextCursor: String?
    private(set) var isLoadingMore = false
    private(set) var loadMoreErrorMessage: String?
    private(set) var refreshErrorMessage: String?
    private(set) var emojiCatalog: [String: CommentEmoji] = [:]
    private(set) var emojiList: [CommentEmoji] = []
    private(set) var isLoadingEmojis = false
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
    private(set) var viewerUID: Int?
    private(set) var focusCommentID: Int?
    private(set) var highlightedCommentID: Int?

    @ObservationIgnored var onCommentCountChanged: ((Int) -> Void)?

    private var currentPage = 0
    private var hasLoaded = false
    private var hasLoadedEmojiCatalog = false
    private var generation = 0

    var bookID: Int { 0 }

    init(
        dynamicID: Int,
        pageSize: Int = 20,
        initialCommentCount: Int? = nil,
        focusCommentID: Int? = nil
    ) {
        self.dynamicID = dynamicID
        self.pageSize = pageSize
        commentCount = initialCommentCount.map { max(0, $0) }
        self.focusCommentID = focusCommentID
    }

    var isEmpty: Bool {
        phase == .loaded && items.isEmpty
    }

    var hasPendingAction: Bool {
        pendingAction != nil
    }

    func applyViewerUID(_ newViewerUID: Int?) {
        viewerUID = newViewerUID
        items = items.map(normalized)
        for key in Array(loadedReplies.keys) {
            loadedReplies[key] = loadedReplies[key]?.map(normalized)
        }
    }

    func setInitialCommentCount(_ count: Int?) {
        guard commentCount == nil, let count else {
            return
        }
        commentCount = max(0, count)
    }

    func applyFocusCommentID(_ id: Int?) {
        focusCommentID = id
        if let id, comment(withID: id) != nil {
            highlightedCommentID = id
        } else {
            highlightedCommentID = nil
        }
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
        sheetRoute = .composer
    }

    func openReply(to comment: Comment, rootCommentID: Int, isGuest: Bool) {
        let resolvedRoot = rootCommentID > 0
            ? rootCommentID
            : (comment.rootCommentID > 0 ? comment.rootCommentID : comment.id)
        let nickname = comment.author.nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        let target = ReplyTarget(
            rootCommentID: resolvedRoot,
            replyToCommentID: comment.id,
            replyToNickname: nickname.isEmpty ? nil : nickname
        )
        if isGuest {
            pendingAction = .reply(target)
            sheetRoute = .login
            return
        }
        composer = ComposerState(mode: .reply(target))
        sheetRoute = .composer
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
        return .dynamicComment(
            dynamicID: dynamicID,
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
        if previous == .composer, route == nil, composer?.isSending != true {
            composer = nil
        }
        sheetRoute = route
    }

    func dismissComposer() {
        guard composer?.isSending != true else {
            return
        }
        composer = nil
        if sheetRoute == .composer {
            sheetRoute = nil
        }
    }

    func updateComposerText(_ text: String) {
        guard var state = composer else {
            return
        }
        state.text = text
        if !state.mentions.isEmpty {
            state.mentionUIDs = CommentMentionResolver.resolve(text: text, mentions: state.mentions, fallback: [])
        }
        state.errorMessage = nil
        composer = state
    }

    func setComposerMentions(_ uids: [Int]) {
        composer?.mentionUIDs = uids
        if uids.isEmpty {
            composer?.mentions = []
        }
    }

    func setComposerMediaJSON(_ json: String?) {
        composer?.mediaJSON = json
    }

    func insertComposerEmoji(_ emoji: CommentEmoji) {
        guard composer != nil else {
            return
        }
        updateComposerText((composer?.text ?? "") + emoji.code)
    }

    func insertComposerMentionTrigger() {
        guard var state = composer else {
            return
        }
        var text = state.text
        if let last = text.last, last.isASCII, last.isLetter || last.isNumber {
            text += " "
        }
        text += "@"
        state.text = text
        state.errorMessage = nil
        composer = state
    }

    func selectComposerMention(_ user: FollowUser) {
        guard var state = composer else {
            return
        }
        let nickname = user.displayName
        state.text = CommentMentionResolver.insertingMention(nickname: nickname, into: state.text)
        state.mentions.removeAll { $0.uid == user.uid }
        state.mentions.append(ComposerMention(uid: user.uid, nickname: nickname))
        state.mentionUIDs = CommentMentionResolver.resolve(
            text: state.text,
            mentions: state.mentions,
            fallback: state.mentionUIDs
        )
        state.errorMessage = nil
        composer = state
    }

    func addComposerImages(_ images: [UIImage], api: any APIClient) async {
        guard var state = composer, !state.isSending, !images.isEmpty else {
            return
        }
        let remaining = CommentComposerLimits.maxImageCount - state.attachments.count
        guard remaining > 0 else {
            return
        }
        let newAttachments = images.prefix(remaining).compactMap { image -> ComposerImageAttachment? in
            guard let data = ImageCompressor.compressedJPEGData(from: image) else {
                return nil
            }
            return ComposerImageAttachment(data: data)
        }
        guard !newAttachments.isEmpty else {
            state.errorMessage = "图片处理失败，请重试"
            composer = state
            return
        }
        state.attachments.append(contentsOf: newAttachments)
        state.errorMessage = nil
        composer = state
        for attachment in newAttachments {
            await uploadComposerAttachment(id: attachment.id, api: api)
        }
    }

    func retryComposerAttachment(id: UUID, api: any APIClient) async {
        guard let attachment = composer?.attachments.first(where: { $0.id == id }),
              attachment.failureMessage != nil else {
            return
        }
        composer?.errorMessage = nil
        await uploadComposerAttachment(id: id, api: api)
    }

    func removeComposerAttachment(id: UUID) {
        guard composer?.isSending != true else {
            return
        }
        composer?.attachments.removeAll { $0.id == id }
        composer?.errorMessage = nil
    }

    private func uploadComposerAttachment(id: UUID, api: any APIClient) async {
        guard let composerID = composer?.id,
              let index = composer?.attachments.firstIndex(where: { $0.id == id }) else {
            return
        }
        composer?.attachments[index].status = .uploading
        let data = composer?.attachments[index].data ?? Data()
        do {
            let media = try await api.uploadImage(ImageUploadRequest(data: data, scene: .dynamic))
            guard composer?.id == composerID,
                  let updatedIndex = composer?.attachments.firstIndex(where: { $0.id == id }) else {
                return
            }
            composer?.attachments[updatedIndex].status = .uploaded(media)
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard composer?.id == composerID,
                  let updatedIndex = composer?.attachments.firstIndex(where: { $0.id == id }) else {
                return
            }
            composer?.attachments[updatedIndex].status = .failed(error.userMessage)
        } catch {
            guard composer?.id == composerID,
                  let updatedIndex = composer?.attachments.firstIndex(where: { $0.id == id }) else {
                return
            }
            composer?.attachments[updatedIndex].status = .failed("图片上传失败，请重试")
        }
    }

    func ensureEmojiCatalog(api: any APIClient, cache: CommunityCache) async {
        await ensureEmojiCatalog(api: api, cache: cache, forceRefresh: false)
    }

    func ensureEmojiCatalog(
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async {
        if !forceRefresh, hasLoadedEmojiCatalog, !emojiCatalog.isEmpty {
            return
        }
        if !forceRefresh, let cached = await cache.emojiCatalog() {
            applyEmojiCatalog(cached)
            return
        }
        guard !isLoadingEmojis else {
            return
        }
        isLoadingEmojis = true
        defer {
            isLoadingEmojis = false
        }
        guard let list = try? await api.commentEmojiList() else {
            return
        }
        await cache.storeEmojiCatalog(list)
        applyEmojiCatalog(list)
    }

    private func applyEmojiCatalog(_ list: [CommentEmoji]) {
        emojiList = list
        emojiCatalog = Dictionary(list.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
        hasLoadedEmojiCatalog = true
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
            state.errorMessage = "请输入评论内容"
            composer = state
            return
        }
        guard content.count <= CommentComposerLimits.maxLength else {
            state.errorMessage = "评论最多 \(CommentComposerLimits.maxLength) 字"
            composer = state
            return
        }
        if state.attachments.contains(where: \.isUploading) {
            state.errorMessage = "图片正在上传，请稍候再发送"
            composer = state
            return
        }
        if state.attachments.contains(where: { $0.failureMessage != nil }) {
            state.errorMessage = "有图片上传失败，请重试或移除后再发送"
            composer = state
            return
        }
        state.isSending = true
        state.errorMessage = nil
        composer = state
        feedbackMessage = nil

        let replyTarget: ReplyTarget? = {
            if case .reply(let target) = state.mode {
                return target
            }
            return nil
        }()
        let replyCommentID: Int = {
            guard let replyTarget else {
                return 0
            }
            return replyTarget.replyToCommentID > 0
                ? replyTarget.replyToCommentID
                : replyTarget.rootCommentID
        }()
        let uploadedMedia = state.attachments.compactMap(\.uploadedMedia)
        let mentionUIDs = CommentMentionResolver.resolve(
            text: content,
            mentions: state.mentions,
            fallback: state.mentionUIDs
        )
        let draft = DynamicCommentDraft(
            dynamicID: dynamicID,
            content: content,
            replyCommentID: replyCommentID,
            mentionUIDs: mentionUIDs,
            mediaJSON: DynamicCommentMediaJSON.encode(uploadedMedia) ?? state.mediaJSON
        )

        do {
            let published = try await api.publishDynamicComment(draft)
            let applied = applyPublished(
                published,
                draft: draft,
                replyTarget: replyTarget,
                author: author
            )
            if composer?.id == state.id {
                composer = nil
                if sheetRoute == .composer {
                    sheetRoute = nil
                }
            }
            await cache.invalidateDynamic(dynamicID: dynamicID)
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
            pendingAction = pendingAction(for: state.mode)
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
            let result = try await api.toggleDynamicCommentVote(
                dynamicID: dynamicID,
                commentID: current.id,
                like: targetLiked
            )
            applyCommentUpdate(id: current.id) {
                $0.copy(likeCount: result.likeCount ?? optimisticCount, liked: result.liked)
            }
            inFlightLikeIDs.remove(current.id)
            await cache.invalidateDynamicCommentPages(dynamicID: dynamicID)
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
        do {
            try await api.deleteDynamicComment(dynamicID: dynamicID, commentID: request.comment.id)
            removeComment(id: request.comment.id, rootCommentID: request.rootCommentID)
            await cache.invalidateDynamic(dynamicID: dynamicID)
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
        nextCursor = nil
        expandedReplyIDs = []
        loadedReplies = [:]
        loadingReplyIDs = []
        replyErrors = [:]

        await loadEmojiCatalog(api: api, cache: cache)
        do {
            let page = try await fetchPage(
                query(page: 1, cursor: nil, commentID: 0),
                api: api,
                cache: cache,
                forceRefresh: forceRefresh
            )
            guard current == generation else {
                return
            }
            applyFirstPage(page)
            hasLoaded = true
            phase = .loaded
            if let focusCommentID {
                await locateFocusedComment(focusCommentID, api: api, cache: cache)
            }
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
            phase = .failed("评论加载失败，请稍后重试")
        }
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        guard hasLoaded else {
            await load(api: api, cache: cache, forceRefresh: true)
            return
        }
        generation += 1
        let current = generation
        refreshErrorMessage = nil
        isLoadingMore = false

        await loadEmojiCatalog(api: api, cache: cache)
        do {
            let page = try await fetchPage(
                query(page: 1, cursor: nil, commentID: 0),
                api: api,
                cache: cache,
                forceRefresh: true
            )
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
                phase = .failed("评论加载失败，请稍后重试")
            } else {
                refreshErrorMessage = "评论刷新失败，请重试"
            }
        }
    }

    func selectSort(_ newSort: CommentSort, api: any APIClient, cache: CommunityCache) async {
        guard newSort != sort else {
            return
        }
        sort = newSort
        await load(api: api, cache: cache, forceRefresh: false)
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
            let page = try await fetchPage(
                query(page: nextPage, cursor: nextCursor, commentID: 0),
                api: api,
                cache: cache,
                forceRefresh: false
            )
            guard current == generation else {
                return
            }
            items = Self.mergeComments(primary: items, secondary: page.items.map(normalized))
            currentPage = max(page.page, nextPage)
            hasMore = page.hasMore
            nextCursor = page.nextCursor
            if let total = page.total {
                updateCount(total)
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
            loadMoreErrorMessage = "加载更多评论失败，请重试"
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
            sheetRoute = .composer
        case .reply(let target):
            if composer == nil {
                composer = ComposerState(mode: .reply(target))
            } else {
                composer?.mode = .reply(target)
                composer?.errorMessage = nil
            }
            sheetRoute = .composer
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

    private func pendingAction(for mode: ComposerState.Mode) -> PendingAction {
        switch mode {
        case .newComment:
            return .compose
        case .reply(let target):
            return .reply(target)
        }
    }

    private func applyFirstPage(_ page: DynamicCommentPage) {
        items = page.items.map(normalized)
        currentPage = page.page
        hasMore = page.hasMore
        nextCursor = page.nextCursor
        if let total = page.total {
            updateCount(total)
        }
        expandedReplyIDs = []
        loadedReplies = [:]
        loadingReplyIDs = []
        replyErrors = [:]
        if let focusCommentID, comment(withID: focusCommentID) != nil {
            highlightedCommentID = focusCommentID
        }
    }

    private func updateCount(_ count: Int) {
        let clamped = max(0, count)
        guard commentCount != clamped else {
            return
        }
        commentCount = clamped
        onCommentCountChanged?(clamped)
    }

    private func loadAllReplies(for commentID: Int, api: any APIClient, cache: CommunityCache) async {
        loadingReplyIDs.insert(commentID)
        let current = generation
        var all: [Comment] = []
        var cursor: String?
        var pageNumber = 1
        do {
            while pageNumber <= 10 {
                let query = DynamicCommentQuery(
                    dynamicID: dynamicID,
                    commentID: commentID,
                    cursor: cursor,
                    sort: .latest,
                    page: pageNumber,
                    pageSize: 50
                )
                let page = try await fetchPage(query, api: api, cache: cache, forceRefresh: false)
                guard current == generation else {
                    return
                }
                all = Self.mergeComments(primary: all, secondary: page.items.map(normalized))
                guard page.hasMore, let next = page.nextCursor, next != cursor else {
                    break
                }
                cursor = next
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

    private func locateFocusedComment(_ id: Int, api: any APIClient, cache: CommunityCache) async {
        if comment(withID: id) != nil {
            highlightedCommentID = id
            return
        }
        let threadQuery = DynamicCommentQuery(
            dynamicID: dynamicID,
            commentID: id,
            cursor: nil,
            sort: .latest,
            page: 1,
            pageSize: 50
        )
        guard let page = try? await fetchPage(threadQuery, api: api, cache: cache, forceRefresh: false) else {
            return
        }
        if let root = page.rootComment.map(normalized) {
            let replies = page.items.map(normalized)
            let mergedReplies = Self.mergeComments(primary: root.replies, secondary: replies)
            loadedReplies[root.id] = mergedReplies
            expandedReplyIDs.insert(root.id)
            if let index = items.firstIndex(where: { $0.id == root.id }) {
                items[index] = items[index].copy(
                    replyCount: max(items[index].replyCount, mergedReplies.count),
                    replies: mergedReplies
                )
            } else {
                items.insert(root.copy(replies: mergedReplies), at: 0)
            }
        } else {
            items = Self.mergeComments(primary: items, secondary: page.items.map(normalized))
        }
        if comment(withID: id) != nil {
            highlightedCommentID = id
        }
    }

    private func applyPublished(
        _ published: PublishedComment,
        draft: DynamicCommentDraft,
        replyTarget: ReplyTarget?,
        author: CommentAuthor
    ) -> Bool {
        guard let comment = makeComment(
            from: published,
            draft: draft,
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
            updateCount((commentCount ?? 0) + 1)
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
        draft: DynamicCommentDraft,
        replyTarget: ReplyTarget?,
        author: CommentAuthor
    ) -> Comment? {
        let rootID = replyTarget?.rootCommentID ?? 0
        let replyToID: Int? = replyTarget.map {
            $0.replyToCommentID > 0 ? $0.replyToCommentID : $0.rootCommentID
        }
        if let remote = published.comment {
            let id = remote.id > 0 ? remote.id : (published.commentID ?? 0)
            guard id > 0 else {
                return nil
            }
            let resolvedAuthor = remote.author.nickname.isEmpty ? author : remote.author
            return Comment(
                id: id,
                rootCommentID: remote.rootCommentID > 0 ? remote.rootCommentID : rootID,
                replyToCommentID: remote.replyToCommentID ?? replyToID,
                replyToNickname: remote.replyToNickname ?? replyTarget?.replyToNickname,
                author: resolvedAuthor,
                content: remote.content.isEmpty ? draft.content : remote.content,
                media: remote.media.isEmpty ? CommentMediaJSON.decode(draft.mediaJSON) : remote.media,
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
            content: draft.content,
            media: CommentMediaJSON.decode(draft.mediaJSON),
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
        let isRoot = rootCommentID == 0 || rootCommentID == id
        if isRoot {
            items.removeAll { $0.id == id }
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
        updateCount(max(0, (commentCount ?? 1) - 1))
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

    private func normalized(_ comment: Comment) -> Comment {
        let mine = comment.isMine || (viewerUID != nil && comment.author.uid == viewerUID)
        let replies = comment.replies.map(normalized)
        return comment.copy(replies: replies, isMine: mine)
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

    private func query(page: Int, cursor: String?, commentID: Int) -> DynamicCommentQuery {
        DynamicCommentQuery(
            dynamicID: dynamicID,
            commentID: commentID,
            cursor: cursor,
            sort: sort,
            page: page,
            pageSize: pageSize
        )
    }

    private func fetchPage(
        _ query: DynamicCommentQuery,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async throws -> DynamicCommentPage {
        if !forceRefresh, let cached = await cache.dynamicCommentPage(for: query) {
            return cached
        }
        let page = try await api.dynamicComments(query)
        await cache.storeDynamicCommentPage(page, for: query)
        return page
    }

    private func loadEmojiCatalog(api: any APIClient, cache: CommunityCache) async {
        await ensureEmojiCatalog(api: api, cache: cache, forceRefresh: false)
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
