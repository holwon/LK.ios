import Foundation
import Testing
@testable import LKS

@MainActor
struct DynamicRepostTests {
    private func makeItem(id: Int = 10, repostCount: Int = 2) -> DynamicItem {
        DynamicItem(
            id: id,
            author: CommentAuthor(
                uid: 1,
                nickname: "作者",
                avatarURL: nil,
                levelName: nil,
                level: nil,
                medals: [],
                followed: false,
                canDM: false,
                dmDisabledReason: nil
            ),
            content: "原动态正文",
            repostCount: repostCount
        )
    }

    @Test func draftValidationAndDefaultRequestID() {
        let draft = RepostDraft(quoteDynamicID: 10, content: "附言", requestID: "repost-1")
        #expect(draft.validationError == nil)
        let tooLong = RepostDraft(
            quoteDynamicID: 10,
            content: String(repeating: "字", count: RepostDraft.contentLimit + 1),
            requestID: "repost-2"
        )
        #expect(tooLong.validationError?.contains("300") == true)
    }

    @Test func quoteDynamicDisplayTextHandlesUnavailable() {
        let normal = QuoteDynamic(id: "10", authorName: "作者", summary: "原文摘要")
        #expect(normal.displayText == "原文摘要")
        let unavailable = QuoteDynamic(id: "10", authorName: "作者", summary: "原文摘要", unavailable: true)
        #expect(unavailable.displayText == "原动态不可见")
    }

    @Test func applyRepostResultSkipsNoopAndIncrementsCount() async {
        let viewModel = DynamicFeedViewModel()
        viewModel.seedForTesting(items: [makeItem()], tab: .mixed)
        let cache = CommunityCache()

        viewModel.applyRepostResult(
            RepostResult(quoteDynamicID: 10, noop: true),
            cache: cache
        )
        #expect(viewModel.item(withID: 10)?.repostCount == 2)

        let created = makeItem(id: 99, repostCount: 0).copy(
            quoteDynamic: QuoteDynamic(id: "10", authorName: "作者", summary: "原动态正文")
        )
        viewModel.applyRepostResult(
            RepostResult(dynamicID: 99, quoteDynamicID: 10, item: created),
            cache: cache
        )
        try? await Task.sleep(for: .milliseconds(50))
        #expect(viewModel.item(withID: 10)?.repostCount == 3)
        #expect(viewModel.item(withID: 99)?.quoteDynamic?.authorName == "作者")
    }
}
