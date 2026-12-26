import XCTest
@testable import Fuyue

@MainActor
final class DiscoverViewModelTests: XCTestCase {
    func testLoadStartsIdleThenShowsBooks() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [.success(Self.page(books: [1, 2]))]
        let viewModel = DiscoverViewModel()

        XCTAssertEqual(viewModel.phase, .idle)
        await viewModel.loadIfNeeded(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertEqual(api.homeFeedCalls, [FakeAPIClient.HomeFeedCall(channel: .hot, page: 1, pageSize: 20)])
    }

    func testLoadFailureShowsReadableMessage() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [.failure(APIError.network("断网"))]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.books.isEmpty)
    }

    func testRetryRecoversAfterFailure() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .failure(APIError.timeout),
            .success(Self.page(books: [3]))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)
        XCTAssertEqual(viewModel.phase, .failed("请求超时，请稍后重试"))

        await viewModel.retry(api: api)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [3])
        XCTAssertEqual(api.homeFeedCallCount, 2)
    }

    func testPaginationAppendsPagesAndStopsAtEnd() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .success(Self.page(books: [1], hasNext: true)),
            .success(Self.page(books: [2], hasNext: false))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)
        await viewModel.loadNextPage(api: api)

        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertFalse(viewModel.hasNext)
        XCTAssertEqual(api.homeFeedCalls.map(\.page), [1, 2])

        await viewModel.loadNextPage(api: api)
        XCTAssertEqual(api.homeFeedCalls.map(\.page), [1, 2])
    }

    func testNextPageOverlapIsDeduplicated() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .success(Self.page(books: [1, 2, 3], hasNext: true)),
            .success(Self.page(books: [2, 3, 4], hasNext: false))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)
        await viewModel.loadNextPage(api: api)

        XCTAssertEqual(viewModel.books.map(\.id), [1, 2, 3, 4])
        XCTAssertEqual(Set(viewModel.books.map(\.id)).count, viewModel.books.count)
    }

    func testFirstPageDuplicateIDsAreDeduplicated() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .success(Self.page(books: [1, 1, 2], hasNext: false))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)

        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
    }

    func testSwitchingChannelsKeepsEachPaginationState() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .success(Self.page(books: [1], hasNext: true)),
            .success(Self.page(books: [2], hasNext: false)),
            .success(Self.page(books: [3], hasNext: false))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)
        await viewModel.loadNextPage(api: api)
        await viewModel.select(.fanfic, api: api)

        XCTAssertEqual(viewModel.selectedChannel, .fanfic)
        XCTAssertEqual(viewModel.books.map(\.id), [3])

        await viewModel.select(.hot, api: api)

        XCTAssertEqual(viewModel.selectedChannel, .hot)
        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertEqual(api.homeFeedCalls.map(\.channel), [.hot, .hot, .fanfic])
        XCTAssertEqual(api.homeFeedCalls.map(\.page), [1, 2, 1])
    }

    func testChannelFailureDoesNotBlockOtherChannels() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .success(Self.page(books: [1])),
            .failure(APIError.timeout)
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)
        await viewModel.select(.fanfic, api: api)

        XCTAssertEqual(viewModel.phase, .failed("请求超时，请稍后重试"))
        XCTAssertTrue(viewModel.books.isEmpty)

        await viewModel.select(.hot, api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [1])
    }

    func testRefreshReplacesCurrentChannelBooks() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .success(Self.page(books: [1, 2], hasNext: true)),
            .success(Self.page(books: [9], hasNext: false))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.loadIfNeeded(api: api)
        await viewModel.refresh(api: api)

        XCTAssertEqual(viewModel.books.map(\.id), [9])
        XCTAssertFalse(viewModel.hasNext)
        XCTAssertEqual(api.homeFeedCalls.map(\.page), [1, 1])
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
