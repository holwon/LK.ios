import Foundation
import Observation

struct ReaderTarget: Identifiable, Hashable, Sendable {
    let bookID: Int
    let bookTitle: String
    let chapterID: Int?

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
    private var pendingRestore: ReadingProgress?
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

    func prepare(
        api: any APIClient,
        settingsStore: ReaderSettingsStore,
        progressStore: ProgressStore,
        isLoggedIn: Bool
    ) async {
        await loadSettings(store: settingsStore, api: api, isLoggedIn: isLoggedIn)
        guard !hasLoaded else {
            return
        }
        let resume = try? await progressStore.progress(bookID: bookID)
        await load(api: api, resume: resume)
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

    func loadChapter(chapterID: Int, api: any APIClient) async {
        phase = .loading
        document = nil
        anchorMap = nil
        restoreEntry = nil
        currentChapterID = chapterID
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
            restoreEntry = Self.makeRestoreEntry(document: loaded, progress: pendingRestore)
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
        pendingRestore = nil
        await loadChapter(chapterID: previousChapterID, api: api)
    }

    func goToNext(api: any APIClient) async {
        guard let nextChapterID else {
            return
        }
        pendingRestore = nil
        await loadChapter(chapterID: nextChapterID, api: api)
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
    }

    func anchorOffset(forBlockIndex index: Int) -> Int? {
        anchorMap?.block(at: index)?.anchorRange.lowerBound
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
