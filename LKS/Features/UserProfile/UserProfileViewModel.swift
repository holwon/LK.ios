import Foundation
import Observation

@MainActor
@Observable
final class UserProfileViewModel {
    enum Segment: String, CaseIterable, Hashable, Sendable {
        case books
        case dynamics
        case bookshelf

        var title: String {
            switch self {
            case .books: "作品"
            case .dynamics: "动态"
            case .bookshelf: "公开书架"
            }
        }
    }

    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    enum DMAction: Equatable {
        case login
        case openConversation
        case blocked(String)
    }

    let uid: Int
    let pageSize: Int

    private(set) var homePhase: Phase = .idle
    private(set) var user: PublicUser?
    private(set) var relation = PublicUserRelation()
    private(set) var selectedSegment: Segment = .books

    private(set) var books: [Book] = []
    private(set) var booksHasMore = false
    private(set) var isLoadingMoreBooks = false
    private(set) var booksLoadMoreError: String?

    private(set) var dynamics: [DynamicItem] = []
    private(set) var dynamicsPhase: Phase = .idle
    private(set) var dynamicsHasMore = false
    private(set) var isLoadingMoreDynamics = false
    private(set) var dynamicsLoadMoreError: String?
    private(set) var dynamicsRefreshError: String?

    private(set) var bookshelfVisible = true
    private(set) var bookshelfReason: String?
    private(set) var bookshelfBooks: [Book] = []
    private(set) var bookshelfPhase: Phase = .idle
    private(set) var bookshelfHasMore = false
    private(set) var isLoadingMoreBookshelf = false
    private(set) var bookshelfLoadMoreError: String?
    private(set) var bookshelfRefreshError: String?

    private(set) var isFollowInFlight = false
    private(set) var showsLoginSheet = false
    private(set) var hasPendingFollow = false
    private(set) var hasPendingDM = false
    private(set) var feedbackMessage: String?
    private(set) var feedNextCursor: String?

    private var currentBooksPage = 0
    private var currentDynamicsPage = 0
    private var currentBookshelfPage = 0
    private var dynamicsGeneration = 0
    private var bookshelfGeneration = 0
    private var viewerUID: Int?
    private var hasLoadedHome = false

    init(uid: Int, pageSize: Int = 20) {
        self.uid = uid
        self.pageSize = pageSize
    }

    func applyViewerUID(_ newViewerUID: Int?) {
        viewerUID = newViewerUID
        if let newViewerUID, newViewerUID == uid, !relation.isSelf {
            relation = PublicUserRelation(
                followed: relation.followed,
                isSelf: true,
                canFollow: false,
                canDM: relation.canDM,
                dmDisabledReason: relation.dmDisabledReason,
                blocked: relation.blocked
            )
        }
    }

    var booksPhase: Phase {
        homePhase
    }

    var isSelf: Bool {
        relation.isSelf || (viewerUID != nil && viewerUID == uid)
    }

    var canShowFollowButton: Bool {
        !isSelf
    }

    var canShowDMButton: Bool {
        !isSelf
    }

    var dmDisabledReason: String {
        let reason = relation.dmDisabledReason?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return reason.isEmpty ? "对方暂时无法接收私信" : reason
    }

    func dmAction(isGuest: Bool) -> DMAction {
        if isGuest {
            return .login
        }
        return relation.canDM ? .openConversation : .blocked(dmDisabledReason)
    }

    func handleDMTap(isGuest: Bool) {
        switch dmAction(isGuest: isGuest) {
        case .login:
            hasPendingDM = true
            showsLoginSheet = true
        case .openConversation:
            break
        case .blocked(let reason):
            feedbackMessage = reason
        }
    }

    var hasPendingLoginAction: Bool {
        hasPendingFollow || hasPendingDM
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        guard !hasLoadedHome else {
            return
        }
        await loadHome(api: api, cache: cache, forceRefresh: false)
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await loadHome(api: api, cache: cache, forceRefresh: false)
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        await loadHome(api: api, cache: cache, forceRefresh: true)
        switch selectedSegment {
        case .books:
            break
        case .dynamics:
            await refreshDynamics(api: api, cache: cache)
        case .bookshelf:
            await refreshBookshelf(api: api, cache: cache)
        }
    }

