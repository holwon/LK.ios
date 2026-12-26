import Foundation
@testable import Fuyue

final class FakeAPIClient: APIClient, @unchecked Sendable {
    enum HomeFeedResponse {
        case success(BookPage)
        case failure(any Error)
    }

    struct LoginCall: Equatable {
        let username: String
        let password: String
    }

    struct ShelfCall: Equatable {
        let bookID: Int
        let add: Bool
    }

    var homeFeedResponses: [HomeFeedResponse] = []
    private(set) var homeFeedCallCount = 0

    var loginSession: Session?
    var loginError: (any Error)?
    private(set) var loginCalls: [LoginCall] = []

    var restoreSessionValue: Session?
    var restoreSessionError: (any Error)?
    private(set) var restoreSessionKeys: [String] = []

    var logoutError: (any Error)?
    private(set) var logoutKeys: [String] = []

    var bookshelfPage: BookPage?
    var bookshelfError: (any Error)?
    private(set) var bookshelfCallCount = 0

    var historyPage: BookPage?
    var historyError: (any Error)?
    private(set) var historyCallCount = 0

    var toggleShelfError: (any Error)?
    private(set) var toggleShelfCalls: [ShelfCall] = []

    var deleteHistoryError: (any Error)?
    private(set) var deletedHistoryBookIDs: [Int] = []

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
        loginCalls.append(LoginCall(username: username, password: password))
        if let loginError {
            throw loginError
        }
        guard let loginSession else {
            throw APIError.network("没有预设登录响应")
        }
        return loginSession
    }

    func restoreSession(securityKey: String) async throws -> Session? {
        restoreSessionKeys.append(securityKey)
        if let restoreSessionError {
            throw restoreSessionError
        }
        return restoreSessionValue
    }

    func logout(securityKey: String) async throws {
        logoutKeys.append(securityKey)
        if let logoutError {
            throw logoutError
        }
    }

    func bookshelf(page: Int, pageSize: Int) async throws -> BookPage {
        bookshelfCallCount += 1
        if let bookshelfError {
            throw bookshelfError
        }
        guard let bookshelfPage else {
            throw APIError.network("没有预设书架响应")
        }
        return bookshelfPage
    }

    func history(page: Int, pageSize: Int) async throws -> BookPage {
        historyCallCount += 1
        if let historyError {
            throw historyError
        }
        guard let historyPage else {
            throw APIError.network("没有预设历史响应")
        }
        return historyPage
    }

    func toggleShelf(bookID: Int, add: Bool) async throws {
        toggleShelfCalls.append(ShelfCall(bookID: bookID, add: add))
        if let toggleShelfError {
            throw toggleShelfError
        }
    }

    func saveHistory(_ progress: ReadingProgress) async throws {
        fatalError("未实现")
    }

    func deleteHistory(bookID: Int) async throws {
        deletedHistoryBookIDs.append(bookID)
        if let deleteHistoryError {
            throw deleteHistoryError
        }
    }

    func readerSettings() async throws -> ReaderSettings? {
        fatalError("未实现")
    }

    func saveReaderSettings(_ settings: ReaderSettings) async throws {
        fatalError("未实现")
    }
}
