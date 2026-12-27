import XCTest
@testable import LKS

final class CommentContentParserTests: XCTestCase {
    private let star = CommentEmoji(
        id: 1,
        code: "[s:46]",
        url: URL(string: "https://static.example.test/ls46.gif")!,
        width: 60,
        height: 37
    )
    private let neko = CommentEmoji(
        id: 2,
        code: "{:neko46:}",
        url: URL(string: "https://static.example.test/neko46.gif")!
    )
    private let shortStar = CommentEmoji(
        id: 3,
        code: "[s:4]",
        url: URL(string: "https://static.example.test/ls4.gif")!
    )

    func testParserPreservesNewlinesAndText() {
        let parsed = CommentContentParser.parse("第一行\n第二行\n\n第四行", emojis: [:])

        XCTAssertEqual(parsed.segments, [.text("第一行\n第二行\n\n第四行")])
        XCTAssertEqual(parsed.plainText, "第一行\n第二行\n\n第四行")
        XCTAssertTrue(parsed.links.isEmpty)
    }

    func testParserNormalizesCRLFAndHandlesEmptyString() {
        XCTAssertTrue(CommentContentParser.parse("", emojis: [:]).segments.isEmpty)
        XCTAssertEqual(CommentContentParser.parse("a\r\nb", emojis: [:]).plainText, "a\nb")
    }

    func testParserReplacesEmojiCodesWithInlineEmoji() {
        let catalog = Dictionary(uniqueKeysWithValues: [star, neko].map { ($0.code, $0) })

        let parsed = CommentContentParser.parse("你好[s:46]世界{:neko46:}!", emojis: catalog)

        XCTAssertEqual(
            parsed.segments,
            [
                .text("你好"),
                .emoji(star),
                .text("世界"),
                .emoji(neko),
                .text("!")
            ]
        )
        XCTAssertTrue(parsed.links.isEmpty)
    }

    func testParserMatchesLongestEmojiCode() {
        let catalog = Dictionary(uniqueKeysWithValues: [star, shortStar].map { ($0.code, $0) })

        let parsed = CommentContentParser.parse("x[s:46]y", emojis: catalog)

        XCTAssertEqual(parsed.segments, [.text("x"), .emoji(star), .text("y")])
    }

    func testParserUnknownEmojiCodeStaysText() {
        let catalog = [star.code: star]

        let parsed = CommentContentParser.parse("[s:999]", emojis: catalog)

        XCTAssertEqual(parsed.segments, [.text("[s:999]")])
    }

    func testParserDetectsHTTPLinksAndTrimsTrailingPunctuation() {
        let parsed = CommentContentParser.parse(
            "看这个 https://example.test/path?q=1。然后 http://example.test/a，还有 https://example.test/b).",
            emojis: [:]
        )

        XCTAssertEqual(
            parsed.links.map(\.absoluteString),
            [
                "https://example.test/path?q=1",
                "http://example.test/a",
                "https://example.test/b"
            ]
        )
        XCTAssertEqual(
            parsed.segments,
            [
                .text("看这个 "),
                .link(label: "https://example.test/path?q=1", url: URL(string: "https://example.test/path?q=1")!),
                .text("。然后 "),
                .link(label: "http://example.test/a", url: URL(string: "http://example.test/a")!),
                .text("，还有 "),
                .link(label: "https://example.test/b", url: URL(string: "https://example.test/b")!),
                .text(").")
            ]
        )
    }

    func testParserDoesNotExecuteHTMLOrJavaScriptLinks() {
        let content = "<script>alert(1)</script> javascript:alert(1) <a href=\"x\">hi</a>"
        let parsed = CommentContentParser.parse(content, emojis: [:])

        XCTAssertEqual(parsed.segments, [.text(content)])
        XCTAssertTrue(parsed.links.isEmpty)
    }

    @MainActor
    func testParseMemoReusesParsedResultUntilContentOrCatalogChanges() {
        var parseCount = 0
        let catalog = [star.code: star]
        let memo = CommentParseMemo(parse: { content, emojis in
            parseCount += 1
            return CommentContentParser.parse(content, emojis: emojis)
        })

        let first = memo.parsed(content: "你好[s:46]", emojis: catalog)
        let second = memo.parsed(content: "你好[s:46]", emojis: catalog)
        XCTAssertEqual(parseCount, 1)
        XCTAssertEqual(first.segments, second.segments)

        let changedContent = memo.parsed(content: "你好[s:46]！", emojis: catalog)
        XCTAssertEqual(parseCount, 2)
        XCTAssertEqual(changedContent.plainText, "你好[s:46]！")

        let withSecondEmoji = memo.parsed(content: "你好[s:46]！", emojis: [star.code: star, neko.code: neko])
        XCTAssertEqual(parseCount, 3)
        XCTAssertEqual(withSecondEmoji.plainText, "你好[s:46]！")
    }

    func testParserDoesNotReplaceEmojiInsideLinks() {
        let catalog = [star.code: star]

        let parsed = CommentContentParser.parse("https://example.test/[s:46]", emojis: catalog)

        XCTAssertEqual(
            parsed.segments,
            [.link(label: "https://example.test/[s:46]", url: URL(string: "https://example.test/[s:46]")!)]
        )
    }
}