    private func loadHome(api: any APIClient, cache: CommunityCache, forceRefresh: Bool) async {
        homePhase = .loading
        booksLoadMoreError = nil
        do {
            let page: PublicUserPage
            if !forceRefresh,
               let cached = await cache.userHome(for: uid, booksPage: 1, pageSize: pageSize) {
                page = cached
            } else {
                page = try await api.publicUserHome(uid: uid, page: 1, pageSize: pageSize)
                await cache.storeUserHome(page, for: uid, booksPage: 1, pageSize: pageSize)
            }
            user = page.user
            relation = page.relation
            books = page.books
            currentBooksPage = 1
            booksHasMore = page.booksHasMore
            homePhase = .loaded
            hasLoadedHome = true
            if let viewerUID, viewerUID == uid, !relation.isSelf {
                relation = PublicUserRelation(
                    followed: relation.followed,
                    isSelf: true,
                    canFollow: false,
                    canDM: relation.canDM,
                    dmDisabledReason: relation.dmDisabledReason,
                    blocked: relation.blocked
                )
            }
            if bookshelfPhase == .idle, let summary = page.bookshelfSummary {
                bookshelfVisible = summary.visible
                bookshelfReason = summary.reason
            }
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            homePhase = .failed(error.userMessage)
        } catch {
            homePhase = .failed("主页加载失败，请稍后重试")
        }
    }

    func selectSegment(_ segment: Segment, api: any APIClient, cache: CommunityCache) async {
        selectedSegment = segment
        switch segment {
        case .books:
            if homePhase == .idle {
                await loadHome(api: api, cache: cache, forceRefresh: false)
            }
        case .dynamics:
            if dynamicsPhase == .idle {
                await loadDynamics(api: api, cache: cache, forceRefresh: false)
            }
        case .bookshelf:
            if bookshelfPhase == .idle {
                await loadBookshelf(api: api, cache: cache, forceRefresh: false)
            }
        }
    }

    func loadMoreBooks(api: any APIClient, cache: CommunityCache) async {
        guard homePhase == .loaded, booksHasMore, !isLoadingMoreBooks else {
            return
        }
        let nextPage = currentBooksPage + 1
        isLoadingMoreBooks = true
        booksLoadMoreError = nil
        do {
            let page: PublicUserPage
            if let cached = await cache.userHome(for: uid, booksPage: nextPage, pageSize: pageSize) {
                page = cached
            } else {
                page = try await api.publicUserHome(uid: uid, page: nextPage, pageSize: pageSize)
                await cache.storeUserHome(page, for: uid, booksPage: nextPage, pageSize: pageSize)
            }
            books = Self.mergeBooks(primary: books, secondary: page.books)
            currentBooksPage = max(page.booksPage, nextPage)
            booksHasMore = page.booksHasMore
            isLoadingMoreBooks = false
        } catch APIError.cancelled {
            isLoadingMoreBooks = false
        } catch let error as APIError {
            isLoadingMoreBooks = false
            booksLoadMoreError = error.userMessage
        } catch {
            isLoadingMoreBooks = false
            booksLoadMoreError = "加载更多失败，请重试"
        }
    }

    func retryLoadMoreBooks(api: any APIClient, cache: CommunityCache) async {
        await loadMoreBooks(api: api, cache: cache)
    }

    func refreshBookshelf(api: any APIClient, cache: CommunityCache) async {
        bookshelfGeneration += 1
        let current = bookshelfGeneration
        bookshelfRefreshError = nil
        do {
            let page = try await api.publicUserBookshelf(uid: uid, page: 1, pageSize: pageSize)
            guard current == bookshelfGeneration else {
                return
            }
            await cache.storeUserBookshelf(page, for: uid, page: 1, pageSize: pageSize)
            applyBookshelf(page, pageNumber: 1)
            bookshelfPhase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == bookshelfGeneration else {
                return
            }
            if bookshelfPhase == .loaded {
                bookshelfRefreshError = error.userMessage
            } else {
                bookshelfPhase = .failed(error.userMessage)
            }
        } catch {
            guard current == bookshelfGeneration else {
                return
            }
            if bookshelfPhase != .loaded {
                bookshelfPhase = .failed("书架加载失败，请稍后重试")
            }
        }
    }

