import Foundation

struct BookListState: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    private(set) var books: [Book] = []
    private(set) var nextPage = 1
    private(set) var hasNext = true
    private(set) var phase: Phase = .idle

    var isLoading: Bool {
        phase == .loading
    }

    var errorMessage: String? {
        if case .failed(let message) = phase {
            return message
        }
        return nil
    }

    mutating func startLoading() {
        phase = .loading
    }

    mutating func replace(with page: BookPage, requestedPage: Int) {
        var seen = Set<Int>()
        books = page.books.filter { seen.insert($0.id).inserted }
        nextPage = requestedPage + 1
        hasNext = page.hasNext
        phase = .loaded
    }

    mutating func apply(_ page: BookPage, requestedPage: Int) {
        books = Self.unique(page.books, excluding: books)
        nextPage = requestedPage + 1
        hasNext = page.hasNext
        phase = .loaded
    }

    private static func unique(_ incoming: [Book], excluding existing: [Book]) -> [Book] {
        var seen = Set(existing.map(\.id))
        let fresh = incoming.filter { seen.insert($0.id).inserted }
        return existing + fresh
    }

    mutating func fail(_ message: String) {
        phase = .failed(message)
    }

    mutating func cancelLoading() {
        phase = books.isEmpty ? .idle : .loaded
    }
}

func userMessage(for error: Error) -> String {
    if let error = error as? APIError {
        return error.userMessage
    }
    return "加载失败，请稍后重试"
}
