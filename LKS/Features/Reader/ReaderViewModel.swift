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

struct ReaderDeepLinkState: Equatable, Sendable {
    let volumeCommentsVolumeID: Int?
    let paragraphNo: Int?
    private(set) var openedVolumeComments = false
    private(set) var openedParagraphComment = false

    init(volumeCommentsVolumeID: Int? = nil, paragraphNo: Int? = nil) {
        self.volumeCommentsVolumeID = volumeCommentsVolumeID.flatMap { $0 > 0 ? $0 : nil }
        self.paragraphNo = paragraphNo.flatMap { $0 > 0 ? $0 : nil }
    }

    var hasPendingVolumeComments: Bool {
        volumeCommentsVolumeID != nil && !openedVolumeComments
    }

    var hasPendingParagraphComment: Bool {
        paragraphNo != nil && !openedParagraphComment
    }

    mutating func consumeVolumeComments() -> Int? {
        guard !openedVolumeComments, let volumeCommentsVolumeID else {
            return nil
        }
        openedVolumeComments = true
        return volumeCommentsVolumeID
    }

    mutating func consumeParagraphNo() -> Int? {
        guard !openedParagraphComment, let paragraphNo else {
            return nil
        }
        openedParagraphComment = true
        return paragraphNo
    }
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

    enum CatalogState: Equatable {
        case idle
        case loading
        case loaded([Volume])
        case failed
    }

    let bookID: Int
    let bookTitle: String
    private(set) var authorName: String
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
    private(set) var paragraphComments = ParagraphCommentState()
    private(set) var bookmarkSyncError: String?
    private var pendingRestore: ReadingProgress?
    private var hasLoaded = false
    private var isLoggedIn = false
    private var chapterCache: ChapterCache?
    private var bookmarkStore: BookmarkStore?
    private var libraryStore: LibraryStore?
    private var volumeTitles: [Int: String] = [:]
    private var chapterTitles: [Int: String] = [:]
    private(set) var catalogState: CatalogState = .idle
    private var inFlightChapters: [Int: Task<Void, Never>] = [:]

