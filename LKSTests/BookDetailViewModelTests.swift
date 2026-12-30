import XCTest
@testable import LKS

@MainActor
final class BookDetailViewModelTests: XCTestCase {
    func testLoadShowsBookAndMergedCatalog() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        let version = Book(id: 99, title: "旧版", authorName: "作者")
        let detailVolume = Volume(
            id: 1,
            title: "第一卷",
            chapterCount: 2,
            chapters: [chapter(id: 11), chapter(id: 12)]
        )
        api.bookDetailResponses = [.success(book(volumes: [detailVolume], alternateVersions: [version]))]
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 1, title: "第一卷", chapterCount: 3)], hasNext: false))
        ]
        api.readerBootstrapResponses = [
            .success(bootstrap(inShelf: true, defaultChapterID: 11, lastChapterID: nil))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.book?.title, "测试书")
        XCTAssertEqual(viewModel.book?.alternateVersions.map(\.id), [99])
        XCTAssertEqual(viewModel.sections.map(\.volumeID), [1])
        XCTAssertEqual(viewModel.sections.first?.chapters.map(\.id), [11, 12])
        XCTAssertTrue(viewModel.inShelf)
        XCTAssertEqual(viewModel.primaryActionTitle, "开始阅读")
        XCTAssertEqual(api.bookDetailCallCount, 1)
        XCTAssertEqual(api.bookVolumesCallCount, 1)
    }

    func testLoadShowsDetailBeforeSlowVolumesFinish() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(volumes: [Volume(id: 1, title: "第一卷", chapterCount: 2)]))]
        api.bookVolumesDelayNanoseconds = 300_000_000
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 1, title: "第一卷", chapterCount: 5)], hasNext: false))
        ]
        api.readerBootstrapResponses = [
            .success(bootstrap(inShelf: true, defaultChapterID: 11, lastChapterID: nil))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        let task = Task { await viewModel.load(api: api, libraryStore: store) }

        for _ in 0..<40 where viewModel.phase != .loaded {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        XCTAssertEqual(viewModel.phase, .loaded, "书籍信息返回后应立即显示详情，不等目录分页")
        XCTAssertEqual(viewModel.book?.title, "测试书")

        await task.value
        XCTAssertEqual(viewModel.sections.first?.chapterCount, 5)
        XCTAssertTrue(viewModel.inShelf)
    }

    func testLoadFailureShowsReadableMessageAndRetryRecovers() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [
            .failure(APIError.network("断网")),
            .success(book())
        ]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [.failure(APIError.timeout)]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)

        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))

        await viewModel.retry(api: api, libraryStore: store)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.book?.id, 1)
    }

    func testExpandVolumeLoadsAndMergesChaptersWithLockMarkers() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        let detailVolume = Volume(id: 5, title: "第五卷", chapterCount: 1, chapters: [chapter(id: 21, volumeID: 5)])
        api.bookDetailResponses = [.success(book(volumes: [detailVolume]))]
        api.bookVolumesResponses = [
            .success(VolumePage(volumes: [Volume(id: 5, title: "第五卷", chapterCount: 3)], hasNext: false))
        ]
        api.readerBootstrapResponses = [.failure(APIError.timeout)]
        api.volumeChaptersResponses = [
            .success(ChapterPage(
                chapters: [
                    chapter(id: 21, volumeID: 5),
                    chapter(id: 22, volumeID: 5, access: .coin(price: 20, unlocked: false))
                ],
                hasNext: true
            )),
            .success(ChapterPage(
                chapters: [chapter(id: 23, volumeID: 5, access: .braveRequired)],
                hasNext: false
            ))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)
        await viewModel.toggleVolume(5, api: api)

        XCTAssertTrue(viewModel.isExpanded(5))
        XCTAssertEqual(viewModel.sections.first?.chapters.map(\.id), [21, 22])
        XCTAssertEqual(viewModel.sections.first?.nextChapterPage, 2)
        XCTAssertEqual(viewModel.sections.first?.chapters[1].access, .coin(price: 20, unlocked: false))
        XCTAssertEqual(viewModel.sections.first?.chapters[1].access.lockLabel, "20 轻币")
        XCTAssertFalse(viewModel.sections.first?.chapters[1].access.isReadable ?? true)

        await viewModel.loadMoreChapters(volumeID: 5, api: api)

        XCTAssertEqual(viewModel.sections.first?.chapters.map(\.id), [21, 22, 23])
        XCTAssertEqual(viewModel.sections.first?.chapters[2].access, .braveRequired)
        XCTAssertEqual(viewModel.sections.first?.chapters[2].access.lockLabel, "勇者题")
        XCTAssertEqual(api.volumeChapterRequests.map { $0.page }, [1, 2])

        await viewModel.toggleVolume(5, api: api)
        XCTAssertFalse(viewModel.isExpanded(5))
    }

    func testStartReadingUsesBootstrapResumeChapter() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(defaultChapterID: 11))]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 11, lastChapterID: 42)),
            .success(bootstrap(defaultChapterID: 11, lastChapterID: 42))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)

        XCTAssertEqual(viewModel.primaryActionTitle, "继续阅读")

        await viewModel.startReading(api: api)

        XCTAssertEqual(viewModel.readerTarget?.bookID, 1)
        XCTAssertEqual(viewModel.readerTarget?.bookTitle, "测试书")
        XCTAssertEqual(viewModel.readerTarget?.chapterID, 42)
    }

    func testStartReadingFallsBackToDefaultChapter() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(defaultChapterID: 11))]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [
            .failure(APIError.timeout),
            .failure(APIError.timeout)
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)
        await viewModel.startReading(api: api)

        XCTAssertEqual(viewModel.primaryActionTitle, "开始阅读")
        XCTAssertEqual(viewModel.readerTarget?.chapterID, 11)
    }

    func testStartReadingTreatsZeroBootstrapChapterAsMissing() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(defaultChapterID: 11))]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 11, lastChapterID: 0)),
            .success(bootstrap(defaultChapterID: 11, lastChapterID: 0))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)

        XCTAssertEqual(viewModel.primaryActionTitle, "开始阅读")

        await viewModel.startReading(api: api)

        XCTAssertEqual(viewModel.readerTarget?.chapterID, 11)
    }

    func testLoggedInStartReadingPrefersLocalProgressChapter() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let progressStore = ProgressStore(directory: directory.appendingPathComponent("progress", isDirectory: true))
        try await progressStore.save(ReadingProgress(
            bookID: 1,
            chapterID: 77,
            volumeID: 1,
            coordinateVersion: "reading-text-v1",
            bodyVersion: 1,
            textSha256: "",
            absoluteTextOffset: 0,
            progressPercent: 12,
            anchorAvailable: false,
            updatedAt: .now
        ))

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(defaultChapterID: 11))]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 11, lastChapterID: 0)),
            .success(bootstrap(defaultChapterID: 11, lastChapterID: 0))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store, progressStore: progressStore, isGuest: false)

        XCTAssertEqual(viewModel.primaryActionTitle, "继续阅读")

        await viewModel.startReading(api: api, progressStore: progressStore, isGuest: false)

        XCTAssertEqual(viewModel.readerTarget?.chapterID, 77)
    }

    func testGuestStartReadingResumesLocalProgressChapter() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }
        let progressStore = ProgressStore(directory: directory.appendingPathComponent("progress", isDirectory: true))
        try await progressStore.save(ReadingProgress(
            bookID: 1,
            chapterID: 77,
            volumeID: 1,
            coordinateVersion: "reading-text-v1",
            bodyVersion: 1,
            textSha256: "",
            absoluteTextOffset: 0,
            progressPercent: 12,
            anchorAvailable: false,
            updatedAt: .now
        ))

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(defaultChapterID: 11))]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [
            .success(bootstrap(defaultChapterID: 11, lastChapterID: nil)),
            .success(bootstrap(defaultChapterID: 11, lastChapterID: nil))
        ]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store, progressStore: progressStore, isGuest: true)

        XCTAssertEqual(viewModel.primaryActionTitle, "继续阅读")

        await viewModel.startReading(api: api, progressStore: progressStore, isGuest: true)

        XCTAssertEqual(viewModel.readerTarget?.chapterID, 77)
        XCTAssertEqual(viewModel.readerTarget?.authorName, "作者")
        XCTAssertEqual(viewModel.readerTarget?.coverURL, URL(string: "https://example.test/cover.jpg"))
    }

    func testGuestShelfActionWritesLocalStoreWithoutAPICall() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book())]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [.success(bootstrap(inShelf: false))]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)
        await viewModel.toggleShelf(api: api, libraryStore: store, isGuest: true)

        XCTAssertTrue(viewModel.inShelf)
        XCTAssertTrue(api.toggleShelfCalls.isEmpty)
        var records = try await store.shelf()
        XCTAssertEqual(records.map(\.bookID), [1])
        XCTAssertEqual(records.first?.title, "测试书")

        await viewModel.toggleShelf(api: api, libraryStore: store, isGuest: true)

        XCTAssertFalse(viewModel.inShelf)
        records = try await store.shelf()
        XCTAssertTrue(records.isEmpty)
    }

    func testLoggedInShelfActionCallsAPIAndWritesLocalStore() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book())]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [.success(bootstrap(inShelf: false))]
        api.toggleShelfResponses = [.success, .success]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)
        await viewModel.toggleShelf(api: api, libraryStore: store, isGuest: false)

        XCTAssertEqual(api.toggleShelfCalls.map { $0.add }, [true])
        XCTAssertTrue(viewModel.inShelf)
        let addedRecords = try await store.shelf()
        XCTAssertEqual(addedRecords.map(\.bookID), [1])

        await viewModel.toggleShelf(api: api, libraryStore: store, isGuest: false)

        XCTAssertEqual(api.toggleShelfCalls.map { $0.add }, [true, false])
        XCTAssertFalse(viewModel.inShelf)
        let removedRecords = try await store.shelf()
        XCTAssertTrue(removedRecords.isEmpty)
    }

    func testCancelledShelfActionKeepsStateWithoutError() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book())]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [.success(bootstrap(inShelf: false))]
        api.toggleShelfError = APIError.cancelled

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)
        await viewModel.toggleShelf(api: api, libraryStore: store, isGuest: false)

        XCTAssertFalse(viewModel.inShelf)
        XCTAssertNil(viewModel.actionErrorMessage)
        let records = try await store.shelf()
        XCTAssertTrue(records.isEmpty)
    }

    func testCancelledCatalogRetryShowsNoError() async throws {
        let (store, directory) = try makeLibraryStore()
        defer { try? FileManager.default.removeItem(at: directory) }

        let api = FakeAPIClient()
        api.bookDetailResponses = [.success(book(volumes: [Volume(id: 1, title: "第一卷", chapterCount: 2)]))]
        api.bookVolumesResponses = [.success(VolumePage(volumes: [], hasNext: false))]
        api.readerBootstrapResponses = [.success(bootstrap(inShelf: false))]

        let viewModel = BookDetailViewModel(bookID: 1)
        await viewModel.load(api: api, libraryStore: store)

        api.bookVolumesError = APIError.cancelled
        await viewModel.retryCatalog(api: api)

        XCTAssertNil(viewModel.catalogErrorMessage)
    }

    private func makeLibraryStore() throws -> (LibraryStore, URL) {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("LKSTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        return (LibraryStore(directory: directory), directory)
    }

    private func book(
        defaultChapterID: Int = 11,
        volumes: [Volume] = [],
        alternateVersions: [Book] = []
    ) -> Book {
        Book(
            id: 1,
            title: "测试书",
            authorName: "作者",
            illustratorName: "插画师",
            coverURL: URL(string: "https://example.test/cover.jpg"),
            summary: "简介",
            wordCount: 123456,
            volumeCount: 2,
            chapterCount: 10,
            defaultVolumeID: 1,
            defaultChapterID: defaultChapterID,
            workType: .lightnovel,
            ratingScore: 8.6,
            tags: ["奇幻"],
            alternateVersions: alternateVersions,
            volumes: volumes,
            isCompleted: false
        )
    }

    private func chapter(
        id: Int,
        volumeID: Int = 1,
        title: String = "",
        wordCount: Int = 1000,
        access: ChapterAccess = .publicAccess
    ) -> ChapterSummary {
        ChapterSummary(
            id: id,
            bookID: 1,
            volumeID: volumeID,
            title: title.isEmpty ? "第 \(id) 章" : title,
            chapterNo: id,
            wordCount: wordCount,
            access: access
        )
    }

    private func bootstrap(
        inShelf: Bool = false,
        defaultChapterID: Int? = nil,
        lastChapterID: Int? = nil
    ) -> ReaderBootstrap {
        ReaderBootstrap(
            bookID: 1,
            defaultChapterID: defaultChapterID,
            defaultVolumeID: 1,
            inShelf: inShelf,
            lastChapterID: lastChapterID,
            lastProgressPercent: nil
        )
    }
}
