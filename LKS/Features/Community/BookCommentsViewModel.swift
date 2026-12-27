import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class BookCommentsViewModel: CommentRowViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    enum PendingAction: Equatable {
        case compose
        case reply(ReplyTarget)
        case like(comment: Comment, rootCommentID: Int)
        case delete(comment: Comment, rootCommentID: Int)
        case report(ReportTarget)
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

    typealias ComposerState = CommentComposerState

    struct DeleteRequest: Identifiable, Equatable {
        let id = UUID()
        let comment: Comment
        let rootCommentID: Int
    }

    let bookID: Int
    let scope: CommentScope
    let pageSize: Int
    let focusCommentID: Int?
    private(set) var scrollTargetCommentID: Int?
    private(set) var phase: Phase = .idle
    private(set) var sort: CommentSort = .hot
    private(set) var items: [Comment] = []
    private(set) var ratingSummary: RatingSummary?
    private(set) var ratingState: RatingState?
    private(set) var total: Int?
    private(set) var hasMore = false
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

    private var currentPage = 0
    private var hasLoaded = false
    private var generation = 0

    init(
        bookID: Int,
        scope: CommentScope = .book,
        pageSize: Int = 20,
        focusCommentID: Int? = nil
    ) {
        self.bookID = bookID
        self.scope = scope
        self.pageSize = pageSize
        self.focusCommentID = focusCommentID.flatMap { $0 > 0 ? $0 : nil }
    }

    var isEmpty: Bool {
        phase == .loaded && items.isEmpty
    }

    var hasPendingAction: Bool {
        pendingAction != nil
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
        sheetRoute = .composer
    }

    func requestDelete(comment: Comment, rootCommentID: Int, isGuest: Bool) {
        let normalizedRoot = normalizedRootID(comment: comment, rootCommentID: rootCommentID)
        if isGuest {
            pendingAction = .delete(comment: comment, rootCommentID: normalizedRoot)
            sheetRoute = .login
            return
        }
        deleteRequest = DeleteRequest(comment: comment, rootCommentID: normalizedRoot)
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
        let snapshot = comment.content
        switch scope {
        case .book:
            return .bookComment(
                bookID: bookID,
                volumeID: 0,
                commentID: comment.id,
                parentID: parentID,
                contentSnapshot: snapshot
            )
        case .volume(let volumeID):
            return .bookComment(
                bookID: bookID,
                volumeID: volumeID,
                commentID: comment.id,
                parentID: parentID,
                contentSnapshot: snapshot
            )
        case .rating:
            return .ratingComment(
                bookID: bookID,
                commentID: comment.id,
                parentID: parentID,
                contentSnapshot: snapshot
            )
        case .paragraph:
            return .paragraphComment(
                bookID: bookID,
                chapterID: 0,
                volumeID: 0,
                commentID: comment.id,
                parentID: parentID,
                contentSnapshot: snapshot
            )
        case .dynamic:
            return .dynamicComment(
                dynamicID: 0,
                commentID: comment.id,
                parentID: parentID,
                contentSnapshot: snapshot
            )
        }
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

    var canAddComposerImage: Bool {
        guard let composer else {
            return false
        }
        return composer.attachments.count < CommentComposerLimits.maxImageCount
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
            let media = try await api.uploadImage(ImageUploadRequest(data: data, scene: .bookComment))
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

    func showFeedback(_ message: String) {
        feedbackMessage = message
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    func resumePendingAction(
        api: any APIClient,
        cache: CommunityCache,
        author: CommentAuthor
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
                composer?.errorMessage = nil
            }
            sheetRoute = .composer
        case .like(let comment, let rootCommentID):
            await toggleLike(
                comment: comment,
                rootCommentID: rootCommentID,
                isGuest: false,
                api: api,
                cache: cache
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
        author: CommentAuthor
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
        let uploadedMedia = state.attachments.compactMap(\.uploadedMedia)
        let mentionUIDs = CommentMentionResolver.resolve(
            text: content,
            mentions: state.mentions,
            fallback: state.mentionUIDs
        )
        let draft = CommentDraft(
            bookID: bookID,
            scope: scope,
            content: content,
            rootCommentID: replyTarget?.rootCommentID ?? 0,
            replyCommentID: replyTarget?.replyToCommentID ?? 0,
            mentionUIDs: mentionUIDs,
            mediaJSON: CommentMediaJSON.encode(uploadedMedia) ?? state.mediaJSON
        )

        do {
            let published = try await api.publishBookComment(draft)
            let applied = applyPublished(published, draft: draft, mode: state.mode, author: author)
            if composer?.id == state.id {
                composer = nil
                if sheetRoute == .composer {
                    sheetRoute = nil
                }
            }
            await cache.invalidateCommentPages()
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
        cache: CommunityCache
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
            let result = try await api.likeBookComment(
                bookID: bookID,
                scope: scope,
                commentID: current.id,
                like: targetLiked
            )
            let finalLiked = result.liked
            let finalCount = result.likeCount ?? optimisticCount
            applyCommentUpdate(id: current.id) {
                $0.copy(likeCount: finalCount, liked: finalLiked)
            }
            inFlightLikeIDs.remove(current.id)
            await cache.invalidateCommentPages()
        } catch APIError.cancelled {
            rollbackLike(previous)
        } catch APIError.unauthorized {
            rollbackLike(previous)
            pendingAction = .like(comment: previous, rootCommentID: rootCommentID)
            sheetRoute = .login
            feedbackMessage = APIError.unauthorized.userMessage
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
        cache: CommunityCache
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
        let rootID = normalizedRootID(comment: request.comment, rootCommentID: request.rootCommentID)
        do {
            try await api.deleteBookComment(
                bookID: bookID,
                scope: scope,
                commentID: request.comment.id,
                rootCommentID: rootID
            )
            removeComment(id: request.comment.id, rootCommentID: rootID)
            await cache.invalidateCommentPages()
        } catch APIError.cancelled {
            return
        } catch APIError.unauthorized {
            pendingAction = .delete(comment: request.comment, rootCommentID: rootID)
            sheetRoute = .login
            feedbackMessage = APIError.unauthorized.userMessage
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
        total = nil
        expandedReplyIDs = []
        loadedReplies = [:]
        loadingReplyIDs = []
        replyErrors = [:]

        await loadEmojiCatalog(api: api, cache: cache)
        do {
            let page = try await fetchPage(
                CommentQuery(scope: scope, bookID: bookID, commentID: 0, page: 1, pageSize: pageSize, sort: sort),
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
                await locateFocusedComment(focusCommentID, api: api, cache: cache, generation: current)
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
                CommentQuery(scope: scope, bookID: bookID, commentID: 0, page: 1, pageSize: pageSize, sort: sort),
                api: api,
                cache: cache,
                forceRefresh: true
            )
            guard current == generation else {
                return
            }
            applyFirstPage(page)
            phase = .loaded
            if let focusCommentID {
                await locateFocusedComment(focusCommentID, api: api, cache: cache, generation: current)
            }
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == generation else {
                return
            }
            if !hasLoaded {
                phase = .failed(error.userMessage)
            } else {
                refreshErrorMessage = error.userMessage
            }
        } catch {
            guard current == generation else {
                return
            }
            if !hasLoaded {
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
                CommentQuery(scope: scope, bookID: bookID, commentID: 0, page: nextPage, pageSize: pageSize, sort: sort),
                api: api,
                cache: cache,
                forceRefresh: false
            )
            guard current == generation else {
                return
            }
            items = Self.mergeComments(primary: items, secondary: page.items)
            currentPage = max(page.page, nextPage)
            hasMore = page.hasMore
            if let total = page.total {
                self.total = total
            }
            if let summary = page.ratingSummary {
                ratingSummary = summary
            }
            if let state = page.ratingState {
                ratingState = state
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

    private func loadAllReplies(for commentID: Int, api: any APIClient, cache: CommunityCache) async {
        loadingReplyIDs.insert(commentID)
        let current = generation
        var all: [Comment] = []
        var pageNumber = 1
        do {
            while pageNumber <= 10 {
                let page = try await fetchPage(
                    CommentQuery(
                        scope: scope,
                        bookID: bookID,
                        commentID: commentID,
                        page: pageNumber,
                        pageSize: 50,
                        sort: .hot
                    ),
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

    private func locateFocusedComment(
        _ id: Int,
        api: any APIClient,
        cache: CommunityCache,
        generation current: Int
    ) async {
        if comment(withID: id) != nil {
            scrollTargetCommentID = id
            return
        }
        let query = CommentQuery(
            scope: scope,
            bookID: bookID,
            commentID: id,
            page: 1,
            pageSize: max(pageSize, 50),
            sort: sort
        )
        guard let page = try? await fetchPage(query, api: api, cache: cache, forceRefresh: false),
              current == generation else {
            if current == generation {
                scrollTargetCommentID = id
            }
            return
        }
        if let root = page.rootComment {
            let replies = Self.mergeComments(primary: root.replies, secondary: page.items)
            let resolved = root.copy(replyCount: max(root.replyCount, replies.count), replies: replies)
            if let index = items.firstIndex(where: { $0.id == resolved.id }) {
                let existing = items[index]
                items[index] = existing.copy(
                    replyCount: max(existing.replyCount, resolved.replyCount),
                    replies: Self.mergeComments(primary: existing.replies, secondary: resolved.replies)
                )
            } else {
                items.insert(resolved, at: 0)
            }
        } else {
            items = Self.mergeComments(primary: items, secondary: page.items)
        }
        if comment(withID: id) != nil {
            scrollTargetCommentID = id
        } else if let root = page.rootComment, items.contains(where: { $0.id == root.id }) {
            scrollTargetCommentID = root.id
        } else {
            scrollTargetCommentID = id
        }
    }

    private func applyFirstPage(_ page: CommentPage) {
        items = page.items
        scrollTargetCommentID = nil
        currentPage = page.page
        hasMore = page.hasMore
        total = page.total
        if let summary = page.ratingSummary {
            ratingSummary = summary
        }
        if let state = page.ratingState {
            ratingState = state
        }
        expandedReplyIDs = []
        loadedReplies = [:]
        loadingReplyIDs = []
        replyErrors = [:]
    }

    private func pendingAction(for mode: ComposerState.Mode) -> PendingAction {
        switch mode {
        case .newComment:
            return .compose
        case .reply(let target):
            return .reply(target)
        }
    }

    private func rollbackLike(_ previous: Comment) {
        applyCommentUpdate(id: previous.id) {
            $0.copy(likeCount: previous.likeCount, liked: previous.liked)
        }
        inFlightLikeIDs.remove(previous.id)
    }

    private func applyPublished(
        _ published: PublishedComment,
        draft: CommentDraft,
        mode: ComposerState.Mode,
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
            draft: draft,
            replyTarget: replyTarget,
            author: author
        ) else {
            return false
        }
        if draft.rootCommentID == 0 {
            items.insert(comment, at: 0)
            if let total {
                self.total = total + 1
            }
            if phase != .loaded {
                phase = .loaded
            }
        } else {
            let rootID = draft.rootCommentID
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
        }
        return true
    }

    private func makeComment(
        from published: PublishedComment,
        draft: CommentDraft,
        replyTarget: ReplyTarget?,
        author: CommentAuthor
    ) -> Comment? {
        if let remote = published.comment {
            let id = remote.id > 0 ? remote.id : (published.commentID ?? 0)
            guard id > 0 else {
                return nil
            }
            let resolvedAuthor = remote.author.nickname.isEmpty ? author : remote.author
            let replyToID = remote.replyToCommentID
                ?? (draft.replyCommentID > 0 ? draft.replyCommentID : nil)
            let replyToNickname = remote.replyToNickname ?? replyTarget?.replyToNickname
            let resolvedType: CommentType = {
                if case .unknown = remote.commentType {
                    return scope == .rating ? .rating : .topic
                }
                return remote.commentType
            }()
            return Comment(
                id: id,
                rootCommentID: draft.rootCommentID,
                replyToCommentID: replyToID,
                replyToNickname: replyToNickname,
                author: resolvedAuthor,
                content: remote.content.isEmpty ? draft.content : remote.content,
                media: remote.media.isEmpty ? CommentMediaJSON.decode(draft.mediaJSON) : remote.media,
                publishedAt: remote.publishedAt ?? Date(),
                likeCount: remote.likeCount,
                liked: remote.liked,
                replyCount: remote.replyCount,
                replies: remote.replies,
                isMine: true,
                ratingStars: remote.ratingStars ?? (draft.ratingStars > 0 ? draft.ratingStars : nil),
                commentType: resolvedType
            )
        }
        guard let id = published.commentID, id > 0 else {
            return nil
        }
        return Comment(
            id: id,
            rootCommentID: draft.rootCommentID,
            replyToCommentID: draft.replyCommentID > 0 ? draft.replyCommentID : nil,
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
            ratingStars: draft.ratingStars > 0 ? draft.ratingStars : nil,
            commentType: scope == .rating ? .rating : .topic
        )
    }

    private func normalizedRootID(comment: Comment, rootCommentID: Int) -> Int {
        rootCommentID == 0 || rootCommentID == comment.id ? 0 : rootCommentID
    }

    private func removeComment(id: Int, rootCommentID: Int) {
        if rootCommentID == 0 {
            items.removeAll { $0.id == id }
            if let total {
                self.total = max(0, total - 1)
            }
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

    private func fetchPage(
        _ query: CommentQuery,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async throws -> CommentPage {
        if !forceRefresh, let cached = await cache.commentPage(for: query) {
            return cached
        }
        let page = try await api.bookComments(query: query)
        await cache.storeCommentPage(page, for: query)
        return page
    }

    func ensureEmojiCatalog(
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool = false
    ) async {
        if !forceRefresh, !emojiCatalog.isEmpty {
            return
        }
        if !forceRefresh, let cached = await cache.emojiCatalog() {
            applyEmojiCatalog(cached)
            return
        }
        if isLoadingEmojis {
            return
        }
        isLoadingEmojis = true
        defer { isLoadingEmojis = false }
        guard let list = try? await api.commentEmojiList() else {
            return
        }
        await cache.storeEmojiCatalog(list)
        applyEmojiCatalog(list)
    }

    private func applyEmojiCatalog(_ list: [CommentEmoji]) {
        emojiList = list
        emojiCatalog = Self.emojiDictionary(list)
    }

    private func loadEmojiCatalog(api: any APIClient, cache: CommunityCache) async {
        await ensureEmojiCatalog(api: api, cache: cache)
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

extension BookCommentsViewModel: CommentComposerModel {
    func ensureEmojiCatalog(api: any APIClient, cache: CommunityCache) async {
        await ensureEmojiCatalog(api: api, cache: cache, forceRefresh: false)
    }
}
