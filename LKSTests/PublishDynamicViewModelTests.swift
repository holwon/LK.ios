import UIKit
import XCTest
@testable import LKS

@MainActor
final class PublishDynamicViewModelTests: XCTestCase {
    func testEmptyContentCannotSubmitAndShowsError() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let viewModel = PublishDynamicViewModel()

        XCTAssertFalse(viewModel.canSubmit)
        viewModel.updateContent("  \n ")
        XCTAssertFalse(viewModel.canSubmit)

        await viewModel.submit(api: api, cache: cache)

        XCTAssertEqual(viewModel.errorMessage, "请输入正文内容")
        XCTAssertTrue(api.publishShortPostCalls.isEmpty)

        viewModel.updateContent(" 你好 ")
        XCTAssertTrue(viewModel.canSubmit)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testTopicTagsLoadSearchAndToggleSelection() async {
        let api = FakeAPIClient()
        api.dynamicTopicTagsResponses = [
            .success([
                TopicTag(id: "1", name: "轻小说"),
                TopicTag(id: "2", name: "推荐")
            ]),
            .success([TopicTag(id: "3", name: "冒险")])
        ]
        let viewModel = PublishDynamicViewModel()

        await viewModel.loadTopicTags(api: api)

        XCTAssertEqual(api.dynamicTopicTagsCalls.first, FakeAPIClient.TopicTagCall(query: "", limit: 50))
        XCTAssertEqual(viewModel.topicOptions.map(\.name), ["轻小说", "推荐"])
        XCTAssertNil(viewModel.topicError)

        viewModel.setTopicQuery(" 冒 ")
        await viewModel.searchTopics(api: api)

        XCTAssertEqual(api.dynamicTopicTagsCalls.last, FakeAPIClient.TopicTagCall(query: "冒", limit: 50))
        XCTAssertEqual(viewModel.topicOptions.map(\.name), ["冒险"])

        viewModel.toggleTopic("轻小说")
        viewModel.toggleTopic("推荐")
        viewModel.toggleTopic("  ")
        XCTAssertEqual(viewModel.selectedTopics, ["轻小说", "推荐"])
        viewModel.toggleTopic("轻小说")
        XCTAssertEqual(viewModel.selectedTopics, ["推荐"])

        api.dynamicTopicTagsResponses = [.failure(APIError.network("offline"))]
        await viewModel.searchTopics(api: api)
        XCTAssertEqual(viewModel.topicError, "网络连接失败，请检查网络后重试")
        XCTAssertEqual(viewModel.selectedTopics, ["推荐"])
    }

    func testAddImagesCompressesUploadsWithDynamicSceneAndCapsAtNine() async {
        let api = FakeAPIClient()
        api.uploadImageResponses = (1...9).map { index in
            .success(
                UploadedMedia(
                    url: URL(string: "https://img.example.test/\(index).jpg")!,
                    width: 1600,
                    height: 1200,
                    resID: "res-\(index)"
                )
            )
        }
        let viewModel = PublishDynamicViewModel()
        let images = (0..<10).map { _ in makeImage() }

        await viewModel.addImages(images, api: api)

        XCTAssertEqual(viewModel.attachments.count, 9)
        XCTAssertEqual(api.uploadImageCalls.count, 9)
        XCTAssertTrue(api.uploadImageCalls.allSatisfy { $0.scene == .dynamic })
        XCTAssertTrue(api.uploadImageCalls.allSatisfy { $0.contentType == "image/jpeg" })
        XCTAssertTrue(viewModel.attachments.allSatisfy { $0.uploadedMedia != nil })
        XCTAssertFalse(viewModel.hasBlockingAttachments)

        await viewModel.addImages([makeImage()], api: api)
        XCTAssertEqual(viewModel.attachments.count, 9)
        XCTAssertEqual(api.uploadImageCalls.count, 9)
    }

