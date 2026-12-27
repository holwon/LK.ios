import Foundation
import Observation

@MainActor
@Observable
final class MessageCenterViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    struct ListState: Equatable {
        var phase: Phase = .idle
        var items: [MessageItem] = []
        var page: Int = 0
        var hasMore: Bool = false
        var total: Int?
        var isLoadingMore: Bool = false
        var loadMoreErrorMessage: String?
        var refreshErrorMessage: String?
        var hasLoaded: Bool = false

        var isEmpty: Bool {
            phase == .loaded && items.isEmpty
        }
    }

    static let defaultTabs: [MessageCategory] = [.dm, .reply, .mention, .like, .fan, .system]

    let pageSize: Int
    var tabs: [MessageCategory]
    private(set) var selectedCategory: MessageCategory
    private(set) var states: [MessageCategory: ListState] = [:]
    private(set) var replyItem: MessageItem?
    private(set) var replyText: String = ""
    private(set) var isSendingReply = false
    private(set) var replyErrorMessage: String?
    private(set) var likedItemIDs: Set<Int> = []
    private(set) var inFlightLikeIDs: Set<Int> = []
    private(set) var feedbackMessage: String?
    private(set) var isMarkingAllRead = false

    private var generations: [MessageCategory: Int] = [:]

    init(
        tabs: [MessageCategory] = MessageCenterViewModel.defaultTabs,
        initialCategory: MessageCategory? = nil,
        pageSize: Int = 20
    ) {
        self.tabs = tabs
        self.pageSize = pageSize
        self.selectedCategory = initialCategory ?? tabs.first ?? .reply
    }

    var selectedState: ListState {
        states[selectedCategory] ?? ListState()
    }

    var phase: Phase { selectedState.phase }
    var items: [MessageItem] { selectedState.items }
    var hasMore: Bool { selectedState.hasMore }
    var isLoadingMore: Bool { selectedState.isLoadingMore }
    var loadMoreErrorMessage: String? { selectedState.loadMoreErrorMessage }
    var refreshErrorMessage: String? { selectedState.refreshErrorMessage }
    var isEmpty: Bool { selectedState.isEmpty }

    func state(for category: MessageCategory) -> ListState {
        states[category] ?? ListState()
    }

    func isLiked(_ item: MessageItem) -> Bool {
        likedItemIDs.contains(item.id)
    }

    func open(
        category: MessageCategory,
        api: any APIClient,
        cache: MessageCache,
        store: MessageUnreadStore,
        isLoggedIn: Bool
    ) async {
        selectedCategory = category
        guard isLoggedIn else {
            return
        }
        if category == .dm {
            // DM unread is cleared only when a conversation is opened.
            return
        }
        await loadIfNeeded(category: category, api: api, cache: cache)
        await store.markCategoryRead(category, api: api, isLoggedIn: true)
        markLocalItemsRead(category: category)
    }

    func loadIfNeeded(
        category: MessageCategory? = nil,
        api: any APIClient,
        cache: MessageCache
    ) async {
        let target = category ?? selectedCategory
        let state = states[target] ?? ListState()
        guard !state.hasLoaded, state.phase != .loading else {
            return
        }
        await load(category: target, api: api, cache: cache, forceRefresh: false)
    }

    func retry(
        category: MessageCategory? = nil,
        api: any APIClient,
        cache: MessageCache
    ) async {
        await load(category: category ?? selectedCategory, api: api, cache: cache, forceRefresh: false)
    }

    func refresh(
        category: MessageCategory? = nil,
        api: any APIClient,
        cache: MessageCache,
        isLoggedIn: Bool
    ) async {
        guard isLoggedIn else {
            return
        }
        let target = category ?? selectedCategory
        let state = states[target] ?? ListState()
        guard state.hasLoaded else {
            await load(category: target, api: api, cache: cache, forceRefresh: true)
            return
        }
        let generation = nextGeneration(target)
        updateState(target) {
            $0.refreshErrorMessage = nil
            $0.isLoadingMore = false
        }
        do {
            let page = try await fetchPage(
                category: target,
                page: 1,
                api: api,
                cache: cache,
                forceRefresh: true
            )
            guard generation == generations[target] else {
                return
            }
            applyFirstPage(page, to: target)
        } catch APIError.cancelled {
        } catch let error as APIError {
            guard generation == generations[target] else {
                return
            }
            updateState(target) { $0.refreshErrorMessage = error.userMessage }
        } catch {
            guard generation == generations[target] else {
                return
            }
            updateState(target) { $0.refreshErrorMessage = "消息刷新失败，请稍后重试" }
        }
    }

    func loadMore(
        category: MessageCategory? = nil,
        api: any APIClient,
        cache: MessageCache,
        isLoggedIn: Bool
    ) async {
        guard isLoggedIn else {
            return
        }
        let target = category ?? selectedCategory
        let state = states[target] ?? ListState()
        guard state.phase == .loaded, state.hasMore, !state.isLoadingMore else {
            return
        }
        let nextPage = max(state.page, 0) + 1
        let generation = generations[target] ?? 0
        updateState(target) {
            $0.isLoadingMore = true
            $0.loadMoreErrorMessage = nil
        }
        do {
            let page = try await fetchPage(
                category: target,
                page: nextPage,
                api: api,
                cache: cache,
                forceRefresh: false
            )
            guard generation == (generations[target] ?? 0) else {
                return
            }
            updateState(target) {
                $0.items = Self.merge(primary: $0.items, secondary: page.items)
                $0.page = max(page.page, nextPage)
                $0.hasMore = page.hasMore
                if let total = page.total {
                    $0.total = total
                }
                $0.isLoadingMore = false
            }
        } catch APIError.cancelled {
            guard generation == (generations[target] ?? 0) else {
                return
            }
            updateState(target) { $0.isLoadingMore = false }
        } catch let error as APIError {
            guard generation == (generations[target] ?? 0) else {
                return
            }
            updateState(target) {
                $0.isLoadingMore = false
                $0.loadMoreErrorMessage = error.userMessage
            }
        } catch {
            guard generation == (generations[target] ?? 0) else {
                return
            }
            updateState(target) {
                $0.isLoadingMore = false
                $0.loadMoreErrorMessage = "加载更多消息失败，请重试"
            }
        }
    }

    func retryLoadMore(
        category: MessageCategory? = nil,
        api: any APIClient,
        cache: MessageCache,
        isLoggedIn: Bool
    ) async {
        await loadMore(category: category, api: api, cache: cache, isLoggedIn: isLoggedIn)
    }

    func markAllRead(
        api: any APIClient,
        store: MessageUnreadStore,
        isLoggedIn: Bool
    ) async {
        guard isLoggedIn, !isMarkingAllRead else {
            return
        }
        isMarkingAllRead = true
        defer { isMarkingAllRead = false }
        await store.markAllRead(api: api, isLoggedIn: true)
        markAllLocalItemsRead()
    }

    func beginReply(to item: MessageItem) {
        replyItem = item
        replyText = ""
        replyErrorMessage = nil
    }

    func cancelReply() {
        replyItem = nil
        replyText = ""
        replyErrorMessage = nil
        isSendingReply = false
    }

    func updateReplyText(_ text: String) {
        replyText = text
        if replyErrorMessage != nil {
            replyErrorMessage = nil
        }
    }

    func sendReply(
        api: any APIClient,
        cache: MessageCache,
        isLoggedIn: Bool
    ) async {
        guard isLoggedIn else {
            replyErrorMessage = "请先登录后再回复"
            return
        }
        guard let item = replyItem else {
            return
        }
        let text = replyText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            replyErrorMessage = "请输入回复内容"
            return
        }
        guard !isSendingReply else {
            return
        }
        isSendingReply = true
        replyErrorMessage = nil
        do {
            try await performReply(item: item, text: text, api: api)
            isSendingReply = false
            replyItem = nil
            replyText = ""
            replyErrorMessage = nil
            feedbackMessage = "回复成功"
            await cache.invalidateCategory(item.category)
        } catch APIError.cancelled {
            isSendingReply = false
        } catch APIError.unauthorized {
            isSendingReply = false
            replyErrorMessage = APIError.unauthorized.userMessage
        } catch let error as APIError {
            isSendingReply = false
            replyErrorMessage = error.userMessage
        } catch let error as MessageInteractionError {
            isSendingReply = false
            replyErrorMessage = error.message
        } catch {
            isSendingReply = false
            replyErrorMessage = "回复失败，请稍后再试"
        }
    }

    func toggleLike(
        for item: MessageItem,
        api: any APIClient,
        cache: MessageCache,
        isLoggedIn: Bool
    ) async {
        guard isLoggedIn else {
            feedbackMessage = "请先登录后再点赞"
            return
        }
        guard item.supportsLike else {
            feedbackMessage = "这条消息暂不支持点赞"
            return
        }
        guard !inFlightLikeIDs.contains(item.id) else {
            return
        }
        let targetLiked = !likedItemIDs.contains(item.id)
        if targetLiked {
            likedItemIDs.insert(item.id)
        } else {
            likedItemIDs.remove(item.id)
        }
        inFlightLikeIDs.insert(item.id)
        feedbackMessage = nil
        do {
            let result = try await performLike(item: item, like: targetLiked, api: api)
            inFlightLikeIDs.remove(item.id)
            if result.liked {
                likedItemIDs.insert(item.id)
            } else {
                likedItemIDs.remove(item.id)
            }
            await cache.invalidateCategory(item.category)
        } catch APIError.cancelled {
            rollbackLike(itemID: item.id, wasLiked: !targetLiked)
        } catch APIError.unauthorized {
            rollbackLike(itemID: item.id, wasLiked: !targetLiked)
            feedbackMessage = APIError.unauthorized.userMessage
        } catch let error as APIError {
            rollbackLike(itemID: item.id, wasLiked: !targetLiked)
            feedbackMessage = error.userMessage
        } catch let error as MessageInteractionError {
            rollbackLike(itemID: item.id, wasLiked: !targetLiked)
            feedbackMessage = error.message
        } catch {
            rollbackLike(itemID: item.id, wasLiked: !targetLiked)
            feedbackMessage = "点赞失败，请稍后再试"
        }
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    func reset() {
        states = [:]
        selectedCategory = tabs.first ?? .dm
        replyItem = nil
        replyText = ""
        replyErrorMessage = nil
        isSendingReply = false
        likedItemIDs = []
        inFlightLikeIDs = []
        feedbackMessage = nil
        generations = [:]
    }

    private func load(
        category: MessageCategory,
        api: any APIClient,
        cache: MessageCache,
        forceRefresh: Bool
    ) async {
        let generation = nextGeneration(category)
        states[category] = ListState(phase: .loading)
        do {
            let page = try await fetchPage(
                category: category,
                page: 1,
                api: api,
                cache: cache,
                forceRefresh: forceRefresh
            )
            guard generation == generations[category] else {
                return
            }
            applyFirstPage(page, to: category)
        } catch APIError.cancelled {
        } catch let error as APIError {
            guard generation == generations[category] else {
                return
            }
            updateState(category) { $0.phase = .failed(error.userMessage) }
        } catch {
            guard generation == generations[category] else {
                return
            }
            updateState(category) { $0.phase = .failed("消息加载失败，请稍后重试") }
        }
    }

    private func fetchPage(
        category: MessageCategory,
        page: Int,
        api: any APIClient,
        cache: MessageCache,
        forceRefresh: Bool
    ) async throws -> MessagePage {
        let key = MessageCacheKey(category: category, page: page, pageSize: pageSize)
        if !forceRefresh, let cached = await cache.page(for: key) {
            return cached
        }
        let result = try await api.messageList(category: category, page: page, pageSize: pageSize)
        await cache.storePage(result, for: key)
        return result
    }

    private func applyFirstPage(_ page: MessagePage, to category: MessageCategory) {
        updateState(category) {
            $0.items = page.items
            $0.page = page.page
            $0.hasMore = page.hasMore
            $0.total = page.total
            $0.phase = .loaded
            $0.hasLoaded = true
            $0.isLoadingMore = false
            $0.loadMoreErrorMessage = nil
            $0.refreshErrorMessage = nil
        }
    }

    private func updateState(_ category: MessageCategory, _ transform: (inout ListState) -> Void) {
        var state = states[category] ?? ListState()
        transform(&state)
        states[category] = state
    }

    private func nextGeneration(_ category: MessageCategory) -> Int {
        let next = (generations[category] ?? 0) + 1
        generations[category] = next
        return next
    }

    private func markLocalItemsRead(category: MessageCategory) {
        updateState(category) {
            $0.items = $0.items.map { $0.markingRead() }
        }
    }

    private func markAllLocalItemsRead() {
        for category in states.keys {
            updateState(category) {
                $0.items = $0.items.map { $0.markingRead() }
            }
        }
    }

    private func rollbackLike(itemID: Int, wasLiked: Bool) {
        inFlightLikeIDs.remove(itemID)
        if wasLiked {
            likedItemIDs.insert(itemID)
        } else {
            likedItemIDs.remove(itemID)
        }
    }

    private func performReply(item: MessageItem, text: String, api: any APIClient) async throws {
        switch item.target {
        case .bookComment(let bookID, let volumeID, let commentID):
            guard commentID > 0 || item.sourceCommentID > 0 else {
                throw MessageInteractionError(message: "这条消息没有可回复的目标。")
            }
            let scope: CommentScope
            if volumeID > 0 {
                scope = .volume(volumeID: volumeID)
            } else if item.targetType?.lowercased().contains("rating") == true {
                scope = .rating
            } else {
                scope = .book
            }
            let root = item.resolvedRootCommentID > 0 ? item.resolvedRootCommentID : commentID
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : commentID
            let replyID = source == root ? 0 : source
            _ = try await api.publishBookComment(
                CommentDraft(
                    bookID: bookID,
                    scope: scope,
                    content: text,
                    rootCommentID: root,
                    replyCommentID: replyID
                )
            )

        case .ratingComment(let bookID, let commentID):
            guard commentID > 0 || item.sourceCommentID > 0 else {
                throw MessageInteractionError(message: "这条消息没有可回复的目标。")
            }
            let root = item.resolvedRootCommentID > 0 ? item.resolvedRootCommentID : commentID
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : commentID
            let replyID = source == root ? 0 : source
            _ = try await api.publishBookComment(
                CommentDraft(
                    bookID: bookID,
                    scope: .rating,
                    content: text,
                    rootCommentID: root,
                    replyCommentID: replyID
                )
            )

        case .paragraphComment(let bookID, let chapterID, let paragraphNo):
            let locator = try await makeParagraphLocator(item: item, bookID: bookID, chapterID: chapterID, paragraphNo: paragraphNo, api: api)
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : item.resolvedRootCommentID
            guard source > 0 else {
                throw MessageInteractionError(message: "这条消息没有可回复的目标。")
            }
            let root = item.resolvedRootCommentID > 0 ? item.resolvedRootCommentID : source
            let replyTo = source == root ? 0 : source
            _ = try await api.publishParagraphCommentReply(
                ParagraphCommentReplyDraft(
                    locator: locator,
                    rootCommentID: root,
                    replyToCommentID: replyTo,
                    content: text
                )
            )

        case .dynamicComment(let dynamicID, let commentID):
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : commentID
            guard source > 0 else {
                throw MessageInteractionError(message: "这条消息没有可回复的目标。")
            }
            _ = try await api.publishDynamicComment(
                DynamicCommentDraft(
                    dynamicID: dynamicID,
                    content: text,
                    replyCommentID: source
                )
            )

        case .user, .book, .none:
            throw MessageInteractionError(message: "这条消息暂不支持回复。")
        }
    }

    private func performLike(item: MessageItem, like: Bool, api: any APIClient) async throws -> CommentLikeResult {
        switch item.target {
        case .bookComment(let bookID, let volumeID, let commentID):
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : commentID
            guard source > 0 else {
                throw MessageInteractionError(message: "这条消息没有可点赞的目标。")
            }
            let scope: CommentScope
            if volumeID > 0 {
                scope = .volume(volumeID: volumeID)
            } else if item.targetType?.lowercased().contains("rating") == true {
                scope = .rating
            } else {
                scope = .book
            }
            return try await api.likeBookComment(
                bookID: bookID,
                scope: scope,
                commentID: source,
                like: like
            )

        case .ratingComment(let bookID, let commentID):
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : commentID
            guard source > 0 else {
                throw MessageInteractionError(message: "这条消息没有可点赞的目标。")
            }
            return try await api.likeBookComment(
                bookID: bookID,
                scope: .rating,
                commentID: source,
                like: like
            )

        case .paragraphComment(let bookID, let chapterID, let paragraphNo):
            let locator = try await makeParagraphLocator(item: item, bookID: bookID, chapterID: chapterID, paragraphNo: paragraphNo, api: api)
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : item.resolvedRootCommentID
            guard source > 0 else {
                throw MessageInteractionError(message: "这条消息没有可点赞的目标。")
            }
            return try await api.toggleParagraphCommentVote(
                ParagraphCommentVote(locator: locator, commentID: source, like: like)
            )

        case .dynamicComment(let dynamicID, let commentID):
            let source = item.sourceCommentID > 0 ? item.sourceCommentID : commentID
            guard source > 0 else {
                throw MessageInteractionError(message: "这条消息没有可点赞的目标。")
            }
            return try await api.toggleDynamicCommentVote(
                dynamicID: dynamicID,
                commentID: source,
                like: like
            )

        case .user, .book, .none:
            throw MessageInteractionError(message: "这条消息暂不支持点赞。")
        }
    }

    private func makeParagraphLocator(
        item: MessageItem,
        bookID: Int,
        chapterID: Int,
        paragraphNo: Int,
        api: any APIClient
    ) async throws -> ParagraphCommentLocator {
        guard paragraphNo > 0 else {
            throw MessageInteractionError(message: "这条消息缺少段落信息。")
        }
        let directHash = item.rawParagraphHash?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !directHash.isEmpty {
            return ParagraphCommentLocator(
                bookID: bookID,
                chapterID: chapterID,
                bodyVersion: item.rawBodyVersion ?? 0,
                paragraphNo: paragraphNo,
                paragraphHash: directHash
            )
        }
        guard let document = try? await api.chapterParagraphs(bookID: bookID, chapterID: chapterID),
              let block = ReaderViewModel.paragraphBlock(number: paragraphNo, in: document),
              let hash = block.paragraphHash,
              !hash.isEmpty
        else {
            throw MessageInteractionError(message: "这条消息缺少段落定位信息。")
        }
        return ParagraphCommentLocator(
            bookID: bookID,
            chapterID: chapterID,
            bodyVersion: item.rawBodyVersion ?? document.selectionBodyVersion,
            paragraphNo: paragraphNo,
            paragraphHash: hash
        )
    }

    private static func merge(primary: [MessageItem], secondary: [MessageItem]) -> [MessageItem] {
        var seen = Set(primary.map(\.id))
        var merged = primary
        for item in secondary where seen.insert(item.id).inserted {
            merged.append(item)
        }
        return merged
    }
}

private struct MessageInteractionError: Error {
    let message: String
}
