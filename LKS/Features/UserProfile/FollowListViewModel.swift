import Foundation
import Observation

@MainActor
@Observable
final class FollowListViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let uid: Int
    let kind: FollowListKind
    let pageSize: Int

    private(set) var phase: Phase = .idle
    private(set) var users: [FollowUser] = []
    private(set) var hasMore = false
    private(set) var isLoadingMore = false
    private(set) var loadMoreErrorMessage: String?
    private(set) var showsLoginSheet = false
    private(set) var hasPendingFollow = false
    private(set) var pendingFollowUID: Int?
    private(set) var feedbackMessage: String?
    private(set) var inFlightFollowUIDs: Set<Int> = []

    private var currentPage = 0
    private var hasLoaded = false
    private var generation = 0

    init(uid: Int, kind: FollowListKind, pageSize: Int = 20) {
        self.uid = uid
        self.kind = kind
        self.pageSize = pageSize
    }

    var navigationTitle: String {
        kind == .following ? "关注" : "粉丝"
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        guard !hasLoaded else {
            return
        }
        await load(api: api, cache: cache, forceRefresh: false)
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await load(api: api, cache: cache, forceRefresh: true)
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        generation += 1
        let current = generation
        loadMoreErrorMessage = nil
        do {
            let page = try await fetch(page: 1, api: api, cache: cache, forceRefresh: true)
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
            if users.isEmpty {
                phase = .failed(error.userMessage)
            } else {
                loadMoreErrorMessage = error.userMessage
            }
        } catch {
            guard current == generation else {
                return
            }
            if users.isEmpty {
                phase = .failed("列表加载失败，请稍后重试")
            }
        }
    }

    private func load(api: any APIClient, cache: CommunityCache, forceRefresh: Bool) async {
        generation += 1
        let current = generation
        phase = .loading
        loadMoreErrorMessage = nil
        do {
            let page = try await fetch(page: 1, api: api, cache: cache, forceRefresh: forceRefresh)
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
            phase = .failed("列表加载失败，请稍后重试")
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
            let page = try await fetch(page: nextPage, api: api, cache: cache, forceRefresh: false)
            guard current == generation else {
                return
            }
            var seen = Set(users.map(\.uid))
            users.append(contentsOf: page.users.filter { seen.insert($0.uid).inserted })
            currentPage = max(page.page, nextPage)
            hasMore = page.hasMore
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
            loadMoreErrorMessage = "加载更多失败，请重试"
        }
    }

    func retryLoadMore(api: any APIClient, cache: CommunityCache) async {
        await loadMore(api: api, cache: cache)
    }

    func toggleFollow(
        user: FollowUser,
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        if isGuest {
            hasPendingFollow = true
            pendingFollowUID = user.uid
            showsLoginSheet = true
            return
        }
        await performFollow(
            uid: user.uid,
            targetFollowed: !user.followed,
            api: api,
            cache: cache,
            onUnauthorized: onUnauthorized
        )
    }

    func dismissLogin(isAuthenticated: Bool = false) {
        showsLoginSheet = false
        if !isAuthenticated {
            hasPendingFollow = false
            pendingFollowUID = nil
        }
    }

    func resumePendingActionAfterLogin(api: any APIClient, cache: CommunityCache) async {
        guard hasPendingFollow, let pendingUID = pendingFollowUID else {
            return
        }
        let current = users.first { $0.uid == pendingUID }
        let targetFollowed = !(current?.followed ?? false)
        hasPendingFollow = false
        pendingFollowUID = nil
        showsLoginSheet = false
        await performFollow(uid: pendingUID, targetFollowed: targetFollowed, api: api, cache: cache)
    }

    func applyExternalFollowChange(uid targetUID: Int, followed: Bool, cache: CommunityCache) async {
        updateFollowState(uid: targetUID, followed: followed)
        await cache.invalidateFollowState(for: targetUID)
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    private func performFollow(
        uid targetUID: Int,
        targetFollowed: Bool,
        api: any APIClient,
        cache: CommunityCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard !inFlightFollowUIDs.contains(targetUID) else {
            return
        }
        let previous = users
        inFlightFollowUIDs.insert(targetUID)
        feedbackMessage = nil
        updateFollowState(uid: targetUID, followed: targetFollowed)

        do {
            let result = try await api.toggleUserFollow(uid: targetUID, follow: targetFollowed)
            updateFollowState(uid: targetUID, followed: result.followed)
            inFlightFollowUIDs.remove(targetUID)
            await cache.invalidateFollowState(for: targetUID)
        } catch APIError.cancelled {
            users = previous
            inFlightFollowUIDs.remove(targetUID)
        } catch APIError.unauthorized {
            users = previous
            inFlightFollowUIDs.remove(targetUID)
            hasPendingFollow = true
            pendingFollowUID = targetUID
            showsLoginSheet = true
            feedbackMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            users = previous
            inFlightFollowUIDs.remove(targetUID)
            feedbackMessage = error.userMessage
        } catch {
            users = previous
            inFlightFollowUIDs.remove(targetUID)
            feedbackMessage = "操作失败，请稍后重试"
        }
    }

    private func updateFollowState(uid targetUID: Int, followed: Bool) {
        users = users.map { $0.uid == targetUID ? $0.withFollowed(followed) : $0 }
    }

    private func applyFirstPage(_ page: FollowPage) {
        users = page.users
        currentPage = page.page
        hasMore = page.hasMore
    }

    private func fetch(
        page: Int,
        api: any APIClient,
        cache: CommunityCache,
        forceRefresh: Bool
    ) async throws -> FollowPage {
        if !forceRefresh,
           let cached = await cache.followPage(kind: kind, uid: uid, page: page, pageSize: pageSize) {
            return cached
        }
        let result: FollowPage
        switch kind {
        case .following:
            result = try await api.userFollowing(uid: uid, page: page, pageSize: pageSize)
        case .followers:
            result = try await api.userFollowers(uid: uid, page: page, pageSize: pageSize)
        }
        await cache.storeFollowPage(result, kind: kind, uid: uid, page: page, pageSize: pageSize)
        return result
    }
}