    func testFailedAttachmentBlocksSubmitAndRetriesOnlyFailedItem() async {
        let api = FakeAPIClient()
        let firstMedia = UploadedMedia(url: URL(string: "https://img.example.test/1.jpg")!)
        let secondMedia = UploadedMedia(url: URL(string: "https://img.example.test/2.jpg")!)
        api.uploadImageResponses = [
            .success(firstMedia),
            .failure(APIError.timeout),
            .success(secondMedia)
        ]
        let cache = CommunityCache()
        let viewModel = PublishDynamicViewModel()
        viewModel.updateContent("带图动态")

        await viewModel.addImages([makeImage(), makeImage()], api: api)

        XCTAssertEqual(viewModel.attachments.count, 2)
        XCTAssertEqual(viewModel.attachments.first?.uploadedMedia, firstMedia)
        XCTAssertNotNil(viewModel.attachments.last?.failureMessage)
        XCTAssertTrue(viewModel.hasBlockingAttachments)
        XCTAssertFalse(viewModel.canSubmit)
        XCTAssertEqual(viewModel.attachmentBlockerMessage, "有图片上传失败，请重试或移除后再发布")

        await viewModel.submit(api: api, cache: cache)
        XCTAssertEqual(viewModel.errorMessage, "有图片上传失败，请重试或移除后再发布")
        XCTAssertTrue(api.publishShortPostCalls.isEmpty)

        let failedID = try! XCTUnwrap(viewModel.attachments.last?.id)
        await viewModel.retryAttachment(id: failedID, api: api)

        XCTAssertEqual(api.uploadImageCalls.count, 3)
        XCTAssertEqual(viewModel.attachments.last?.uploadedMedia, secondMedia)
        XCTAssertFalse(viewModel.hasBlockingAttachments)
        XCTAssertTrue(viewModel.canSubmit)
        XCTAssertNil(viewModel.errorMessage)

        viewModel.removeAttachment(id: failedID)
        XCTAssertEqual(viewModel.attachments.count, 1)
    }

    func testUploadingAttachmentBlocksSubmitUntilFinished() async {
        let api = FakeAPIClient()
        api.uploadImageDelayNanoseconds = 100_000_000
        api.uploadImageResponses = [
            .success(UploadedMedia(url: URL(string: "https://img.example.test/1.jpg")!))
        ]
        let viewModel = PublishDynamicViewModel()
        viewModel.updateContent("正文")

        let uploadTask = Task { await viewModel.addImages([self.makeImage()], api: api) }
        for _ in 0..<10_000 where viewModel.attachments.isEmpty {
            await Task.yield()
        }

        XCTAssertTrue(viewModel.attachments.first?.isUploading == true)
        XCTAssertFalse(viewModel.canSubmit)
        XCTAssertEqual(viewModel.attachmentBlockerMessage, "图片正在上传，请稍候再发布")

        await uploadTask.value
        XCTAssertFalse(viewModel.hasBlockingAttachments)
        XCTAssertTrue(viewModel.canSubmit)
    }

    func testLinkedBookSearchSelectAndRemove() async {
        let api = FakeAPIClient()
        let book = makeBook(1338, title: "测试书")
        api.searchResponses = [.success(BookPage(books: [book], page: 1, pageSize: 20, hasNext: false, total: 1))]
        let viewModel = PublishDynamicViewModel()

        viewModel.setBookQuery(" 测试 ")
        await viewModel.searchBooks(api: api)

        XCTAssertEqual(api.searchCalls.first?.query, "测试")
        XCTAssertEqual(api.searchCalls.first?.page, 1)
        XCTAssertEqual(api.searchCalls.first?.pageSize, 20)
        XCTAssertEqual(viewModel.bookResults.map(\.id), [1338])
        XCTAssertNil(viewModel.linkedBook)

        viewModel.selectBook(book)
        XCTAssertEqual(viewModel.linkedBook?.bookID, 1338)
        XCTAssertEqual(viewModel.linkedBook?.title, "测试书")
        XCTAssertEqual(viewModel.linkedBook?.summary, "简介 1338")
        XCTAssertTrue(viewModel.bookResults.isEmpty)
        XCTAssertEqual(viewModel.bookQuery, "")

        viewModel.removeLinkedBook()
        XCTAssertNil(viewModel.linkedBook)

        viewModel.setBookQuery("  ")
        await viewModel.searchBooks(api: api)
        XCTAssertEqual(api.searchCalls.count, 1)
        XCTAssertTrue(viewModel.bookResults.isEmpty)
    }