    func retryBookshelf(api: any APIClient, cache: CommunityCache) async {
        await loadBookshelf(api: api, cache: cache, forceRefresh: true)
    }

    private func loadBookshelf(api: any APIClient, cache: CommunityCache, forceRefresh: Bool) async {
        bookshelfGeneration += 1
        let current = bookshelfGeneration
        bookshelfPhase = .loading
        bookshelfLoadMoreError = nil
        bookshelfRefreshError = nil
        do {
            let page: PublicBookshelfPage
            if !forceRefresh, let cached = await cache.userBookshelf(for: uid, page: 1, pageSize: pageSize) {
                page = cached
            } else {
                page = try await api.publicUserBookshelf(uid: uid, page: 1, pageSize: pageSize)
                await cache.storeUserBookshelf(page, for: uid, page: 1, pageSize: pageSize)
            }
            guard current == bookshelfGeneration else {
                return
            }
            applyBookshelf(page, pageNumber: 1)
            bookshelfPhase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == bookshelfGeneration else {
                return
            }
            bookshelfPhase = .failed(error.userMessage)
        } catch {
            guard current == bookshelfGeneration else {
                return
            }
            bookshelfPhase = .failed("书架加载失败，请稍后重试")
        }
    }

    func loadMoreBookshelf(api: any APIClient, cache: CommunityCache) async {
        guard bookshelfPhase == .loaded, bookshelfVisible, bookshelfHasMore, !isLoadingMoreBookshelf else {
            return
        }
        let nextPage = currentBookshelfPage + 1
        isLoadingMoreBookshelf = true
        bookshelfLoadMoreError = nil
        let current = bookshelfGeneration
        do {
            let page: PublicBookshelfPage
            if let cached = await cache.userBookshelf(for: uid, page: nextPage, pageSize: pageSize) {
                page = cached
            } else {
                page = try await api.publicUserBookshelf(uid: uid, page: nextPage, pageSize: pageSize)
                await cache.storeUserBookshelf(page, for: uid, page: nextPage, pageSize: pageSize)
            }
            guard current == bookshelfGeneration else {
                return
            }
            bookshelfBooks = Self.mergeBooks(primary: bookshelfBooks, secondary: page.books)
            currentBookshelfPage = max(page.page, nextPage)
            bookshelfHasMore = page.hasMore
            isLoadingMoreBookshelf = false
        } catch APIError.cancelled {
            if current == bookshelfGeneration {
                isLoadingMoreBookshelf = false
            }
        } catch let error as APIError {
            guard current == bookshelfGeneration else {
                return
            }
            isLoadingMoreBookshelf = false
            bookshelfLoadMoreError = error.userMessage
        } catch {
            guard current == bookshelfGeneration else {
                return
            }
            isLoadingMoreBookshelf = false
            bookshelfLoadMoreError = "加载更多失败，请重试"
        }
    }

    func retryLoadMoreBookshelf(api: any APIClient, cache: CommunityCache) async {
        await loadMoreBookshelf(api: api, cache: cache)
    }

    private func applyBookshelf(_ page: PublicBookshelfPage, pageNumber: Int) {
        bookshelfVisible = page.visible
        bookshelfReason = page.reason
        bookshelfBooks = page.books
        currentBookshelfPage = max(page.page, pageNumber)
        bookshelfHasMore = page.hasMore
    }

