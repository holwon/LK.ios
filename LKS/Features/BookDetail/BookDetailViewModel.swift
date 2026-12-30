import Foundation
import Observation

@MainActor
@Observable
final class BookDetailViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    struct VolumeSection: Identifiable, Hashable {
        let volumeID: Int
        var title: String
        var chapterCount: Int
        var chapters: [ChapterSummary]
        var didLoadChapters: Bool
        var nextChapterPage: Int?
        var isLoadingChapters: Bool
        var errorMessage: String?

        var id: Int { volumeID }
    }

    let bookID: Int
    private(set) var phase: Phase = .idle
    private(set) var book: Book?
    private(set) var sections: [VolumeSection] = []
    private(set) var expandedVolumeIDs: Set<Int> = []
    private(set) var bootstrap: ReaderBootstrap?
    private(set) var inShelf = false
    private(set) var isUpdatingShelf = false
    private(set) var isPreparingReader = false
    private(set) var catalogErrorMessage: String?
    var readerTarget: ReaderTarget?
    var actionErrorMessage: String?

    private let chapterPageSize = 50
    private var hasLoaded = false
    private var localResumeChapterID: Int?
    private var loadGeneration = 0
    private var currentLoadID = 0

    init(bookID: Int) {
        self.bookID = bookID
    }

    var primaryActionTitle: String {
        let resumeID = Self.positiveID(bootstrap?.lastChapterID) ?? Self.positiveID(localResumeChapterID)
        return resumeID == nil ? "开始阅读" : "继续阅读"
    }

    func isExpanded(_ volumeID: Int) -> Bool {
        expandedVolumeIDs.contains(volumeID)
    }

    func loadIfNeeded(
        api: any APIClient,
        libraryStore: LibraryStore,
        progressStore: ProgressStore? = nil,
        isGuest: Bool = false
    ) async {
        guard !hasLoaded else {
            return
        }
        await load(api: api, libraryStore: libraryStore, progressStore: progressStore, isGuest: isGuest)
    }

    func load(
        api: any APIClient,
        libraryStore: LibraryStore,
        progressStore: ProgressStore? = nil,
        isGuest: Bool = false
    ) async {
        loadGeneration += 1
        currentLoadID = loadGeneration
        phase = .loading
        catalogErrorMessage = nil
        do {
            async let volumesTask = Self.fetchAllVolumes(api: api, bookID: bookID)
            async let bootstrapTask = api.readerBootstrap(bookID: bookID)
            let book = try await api.bookDetail(bookID: bookID)

            let localShelf = (try? await libraryStore.shelf()) ?? []
            if let progressStore,
               let progress = try? await progressStore.progress(bookID: bookID),
               progress.chapterID > 0 {
                localResumeChapterID = progress.chapterID
            } else {
                localResumeChapterID = nil
            }

            self.book = book
            sections = Self.makeSections(detailVolumes: book.volumes, fetchedVolumes: [])
            hasLoaded = true
            phase = .loaded

            let fetchedVolumes = try? await volumesTask
            let bootstrap = try? await bootstrapTask
            guard book.id == self.book?.id, currentLoadID == loadGeneration else {
                return
            }
            self.bootstrap = bootstrap
            inShelf = bootstrap?.inShelf == true || localShelf.contains { $0.bookID == book.id }
            sections = Self.makeSections(detailVolumes: book.volumes, fetchedVolumes: fetchedVolumes ?? [])
            if fetchedVolumes == nil && book.volumes.isEmpty {
                catalogErrorMessage = "目录加载失败，请重试"
            }
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            phase = .failed(error.userMessage)
        } catch {
            phase = .failed("加载失败，请稍后重试")
        }
    }

    func retry(
        api: any APIClient,
        libraryStore: LibraryStore,
        progressStore: ProgressStore? = nil,
        isGuest: Bool = false
    ) async {
        await load(api: api, libraryStore: libraryStore, progressStore: progressStore, isGuest: isGuest)
    }

    func retryCatalog(api: any APIClient) async {
        guard let book else {
            return
        }
        catalogErrorMessage = nil
        do {
            let volumes = try await Self.fetchAllVolumes(api: api, bookID: bookID)
            sections = Self.makeSections(detailVolumes: book.volumes, fetchedVolumes: volumes)
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            catalogErrorMessage = error.userMessage
        } catch {
            catalogErrorMessage = "目录加载失败，请重试"
        }
    }

    func toggleVolume(_ volumeID: Int, api: any APIClient) async {
        if expandedVolumeIDs.contains(volumeID) {
            expandedVolumeIDs.remove(volumeID)
            return
        }
        expandedVolumeIDs.insert(volumeID)
        guard let section = sections.first(where: { $0.volumeID == volumeID }),
              !section.didLoadChapters,
              !section.isLoadingChapters
        else {
            return
        }
        await loadChapterPage(volumeID: volumeID, page: 1, api: api)
    }

    func loadMoreChapters(volumeID: Int, api: any APIClient) async {
        guard let section = sections.first(where: { $0.volumeID == volumeID }),
              let page = section.nextChapterPage
        else {
            return
        }
        await loadChapterPage(volumeID: volumeID, page: page, api: api)
    }

    func retryChapters(volumeID: Int, api: any APIClient) async {
        guard let section = sections.first(where: { $0.volumeID == volumeID }) else {
            return
        }
        await loadChapterPage(volumeID: volumeID, page: section.nextChapterPage ?? 1, api: api)
    }

    func startReading(
        api: any APIClient,
        progressStore: ProgressStore? = nil,
        isGuest: Bool = false
    ) async {
        guard !isPreparingReader else {
            return
        }
        isPreparingReader = true
        defer { isPreparingReader = false }

        if bootstrap == nil, let fresh = try? await api.readerBootstrap(bookID: bookID) {
            bootstrap = fresh
            if fresh.inShelf {
                inShelf = true
            }
        }

        var chapterID = Self.positiveID(bootstrap?.lastChapterID)
            ?? Self.positiveID(bootstrap?.defaultChapterID)
            ?? Self.positiveID(book?.defaultChapterID)
        if let progressStore,
           let progress = try? await progressStore.progress(bookID: bookID),
           progress.chapterID > 0 {
            chapterID = progress.chapterID
        }
        if chapterID == nil,
           let firstSection = sections.first,
           !firstSection.didLoadChapters,
           !firstSection.isLoadingChapters {
            await loadChapterPage(volumeID: firstSection.volumeID, page: 1, api: api)
        }
        chapterID = Self.positiveID(chapterID) ?? Self.positiveID(firstReadableChapterID())

        guard let book, let chapterID else {
            actionErrorMessage = "暂无可阅读章节"
            return
        }
        readerTarget = ReaderTarget(
            bookID: book.id,
            bookTitle: book.title,
            chapterID: chapterID,
            authorName: book.authorName,
            coverURL: book.coverURL
        )
    }

    private static func positiveID(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }

    func openChapter(_ chapter: ChapterSummary) {
        guard let book else {
            return
        }
        readerTarget = ReaderTarget(
            bookID: book.id,
            bookTitle: book.title,
            chapterID: chapter.id,
            authorName: book.authorName,
            coverURL: book.coverURL
        )
    }

    func toggleShelf(api: any APIClient, libraryStore: LibraryStore, isGuest: Bool) async {
        guard let book, !isUpdatingShelf else {
            return
        }
        isUpdatingShelf = true
        defer { isUpdatingShelf = false }

        let add = !inShelf
        do {
            if !isGuest {
                try await api.toggleShelf(bookID: book.id, add: add)
            }
            try await updateLocalShelf(book: book, add: add, libraryStore: libraryStore)
            inShelf = add
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            actionErrorMessage = error.userMessage
        } catch {
            actionErrorMessage = "书架操作失败，请稍后重试"
        }
    }

    private func loadChapterPage(volumeID: Int, page: Int, api: any APIClient) async {
        guard let index = sections.firstIndex(where: { $0.volumeID == volumeID }) else {
            return
        }
        sections[index].isLoadingChapters = true
        sections[index].errorMessage = nil
        do {
            let response = try await api.volumeChapters(volumeID: volumeID, page: page, pageSize: chapterPageSize)
            guard let currentIndex = sections.firstIndex(where: { $0.volumeID == volumeID }) else {
                return
            }
            sections[currentIndex].chapters = Self.mergeChapters(
                primary: sections[currentIndex].chapters,
                secondary: response.chapters
            )
            sections[currentIndex].didLoadChapters = true
            sections[currentIndex].nextChapterPage = response.hasNext ? page + 1 : nil
            sections[currentIndex].isLoadingChapters = false
        } catch APIError.cancelled {
            sections[index].isLoadingChapters = false
        } catch let error as APIError {
            sections[index].errorMessage = error.userMessage
            sections[index].isLoadingChapters = false
        } catch {
            sections[index].errorMessage = "章节加载失败，请重试"
            sections[index].isLoadingChapters = false
        }
    }

    private func firstReadableChapterID() -> Int? {
        for section in sections {
            if let chapter = section.chapters.first(where: { $0.access.isReadable }) {
                return chapter.id
            }
        }
        return sections.first?.chapters.first?.id
    }

    private func updateLocalShelf(book: Book, add: Bool, libraryStore: LibraryStore) async throws {
        var records = try await libraryStore.shelf()
        if add {
            if records.contains(where: { $0.bookID == book.id }) {
                if let index = records.firstIndex(where: { $0.bookID == book.id }) {
                    records[index].addedAt = Date()
                }
            } else {
                records.append(
                    ShelfRecord(
                        bookID: book.id,
                        title: book.title,
                        authorName: book.authorName,
                        coverURL: book.coverURL,
                        addedAt: Date(),
                        lastReadAt: nil,
                        progressPercent: 0,
                        isFinished: book.isCompleted ?? false,
                        isCached: false
                    )
                )
            }
        } else {
            records.removeAll { $0.bookID == book.id }
        }
        try await libraryStore.saveShelf(records)
    }

    private static func fetchAllVolumes(api: any APIClient, bookID: Int) async throws -> [Volume] {
        var volumes: [Volume] = []
        var page = 1
        while page <= 20 {
            let response = try await api.bookVolumes(bookID: bookID, page: page, pageSize: 50)
            volumes.append(contentsOf: response.volumes)
            guard response.hasNext else {
                break
            }
            page += 1
        }
        return volumes
    }

    static func makeSections(detailVolumes: [Volume], fetchedVolumes: [Volume]) -> [VolumeSection] {
        mergeVolumes(detail: detailVolumes, fetched: fetchedVolumes).map { volume in
            VolumeSection(
                volumeID: volume.id,
                title: volume.title,
                chapterCount: max(volume.chapterCount, volume.chapters.count),
                chapters: volume.chapters,
                didLoadChapters: false,
                nextChapterPage: nil,
                isLoadingChapters: false,
                errorMessage: nil
            )
        }
    }

    static func mergeVolumes(detail: [Volume], fetched: [Volume]) -> [Volume] {
        guard !fetched.isEmpty else {
            return detail
        }
        guard !detail.isEmpty else {
            return fetched
        }
        var detailByID = Dictionary(detail.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var merged: [Volume] = []
        for volume in fetched {
            guard let detailVolume = detailByID.removeValue(forKey: volume.id) else {
                merged.append(volume)
                continue
            }
            merged.append(
                Volume(
                    id: volume.id,
                    title: volume.title.isEmpty ? detailVolume.title : volume.title,
                    chapterCount: max(volume.chapterCount, detailVolume.chapterCount),
                    chapters: mergeChapters(primary: volume.chapters, secondary: detailVolume.chapters)
                )
            )
        }
        for volume in detail where detailByID[volume.id] != nil {
            merged.append(volume)
        }
        return merged
    }

    static func mergeChapters(primary: [ChapterSummary], secondary: [ChapterSummary]) -> [ChapterSummary] {
        guard !primary.isEmpty else {
            return secondary
        }
        guard !secondary.isEmpty else {
            return primary
        }
        let primaryIDs = Set(primary.map(\.id))
        let secondaryIDs = Set(secondary.map(\.id))
        if secondaryIDs.isSuperset(of: primaryIDs), secondary.count >= primary.count {
            return secondary
        }
        if primaryIDs.isSuperset(of: secondaryIDs), primary.count >= secondary.count {
            return primary
        }
        var merged = primary
        merged.append(contentsOf: secondary.filter { !primaryIDs.contains($0.id) })
        return merged
    }
}
