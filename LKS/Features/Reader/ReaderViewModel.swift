import Foundation
import Observation

struct ReaderTarget: Identifiable, Hashable, Sendable {
    let bookID: Int
    let bookTitle: String
    let chapterID: Int?
    let authorName: String
    let coverURL: URL?

    init(
        bookID: Int,
        bookTitle: String,
        chapterID: Int?,
        authorName: String = "",
        coverURL: URL? = nil
    ) {
        self.bookID = bookID
        self.bookTitle = bookTitle
        self.chapterID = chapterID
        self.authorName = authorName
        self.coverURL = coverURL
    }

    var id: String { "\(bookID)-\(chapterID ?? 0)" }
}

struct ReaderRestoreEntry: Equatable, Sendable {
    let chapterID: Int
    let anchorOffset: Int?
    let progressPercent: Double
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
    private let authorName: String
    private let coverURL: URL?
    private let requestedChapterID: Int?
    private(set) var phase: Phase = .idle
    private(set) var detail: ChapterDetail?
    private(set) var document: ChapterDocument?
    private(set) var currentChapterID: Int?
    private(set) var settings = ReaderSettings()
    private(set) var previousChapterID: Int?
    private(set) var nextChapterID: Int?
    private(set) var restoreEntry: ReaderRestoreEntry?
    private(set) var anchorMap: ReadingAnchorMap?
    private(set) var isOfflineContent = false
    private(set) var bookmarks: [Bookmark] = []
    private var pendingRestore: ReadingProgress?
    private var hasLoaded = false
    private var chapterCache: ChapterCache?
    private var bookmarkStore: BookmarkStore?
    private var libraryStore: LibraryStore?
    private var volumeTitles: [Int: String] = [:]
    private var inFlightChapters: [Int: Task<Void, Never>] = [:]

    init(target: ReaderTarget) {
        bookID = target.bookID
        bookTitle = target.bookTitle
        authorName = target.authorName
        coverURL = target.coverURL
        requestedChapterID = target.chapterID
        currentChapterID = target.chapterID
    }

    var chapterTitle: String {
        detail?.title ?? ""
    }