    func refreshDynamics(api: any APIClient, cache: CommunityCache) async {
        dynamicsGeneration += 1
        let current = dynamicsGeneration
        dynamicsRefreshError = nil
        do {
            let page = try await api.userFeed(uid: uid, cursor: nil, page: 1, pageSize: pageSize)
            guard current == dynamicsGeneration else {
                return
            }
            await cache.storeUserFeed(page, for: uid, cursor: nil, page: 1, pageSize: pageSize)
            applyDynamicsFirstPage(page)
            dynamicsPhase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == dynamicsGeneration else {
                return
            }
            if dynamicsPhase == .loaded {
                dynamicsRefreshError = error.userMessage
            } else {
                dynamicsPhase = .failed(error.userMessage)
            }
        } catch {
            guard current == dynamicsGeneration else {
                return
            }
            if dynamicsPhase == .loaded {
                dynamicsRefreshError = "动态刷新失败，请重试"
            } else {
                dynamicsPhase = .failed("动态加载失败，请稍后重试")
            }
        }
    }

    func retryDynamics(api: any APIClient, cache: CommunityCache) async {
        await loadDynamics(api: api, cache: cache, forceRefresh: true)
    }

    private func loadDynamics(api: any APIClient, cache: CommunityCache, forceRefresh: Bool) async {
        dynamicsGeneration += 1
        let current = dynamicsGeneration
        dynamicsPhase = .loading
        dynamicsLoadMoreError = nil
        dynamicsRefreshError = nil
        do {
            let page: DynamicPage
            if !forceRefresh, let cached = await cache.userFeed(for: uid, cursor: nil, page: 1, pageSize: pageSize) {
                page = cached
            } else {
                page = try await api.userFeed(uid: uid, cursor: nil, page: 1, pageSize: pageSize)
                await cache.storeUserFeed(page, for: uid, cursor: nil, page: 1, pageSize: pageSize)
            }
            guard current == dynamicsGeneration else {
                return
            }
            applyDynamicsFirstPage(page)
            dynamicsPhase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            guard current == dynamicsGeneration else {
                return
            }
            dynamicsPhase = .failed(error.userMessage)
        } catch {
            guard current == dynamicsGeneration else {
                return
            }
            dynamicsPhase = .failed("动态加载失败，请稍后重试")
        }
    }

    private func applyDynamicsFirstPage(_ page: DynamicPage) {
        dynamics = page.items
        currentDynamicsPage = 1
        dynamicsHasMore = page.hasMore
        feedNextCursor = page.nextCursor
    }

    func loadMoreDynamics(api: any APIClient, cache: CommunityCache) async {
        guard dynamicsPhase == .loaded, dynamicsHasMore, !isLoadingMoreDynamics else {
            return
        }
        let nextPage = currentDynamicsPage + 1
        let cursor = feedNextCursor
        isLoadingMoreDynamics = true
        dynamicsLoadMoreError = nil
        let current = dynamicsGeneration
        do {
            let page: DynamicPage
            if let cached = await cache.userFeed(for: uid, cursor: cursor, page: nextPage, pageSize: pageSize) {
                page = cached
            } else {
                page = try await api.userFeed(uid: uid, cursor: cursor, page: nextPage, pageSize: pageSize)
                await cache.storeUserFeed(page, for: uid, cursor: cursor, page: nextPage, pageSize: pageSize)
            }
            guard current == dynamicsGeneration else {
                return
            }
            var seen = Set(dynamics.map(\.id))
            dynamics.append(contentsOf: page.items.filter { seen.insert($0.id).inserted })
            currentDynamicsPage = max(page.page, nextPage)
            dynamicsHasMore = page.hasMore
            feedNextCursor = page.nextCursor
            isLoadingMoreDynamics = false
        } catch APIError.cancelled {
            if current == dynamicsGeneration {
                isLoadingMoreDynamics = false
            }
        } catch let error as APIError {
            guard current == dynamicsGeneration else {
                return
            }
            isLoadingMoreDynamics = false
            dynamicsLoadMoreError = error.userMessage
        } catch {
            guard current == dynamicsGeneration else {
                return
            }
            isLoadingMoreDynamics = false
            dynamicsLoadMoreError = "加载更多失败，请重试"
        }
    }

    func retryLoadMoreDynamics(api: any APIClient, cache: CommunityCache) async {
        await loadMoreDynamics(api: api, cache: cache)
    }

