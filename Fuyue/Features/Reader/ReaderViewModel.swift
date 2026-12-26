import Foundation
import Observation

struct ReaderTarget: Identifiable, Hashable, Sendable {
    let bookID: Int
    let bookTitle: String
    let chapterID: Int?

    var id: String { "\(bookID)-\(chapterID ?? 0)" }
}

@MainActor
@Observable
final class ReaderViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case locked
        case failed(String)
    }

    let bookID: Int
    let bookTitle: String
    private let requestedChapterID: Int?
    private(set) var phase: Phase = .idle
    private(set) var detail: ChapterDetail?
    private(set) var document: ChapterDocument?
    private(set) var currentChapterID: Int?
    private(set) var settings = ReaderSettings()
    private(set) var previousChapterID: Int?
    private(set) var nextChapterID: Int?
    private var hasLoaded = false

    init(target: ReaderTarget) {
        bookID = target.bookID
        bookTitle = target.bookTitle
        requestedChapterID = target.chapterID
        currentChapterID = target.chapterID
    }

    var chapterTitle: String {
        detail?.title ?? ""
    }

    var access: ChapterAccess {
        detail?.access ?? .unknown("")
    }

    var canGoPrevious: Bool {
        previousChapterID != nil
    }

    var canGoNext: Bool {
        nextChapterID != nil
    }

    func loadIfNeeded(api: any APIClient) async {
        guard !hasLoaded else {
            return
        }
        await load(api: api)
    }

    func load(api: any APIClient) async {
        phase = .loading
        var chapterID = requestedChapterID
        if chapterID == nil {
            do {
                let bootstrap = try await api.readerBootstrap(bookID: bookID)
                chapterID = bootstrap.lastChapterID ?? bootstrap.defaultChapterID
            } catch APIError.cancelled {
                return
            } catch {
                chapterID = nil
            }
        }
        guard let chapterID else {
            phase = .failed("暂无可阅读章节")
            return
        }
        await loadChapter(chapterID: chapterID, api: api)
    }

    func retry(api: any APIClient) async {
        if let currentChapterID {
            await loadChapter(chapterID: currentChapterID, api: api)
        } else {
            await load(api: api)
        }
    }

    func loadChapter(chapterID: Int, api: any APIClient) async {
        phase = .loading
        document = nil
        currentChapterID = chapterID
        do {
            let detail = try await api.chapterDetail(bookID: bookID, chapterID: chapterID)
            self.detail = detail
            previousChapterID = detail.previousChapterID
            nextChapterID = detail.nextChapterID
            guard detail.access.isReadable else {
                document = nil
                hasLoaded = true
                phase = .locked
                return
            }
            let paragraphBookID = detail.bookID != 0 ? detail.bookID : bookID
            document = try await api.chapterParagraphs(bookID: paragraphBookID, chapterID: chapterID)
            hasLoaded = true
            phase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            phase = .failed(error.userMessage)
        } catch {
            phase = .failed("加载失败，请稍后重试")
        }
    }

    func goToPrevious(api: any APIClient) async {
        guard let previousChapterID else {
            return
        }
        await loadChapter(chapterID: previousChapterID, api: api)
    }

    func goToNext(api: any APIClient) async {
        guard let nextChapterID else {
            return
        }
        await loadChapter(chapterID: nextChapterID, api: api)
    }
}
