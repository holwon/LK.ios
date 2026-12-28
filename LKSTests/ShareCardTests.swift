import Foundation
import Testing
@testable import LKS

struct ShareCardTests {
    @Test func bookCardLinkAndAccessibilityLabel() {
        let book = Book(
            id: 1271,
            title: "测试轻小说",
            authorName: "测试作者"
        )
        let content = ShareCardContentBuilder.bookCard(for: book)
        #expect(content.link.absoluteString == "https://www.lightnovel.fun/book/1271")
        #expect(content.accessibilityLabel == "分享卡片：《测试轻小说》，作者 测试作者")
    }

    @Test func excerptTruncationPreservesLimitAndEllipsis() {
        let long = String(repeating: "甲", count: 200)
        let truncated = ExcerptShareCard.truncate(long, limit: ExcerptShareCard.excerptLimit)
        #expect(truncated.count == ExcerptShareCard.excerptLimit + 1)
        #expect(truncated.hasSuffix("…"))
        let short = ExcerptShareCard.truncate("  短摘录  ", limit: 160)
        #expect(short == "短摘录")
    }

    @Test func excerptCardLinkAccessibilityAndChapter() {
        let content = ShareCardContentBuilder.excerptCard(
            bookID: 42,
            bookTitle: "书名",
            author: "作者",
            excerpt: "一句摘录",
            chapterTitle: "第三章"
        )
        guard case .excerpt(let card) = content else {
            Issue.record("期望书摘卡片")
            return
        }
        #expect(card.link.absoluteString == "https://www.lightnovel.fun/book/42")
        #expect(card.truncatedExcerpt == "一句摘录")
        #expect(card.chapterTitle == "第三章")
        #expect(content.accessibilityLabel.contains("分享卡片"))
        #expect(content.accessibilityLabel.contains("《书名》"))
        #expect(content.accessibilityLabel.contains("作者"))
    }
}
