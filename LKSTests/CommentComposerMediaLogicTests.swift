import XCTest
@testable import LKS

final class CommentComposerMediaLogicTests: XCTestCase {
    func testActiveMentionQueryDetectsAtToken() {
        XCTAssertEqual(CommentMentionResolver.activeQuery(in: "@"), "")
        XCTAssertEqual(CommentMentionResolver.activeQuery(in: "你好@小"), "小")
        XCTAssertEqual(CommentMentionResolver.activeQuery(in: "你好 @小明"), "小明")
        XCTAssertEqual(CommentMentionResolver.activeQuery(in: "第一行\n@张"), "张")
        XCTAssertNil(CommentMentionResolver.activeQuery(in: "你好@小明 "))
        XCTAssertNil(CommentMentionResolver.activeQuery(in: "a@b"))
        XCTAssertNil(CommentMentionResolver.activeQuery(in: "没有提及"))
        XCTAssertEqual(CommentMentionResolver.activeQuery(in: "你好@小明@小红"), "小红")
    }

    func testInsertingMentionReplacesActiveTokenOrAppends() {
        XCTAssertEqual(
            CommentMentionResolver.insertingMention(nickname: "小明", into: "你好@小"),
            "你好@小明 "
        )
        XCTAssertEqual(
            CommentMentionResolver.insertingMention(nickname: "小明", into: "@"),
            "@小明 "
        )
        XCTAssertEqual(
            CommentMentionResolver.insertingMention(nickname: "小明", into: "昨天"),
            "昨天@小明 "
        )
        XCTAssertEqual(
            CommentMentionResolver.insertingMention(nickname: "小明", into: "昨天 "),
            "昨天 @小明 "
        )
    }

    func testMentionResolutionDropsDeletedTokensAndKeepsOrder() {
        let mentions = [
            ComposerMention(uid: 11, nickname: "小明"),
            ComposerMention(uid: 22, nickname: "小红")
        ]

        XCTAssertEqual(
            CommentMentionResolver.resolve(text: "你好 @小明 ", mentions: mentions, fallback: []),
            [11]
        )
        XCTAssertEqual(
            CommentMentionResolver.resolve(text: "@小明 和 @小红", mentions: mentions, fallback: []),
            [11, 22]
        )
        XCTAssertEqual(
            CommentMentionResolver.resolve(text: "已删除提及", mentions: mentions, fallback: []),
            []
        )
        XCTAssertEqual(
            CommentMentionResolver.resolve(text: "任意文本", mentions: [], fallback: [5, 8]),
            [5, 8]
        )
    }

    func testCommentMediaJSONEncodesSiteCommentSchema() throws {
        let media = [
            UploadedMedia(
                url: URL(string: "https://img.example.test/1.jpg")!,
                width: 1600,
                height: 1200,
                resID: "res-1"
            ),
            UploadedMedia(url: URL(string: "https://img.example.test/2.jpg")!)
        ]

        let json = try XCTUnwrap(CommentMediaJSON.encode(media))
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [[String: Any]])

        XCTAssertEqual(raw.count, 2)
        XCTAssertEqual(raw[0]["url"] as? String, "https://img.example.test/1.jpg")
        XCTAssertEqual(raw[0]["width"] as? Int, 1600)
        XCTAssertEqual(raw[0]["height"] as? Int, 1200)
        XCTAssertEqual(raw[0]["resId"] as? String, "res-1")
        XCTAssertEqual(raw[1]["url"] as? String, "https://img.example.test/2.jpg")
        XCTAssertNil(raw[1]["width"])
        XCTAssertNil(raw[1]["height"])
        XCTAssertNil(raw[1]["resId"])
        XCTAssertNil(CommentMediaJSON.encode([]))
    }

    func testCommentMediaJSONDecodesMediaForOptimisticRendering() {
        let json = """
        [
          {"url":"https://img.example.test/1.jpg","width":1600,"height":"1200"},
          {"res_url":"//cdn.example.test/2.jpg"},
          "https://img.example.test/1.jpg"
        ]
        """

        let media = CommentMediaJSON.decode(json)

        XCTAssertEqual(media.map(\.url.absoluteString), [
            "https://img.example.test/1.jpg",
            "https://cdn.example.test/2.jpg"
        ])
        XCTAssertEqual(media.first?.width, 1600)
        XCTAssertEqual(media.first?.height, 1200)
        XCTAssertTrue(CommentMediaJSON.decode(nil).isEmpty)
        XCTAssertTrue(CommentMediaJSON.decode("not json").isEmpty)
    }
}
