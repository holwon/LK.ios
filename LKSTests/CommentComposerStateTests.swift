import UIKit
import XCTest
@testable import LKS

@MainActor
final class CommentComposerStateTests: XCTestCase {
    private let viewer = CommentAuthor(
        uid: 42,
        nickname: "我",
        avatarURL: nil,
        levelName: nil,
        level: nil,
        medals: [],
        followed: false,
        canDM: false,
        dmDisabledReason: nil
    )

    func testInsertEmojiCodeRendersInlineEmoji() async throws {
        let emoji = CommentEmoji(
            id: 815,
            code: "[s:1]",
            url: URL(string: "https://static.example.test/ls1.gif")!,
            width: 60,
            height: 67
        )
        let api = FakeAPIClient()
        api.commentEmojis = [emoji]
        api.bookCommentsResponses = [
            .success(CommentPage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("你好")
        viewModel.insertComposerEmoji(emoji)
        viewModel.updateComposerText((viewModel.composer?.text ?? "") + "!")

        let text = try XCTUnwrap(viewModel.composer?.text)
        XCTAssertEqual(text, "你好[s:1]!")
        let parsed = CommentContentParser.parse(text, emojis: viewModel.emojiCatalog)
        XCTAssertEqual(
            parsed.segments,
            [.text("你好"), .emoji(emoji), .text("!")]
        )
    }

    func testComposerEnsureEmojiCatalogLoadsAndCachesWithoutComments() async {
        let emoji = CommentEmoji(
            id: 1,
            code: "{:neko46:}",
            url: URL(string: "https://static.example.test/neko46.gif")!
        )
        let api = FakeAPIClient()
        api.commentEmojis = [emoji]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)

        await viewModel.ensureEmojiCatalog(api: api, cache: cache)

        XCTAssertEqual(viewModel.emojiList, [emoji])
        XCTAssertEqual(viewModel.emojiCatalog["{:neko46:}"], emoji)
        XCTAssertFalse(viewModel.isLoadingEmojis)
        XCTAssertEqual(api.commentEmojiCallCount, 1)

        let second = BookCommentsViewModel(bookID: 1338)
        await second.ensureEmojiCatalog(api: api, cache: cache)

        XCTAssertEqual(second.emojiList, [emoji])
        XCTAssertEqual(api.commentEmojiCallCount, 1)
    }

    func testComposerEmojiFailureShowsEmptyThenRetryLoads() async {
        let emoji = CommentEmoji(
            id: 2,
            code: "[s:2]",
            url: URL(string: "https://static.example.test/ls2.gif")!
        )
        let api = FakeAPIClient()
        api.commentEmojiError = APIError.network("断网")
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)

        await viewModel.ensureEmojiCatalog(api: api, cache: cache)
        XCTAssertTrue(viewModel.emojiList.isEmpty)
        XCTAssertFalse(viewModel.isLoadingEmojis)

        api.commentEmojiError = nil
        api.commentEmojis = [emoji]
        await viewModel.ensureEmojiCatalog(api: api, cache: cache)

        XCTAssertEqual(viewModel.emojiList, [emoji])
        XCTAssertEqual(api.commentEmojiCallCount, 2)
    }

