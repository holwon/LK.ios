import XCTest
@testable import LKS

@MainActor
final class FollowListViewModelTests: XCTestCase {
    func testLoadsFollowingPageOneAndPaginatesWithCache() async {
        let api = FakeAPIClient()
        api.userFollowingResponses = [
            .success(FollowPage(users: [makeUser(1, followed: true), makeUser(2, followed: false)], page: 1, hasMore: true, total: 3)),
            .success(FollowPage(users: [makeUser(3, followed: true)], page: 2, hasMore: false, total: 3))
        ]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .following)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.users.map(\.uid), [1, 2])
        XCTAssertTrue(viewModel.hasMore)
        XCTAssertTrue(viewModel.users.contains { $0.uid == 1 })

        await viewModel.loadMore(api: api, cache: cache)
        XCTAssertEqual(viewModel.users.map(\.uid), [1, 2, 3])
        XCTAssertFalse(viewModel.hasMore)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(api.userFollowingCalls.count, 2)
        XCTAssertTrue(api.userFollowersCalls.isEmpty)

        let cached = FollowListViewModel(uid: 7, kind: .following)
        await cached.loadIfNeeded(api: api, cache: cache)
        await cached.loadMore(api: api, cache: cache)
        XCTAssertEqual(cached.users.map(\.uid), [1, 2, 3])
        XCTAssertEqual(api.userFollowingCalls.count, 2)
    }

    func testFollowersUsesFollowersEndpointAndSupportsRetryAndLoadMoreRetry() async {
        let api = FakeAPIClient()
        api.userFollowersResponses = [
            .failure(APIError.network("断网")),
            .success(FollowPage(users: [makeUser(10)], page: 1, hasMore: true, total: 2)),
            .failure(APIError.network("断网")),
            .success(FollowPage(users: [makeUser(11)], page: 2, hasMore: false, total: 2))
        ]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .followers)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))

        await viewModel.retry(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.users.map(\.uid), [10])

        await viewModel.loadMore(api: api, cache: cache)
        XCTAssertEqual(viewModel.users.map(\.uid), [10])
        XCTAssertNotNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.isLoadingMore)

        await viewModel.retryLoadMore(api: api, cache: cache)
        XCTAssertEqual(viewModel.users.map(\.uid), [10, 11])
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertTrue(api.userFollowingCalls.isEmpty)
        XCTAssertEqual(api.userFollowersCalls.map(\.page), [1, 1, 2, 2])
    }

    func testRefreshBypassesCache() async {
        let api = FakeAPIClient()
        api.userFollowersResponses = [
            .success(FollowPage(users: [makeUser(10)], page: 1, hasMore: false)),
            .success(FollowPage(users: [makeUser(12)], page: 1, hasMore: false))
        ]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .followers)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(viewModel.users.map(\.uid), [12])
        XCTAssertEqual(api.userFollowersCalls.count, 2)
    }

    func testToggleFollowUpdatesListItemOptimisticallyAndInvalidatesFollowCaches() async {
        let api = FakeAPIClient()
        api.userFollowingResponses = [
            .success(FollowPage(users: [makeUser(20, followed: false)], page: 1, hasMore: false))
        ]
        api.toggleFollowResponses = [.success(UserFollowResult(followed: true, followerCount: nil))]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .following)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await cache.storeFollowPage(
            FollowPage(users: [], page: 1, hasMore: false),
            kind: .followers,
            uid: 99,
            page: 1,
            pageSize: 20
        )

        await viewModel.toggleFollow(user: makeUser(20, followed: false), isGuest: false, api: api, cache: cache)

        XCTAssertEqual(viewModel.users.first?.followed, true)
        XCTAssertEqual(api.toggleFollowCalls, [FakeAPIClient.ToggleFollowCall(uid: 20, follow: true)])
        let cachedFollowers = await cache.followPage(kind: .followers, uid: 99, page: 1, pageSize: 20)
        XCTAssertNil(cachedFollowers)
    }

    func testToggleFollowFailureRollsBackAndGuestOpensLoginGate() async {
        let api = FakeAPIClient()
        api.userFollowersResponses = [
            .success(FollowPage(users: [makeUser(20, followed: false)], page: 1, hasMore: false))
        ]
        api.toggleFollowResponses = [.failure(APIError.network("断网"))]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .followers)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(user: makeUser(20, followed: false), isGuest: true, api: api, cache: cache)
        XCTAssertTrue(viewModel.showsLoginSheet)
        XCTAssertTrue(viewModel.hasPendingFollow)
        XCTAssertEqual(viewModel.pendingFollowUID, 20)
        XCTAssertTrue(api.toggleFollowCalls.isEmpty)

        await viewModel.dismissLogin()
        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertNil(viewModel.pendingFollowUID)

        await viewModel.toggleFollow(user: makeUser(20, followed: false), isGuest: false, api: api, cache: cache)
        XCTAssertEqual(viewModel.users.first?.followed, false)
        XCTAssertEqual(viewModel.feedbackMessage, "网络连接失败，请检查网络后重试")
    }

    func testResumePendingFollowAfterLoginCallsAPI() async {
        let api = FakeAPIClient()
        api.userFollowersResponses = [
            .success(FollowPage(users: [makeUser(20, followed: false)], page: 1, hasMore: false))
        ]
        api.toggleFollowResponses = [.success(UserFollowResult(followed: true, followerCount: nil))]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .followers)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(user: makeUser(20, followed: false), isGuest: true, api: api, cache: cache)
        await viewModel.resumePendingActionAfterLogin(api: api, cache: cache)

        XCTAssertFalse(viewModel.showsLoginSheet)
        XCTAssertFalse(viewModel.hasPendingFollow)
        XCTAssertEqual(viewModel.users.first?.followed, true)
        XCTAssertEqual(api.toggleFollowCalls, [FakeAPIClient.ToggleFollowCall(uid: 20, follow: true)])
    }

    func testDismissLoginAfterAuthenticationKeepsPendingFollowForResume() async {
        let api = FakeAPIClient()
        api.userFollowersResponses = [
            .success(FollowPage(users: [makeUser(20, followed: false)], page: 1, hasMore: false))
        ]
        api.toggleFollowResponses = [.success(UserFollowResult(followed: true, followerCount: nil))]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .followers)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.toggleFollow(user: makeUser(20, followed: false), isGuest: true, api: api, cache: cache)
        viewModel.dismissLogin(isAuthenticated: true)

        XCTAssertTrue(viewModel.hasPendingFollow)
        XCTAssertEqual(viewModel.pendingFollowUID, 20)

        await viewModel.resumePendingActionAfterLogin(api: api, cache: cache)

        XCTAssertFalse(viewModel.hasPendingFollow)
        XCTAssertEqual(viewModel.users.first?.followed, true)
        XCTAssertEqual(api.toggleFollowCalls, [FakeAPIClient.ToggleFollowCall(uid: 20, follow: true)])
    }

    func testSyncFollowStateFromAnotherScreenUpdatesMatchingRow() async {
        let api = FakeAPIClient()
        api.userFollowersResponses = [
            .success(FollowPage(users: [makeUser(20, followed: false), makeUser(21, followed: false)], page: 1, hasMore: false))
        ]
        let cache = CommunityCache()
        let viewModel = FollowListViewModel(uid: 7, kind: .followers)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        await viewModel.applyExternalFollowChange(uid: 20, followed: true, cache: cache)

        XCTAssertTrue(viewModel.users.first { $0.uid == 20 }?.followed ?? false)
        XCTAssertFalse(viewModel.users.first { $0.uid == 21 }?.followed ?? true)
    }

    private func makeUser(_ uid: Int, followed: Bool = false) -> FollowUser {
        FollowUser(uid: uid, nickname: "用户\(uid)", followed: followed)
    }
}