    func testBookSearchFailureShowsError() async {
        let api = FakeAPIClient()
        api.searchResponses = [.failure(APIError.network("offline"))]
        let viewModel = PublishDynamicViewModel()
        viewModel.setBookQuery("测试")

        await viewModel.searchBooks(api: api)

        XCTAssertEqual(viewModel.bookSearchError, "网络连接失败，请检查网络后重试")
        XCTAssertFalse(viewModel.isSearchingBooks)
    }

    func testSubmitBuildsDraftFromInputsAndInvalidatesFeedCache() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let media = UploadedMedia(
            url: URL(string: "https://img.example.test/1.jpg")!,
            resURL: URL(string: "https://cdn.example.test/1.jpg"),
            resPath: "/uploads/1.jpg",
            storedURL: URL(string: "https://store.example.test/1.jpg"),
            sourceURL: URL(string: "https://source.example.test/1.jpg"),
            width: 1600,
            height: 1200,
            resID: "res-1"
        )
        api.uploadImageResponses = [.success(media)]
        await cache.storeDynamicFeed(
            DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20
        )
        let book = makeBook(1338, title: "测试书")
        let viewModel = PublishDynamicViewModel(requestIDGenerator: { "short-post-fixed" })
        viewModel.updateContent(" 发布正文 ")
        viewModel.toggleTopic("轻小说")
        await viewModel.addImages([makeImage()], api: api)
        viewModel.selectBook(book)
        let publishedItem = makeDynamic(1201, content: "发布正文")
        api.publishShortPostResponses = [.success(PublishedDynamic(dynamicID: 1201, item: publishedItem))]

        await viewModel.submit(api: api, cache: cache)

        let draft = try! XCTUnwrap(api.publishShortPostCalls.first)
        XCTAssertEqual(draft.title, "")
        XCTAssertEqual(draft.content, "发布正文")
        XCTAssertEqual(draft.topicTags, ["轻小说"])
        XCTAssertEqual(draft.requestID, "short-post-fixed")
        XCTAssertEqual(draft.mediaJSON, DynamicCommentMediaJSON.encode([media]))
        XCTAssertEqual(
            draft.quoteBook,
            DynamicPublishBook(
                bookID: 1338,
                title: "测试书",
                coverURL: URL(string: "https://img.example.test/cover-1338.png"),
                summary: "简介 1338"
            )
        )
        XCTAssertEqual(viewModel.publishedDynamic, PublishedDynamic(dynamicID: 1201, item: publishedItem))
        XCTAssertNil(viewModel.errorMessage)
        XCTAssertFalse(viewModel.isSending)