    var currentVolumeID: Int? {
        if let volumeID = document?.volumeID, volumeID > 0 {
            return volumeID
        }
        if phase == .locked, let volumeID = detail?.volumeID, volumeID > 0 {
            return volumeID
        }
        return nil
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

    func prepare(
        api: any APIClient,
        settingsStore: ReaderSettingsStore,
        progressStore: ProgressStore,
        bookmarkStore: BookmarkStore,
        chapterCache: ChapterCache,
        libraryStore: LibraryStore? = nil,
        isLoggedIn: Bool
    ) async {
        configure(bookmarkStore: bookmarkStore, chapterCache: chapterCache)
        self.libraryStore = libraryStore
        await loadBookmarks()
        await loadSettings(store: settingsStore, api: api, isLoggedIn: isLoggedIn)
        guard !hasLoaded else {
            return
        }
        let resume = try? await progressStore.progress(bookID: bookID)
        await load(api: api, resume: resume)
    }

    func configure(bookmarkStore: BookmarkStore?, chapterCache: ChapterCache?) {
        self.bookmarkStore = bookmarkStore
        self.chapterCache = chapterCache
    }

    func loadIfNeeded(api: any APIClient) async {
        guard !hasLoaded else {
            return
        }
        await load(api: api)
    }

    func load(api: any APIClient) async {
        await load(api: api, resume: nil)
    }

    func load(api: any APIClient, resume: ReadingProgress?) async {
        phase = .loading
        pendingRestore = resume
        var chapterID = requestedChapterID
        if chapterID == nil, let resume, resume.chapterID > 0 {
            chapterID = resume.chapterID
        }
        if chapterID == nil {
            do {
                let bootstrap = try await api.readerBootstrap(bookID: bookID)
                chapterID = bootstrap.lastChapterID ?? bootstrap.defaultChapterID
                if resume == nil, let chapterID, let percent = bootstrap.lastProgressPercent {
                    pendingRestore = ReadingProgress(
                        bookID: bookID,
                        chapterID: chapterID,
                        volumeID: 0,
                        coordinateVersion: "legacy-percentage-v1",
                        bodyVersion: 0,
                        textSha256: "",
                        absoluteTextOffset: 0,
                        progressPercent: percent,
                        anchorAvailable: false,
                        updatedAt: .now
                    )
                }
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
            await load(api: api, resume: pendingRestore)
        }
    }

    func loadChapter(
        chapterID: Int,
        api: any APIClient,
        restore: ReaderRestoreEntry? = nil
    ) async {
        phase = .loading
        document = nil
        anchorMap = nil
        restoreEntry = nil
        isOfflineContent = false
        currentChapterID = chapterID

        var cached: CachedChapter?
        if let chapterCache {
            cached = try? await chapterCache.chapter(bookID: bookID, chapterID: chapterID)
        }
        if let cached, !cached.isExpired {
            apply(cached: cached, restore: restore)
            await recordHistory(progressPercent: restoreEntry?.progressPercent ?? 0)
            prefetchNeighbors(api: api)
            return
        }

        do {
            let detail = try await api.chapterDetail(bookID: bookID, chapterID: chapterID)
            self.detail = detail
            previousChapterID = detail.previousChapterID
            nextChapterID = detail.nextChapterID
            guard detail.access.isReadable else {
                hasLoaded = true
                phase = .locked
                return
            }
            let paragraphBookID = detail.bookID != 0 ? detail.bookID : bookID
            let loaded = try await api.chapterParagraphs(bookID: paragraphBookID, chapterID: chapterID)
            document = loaded
            anchorMap = ReadingAnchorMap(document: loaded)
            restoreEntry = restore ?? Self.makeRestoreEntry(document: loaded, progress: pendingRestore)
            hasLoaded = true
            phase = .loaded
            await recordHistory(progressPercent: restoreEntry?.progressPercent ?? 0)
            if let chapterCache {
                try? await chapterCache.store(bookID: bookID, detail: detail, document: loaded)
            }
            prefetchNeighbors(api: api)
        } catch APIError.cancelled {
            return
        } catch {
            if let cached {
                apply(cached: cached, restore: restore)
                await recordHistory(progressPercent: restoreEntry?.progressPercent ?? 0)
                return
            }
            if let apiError = error as? APIError {
                phase = .failed(apiError.userMessage)
            } else {
                phase = .failed("加载失败，请稍后重试")
            }
        }
    }

    private func apply(cached: CachedChapter, restore: ReaderRestoreEntry?) {
        detail = cached.detail
        previousChapterID = cached.detail.previousChapterID
        nextChapterID = cached.detail.nextChapterID
        document = cached.document
        anchorMap = ReadingAnchorMap(document: cached.document)
        restoreEntry = restore ?? Self.makeRestoreEntry(document: cached.document, progress: pendingRestore)
        isOfflineContent = cached.isExpired
        hasLoaded = true
        phase = .loaded
    }

    func goToPrevious(api: any APIClient) async {
        guard let previousChapterID else {
            return
        }
        pendingRestore = nil
        await loadChapter(chapterID: previousChapterID, api: api)
        prefetchNeighbors(api: api)
    }

    func goToNext(api: any APIClient) async {
        guard let nextChapterID else {
            return
        }
        pendingRestore = nil
        await loadChapter(chapterID: nextChapterID, api: api)
        prefetchNeighbors(api: api)
    }

    private func prefetchNeighbors(api: any APIClient) {
        guard let chapterCache else {
            return
        }
        for neighborID in [previousChapterID, nextChapterID].compactMap({ $0 }) {
            guard inFlightChapters[neighborID] == nil else {
                continue
            }
            inFlightChapters[neighborID] = Task { [weak self] in
                guard let self else {
                    return
                }
                defer { self.inFlightChapters.removeValue(forKey: neighborID) }
                if let cached = try? await chapterCache.chapter(bookID: self.bookID, chapterID: neighborID),
                   !cached.isExpired {
                    return
                }
                guard let detail = try? await api.chapterDetail(bookID: self.bookID, chapterID: neighborID),
                      detail.access.isReadable else {
                    return
                }
                let paragraphBookID = detail.bookID != 0 ? detail.bookID : self.bookID
                guard let document = try? await api.chapterParagraphs(
                    bookID: paragraphBookID,
                    chapterID: neighborID
                ) else {
                    return
                }
                try? await chapterCache.store(bookID: self.bookID, detail: detail, document: document)
            }
        }
    }

    func loadSettings(store: ReaderSettingsStore, api: any APIClient, isLoggedIn: Bool) async {
        if let local = try? await store.load() {
            settings = local
        } else {
            settings = ReaderSettings()
        }
        guard isLoggedIn else {
            return
        }
        do {
            if let remote = try await api.readerSettings() {
                let normalized = remote.clamped
                settings = normalized
                try? await store.save(normalized)
            }
        } catch {
            return
        }
    }

    func updateSettings(
        _ newSettings: ReaderSettings,
        store: ReaderSettingsStore,
        api: any APIClient,
        isLoggedIn: Bool
    ) {
        let normalized = newSettings.clamped
        guard normalized != settings else {
            return
        }
        settings = normalized
        Task {
            try? await store.save(normalized)
            guard isLoggedIn else {
                return
            }
            try? await api.saveReaderSettings(normalized)
        }
    }

    func makeProgress(anchorOffset: Int?, progressPercent: Double) -> ReadingProgress? {
        guard let document else {
            return nil
        }
        let fallbackPercent = progressPercent.isFinite
            ? min(max(progressPercent, 0), 100)
            : 0
        if let anchor = document.anchor,
           anchor.coordinateVersion == "reading-text-v1",
           ReadingAnchorMap(document: document) != nil {
            let offset = min(max(anchorOffset ?? 0, 0), anchor.charCount)
            let percent = anchor.charCount > 0
                ? Double(offset) / Double(anchor.charCount) * 100
                : fallbackPercent
            return ReadingProgress(
                bookID: bookID,
                chapterID: document.id,
                volumeID: document.volumeID,
                coordinateVersion: anchor.coordinateVersion,
                bodyVersion: anchor.bodyVersion,
                textSha256: anchor.textSha256,
                absoluteTextOffset: offset,
                progressPercent: percent,
                anchorAvailable: true,
                updatedAt: .now
            )
        }
        return ReadingProgress(
            bookID: bookID,
            chapterID: document.id,
            volumeID: document.volumeID,
            coordinateVersion: "legacy-percentage-v1",
            bodyVersion: document.bodyVersion,
            textSha256: "",
            absoluteTextOffset: 0,
            progressPercent: fallbackPercent,
            anchorAvailable: false,
            updatedAt: .now
        )
    }

    func saveProgress(
        anchorOffset: Int?,
        progressPercent: Double,
        store: ProgressStore,
        api: any APIClient,
        isLoggedIn: Bool
    ) async {
        guard let progress = makeProgress(
            anchorOffset: anchorOffset,
            progressPercent: progressPercent
        ) else {
            return
        }
        await store.scheduleSave(progress) { [api, isLoggedIn] progress in
            guard isLoggedIn else {
                return
            }
            try? await api.saveHistory(progress)
        }
        await recordHistory(progressPercent: progress.progressPercent)
    }

    private func recordHistory(progressPercent: Double) async {
        guard let libraryStore, let document else {
            return
        }
        let clamped = progressPercent.isFinite ? min(max(progressPercent, 0), 100) : 0
        let existing = (try? await libraryStore.history())?.first { $0.bookID == bookID }
        let record = HistoryRecord(
            bookID: bookID,
            title: bookTitle.isEmpty ? (existing?.title ?? "未命名书籍") : bookTitle,
            authorName: authorName.isEmpty ? (existing?.authorName ?? "未知作者") : authorName,
            coverURL: coverURL ?? existing?.coverURL,
            chapterID: document.id,
            chapterTitle: detail?.title ?? document.title,
            lastReadAt: .now,
            progressPercent: clamped / 100
        )
        try? await libraryStore.upsertHistory(record)
    }

    func anchorOffset(forBlockIndex index: Int) -> Int? {
        anchorMap?.block(at: index)?.anchorRange.lowerBound
    }

    func loadBookmarks() async {
        guard let bookmarkStore else {
            return
        }
        bookmarks = (try? await bookmarkStore.bookmarks(bookID: bookID)) ?? []
    }

    func bookmark(in range: Range<Int>) -> Bookmark? {
        guard let currentChapterID else {
            return nil
        }
        return bookmarks.first {
            $0.chapterID == currentChapterID && range.contains($0.absoluteTextOffset)
        }
    }

    func addBookmark(
        anchorOffset: Int,
        progressPercent: Double,
        api: any APIClient
    ) async -> Bool {
        guard let document, let bookmarkStore else {
            return false
        }
        guard !bookmarks.contains(where: {
            $0.chapterID == document.id && $0.absoluteTextOffset == anchorOffset
        }) else {
            return false
        }
        let bookmark = Bookmark(
            id: UUID(),
            bookID: bookID,
            chapterID: document.id,
            chapterTitle: document.title,
            volumeTitle: await volumeTitle(for: document.volumeID, api: api),
            absoluteTextOffset: anchorOffset,
            progressPercent: min(max(progressPercent.isFinite ? progressPercent : 0, 0), 100),
            createdAt: .now
        )
        do {
            try await bookmarkStore.save(bookmark)
            await loadBookmarks()
            return true
        } catch {
            return false
        }
    }

    func deleteBookmark(id: UUID) async {
        guard let bookmarkStore else {
            return
        }
        try? await bookmarkStore.remove(id: id)
        await loadBookmarks()
    }

    private func volumeTitle(for volumeID: Int, api: any APIClient) async -> String {
        guard volumeID != 0 else {
            return ""
        }
        if let title = volumeTitles[volumeID] {
            return title
        }
        guard let page = try? await api.bookVolumes(bookID: bookID, page: 1, pageSize: 100) else {
            return ""
        }
        for volume in page.volumes {
            volumeTitles[volume.id] = volume.title
        }
        return volumeTitles[volumeID] ?? ""
    }

    static func makeRestoreEntry(
        document: ChapterDocument,
        progress: ReadingProgress?
    ) -> ReaderRestoreEntry? {
        guard let progress, progress.chapterID == document.id else {
            return nil
        }
        let percent = progress.progressPercent.isFinite
            ? min(max(progress.progressPercent, 0), 100)
            : 0
        if let anchor = document.anchor,
           anchor.coordinateVersion == "reading-text-v1",
           progress.coordinateVersion == anchor.coordinateVersion,
           progress.anchorAvailable,
           progress.bodyVersion == anchor.bodyVersion,
           progress.textSha256 == anchor.textSha256,
           ReadingAnchorMap(document: document) != nil {
            let offset = min(max(progress.absoluteTextOffset, 0), anchor.charCount)
            return ReaderRestoreEntry(
                chapterID: document.id,
                anchorOffset: offset,
                progressPercent: percent
            )
        }
        return ReaderRestoreEntry(
            chapterID: document.id,
            anchorOffset: nil,
            progressPercent: percent
        )
    }
}