    func testMentionTriggerAndSelectionInsertNicknameAndResolveUIDs() async throws {
        let api = FakeAPIClient()
        api.publishCommentResponses = [
            .success(PublishedComment(commentID: 9001)),
            .success(PublishedComment(commentID: 9002))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)

        viewModel.updateComposerText("你好")
        viewModel.insertComposerMentionTrigger()
        XCTAssertEqual(viewModel.composer?.text, "你好@")
        XCTAssertEqual(CommentMentionResolver.activeQuery(in: viewModel.composer?.text ?? ""), "")

        viewModel.updateComposerText("你好@小")
        viewModel.selectComposerMention(FollowUser(uid: 77, nickname: "小明"))
        XCTAssertEqual(viewModel.composer?.text, "你好@小明 ")
        XCTAssertEqual(viewModel.composer?.mentions, [ComposerMention(uid: 77, nickname: "小明")])
        XCTAssertEqual(viewModel.composer?.mentionUIDs, [77])

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)
        XCTAssertEqual(api.publishCommentCalls.first?.mentionUIDs, [77])

        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("你好@小")
        viewModel.selectComposerMention(FollowUser(uid: 77, nickname: "小明"))
        viewModel.updateComposerText("删除了提及")
        XCTAssertEqual(viewModel.composer?.mentionUIDs, [])
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)
        XCTAssertEqual(api.publishCommentCalls.last?.mentionUIDs, [])
    }

    func testSendComposerPassesMediaJSONAndOptimisticCommentShowsMedia() async throws {
        let api = FakeAPIClient()
        let media = UploadedMedia(
            url: URL(string: "https://img.example.test/1.jpg")!,
            width: 1600,
            height: 1200,
            resID: "res-1"
        )
        api.uploadImageResponses = [.success(media)]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9001))]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("看看@小")
        viewModel.selectComposerMention(FollowUser(uid: 77, nickname: "小明"))
        viewModel.updateComposerText((viewModel.composer?.text ?? "") + "的图")

        await viewModel.addComposerImages([makeImage(width: 80, height: 60)], api: api)
        let attachment = try XCTUnwrap(viewModel.composer?.attachments.first)
        XCTAssertEqual(attachment.uploadedMedia, media)
        XCTAssertEqual(api.uploadImageCalls.count, 1)
        XCTAssertEqual(api.uploadImageCalls.first?.scene, .bookComment)
        XCTAssertEqual(api.uploadImageCalls.first?.filename, "image.jpg")
        XCTAssertEqual(api.uploadImageCalls.first?.contentType, "image/jpeg")
        let uploadedData = try XCTUnwrap(api.uploadImageCalls.first?.data)
        XCTAssertEqual(Array(uploadedData.prefix(2)), [0xFF, 0xD8])

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        let draft = try XCTUnwrap(api.publishCommentCalls.first)
        XCTAssertEqual(draft.content, "看看@小明 的图")
        XCTAssertEqual(draft.mentionUIDs, [77])
        let mediaJSON = try XCTUnwrap(draft.mediaJSON)
        let raw = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(mediaJSON.utf8)) as? [[String: Any]])
        XCTAssertEqual(raw.first?["url"] as? String, "https://img.example.test/1.jpg")
        XCTAssertEqual(raw.first?["width"] as? Int, 1600)
        XCTAssertEqual(raw.first?["height"] as? Int, 1200)
        XCTAssertEqual(raw.first?["resId"] as? String, "res-1")

        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(viewModel.items.first?.id, 9001)
        XCTAssertEqual(viewModel.items.first?.media.map(\.url.absoluteString), ["https://img.example.test/1.jpg"])
        XCTAssertEqual(viewModel.items.first?.media.first?.width, 1600)
    }

    func testComposerImagesCapAtNineAndUploadCompressedJPEG() async {
        let api = FakeAPIClient()
        api.uploadImageResponses = (0..<9).map { index in
            .success(UploadedMedia(url: URL(string: "https://img.example.test/\(index).jpg")!))
        }
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)

        await viewModel.addComposerImages(
            (0..<10).map { _ in makeImage(width: 100, height: 80) },
            api: api
        )

        XCTAssertEqual(viewModel.composer?.attachments.count, 9)
        XCTAssertEqual(api.uploadImageCalls.count, 9)
        XCTAssertTrue(viewModel.composer?.attachments.allSatisfy { $0.uploadedMedia != nil } == true)
        XCTAssertFalse(viewModel.canAddComposerImage)
        for call in api.uploadImageCalls {
            XCTAssertEqual(call.scene, .bookComment)
            XCTAssertEqual(call.contentType, "image/jpeg")
            XCTAssertEqual(call.filename, "image.jpg")
            XCTAssertEqual(Array(call.data.prefix(2)), [0xFF, 0xD8])
            let decoded = UIImage(data: call.data)?.cgImage
            XCTAssertNotNil(decoded)
            if let decoded {
                XCTAssertLessThanOrEqual(max(decoded.width, decoded.height), 1600)
            }
        }
    }

    func testComposerImageFailureCanRetrySingleItemAndRemove() async throws {
        let first = UploadedMedia(url: URL(string: "https://img.example.test/1.jpg")!)
        let second = UploadedMedia(url: URL(string: "https://img.example.test/2.jpg")!)
        let api = FakeAPIClient()
        api.uploadImageResponses = [
            .success(first),
            .failure(APIError.network("断网")),
            .success(second)
        ]
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)

        await viewModel.addComposerImages(
            [makeImage(width: 60, height: 60), makeImage(width: 60, height: 60)],
            api: api
        )

        var attachments = try XCTUnwrap(viewModel.composer?.attachments)
        XCTAssertEqual(attachments.count, 2)
        XCTAssertEqual(attachments[0].status, .uploaded(first))
        XCTAssertEqual(attachments[1].status, .failed("网络连接失败，请检查网络后重试"))

        let failedID = attachments[1].id
        await viewModel.retryComposerAttachment(id: failedID, api: api)

        attachments = try XCTUnwrap(viewModel.composer?.attachments)
        XCTAssertEqual(attachments[0].status, .uploaded(first))
        XCTAssertEqual(attachments[1].status, .uploaded(second))
        XCTAssertEqual(api.uploadImageCalls.count, 3)
        XCTAssertEqual(api.uploadImageCalls.last?.data, api.uploadImageCalls[1].data)

        viewModel.removeComposerAttachment(id: attachments[0].id)
        XCTAssertEqual(viewModel.composer?.attachments.map(\.id), [failedID])
    }

    func testSendBlocksOnFailedImageThenSucceedsAfterRetry() async throws {
        let media = UploadedMedia(url: URL(string: "https://img.example.test/1.jpg")!)
        let api = FakeAPIClient()
        api.uploadImageResponses = [
            .failure(APIError.timeout),
            .success(media)
        ]
        api.publishCommentResponses = [.success(PublishedComment(commentID: 9001))]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("带图的评论")
        await viewModel.addComposerImages([makeImage(width: 60, height: 60)], api: api)

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)
        XCTAssertTrue(api.publishCommentCalls.isEmpty)
        XCTAssertEqual(viewModel.composer?.errorMessage, "有图片上传失败，请重试或移除后再发送")
        XCTAssertEqual(viewModel.composer?.text, "带图的评论")
        XCTAssertNotNil(viewModel.composer?.attachments.first?.failureMessage)

        let id = try XCTUnwrap(viewModel.composer?.attachments.first?.id)
        await viewModel.retryComposerAttachment(id: id, api: api)
        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(api.publishCommentCalls.count, 1)
        XCTAssertEqual(
            api.publishCommentCalls.first?.mediaJSON,
            CommentMediaJSON.encode([media])
        )
        XCTAssertNil(viewModel.composer)
    }

    func testPublishFailurePreservesTextAndUploadedImagesForRetry() async throws {
        let media = UploadedMedia(url: URL(string: "https://img.example.test/1.jpg")!)
        let api = FakeAPIClient()
        api.uploadImageResponses = [.success(media)]
        api.publishCommentResponses = [
            .failure(APIError.network("断网")),
            .success(PublishedComment(commentID: 9001))
        ]
        let cache = CommunityCache()
        let viewModel = BookCommentsViewModel(bookID: 1338)
        viewModel.openComposer(isGuest: false)
        viewModel.updateComposerText("失败后保留")
        await viewModel.addComposerImages([makeImage(width: 60, height: 60)], api: api)

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertEqual(viewModel.composer?.text, "失败后保留")
        XCTAssertEqual(viewModel.composer?.attachments.map(\.status), [.uploaded(media)])
        XCTAssertEqual(viewModel.composer?.errorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertEqual(viewModel.composer?.isSending, false)

        await viewModel.sendComposer(api: api, cache: cache, author: viewer)

        XCTAssertNil(viewModel.composer)
        XCTAssertEqual(api.publishCommentCalls.count, 2)
        XCTAssertEqual(api.publishCommentCalls[0].mediaJSON, api.publishCommentCalls[1].mediaJSON)
        XCTAssertEqual(api.uploadImageCalls.count, 1)
    }

    func testMentionCandidatesLoadCacheAndFilterByNickname() async {
        let users = [
            FollowUser(uid: 1, nickname: "小明"),
            FollowUser(uid: 2, nickname: "小红"),
            FollowUser(uid: 3, nickname: "大明明")
        ]
        let api = FakeAPIClient()
        api.userFollowingResponses = [
            .success(FollowPage(users: users, page: 1, hasMore: true, total: 4))
        ]
        let cache = CommunityCache()
        let model = MentionCandidatesViewModel(uid: 42)

        await model.loadIfNeeded(api: api, cache: cache)

        XCTAssertEqual(model.phase, .loaded)
        XCTAssertEqual(api.userFollowingCalls, [.init(uid: 42, page: 1, pageSize: 50)])
        XCTAssertEqual(model.filteredUsers(query: "").map(\.uid), [1, 2, 3])
        XCTAssertEqual(model.filteredUsers(query: "小").map(\.uid), [1, 2])
        XCTAssertEqual(model.filteredUsers(query: " 明 ").map(\.uid), [1, 3])
        XCTAssertTrue(model.filteredUsers(query: "不存在").isEmpty)
        XCTAssertTrue(model.hasMore)

        let second = MentionCandidatesViewModel(uid: 42)
        await second.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(api.userFollowingCalls.count, 1)
        XCTAssertEqual(second.users.map(\.uid), [1, 2, 3])
    }

    func testMentionCandidatesEmptyStateAndFailureRetry() async {
        let api = FakeAPIClient()
        api.userFollowingResponses = [
            .failure(APIError.network("断网")),
            .success(FollowPage(users: [], page: 1, hasMore: false))
        ]
        let cache = CommunityCache()
        let model = MentionCandidatesViewModel(uid: 42)

        await model.loadIfNeeded(api: api, cache: cache)
        XCTAssertEqual(model.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertFalse(model.isEmpty)

        await model.retry(api: api, cache: cache)
        XCTAssertEqual(model.phase, .loaded)
        XCTAssertTrue(model.isEmpty)
        XCTAssertTrue(model.filteredUsers(query: "").isEmpty)
    }

    func testMentionCandidatesLoadMoreAppendsNextPage() async {
        let api = FakeAPIClient()
        api.userFollowingResponses = [
            .success(FollowPage(users: [FollowUser(uid: 1, nickname: "小明")], page: 1, hasMore: true)),
            .success(FollowPage(users: [FollowUser(uid: 2, nickname: "小红"), FollowUser(uid: 1, nickname: "小明")], page: 2, hasMore: false))
        ]
        let cache = CommunityCache()
        let model = MentionCandidatesViewModel(uid: 42)
        await model.loadIfNeeded(api: api, cache: cache)

        await model.loadMore(api: api, cache: cache)

        XCTAssertEqual(model.users.map(\.uid), [1, 2])
        XCTAssertFalse(model.hasMore)
        XCTAssertEqual(api.userFollowingCalls.map(\.page), [1, 2])
    }

    private func makeImage(width: Int, height: Int) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: height), format: format)
        return renderer.image { context in
            UIColor.green.setFill()
            context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        }
    }
}
