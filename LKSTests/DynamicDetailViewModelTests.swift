import XCTest
@testable import LKS

@MainActor
final class DynamicDetailViewModelTests: XCTestCase {
    func testLoadsDetailCachesAndSecondViewModelUsesCache() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let item = makeDynamic(5, content: "详情内容")
        api.dynamicDetailResponses = [.success(item)]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(api.dynamicDetailCalls, [5])
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.item, item)
        let cached = await cache.dynamicDetail(for: 5)
        XCTAssertEqual(cached, item)

        let secondViewModel = DynamicDetailViewModel(dynamicID: 5)
        await secondViewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(api.dynamicDetailCalls.count, 1)
        XCTAssertEqual(secondViewModel.item, item)
        XCTAssertEqual(secondViewModel.phase, .loaded)
    }

    func testRefreshBypassesCacheAndUpdatesItem() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let old = makeDynamic(5, content: "旧内容")
        let updated = makeDynamic(5, content: "新内容", likeCount: 8)
        api.dynamicDetailResponses = [.success(old), .success(updated)]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)

        await viewModel.loadIfNeeded(api: api, cache: cache)
        await viewModel.refresh(api: api, cache: cache)

        XCTAssertEqual(api.dynamicDetailCalls, [5, 5])
        XCTAssertEqual(viewModel.item, updated)
        let cached = await cache.dynamicDetail(for: 5)
        XCTAssertEqual(cached, updated)
    }

    func testExpiredCacheRefetchesFromNetwork() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        await cache.storeDynamicDetail(
            makeDynamic(5, content: "过期内容"),
            now: Date().addingTimeInterval(-31 * 60)
        )
        let fresh = makeDynamic(5, content: "最新内容")
        api.dynamicDetailResponses = [.success(fresh)]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(api.dynamicDetailCalls, [5])
        XCTAssertEqual(viewModel.item, fresh)
    }

    func testFreshCacheShortCircuitsNetwork() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let cachedItem = makeDynamic(5, content: "缓存内容")
        await cache.storeDynamicDetail(cachedItem, now: Date())
        let viewModel = DynamicDetailViewModel(dynamicID: 5)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertTrue(api.dynamicDetailCalls.isEmpty)
        XCTAssertEqual(viewModel.item, cachedItem)
        XCTAssertEqual(viewModel.phase, .loaded)
    }

    func testFailureThenRetryLoadsDetail() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicDetailResponses = [
            .failure(APIError.timeout),
            .success(makeDynamic(5, content: "恢复"))
        ]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)

        await viewModel.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .failed("请求超时，请稍后重试"))
        XCTAssertNil(viewModel.item)

        await viewModel.retry(api: api, cache: cache)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.item?.content, "恢复")
    }
}
