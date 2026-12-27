import Foundation
import Observation

@MainActor
@Observable
final class BookCommentsViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let bookID: Int
    let scope: CommentScope
    let pageSize: Int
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
    private(set) var expandedReplyIDs: Set<Int> = []
    private(set) var loadedReplies: [Int: [Comment]] = [:]
    private(set) var loadingReplyIDs: Set<Int> = []
    private(set) var replyErrors: [Int: String] = [:]

    private var currentPage = 0
    private var hasLoaded = false
    private var generation = 0

    init(bookID: Int, scope: CommentScope = .book, pageSize: Int = 20) {
        self.bookID = bookID
        self.scope = scope
        self.pageSize = pageSize
    }

    var isEmpty: Bool {
        phase == .loaded && items.isEmpty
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
                CommentQuery(scope: scope, bookID: bookID, page: 1, pageSize: pageSize, sort: sort),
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
                CommentQuery(scope: scope, bookID: bookID, page: 1, pageSize: pageSize, sort: sort),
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
                CommentQuery(scope: scope, bookID: bookID, page: nextPage, pageSize: pageSize, sort: sort),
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

    private func applyFirstPage(_ page: CommentPage) {
        items = page.items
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
