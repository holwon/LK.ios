import Foundation
import Testing
@testable import LKS

@MainActor
struct BookSearchViewModelTests {
    private func makeDetail(id: Int, access: ChapterAccess = .publicAccess, title: String? = nil) -> ChapterDetail {
        ChapterDetail(
            id: id,
            bookID: 1,
            volumeID: 1,
            title: title ?? "第\(id)章",
            chapterNo: id,
            access: access,
            wordCount: 100,
            body: ChapterBody(
                bodyVersion: 1,
                charCount: 0,
                bodyText: "",
                bodyHTML: "",
                readingAnchor: nil,
                paragraphs: []
            ),
            previousChapterID: nil,
            nextChapterID: nil
        )
    }

    private func makeDocument(id: Int, text: String) -> ChapterDocument {
        ChapterDocument(
            id: id,
            bookID: 1,
            volumeID: 1,
            title: "第\(id)章",
            chapterNo: id,
            bodyVersion: 1,
            blocks: [
                .paragraph(
                    ParagraphBlock(
                        number: 1,
                        text: text,
                        indentEm: 0,
                        spacingBefore: 0,
                        spacingAfter: 0,
                        anchorRange: 0..<text.unicodeScalars.count
                    )
                )
            ],
            anchor: nil,
            anchorQuality: .none
        )
    }

    private func makeCache() async -> ChapterCache {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("book-search-\(UUID().uuidString)", isDirectory: true)
        return ChapterCache(directory: directory)
    }

    @Test func prefersCachedChaptersAndLimitsConcurrency() async {
        let api = FakeAPIClient()
        let cache = await makeCache()
        let catalog = [1, 2, 3, 4, 5]
        for id in [1, 2] {
            try? await cache.store(bookID: 1, detail: makeDetail(id: id), document: makeDocument(id: id, text: " cached 命中 "))
        }
        for id in catalog {
            api.chapterDetailByID[id] = makeDetail(id: id)
            api.chapterParagraphsByID[id] = makeDocument(id: id, text: " remote 命中 ")
        }
        api.chapterDetailDelayNanoseconds = 20_000_000

        let model = BookSearchViewModel(bookID: 1, chapterCache: cache)
        model.attach(api: api, catalog: catalog, titles: [:])
        model.updateKeyword("命中")
        try? await Task.sleep(for: .milliseconds(450))
        let peakLoads = await api.peakConcurrentChapterLoads
        await MainActor.run {
            #expect(model.phase == .done)
            #expect(model.result.hitsByChapter.count == 5)
            #expect(model.result.searchedCount == 5)
            #expect(model.result.failedCount == 0)
            #expect(peakLoads <= BookSearchEngine.maxConcurrentLoads)
            #expect(api.chapterDetailCallCount <= 3)
        }
    }

    @Test func skipsLockedChaptersAndRetriesFailed() async {
        let api = FakeAPIClient()
        let catalog = [1, 2, 3]
        api.chapterDetailByID[1] = makeDetail(id: 1)
        api.chapterParagraphsByID[1] = makeDocument(id: 1, text: "命中一")
        api.chapterDetailByID[2] = makeDetail(id: 2, access: .braveRequired)
        api.chapterDetailByID[3] = makeDetail(id: 3)
        api.chapterDetailErrors[3] = APIError.network("临时失败")

        let model = BookSearchViewModel(bookID: 1, chapterCache: nil)
        model.attach(api: api, catalog: catalog, titles: [:])
        model.updateKeyword("命中")
        try? await Task.sleep(for: .milliseconds(400))
        await MainActor.run {
            #expect(model.phase == .done)
            #expect(model.result.hitsByChapter.map(\.chapterID) == [1])
            #expect(model.result.skippedLockedCount == 1)
            #expect(model.result.failedCount == 1)
            #expect(model.failedChapterIDs == [3])
            #expect(model.warningText == "跳过锁定章节 1 章，1 章加载失败")
        }

        api.chapterDetailErrors.removeValue(forKey: 3)
        api.chapterParagraphsByID[3] = makeDocument(id: 3, text: "命中三")
        await MainActor.run {
            model.retryFailed()
        }
        try? await Task.sleep(for: .milliseconds(400))
        await MainActor.run {
            #expect(model.result.hitsByChapter.map(\.chapterID) == [1, 3])
            #expect(model.result.failedCount == 0)
            #expect(model.result.searchedCount == 3)
        }
    }

    @Test func cancelStaleSearchAndAllFailedState() async {
        let api = FakeAPIClient()
        let catalog = [1, 2]
        api.chapterDetailErrors[1] = APIError.network("失败")
        api.chapterDetailErrors[2] = APIError.network("失败")

        let model = BookSearchViewModel(bookID: 1, chapterCache: nil)
        model.attach(api: api, catalog: catalog, titles: [:])
        model.updateKeyword("命中")
        try? await Task.sleep(for: .milliseconds(400))
        await MainActor.run {
            #expect(model.phase == .allFailed("全部章节加载失败，请检查网络后重试"))
            #expect(model.statusText.contains("全部章节加载失败"))
            model.updateKeyword("")
            #expect(model.phase == .idle)
            #expect(model.result.hitsByChapter.isEmpty)
        }
    }
}
