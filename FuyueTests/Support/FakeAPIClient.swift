import Foundation
@testable import Fuyue

final class FakeAPIClient: APIClient, @unchecked Sendable {
    enum HomeFeedResponse {
        case success(BookPage)
        case failure(any Error)
    }

    var homeFeedResponses: [HomeFeedResponse] = []
    private(set) var homeFeedCallCount = 0

    func homeFeed(channel: HomeChannel, page: Int, pageSize: Int) async throws -> BookPage {
        homeFeedCallCount += 1
        guard !homeFeedResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch homeFeedResponses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func rankList(scene: RankScene, page: Int, pageSize: Int) async throws -> BookPage {
        fatalError("未实现")
    }

    func search(query: String, page: Int, pageSize: Int, channelCode: String?, primaryTag: String?) async throws -> BookPage {
        fatalError("未实现")
    }

    func searchTaxonomy() async throws -> SearchTaxonomy {
        fatalError("未实现")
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
}
