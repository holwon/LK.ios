import Foundation
import XCTest
@testable import LKS

@MainActor
final class SearchViewModelTests: XCTestCase {
    func testSubmitSendsQueryPageChannelAndTag() async {
        let api = FakeAPIClient()
        api.searchResponses = [
            .success(Self.page(books: [1])),
            .success(Self.page(books: [1])),
            .success(Self.page(books: [1]))
        ]
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())
        viewModel.query = "剑"

        await viewModel.submit(api: api)
        await viewModel.selectChannel(TaxonomyItem(id: "original", name: "原创"), api: api)
        await viewModel.selectTag(TaxonomyItem(id: "tag-1", name: "冒险"), api: api)

        XCTAssertEqual(
            api.searchCalls,
            [
                FakeAPIClient.SearchCall(query: "剑", page: 1, pageSize: 20, channelCode: nil, primaryTag: nil),
                FakeAPIClient.SearchCall(query: "剑", page: 1, pageSize: 20, channelCode: "original", primaryTag: nil),
                FakeAPIClient.SearchCall(query: "剑", page: 1, pageSize: 20, channelCode: "original", primaryTag: "tag-1")
            ]
        )
    }

    func testPaginationAppendsSearchResults() async {
        let api = FakeAPIClient()
        api.searchResponses = [
            .success(Self.page(books: [1], hasNext: true)),
            .success(Self.page(books: [2], hasNext: false))
        ]
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())
        viewModel.query = "剑"

        await viewModel.submit(api: api)
        await viewModel.loadNextPage(api: api)

        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertFalse(viewModel.hasNext)
        XCTAssertEqual(api.searchCalls.map(\.page), [1, 2])

        await viewModel.loadNextPage(api: api)
        XCTAssertEqual(api.searchCalls.map(\.page), [1, 2])
    }

    func testEmptyResultShowsNoResults() async {
        let api = FakeAPIClient()
        api.searchResponses = [.success(Self.page(books: []))]
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())
        viewModel.query = "不存在"

        await viewModel.submit(api: api)

        XCTAssertTrue(viewModel.books.isEmpty)
        XCTAssertTrue(viewModel.isShowingNoResults)
    }

    func testSearchFailureShowsReadableMessage() async {
        let api = FakeAPIClient()
        api.searchResponses = [.failure(APIError.network("断网"))]
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())
        viewModel.query = "剑"

        await viewModel.submit(api: api)

        XCTAssertEqual(viewModel.errorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertTrue(viewModel.books.isEmpty)
    }

    func testDebounceSearchesAfterInterval() async throws {
        let api = FakeAPIClient()
        api.searchResponses = [.success(Self.page(books: [1]))]
        let viewModel = SearchViewModel(
            historyStore: makeHistoryStore(),
            debounceInterval: .milliseconds(10)
        )
        viewModel.query = "剑"

        viewModel.queryChanged(api: api)
        XCTAssertTrue(api.searchCalls.isEmpty)

        try await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(api.searchCalls.map(\.query), ["剑"])
    }

    func testSubmitCancelsPendingDebounce() async throws {
        let api = FakeAPIClient()
        api.searchResponses = [.success(Self.page(books: [1]))]
        let viewModel = SearchViewModel(
            historyStore: makeHistoryStore(),
            debounceInterval: .milliseconds(50)
        )
        viewModel.query = "剑"

        viewModel.queryChanged(api: api)
        await viewModel.submit(api: api)
        try await Task.sleep(for: .milliseconds(150))

        XCTAssertEqual(api.searchCalls.count, 1)
    }

    func testHistoryTrimsToTwentyAndDeletesSingleTerm() async throws {
        let store = SearchHistoryStore(directory: makeHistoryDirectory())
        for index in 0..<25 {
            try await store.add("词\(index)")
        }

        let stored = try await store.terms()
        XCTAssertEqual(stored.count, 20)
        XCTAssertEqual(stored.first, "词24")
        XCTAssertEqual(stored.last, "词5")

        let viewModel = SearchViewModel(historyStore: store)
        await viewModel.loadHistory()
        await viewModel.deleteHistory("词24")

        XCTAssertEqual(viewModel.history.count, 19)
        XCTAssertEqual(viewModel.history.first, "词23")
        let remaining = try await store.terms()
        XCTAssertEqual(remaining.count, 19)
    }

    func testClearHistoryRemovesAllTerms() async throws {
        let store = SearchHistoryStore(directory: makeHistoryDirectory())
        try await store.add("甲")
        try await store.add("乙")
        let viewModel = SearchViewModel(historyStore: store)
        await viewModel.loadHistory()

        await viewModel.clearHistory()

        XCTAssertTrue(viewModel.history.isEmpty)
        let remaining = try await store.terms()
        XCTAssertTrue(remaining.isEmpty)
    }

    func testLoadTaxonomyPopulatesChannelsAndTags() async {
        let api = FakeAPIClient()
        api.taxonomy = SearchTaxonomy(
            channels: [TaxonomyItem(id: "original", name: "原创")],
            tags: [TaxonomyItem(id: "tag-1", name: "冒险")]
        )
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())

        await viewModel.loadTaxonomy(api: api)

        XCTAssertEqual(viewModel.taxonomy?.channels.map(\.name), ["原创"])
        XCTAssertEqual(viewModel.taxonomy?.tags.map(\.name), ["冒险"])
    }

    func testHotSearchLoadsOnceWithinTTL() async {
        let api = FakeAPIClient()
        api.hotSearchItems = [
            HotSearchItem(id: "1", title: "药火煅刀", badge: "热"),
            HotSearchItem(id: "2", title: "流转")
        ]
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())

        await viewModel.loadHotSearchIfNeeded(api: api)
        XCTAssertEqual(viewModel.hotSearches.map(\.title), ["药火煅刀", "流转"])
        let firstCount = api.hotSearchCallCount

        await viewModel.loadHotSearchIfNeeded(api: api)
        XCTAssertEqual(api.hotSearchCallCount, firstCount, "10 分钟内不应重复请求")
    }

    func testHotSearchFailureHidesSection() async {
        let api = FakeAPIClient()
        api.hotSearchError = APIError.network("断网")
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())

        await viewModel.loadHotSearchIfNeeded(api: api)

        XCTAssertFalse(viewModel.hasHotSearches)
        XCTAssertFalse(viewModel.isHotSearchFresh)
    }

    func testRefreshHotSearchReloadsAfterFailure() async {
        let api = FakeAPIClient()
        api.hotSearchError = APIError.network("断网")
        let viewModel = SearchViewModel(historyStore: makeHistoryStore())
        await viewModel.refreshHotSearch(api: api)
        XCTAssertFalse(viewModel.hasHotSearches)

        api.hotSearchError = nil
        api.hotSearchItems = [HotSearchItem(id: "1", title: "流转")]
        await viewModel.refreshHotSearch(api: api)

        XCTAssertEqual(viewModel.hotSearches.map(\.title), ["流转"])
        XCTAssertTrue(viewModel.isHotSearchFresh)
    }

    private func makeHistoryStore() -> SearchHistoryStore {
        SearchHistoryStore(directory: makeHistoryDirectory())
    }

    private func makeHistoryDirectory() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("LKSTests-\(UUID().uuidString)", isDirectory: true)
    }

    private static func page(books: [Int], hasNext: Bool = false) -> BookPage {
        BookPage(
            books: books.map(book(id:)),
            page: 1,
            pageSize: 20,
            hasNext: hasNext,
            total: books.count
        )
    }

    private static func book(id: Int) -> Book {
        Book(id: id, title: "书\(id)", authorName: "作者\(id)")
    }
}
