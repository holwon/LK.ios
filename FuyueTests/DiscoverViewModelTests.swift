import XCTest
@testable import Fuyue

@MainActor
final class DiscoverViewModelTests: XCTestCase {
    func testLoadStartsIdleThenShowsBooks() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [.success(Self.page(books: [Self.book(id: 1), Self.book(id: 2)]))]
        let viewModel = DiscoverViewModel()

        XCTAssertEqual(viewModel.phase, .idle)
        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertEqual(api.homeFeedCallCount, 1)
    }

    func testLoadFailureShowsReadableMessage() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [.failure(APIError.network("断网"))]
        let viewModel = DiscoverViewModel()

        await viewModel.load(api: api)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.books.isEmpty)
    }

    func testRetryRecoversAfterFailure() async {
        let api = FakeAPIClient()
        api.homeFeedResponses = [
            .failure(APIError.timeout),
            .success(Self.page(books: [Self.book(id: 3)]))
        ]
        let viewModel = DiscoverViewModel()

        await viewModel.load(api: api)
        XCTAssertEqual(viewModel.phase, .failed("请求超时，请稍后重试"))

        await viewModel.retry(api: api)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [3])
        XCTAssertEqual(api.homeFeedCallCount, 2)
    }

    private static func page(books: [Book]) -> BookPage {
        BookPage(books: books, page: 1, pageSize: 20, hasNext: false, total: books.count)
    }

    private static func book(id: Int) -> Book {
        Book(id: id, title: "书\(id)", authorName: "作者\(id)")
    }
}
