import XCTest
@testable import LKS

final class MessageTargetParserTests: XCTestCase {
    func testBookAndRatingCommentsResolveToBookComment() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "book_comment",
                targetBookID: 1338,
                targetCommentID: 77
            )),
            .bookComment(bookID: 1338, volumeID: 0, commentID: 77)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "rating_comment",
                targetBookID: 1338,
                targetCommentID: 78
            )),
            .ratingComment(bookID: 1338, commentID: 78)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/cn/book/1338?comment_id=79"
            )),
            .bookComment(bookID: 1338, volumeID: 0, commentID: 79)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/cn/book/1338?rating=1&comment_id=80"
            )),
            .ratingComment(bookID: 1338, commentID: 80)
        )
    }

    func testBookCommentURLWithReplyAndFragmentTracksRootAndReply() {
        let resolution = MessageTargetParser.resolve(MessageTargetFields(
            targetURL: "https://www.lightnovel.fun/book/1338?comment_id=77#comment-88"
        ))

        XCTAssertEqual(resolution.target, .bookComment(bookID: 1338, volumeID: 0, commentID: 77))
        XCTAssertEqual(resolution.bookID, 1338)
        XCTAssertEqual(resolution.commentID, 77)
        XCTAssertEqual(resolution.replyID, 88)
        XCTAssertEqual(resolution.rootCommentID, 77)

        let rootQuery = MessageTargetParser.resolve(MessageTargetFields(
            targetURL: "https://www.lightnovel.fun/book/1338?root_comment_id=77&reply_id=88"
        ))
        XCTAssertEqual(rootQuery.target, .bookComment(bookID: 1338, volumeID: 0, commentID: 77))
        XCTAssertEqual(rootQuery.replyID, 88)
        XCTAssertEqual(rootQuery.rootCommentID, 77)
    }

    func testVolumeCommentResolvesFromFieldsAndURL() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "volume_comment",
                targetBookID: 1338,
                targetVolumeID: 9,
                targetCommentID: 55
            )),
            .bookComment(bookID: 1338, volumeID: 9, commentID: 55)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                contentTargetURL: "/cn/book/1338?volume_id=9&comment_id=56"
            )),
            .bookComment(bookID: 1338, volumeID: 9, commentID: 56)
        )
    }

    func testParagraphCommentResolvesFromFieldsAndURL() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "paragraph_comment",
                targetBookID: 1338,
                targetChapterID: 324572,
                paragraphNo: 12
            )),
            .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 12)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/cn/book/1338/chapter/324572?paragraph_no=13"
            )),
            .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 13)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/book/1338/chapter/324572#paragraph-14"
            )),
            .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 14)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "chapter",
                targetBookID: 1338,
                targetChapterID: 324572
            )),
            .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 0)
        )
    }

    func testDynamicCommentResolvesFromFieldsAndURL() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "dynamic_comment",
                targetDynamicID: 501,
                targetCommentID: 101,
                targetReplyID: 102,
                rootCommentID: 101
            )),
            .dynamicComment(dynamicID: 501, commentID: 102)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/cn/dynamic/502?comment_id=103&reply_id=104"
            )),
            .dynamicComment(dynamicID: 502, commentID: 104)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "dynamic",
                targetDynamicID: 503
            )),
            .dynamicComment(dynamicID: 503, commentID: 0)
        )
    }

    func testUserAndBookTargetsResolve() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "user",
                targetUserID: 42
            )),
            .user(uid: 42)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/cn/user/43"
            )),
            .user(uid: 43)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "book",
                targetBookID: 1338
            )),
            .book(bookID: 1338)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/book/1339"
            )),
            .book(bookID: 1339)
        )
    }

    func testJumpFieldsResolveTargets() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                jumpType: "book",
                jumpTarget: "1338"
            )),
            .book(bookID: 1338)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                jumpType: "user",
                jumpTarget: "user:42"
            )),
            .user(uid: 42)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                jumpType: "book_comment",
                jumpTarget: "book:1338",
                jumpValue: "comment:77"
            )),
            .bookComment(bookID: 1338, volumeID: 0, commentID: 77)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                jumpType: "paragraph_comment",
                jumpTarget: "chapter:324572",
                jumpValue: "book:1338"
            )),
            .paragraphComment(bookID: 1338, chapterID: 324572, paragraphNo: 0)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                jumpType: "url",
                jumpTarget: "https://www.lightnovel.fun/book/1338?comment_id=81#comment-81"
            )),
            .bookComment(bookID: 1338, volumeID: 0, commentID: 81)
        )
    }

    func testFallbackToSourceUserForFanAndLikeWithoutTarget() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                sourceUserUID: 42,
                category: .fan
            )),
            .user(uid: 42)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                sourceUserUID: 43,
                category: .like
            )),
            .user(uid: 43)
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                sourceUserUID: 44,
                category: .reply
            )),
            .none
        )
    }

    func testUnknownOrSystemURLResolvesNone() {
        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetURL: "https://www.lightnovel.fun/help/center",
                category: .system
            )),
            .none
        )

        XCTAssertEqual(
            MessageTargetParser.target(MessageTargetFields(
                targetType: "system",
                targetURL: ""
            )),
            .none
        )
    }
}
