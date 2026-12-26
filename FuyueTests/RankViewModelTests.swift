import XCTest
@testable import Fuyue

@MainActor
final class RankViewModelTests: XCTestCase {
    func testLoadsWeeklyRankByDefaultAndSwitchesScenes() async {
        let api = FakeAPIClient()
        api.rankResponses = [
            .success(Self.page(books: [1])),
            .success(Self.page(books: [2]))
        ]
        let viewModel = RankViewModel()

        XCTAssertEqual(viewModel.selectedScene, .weeklyHot)
        await viewModel.loadIfNeeded(api: api)
        XCTAssertEqual(viewModel.books.map(\.id), [1])

        await viewModel.select(.dailyFresh, api: api)

        XCTAssertEqual(viewModel.selectedScene, .dailyFresh)
        XCTAssertEqual(viewModel.books.map(\.id), [2])
        XCTAssertEqual(api.rankCalls.map(\.scene), [.weeklyHot, .dailyFresh])
    }

    func testRankPaginationAppendsAndRetriesAfterFailure() async {
        let api = FakeAPIClient()
        api.rankResponses = [
            .success(Self.page(books: [1], hasNext: true)),
            .failure(APIError.timeout),
            .success(Self.page(books: [2], hasNext: false))
        ]
        let viewModel = RankViewModel()

        await viewModel.loadIfNeeded(api: api)
        await viewModel.loadNextPage(api: api)
        XCTAssertEqual(viewModel.phase, .failed("请求超时，请稍后重试"))
        XCTAssertEqual(viewModel.books.map(\.id), [1])

        await viewModel.retry(api: api)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.books.map(\.id), [1, 2])
        XCTAssertFalse(viewModel.hasNext)
        XCTAssertEqual(api.rankCalls.map(\.page), [1, 2, 2])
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
