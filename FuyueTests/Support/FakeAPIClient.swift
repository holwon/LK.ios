import Foundation
@testable import Fuyue

final class FakeAPIClient: APIClient, @unchecked Sendable {
    enum Response {
        case success(BookPage)
        case failure(any Error)
    }

    struct HomeFeedCall: Equatable {
        let channel: HomeChannel
        let page: Int
        let pageSize: Int
    }

    struct RankCall: Equatable {
        let scene: RankScene
        let page: Int
        let pageSize: Int
    }

    struct SearchCall: Equatable {
        let query: String
        let page: Int
        let pageSize: Int
        let channelCode: String?
        let primaryTag: String?
    }

    var homeFeedResponses: [Response] = []
    private(set) var homeFeedCalls: [HomeFeedCall] = []

    var rankResponses: [Response] = []
    private(set) var rankCalls: [RankCall] = []

    var searchResponses: [Response] = []
    private(set) var searchCalls: [SearchCall] = []

    var taxonomy = SearchTaxonomy(channels: [], tags: [])
    var taxonomyError: (any Error)?

    var homeFeedCallCount: Int {
        homeFeedCalls.count
    }

    func homeFeed(channel: HomeChannel, page: Int, pageSize: Int) async throws -> BookPage {
        homeFeedCalls.append(HomeFeedCall(channel: channel, page: page, pageSize: pageSize))
        return try consume(&homeFeedResponses)
    }

    func rankList(scene: RankScene, page: Int, pageSize: Int) async throws -> BookPage {
        rankCalls.append(RankCall(scene: scene, page: page, pageSize: pageSize))
        return try consume(&rankResponses)
    }

    func search(query: String, page: Int, pageSize: Int, channelCode: String?, primaryTag: String?) async throws -> BookPage {
        searchCalls.append(
            SearchCall(
                query: query,
                page: page,
                pageSize: pageSize,
                channelCode: channelCode,
                primaryTag: primaryTag
            )
        )
        return try consume(&searchResponses)
    }

    func searchTaxonomy() async throws -> SearchTaxonomy {
        if let taxonomyError {
            throw taxonomyError
        }
        return taxonomy
    }

    func bookDetail(bookID: Int) async throws -> Book {
        fatalError("未实现")
    }

    func bookVolumes(bookID: Int, page: Int, pageSize: Int) async throws -> VolumePage {
        fatalError("未实现")
    }

    func volumeChapters(volumeID: Int, page: Int, pageSize: Int) async throws -> ChapterPage {
        fatalError("未实现")
    }

    func chapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetail {
        fatalError("未实现")
    }

    func chapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterDocument {
        fatalError("未实现")
    }

    func readerBootstrap(bookID: Int) async throws -> ReaderBootstrap {
        fatalError("未实现")
    }

    func bookLibraryState(bookID: Int) async throws -> LibraryState {
        fatalError("未实现")
    }

    func login(username: String, password: String) async throws -> Session {
        fatalError("未实现")
    }

    func restoreSession(securityKey: String) async throws -> Session? {
        fatalError("未实现")
    }

    func logout(securityKey: String) async throws {
        fatalError("未实现")
    }

    func bookshelf(page: Int, pageSize: Int) async throws -> BookPage {
        fatalError("未实现")
    }

    func history(page: Int, pageSize: Int) async throws -> BookPage {
        fatalError("未实现")
    }

    func toggleShelf(bookID: Int, add: Bool) async throws {
        fatalError("未实现")
    }

    func saveHistory(_ progress: ReadingProgress) async throws {
        fatalError("未实现")
    }

    func deleteHistory(bookID: Int) async throws {
        fatalError("未实现")
    }

    func readerSettings() async throws -> ReaderSettings? {
        fatalError("未实现")
    }

    func saveReaderSettings(_ settings: ReaderSettings) async throws {
        fatalError("未实现")
    }

    private func consume(_ responses: inout [Response]) throws -> BookPage {
        guard !responses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch responses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }
}