    func toggleFollow(
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache
    ) async {
        if isGuest {
            hasPendingFollow = true
            showsLoginSheet = true
            return
        }
        guard canShowFollowButton, relation.canFollow || relation.followed else {
            if let reason = relation.dmDisabledReason, !isGuest {
                feedbackMessage = reason
            }
            return
        }
        await performFollow(api: api, cache: cache, targetUID: uid)
    }

    func dismissLogin(isAuthenticated: Bool = false) {
        showsLoginSheet = false
        if !isAuthenticated {
            hasPendingFollow = false
            hasPendingDM = false
        }
    }

    func resumePendingActionAfterLogin(api: any APIClient, cache: CommunityCache) async {
        guard hasPendingFollow else {
            return
        }
        hasPendingFollow = false
        showsLoginSheet = false
        await performFollow(api: api, cache: cache, targetUID: uid)
    }

    func resumePendingDMAfterLogin(api: any APIClient, cache: CommunityCache) async -> Bool {
        guard hasPendingDM else {
            return false
        }
        hasPendingDM = false
        showsLoginSheet = false
        await loadHome(api: api, cache: cache, forceRefresh: true)
        return relation.canDM
    }

    func applyFollowChange(uid targetUID: Int, followed: Bool, followerCount: Int?, cache: CommunityCache) async {
        if targetUID == uid {
            let changed = relation.followed != followed
            relation = relation.withFollowed(followed)
            if let currentUser = user {
                let updatedCount: Int
                if let followerCount {
                    updatedCount = followerCount
                } else {
                    updatedCount = max(0, currentUser.followerCount + (changed ? (followed ? 1 : -1) : 0))
                }
                user = currentUser.withCounts(followerCount: updatedCount)
            }
        }
        await cache.invalidateFollowState(for: targetUID)
    }

    private func performFollow(
        api: any APIClient,
        cache: CommunityCache,
        targetUID: Int
    ) async {
        guard !isFollowInFlight else {
            return
        }
        let targetFollowed = !relation.followed
        let previousRelation = relation
        let previousUser = user
        isFollowInFlight = true
        feedbackMessage = nil
        relation = relation.withFollowed(targetFollowed)
        if let currentUser = user {
            let delta = targetFollowed ? 1 : -1
            user = currentUser.withCounts(followerCount: max(0, currentUser.followerCount + delta))
        }

        do {
            let result = try await api.toggleUserFollow(uid: targetUID, follow: targetFollowed)
            isFollowInFlight = false
            if relation.followed != result.followed {
                relation = relation.withFollowed(result.followed)
            }
            if let count = result.followerCount, let currentUser = user {
                user = currentUser.withCounts(followerCount: count)
            }
            await cache.invalidateFollowState(for: targetUID)
        } catch APIError.cancelled {
            relation = previousRelation
            user = previousUser
            isFollowInFlight = false
        } catch APIError.unauthorized {
            relation = previousRelation
            user = previousUser
            isFollowInFlight = false
            hasPendingFollow = true
            showsLoginSheet = true
            feedbackMessage = APIError.unauthorized.userMessage
        } catch let error as APIError {
            relation = previousRelation
            user = previousUser
            isFollowInFlight = false
            feedbackMessage = error.userMessage
        } catch {
            relation = previousRelation
            user = previousUser
            isFollowInFlight = false
            feedbackMessage = "操作失败，请稍后重试"
        }
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    private static func mergeBooks(primary: [Book], secondary: [Book]) -> [Book] {
        var seen = Set(primary.map(\.id))
        var merged = primary
        for book in secondary where seen.insert(book.id).inserted {
            merged.append(book)
        }
        return merged
    }
}

extension PublicUser {
    func withCounts(followerCount: Int, followingCount: Int? = nil) -> PublicUser {
        PublicUser(
            uid: uid,
            nickname: nickname,
            avatarURL: avatarURL,
            levelName: levelName,
            level: level,
            signature: signature,
            badges: badges,
            followerCount: followerCount,
            followingCount: followingCount ?? self.followingCount,
            publishArticleCount: publishArticleCount
        )
    }
}
