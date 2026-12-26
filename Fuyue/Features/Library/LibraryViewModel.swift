import Foundation
import Observation

@MainActor
@Observable
final class LibraryViewModel {
    enum Segment: String, CaseIterable, Identifiable {
        case shelf = "书架"
        case history = "历史"

        var id: String { rawValue }
    }

    enum ShelfFilter: String, CaseIterable, Identifiable {
        case all = "全部"
        case reading = "在读"
        case finished = "已读"
        case cached = "已缓存"

        var id: String { rawValue }

        func matches(_ record: ShelfRecord) -> Bool {
            switch self {
            case .all:
                true
            case .reading:
                !record.isFinished
            case .finished:
                record.isFinished
            case .cached:
                record.isCached
            }
        }
    }

    enum Layout {
        case grid
        case list

        var toggled: Layout {
            self == .grid ? .list : .grid
        }

        var systemImage: String {
            self == .grid ? "list.bullet" : "rectangle.grid.2x2"
        }

        var accessibilityLabel: String {
            self == .grid ? "切换为列表" : "切换为网格"
        }
    }

    var segment: Segment = .shelf
    var shelfFilter: ShelfFilter = .all
    var layout: Layout = .grid

    private(set) var shelf: [ShelfRecord] = []
    private(set) var history: [HistoryRecord] = []
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var feedback: String?

    var filteredShelf: [ShelfRecord] {
        shelf
            .filter { shelfFilter.matches($0) }
            .sorted { lhs, rhs in
                if lhs.lastReadAt != rhs.lastReadAt {
                    return (lhs.lastReadAt ?? .distantPast) > (rhs.lastReadAt ?? .distantPast)
                }
                return lhs.addedAt > rhs.addedAt
            }
    }

    var sortedHistory: [HistoryRecord] {
        history.sorted { $0.lastReadAt > $1.lastReadAt }
    }

    func load(
        store: LibraryStore,
        api: any APIClient,
        isLoggedIn: Bool,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        isLoading = true
        errorMessage = nil
        do {
            shelf = try await store.shelf()
            history = try await store.history()
        } catch {
            errorMessage = "读取本地书架失败"
        }
        if isLoggedIn {
            await sync(store: store, api: api, onUnauthorized: onUnauthorized)
        }
        isLoading = false
    }

    func removeFromShelf(
        bookID: Int,
        store: LibraryStore,
        api: any APIClient,
        isLoggedIn: Bool,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        if isLoggedIn {
            do {
                try await api.toggleShelf(bookID: bookID, add: false)
            } catch APIError.unauthorized {
                await onUnauthorized()
                return
            } catch let error as APIError {
                errorMessage = error.userMessage
                return
            } catch {
                errorMessage = "移出书架失败，请稍后重试"
                return
            }
        }
        do {
            try await store.removeShelf(bookID: bookID)
            shelf = try await store.shelf()
            presentFeedback("已移出书架")
        } catch {
            errorMessage = "移出书架失败，请稍后重试"
        }
    }

    func deleteHistory(
        bookID: Int,
        store: LibraryStore,
        api: any APIClient,
        isLoggedIn: Bool,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        if isLoggedIn {
            do {
                try await api.deleteHistory(bookID: bookID)
            } catch APIError.unauthorized {
                await onUnauthorized()
                return
            } catch let error as APIError {
                errorMessage = error.userMessage
                return
            } catch {
                errorMessage = "删除历史失败，请稍后重试"
                return
            }
        }
        do {
            try await store.removeHistory(bookID: bookID)
            history = try await store.history()
            presentFeedback("已删除阅读记录")
        } catch {
            errorMessage = "删除历史失败，请稍后重试"
        }
    }

    func dismissError() {
        errorMessage = nil
    }

    static func mergeShelf(local: [ShelfRecord], remote: [Book], now: Date = .now) -> [ShelfRecord] {
        var records = Dictionary(local.map { ($0.bookID, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, book) in remote.enumerated() {
            let existing = records[book.id]
            records[book.id] = ShelfRecord(
                bookID: book.id,
                title: book.title.isEmpty ? (existing?.title ?? "未命名书籍") : book.title,
                authorName: book.authorName.isEmpty ? (existing?.authorName ?? "未知作者") : book.authorName,
                coverURL: book.coverURL ?? existing?.coverURL,
                addedAt: existing?.addedAt ?? now.addingTimeInterval(-Double(index)),
                lastReadAt: existing?.lastReadAt,
                progressPercent: existing?.progressPercent ?? 0,
                isFinished: existing?.isFinished ?? false,
                isCached: existing?.isCached ?? false
            )
        }
        return records.values.sorted { $0.addedAt > $1.addedAt }
    }

    static func mergeHistory(local: [HistoryRecord], remote: [Book], now: Date = .now) -> [HistoryRecord] {
        var records = Dictionary(local.map { ($0.bookID, $0) }, uniquingKeysWith: { first, _ in first })
        for (index, book) in remote.enumerated() {
            let existing = records[book.id]
            records[book.id] = HistoryRecord(
                bookID: book.id,
                title: book.title.isEmpty ? (existing?.title ?? "未命名书籍") : book.title,
                authorName: book.authorName.isEmpty ? (existing?.authorName ?? "未知作者") : book.authorName,
                coverURL: book.coverURL ?? existing?.coverURL,
                chapterID: existing?.chapterID ?? book.defaultChapterID ?? 0,
                chapterTitle: existing?.chapterTitle ?? "",
                lastReadAt: existing?.lastReadAt ?? now.addingTimeInterval(-Double(index)),
                progressPercent: existing?.progressPercent ?? 0
            )
        }
        return records.values.sorted { $0.lastReadAt > $1.lastReadAt }
    }

    private func sync(
        store: LibraryStore,
        api: any APIClient,
        onUnauthorized: @MainActor () async -> Void
    ) async {
        do {
            async let remoteShelf = api.bookshelf(page: 1, pageSize: 50)
            async let remoteHistory = api.history(page: 1, pageSize: 50)
            let shelfPage = try await remoteShelf
            let historyPage = try await remoteHistory
            shelf = Self.mergeShelf(local: shelf, remote: shelfPage.books)
            history = Self.mergeHistory(local: history, remote: historyPage.books)
            try await store.saveShelf(shelf)
            try await store.saveHistory(history)
        } catch APIError.unauthorized {
            await onUnauthorized()
        } catch let error as APIError {
            errorMessage = error.userMessage
        } catch {
            errorMessage = "同步书架失败，请稍后重试"
        }
    }

    private func presentFeedback(_ message: String) {
        feedback = message
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(2))
            guard let self, self.feedback == message else {
                return
            }
            self.feedback = nil
        }
    }
}