    init(target: ReaderTarget) {
        bookID = target.bookID
        bookTitle = target.bookTitle
        authorName = target.authorName
        coverURL = target.coverURL
        requestedChapterID = (target.chapterID ?? 0) > 0 ? target.chapterID : nil
        currentChapterID = (target.chapterID ?? 0) > 0 ? target.chapterID : nil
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
        self.isLoggedIn = isLoggedIn
        bookmarkSyncError = nil
        await loadBookmarks(api: api, isLoggedIn: isLoggedIn)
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
        var chapterID = requestedChapterID.flatMap { $0 > 0 ? $0 : nil }
        if chapterID == nil, let resume, resume.chapterID > 0 {
            chapterID = resume.chapterID
        }
        if chapterID == nil {
            do {
                let bootstrap = try await api.readerBootstrap(bookID: bookID)
                chapterID = bootstrap.lastChapterID.flatMap { $0 > 0 ? $0 : nil }
                    ?? bootstrap.defaultChapterID.flatMap { $0 > 0 ? $0 : nil }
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
        paragraphComments = ParagraphCommentState()
        currentChapterID = chapterID

        var cached: CachedChapter?
        if let chapterCache {
            cached = try? await chapterCache.chapter(bookID: bookID, chapterID: chapterID)
        }
        if let cached, !cached.isExpired {
            apply(cached: cached, restore: restore)
            await recordHistory(progressPercent: restoreEntry?.progressPercent ?? 0)
            await resolveNavigationFromCatalogIfNeeded(chapterID: chapterID, api: api)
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
                await resolveNavigationFromCatalogIfNeeded(chapterID: chapterID, api: api)
                return
            }
            let paragraphBookID = detail.bookID != 0 ? detail.bookID : bookID
            let loaded = try await api.chapterParagraphs(bookID: paragraphBookID, chapterID: chapterID)
            document = loaded
            anchorMap = ReadingAnchorMap(document: loaded)
            syncParagraphComments()
            restoreEntry = restore ?? Self.makeRestoreEntry(document: loaded, progress: pendingRestore)
            hasLoaded = true
            phase = .loaded
            await recordHistory(progressPercent: restoreEntry?.progressPercent ?? 0)
            if let chapterCache {
                try? await chapterCache.store(bookID: bookID, detail: detail, document: loaded)
            }
            await resolveNavigationFromCatalogIfNeeded(chapterID: chapterID, api: api)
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
        syncParagraphComments()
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

    func loadCatalog(api: any APIClient) async {
        switch catalogState {
        case .loading, .loaded:
            return
        case .idle, .failed:
            break
        }
        catalogState = .loading
        if let volumes = await fetchCatalog(api: api) {
            catalogState = .loaded(volumes)
        } else {
            catalogState = Task.isCancelled ? .idle : .failed
        }
    }

    func retryCatalog(api: any APIClient) async {
        catalogState = .idle
        await loadCatalog(api: api)
    }

    func catalogChapterIDs(api: any APIClient) async -> [Int] {
        if case .loaded(let volumes) = catalogState {
            return Self.chapterIDs(in: volumes)
        }
        guard let volumes = await fetchCatalog(api: api) else {
            return []
        }
        catalogState = .loaded(volumes)
        return Self.chapterIDs(in: volumes)
    }

    func chapterTitlesByID(api: any APIClient) async -> [Int: String] {
        if case .loaded = catalogState {
            return chapterTitles
        }
        if let volumes = await fetchCatalog(api: api) {
            catalogState = .loaded(volumes)
        }
        return chapterTitles
    }

    private func resolveNavigationFromCatalogIfNeeded(chapterID: Int, api: any APIClient) async {
        guard previousChapterID == nil, nextChapterID == nil else {
            return
        }
        let catalog: [Int]
        if case .loaded(let volumes) = catalogState {
            catalog = Self.chapterIDs(in: volumes)
        } else if let volumes = await fetchCatalog(api: api) {
            catalogState = .loaded(volumes)
            catalog = Self.chapterIDs(in: volumes)
        } else {
            return
        }
        guard currentChapterID == chapterID,
              previousChapterID == nil,
              nextChapterID == nil,
              let index = catalog.firstIndex(of: chapterID)
        else {
            return
        }
        previousChapterID = index > 0 ? catalog[index - 1] : nil
        nextChapterID = index + 1 < catalog.count ? catalog[index + 1] : nil
    }

    private static func chapterIDs(in volumes: [Volume]) -> [Int] {
        volumes.flatMap { $0.chapters.map(\.id) }
    }

    private func fetchCatalog(api: any APIClient) async -> [Volume]? {
        var volumes: [Volume] = []
        var volumePageNumber = 1
        while volumePageNumber <= 20 {
            guard let page = try? await api.bookVolumes(
                bookID: bookID,
                page: volumePageNumber,
                pageSize: 50
            ) else {
                return nil
            }
            for volume in page.volumes {
                volumeTitles[volume.id] = volume.title
                volumes.append(volume)
            }
            guard page.hasNext else {
                break
            }
            volumePageNumber += 1
        }
        guard !volumes.isEmpty else {
            return nil
        }
        let fetchedChapters = await Self.fetchChaptersConcurrently(
            volumeIDs: volumes.map(\.id),
            api: api
        )
        guard fetchedChapters.count == volumes.count else {
            return nil
        }
        var result: [Volume] = []
        for volume in volumes {
            guard let chapters = fetchedChapters[volume.id] else {
                return nil
            }
            for chapter in chapters {
                chapterTitles[chapter.id] = chapter.title
            }
            result.append(
                Volume(
                    id: volume.id,
                    title: volume.title,
                    chapterCount: max(volume.chapterCount, chapters.count),
                    chapters: chapters
                )
            )
        }
        return result
    }

    private static func fetchChaptersConcurrently(
        volumeIDs: [Int],
        api: any APIClient
    ) async -> [Int: [ChapterSummary]] {
        await withTaskGroup(of: (Int, [ChapterSummary]?).self) { group in
            var results: [Int: [ChapterSummary]] = [:]
            var iterator = volumeIDs.makeIterator()
            let maxConcurrent = 6
            func addNext() {
                guard let volumeID = iterator.next() else {
                    return
                }
                group.addTask {
                    let chapters = await Self.fetchAllChapters(volumeID: volumeID, api: api)
                    return (volumeID, chapters)
                }
            }
            for _ in 0..<min(maxConcurrent, volumeIDs.count) {
                addNext()
            }
            while let (volumeID, chapters) = await group.next() {
                if let chapters {
                    results[volumeID] = chapters
                }
                addNext()
            }
            return results
        }
    }

    private static func fetchAllChapters(
        volumeID: Int,
        api: any APIClient
    ) async -> [ChapterSummary]? {
        var chapters: [ChapterSummary] = []
        var pageNumber = 1
        while pageNumber <= 20 {
            guard let page = try? await api.volumeChapters(
                volumeID: volumeID,
                page: pageNumber,
                pageSize: 50
            ) else {
                return nil
            }
            chapters.append(contentsOf: page.chapters)
            guard page.hasNext else {
                break
            }
            pageNumber += 1
        }
        return chapters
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

    var paragraphDescriptors: [ReaderParagraphDescriptor] {
        guard let document else {
            return []
        }
        return Self.makeParagraphDescriptors(
            document: document,
            state: paragraphComments,
            anchorMap: anchorMap
        )
    }

    func paragraphCommentCount(for paragraphNo: Int) -> Int {
        max(0, paragraphComments.counts[paragraphNo] ?? 0)
    }

    func setParagraphCommentCount(_ count: Int, for paragraphNo: Int) {
        paragraphComments.counts[paragraphNo] = max(0, count)
    }

    func updateParagraphCommentLocator(_ locator: ParagraphCommentLocator) {
        guard locator.chapterID == document?.id else {
            return
        }
        paragraphComments.bodyVersion = locator.bodyVersion
        if !locator.paragraphHash.isEmpty {
            paragraphComments.hashes[locator.paragraphNo] = locator.paragraphHash
        }
    }

    func paragraphCommentTarget(for paragraphNo: Int) -> ParagraphCommentTarget? {
        guard let document,
              let block = Self.paragraphBlock(number: paragraphNo, in: document),
              let hash = paragraphComments.hashes[paragraphNo] ?? block.paragraphHash,
              !hash.isEmpty
        else {
            return nil
        }
        let resolvedBookID = document.bookID != 0 ? document.bookID : bookID
        return ParagraphCommentTarget(
            locator: ParagraphCommentLocator(
                bookID: resolvedBookID,
                chapterID: document.id,
                bodyVersion: paragraphComments.bodyVersion,
                paragraphNo: paragraphNo,
                paragraphHash: hash
            ),
            volumeID: document.volumeID,
            excerpt: block.text,
            initialCount: paragraphCommentCount(for: paragraphNo)
        )
    }

    static func paragraphBlock(number: Int, in document: ChapterDocument) -> ParagraphBlock? {
        for block in document.blocks {
            if case .paragraph(let paragraph) = block, paragraph.number == number {
                return paragraph
            }
        }
        return nil
    }

    static func makeParagraphDescriptors(
        document: ChapterDocument,
        state: ParagraphCommentState,
        anchorMap: ReadingAnchorMap?
    ) -> [ReaderParagraphDescriptor] {
        var result: [ReaderParagraphDescriptor] = []
        var cursor = 0
        for (index, block) in document.blocks.enumerated() {
            switch block {
            case .paragraph(let paragraph):
                guard !paragraph.text.isEmpty else {
                    continue
                }
                let mapped = anchorMap?.block(at: index)?.anchorRange ?? paragraph.anchorRange
                let range: Range<Int>
                if let mapped {
                    range = mapped
                    cursor = max(cursor, mapped.upperBound + 1)
                } else {
                    let start = cursor
                    let end = start + paragraph.text.unicodeScalars.count
                    range = start..<end
                    cursor = end + 1
                }
                let hash = state.hashes[paragraph.number] ?? paragraph.paragraphHash
                let count = state.counts[paragraph.number] ?? paragraph.commentCount
                result.append(
                    ReaderParagraphDescriptor(
                        number: paragraph.number,
                        anchorRange: range,
                        commentCount: max(0, count),
                        hasHash: hash?.isEmpty == false
                    )
                )
            case .image(let image):
                if let mapped = anchorMap?.block(at: index)?.anchorRange {
                    cursor = max(cursor, mapped.upperBound + 1)
                } else if let offset = image.anchorOffset {
                    cursor = max(cursor, offset + 1)
                } else {
                    cursor += 1
                }
            }
        }
        return result
    }

    private func syncParagraphComments() {
        guard let document else {
            paragraphComments = ParagraphCommentState()
            return
        }
        var hashes: [Int: String] = [:]
        var counts: [Int: Int] = [:]
        for block in document.blocks {
            guard case .paragraph(let paragraph) = block else {
                continue
            }
            if let hash = paragraph.paragraphHash, !hash.isEmpty {
                hashes[paragraph.number] = hash
            }
            counts[paragraph.number] = max(0, paragraph.commentCount)
        }
        paragraphComments = ParagraphCommentState(
            bodyVersion: document.selectionBodyVersion,
            hashes: hashes,
            counts: counts
        )
    }

    func loadBookmarks(api: (any APIClient)? = nil, isLoggedIn: Bool = false) async {
        guard let bookmarkStore else {
            return
        }
        if isLoggedIn, let api {
            await syncBookmarks(api: api)
            return
        }
        bookmarks = (try? await bookmarkStore.bookmarks(bookID: bookID)) ?? []
    }

    private func syncBookmarks(api: any APIClient) async {
        guard let bookmarkStore else {
            return
        }
        let local = (try? await bookmarkStore.bookmarks(bookID: bookID)) ?? []
        let remote: [Bookmark]
        do {
            remote = try await api.bookmarks(bookID: bookID)
        } catch {
            bookmarks = local
            bookmarkSyncError = "书签同步失败，已显示本机记录"
            return
        }
        do {
            if remote.isEmpty && !local.isEmpty {
                var uploaded: [Bookmark] = []
                for item in local {
                    let serverID = try await api.addBookmark(
                        bookID: bookID,
                        chapterID: item.chapterID,
                        position: item.absoluteTextOffset,
                        label: item.label ?? item.chapterTitle
                    )
                    var copy = item
                    copy.serverID = serverID
                    uploaded.append(copy)
                }
                try await bookmarkStore.replaceBookRecords(uploaded, bookID: bookID)
            } else if !remote.isEmpty {
                let merged = Self.reconcile(server: remote, local: local)
                try await bookmarkStore.replaceBookRecords(merged, bookID: bookID)
            }
            bookmarks = (try? await bookmarkStore.bookmarks(bookID: bookID)) ?? []
            bookmarkSyncError = nil
        } catch {
            bookmarks = local
            bookmarkSyncError = "书签同步失败，已显示本机记录"
        }
    }

    private static func reconcile(server: [Bookmark], local: [Bookmark]) -> [Bookmark] {
        var usedLocalIDs = Set<UUID>()
        return server.map { remote in
            guard let serverID = remote.serverID,
                  let match = local.first(where: {
                      $0.serverID == serverID && !usedLocalIDs.contains($0.id)
                  })
            else {
                return remote
            }
            usedLocalIDs.insert(match.id)
            return Bookmark(
                id: match.id,
                bookID: remote.bookID,
                chapterID: remote.chapterID,
                chapterTitle: remote.chapterTitle,
                volumeTitle: remote.volumeTitle,
                absoluteTextOffset: remote.absoluteTextOffset,
                progressPercent: remote.progressPercent,
                createdAt: match.createdAt,
                serverID: remote.serverID,
                label: remote.label
            )
        }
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
        api: any APIClient,
        isLoggedIn: Bool = false
    ) async -> Bool {
        guard let document, let bookmarkStore else {
            return false
        }
        guard !bookmarks.contains(where: {
            $0.chapterID == document.id && $0.absoluteTextOffset == anchorOffset
        }) else {
            return false
        }
        var bookmark = Bookmark(
            id: UUID(),
            bookID: bookID,
            chapterID: document.id,
            chapterTitle: document.title,
            volumeTitle: await volumeTitle(for: document.volumeID, api: api),
            absoluteTextOffset: anchorOffset,
            progressPercent: min(max(progressPercent.isFinite ? progressPercent : 0, 0), 100),
            createdAt: .now
        )
        if isLoggedIn {
            do {
                let serverID = try await api.addBookmark(
                    bookID: bookID,
                    chapterID: document.id,
                    position: anchorOffset,
                    label: document.title
                )
                bookmark.serverID = serverID
                bookmark.label = document.title
            } catch {
                bookmarkSyncError = "书签保存到站点失败，未添加"
                return false
            }
        }
        do {
            try await bookmarkStore.save(bookmark)
            await loadBookmarks()
            bookmarkSyncError = nil
            return true
        } catch {
            return false
        }
    }

    @discardableResult
    func deleteBookmark(id: UUID, api: (any APIClient)? = nil) async -> Bool {
        guard let bookmarkStore else {
            return false
        }
        let target = bookmarks.first { $0.id == id }
        if let serverID = target?.serverID, let api {
            do {
                try await api.deleteBookmark(bookmarkID: serverID)
            } catch {
                bookmarkSyncError = "书签删除失败，已保留本机记录"
                return false
            }
        }
        try? await bookmarkStore.remove(id: id)
        await loadBookmarks()
        return true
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