        let cached = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertNil(cached)
    }

    func testDefaultRequestIDUsesShortPostTimestampFormat() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.publishShortPostResponses = [
            .success(PublishedDynamic(dynamicID: 1, item: makeDynamic(1)))
        ]
        let viewModel = PublishDynamicViewModel()
        viewModel.updateContent("正文")

        await viewModel.submit(api: api, cache: cache)

        let requestID = try! XCTUnwrap(api.publishShortPostCalls.first?.requestID)
        XCTAssertTrue(requestID.hasPrefix("short-post-"), "request_id 应以 short-post- 开头: \(requestID)")
        let suffix = requestID.dropFirst("short-post-".count)
        XCTAssertFalse(suffix.isEmpty)
        XCTAssertTrue(suffix.allSatisfy(\.isNumber), "request_id 后缀应为时间戳数字: \(requestID)")
    }

    func testPublishFailureKeepsInputsAndRetrySucceeds() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let media = UploadedMedia(url: URL(string: "https://img.example.test/1.jpg")!)
        api.uploadImageResponses = [.success(media)]
        let book = makeBook(1338, title: "测试书")
        let viewModel = PublishDynamicViewModel(requestIDGenerator: { "short-post-retry" })
        viewModel.updateContent("保留的正文")
        viewModel.toggleTopic("推荐")
        await viewModel.addImages([makeImage()], api: api)
        let attachment = try! XCTUnwrap(viewModel.attachments.first)
        viewModel.selectBook(book)

        api.publishShortPostResponses = [
            .failure(APIError.network("offline")),
            .success(PublishedDynamic(dynamicID: 1201, item: makeDynamic(1201, content: "保留的正文")))
        ]

        await viewModel.submit(api: api, cache: cache)

        XCTAssertEqual(viewModel.errorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertNil(viewModel.publishedDynamic)
        XCTAssertEqual(viewModel.content, "保留的正文")
        XCTAssertEqual(viewModel.selectedTopics, ["推荐"])
        XCTAssertEqual(viewModel.attachments.first?.id, attachment.id)
        XCTAssertEqual(viewModel.attachments.first?.uploadedMedia, media)
        XCTAssertEqual(viewModel.linkedBook?.bookID, 1338)
        XCTAssertTrue(viewModel.canSubmit)

        await viewModel.submit(api: api, cache: cache)

        XCTAssertEqual(api.publishShortPostCalls.count, 2)
        XCTAssertEqual(api.publishShortPostCalls[1].content, "保留的正文")
        XCTAssertEqual(api.publishShortPostCalls[1].topicTags, ["推荐"])
        XCTAssertEqual(api.publishShortPostCalls[1].quoteBook?.bookID, 1338)
        XCTAssertEqual(api.publishShortPostCalls[1].mediaJSON, DynamicCommentMediaJSON.encode([media]))
        XCTAssertEqual(viewModel.publishedDynamic?.dynamicID, 1201)
        XCTAssertNil(viewModel.errorMessage)
    }

    func testPublishUnauthorizedKeepsDraftAndCallsHandler() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.publishShortPostResponses = [.failure(APIError.unauthorized)]
        let viewModel = PublishDynamicViewModel()
        viewModel.updateContent("正文")
        var unauthorizedCalled = false

        await viewModel.submit(api: api, cache: cache) {
            unauthorizedCalled = true
        }

        XCTAssertTrue(unauthorizedCalled)
        XCTAssertEqual(viewModel.errorMessage, "登录已失效，请重新登录")
        XCTAssertEqual(viewModel.content, "正文")
        XCTAssertFalse(viewModel.isSending)
        XCTAssertNil(viewModel.publishedDynamic)
    }

    func testFeedDeleteOwnDynamicCallsAPIAndRemovesItem() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let item = makeDynamic(1)
        api.dynamicFeedResponses = [.success(DynamicPage(items: [item], page: 1, hasMore: false))]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        await cache.storeDynamicDetail(item)

        viewModel.requestDelete(dynamicID: 1, viewerUID: 8)
        XCTAssertNil(viewModel.deleteRequest)

        viewModel.requestDelete(dynamicID: 1, viewerUID: 7)
        XCTAssertEqual(viewModel.deleteRequest, 1)

        await viewModel.confirmDelete(api: api, cache: cache)

        XCTAssertEqual(api.deleteDynamicCalls, [1])
        XCTAssertNil(viewModel.deleteRequest)
        XCTAssertFalse(viewModel.isDeleting)
        XCTAssertTrue(viewModel.items.isEmpty)
        let cachedDetail = await cache.dynamicDetail(for: 1)
        let cachedFeed = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertNil(cachedDetail)
        XCTAssertNil(cachedFeed)
    }

    func testFeedDeleteFailureKeepsItemAndShowsFeedback() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let item = makeDynamic(1)
        api.dynamicFeedResponses = [.success(DynamicPage(items: [item], page: 1, hasMore: false))]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        api.deleteDynamicResponses = [.failure(APIError.timeout)]
        viewModel.requestDelete(dynamicID: 1, viewerUID: 7)

        await viewModel.confirmDelete(api: api, cache: cache)

        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.interactions.feedbackMessage, "请求超时，请稍后重试")
        XCTAssertNil(viewModel.deleteRequest)
        XCTAssertFalse(viewModel.isDeleting)
    }

    func testFeedDeleteUnauthorizedCallsHandlerAndKeepsItem() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [.success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false))]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        api.deleteDynamicResponses = [.failure(APIError.unauthorized)]
        viewModel.requestDelete(dynamicID: 1, viewerUID: 7)
        var unauthorizedCalled = false

        await viewModel.confirmDelete(api: api, cache: cache) {
            unauthorizedCalled = true
        }

        XCTAssertTrue(unauthorizedCalled)
        XCTAssertEqual(viewModel.items.map(\.id), [1])
        XCTAssertEqual(viewModel.interactions.feedbackMessage, "登录已失效，请重新登录")
    }

    func testDetailDeleteRequiresOwnershipAndHandlesFailureAndSuccess() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        let item = makeDynamic(5, content: "详情")
        api.dynamicDetailResponses = [.success(item)]
        let viewModel = DynamicDetailViewModel(dynamicID: 5)
        await viewModel.loadIfNeeded(api: api, cache: cache)

        let notOwned = await viewModel.delete(viewerUID: 8, api: api, cache: cache)
        XCTAssertFalse(notOwned)
        XCTAssertTrue(api.deleteDynamicCalls.isEmpty)
        XCTAssertEqual(viewModel.deleteError, "只能删除自己的动态")
        viewModel.clearDeleteError()

        api.deleteDynamicResponses = [.failure(APIError.timeout)]
        let failed = await viewModel.delete(viewerUID: 7, api: api, cache: cache)
        XCTAssertFalse(failed)
        XCTAssertEqual(viewModel.deleteError, "请求超时，请稍后重试")
        XCTAssertNotNil(viewModel.item)
        XCTAssertFalse(viewModel.isDeleting)
        viewModel.clearDeleteError()

        await cache.storeDynamicFeed(
            DynamicPage(items: [item], page: 1, hasMore: false),
            for: .mixed,
            cursor: nil,
            page: 1,
            pageSize: 20
        )
        api.deleteDynamicResponses = [.success]
        let deleted = await viewModel.delete(viewerUID: 7, api: api, cache: cache)

        XCTAssertTrue(deleted)
        XCTAssertEqual(api.deleteDynamicCalls, [5, 5])
        XCTAssertNil(viewModel.item)
        XCTAssertNil(viewModel.deleteError)
        let cachedDetail = await cache.dynamicDetail(for: 5)
        let cachedFeed = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertNil(cachedDetail)
        XCTAssertNil(cachedFeed)
    }

    func testOwnershipRequiresMatchingNonZeroViewer() {
        let item = makeDynamic(1)
        XCTAssertTrue(item.isOwned(by: 7))
        XCTAssertFalse(item.isOwned(by: 8))
        XCTAssertFalse(item.isOwned(by: nil))
        XCTAssertFalse(item.isOwned(by: 0))
    }

    func testRefreshAfterPublishPrependsPublishedItemWhenServerPageIsStale() async {
        let api = FakeAPIClient()
        let cache = CommunityCache()
        api.dynamicFeedResponses = [
            .success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false)),
            .success(DynamicPage(items: [makeDynamic(1)], page: 1, hasMore: false))
        ]
        let viewModel = DynamicFeedViewModel()
        await viewModel.loadIfNeeded(api: api, cache: cache)
        let published = makeDynamic(9, content: "新动态")

        await viewModel.refreshAfterPublish(
            api: api,
            cache: cache,
            published: PublishedDynamic(dynamicID: 9, item: published)
        )

        XCTAssertEqual(viewModel.items.map(\.id), [9, 1])
        let cached = await cache.dynamicFeed(for: .mixed, cursor: nil, page: 1, pageSize: 20)
        XCTAssertEqual(cached?.items.map(\.id), [9, 1])
    }

    private func makeImage() -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8))
        return renderer.image { context in
            UIColor.systemBlue.setFill()
            context.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
        }
    }

    private func makeBook(_ id: Int, title: String) -> Book {
        Book(
            id: id,
            title: title,
            authorName: "作者\(id)",
            coverURL: URL(string: "https://img.example.test/cover-\(id).png"),
            summary: "简介 \(id)"
        )
    }
}
