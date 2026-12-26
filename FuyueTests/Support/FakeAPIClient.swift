import Foundation
@testable import Fuyue

final class FakeAPIClient: APIClient, @unchecked Sendable {
    enum HomeFeedResponse {
        case success(BookPage)
        case failure(any Error)
    }

    enum BookDetailResponse {
        case success(Book)
        case failure(any Error)
    }

    enum BookVolumesResponse {
        case success(VolumePage)
        case failure(any Error)
    }

    enum VolumeChaptersResponse {
        case success(ChapterPage)
        case failure(any Error)
    }

    enum ReaderBootstrapResponse {
        case success(ReaderBootstrap)
        case failure(any Error)
    }

    enum ChapterDetailResponse {
        case success(ChapterDetail)
        case failure(any Error)
    }

    enum ChapterParagraphsResponse {
        case success(ChapterDocument)
        case failure(any Error)
    }

    enum ToggleShelfResponse {
        case success
        case failure(any Error)
    }

    var homeFeedResponses: [HomeFeedResponse] = []
    var bookDetailResponses: [BookDetailResponse] = []
    var bookVolumesResponses: [BookVolumesResponse] = []
    var volumeChaptersResponses: [VolumeChaptersResponse] = []
    var readerBootstrapResponses: [ReaderBootstrapResponse] = []
    var chapterDetailResponses: [ChapterDetailResponse] = []
    var chapterParagraphsResponses: [ChapterParagraphsResponse] = []
    var toggleShelfResponses: [ToggleShelfResponse] = []

    private(set) var homeFeedCallCount = 0
    private(set) var bookDetailCallCount = 0
    private(set) var bookVolumesCallCount = 0
    private(set) var volumeChaptersCallCount = 0
    private(set) var readerBootstrapCallCount = 0
    private(set) var chapterDetailCallCount = 0
    private(set) var chapterParagraphsCallCount = 0
    private(set) var volumeChapterRequests: [(volumeID: Int, page: Int)] = []
    private(set) var toggleShelfCalls: [(bookID: Int, add: Bool)] = []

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
        bookDetailCallCount += 1
        guard !bookDetailResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch bookDetailResponses.removeFirst() {
        case .success(let book):
            return book
        case .failure(let error):
            throw error
        }
    }

    func bookVolumes(bookID: Int, page: Int, pageSize: Int) async throws -> VolumePage {
        bookVolumesCallCount += 1
        guard !bookVolumesResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch bookVolumesResponses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func volumeChapters(volumeID: Int, page: Int, pageSize: Int) async throws -> ChapterPage {
        volumeChaptersCallCount += 1
        volumeChapterRequests.append((volumeID: volumeID, page: page))
        guard !volumeChaptersResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch volumeChaptersResponses.removeFirst() {
        case .success(let page):
            return page
        case .failure(let error):
            throw error
        }
    }

    func chapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetail {
        chapterDetailCallCount += 1
        guard !chapterDetailResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch chapterDetailResponses.removeFirst() {
        case .success(let detail):
            return detail
        case .failure(let error):
            throw error
        }
    }

    func chapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterDocument {
        chapterParagraphsCallCount += 1
        guard !chapterParagraphsResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch chapterParagraphsResponses.removeFirst() {
        case .success(let document):
            return document
        case .failure(let error):
            throw error
        }
    }

    func readerBootstrap(bookID: Int) async throws -> ReaderBootstrap {
        readerBootstrapCallCount += 1
        guard !readerBootstrapResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch readerBootstrapResponses.removeFirst() {
        case .success(let bootstrap):
            return bootstrap
        case .failure(let error):
            throw error
        }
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
        toggleShelfCalls.append((bookID: bookID, add: add))
        guard !toggleShelfResponses.isEmpty else {
            throw APIError.network("没有预设响应")
        }
        switch toggleShelfResponses.removeFirst() {
        case .success:
            return
        case .failure(let error):
            throw error
        }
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
