import XCTest
@testable import LKS

@MainActor
final class DMConversationViewModelTests: XCTestCase {
    func testOpenLoadsThreadStateAndMessagesChronologicallyAndMarksRead() async {
        let api = FakeAPIClient()
        api.messageSummaryResponses = [
            .success(MessageSummary(unreadCount: 3, replyCount: 1, dmCount: 2))
        ]
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        let older = DMMessage(
            id: 1,
            conversationID: 501,
            senderUID: 7,
            content: "第一条",
            time: Date(timeIntervalSince1970: 1_000),
            isMine: false
        )
        let newer = DMMessage(
            id: 2,
            conversationID: 501,
            senderUID: 7,
            content: "第二条",
            time: Date(timeIntervalSince1970: 2_000),
            isMine: false
        )
        let mine = DMMessage(
            id: 3,
            conversationID: 501,
            senderUID: 42,
            content: "我发的",
            time: Date(timeIntervalSince1970: 3_000),
            isMine: false
        )
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [mine, newer, older], page: 1, hasMore: false, total: 3))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        await store.refresh(api: api, isLoggedIn: true)
        let viewModel = makeViewModel(accountUID: 42)

        await viewModel.open(api: api, cache: cache, store: store, isLoggedIn: true)

        XCTAssertEqual(api.dmThreadStateCalls, [77])
        XCTAssertEqual(api.dmMessageCalls, [FakeAPIClient.DMMessageCall(peerUID: 77, page: 1, pageSize: 20)])
        XCTAssertEqual(api.markDMReadCallCount, 1)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.messages.map(\.id), [1, 2, 3])
        XCTAssertEqual(viewModel.messages.map(\.isMine), [false, false, true])
        XCTAssertTrue(viewModel.canSend)
        XCTAssertNil(viewModel.disabledReason)
        XCTAssertNil(viewModel.threadStateErrorMessage)
        XCTAssertEqual(store.unreadCount(for: .dm), 0)
        XCTAssertEqual(store.totalUnread, 1)
        let cached = await cache.dmMessagePage(accountUID: 42, peerUID: 77, page: 1, pageSize: 20)
        XCTAssertEqual(cached?.items.map(\.id), [1, 2, 3])
    }

    func testThreadStateCanDMFalseShowsReasonDisablesSendAndBlocksSend() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: false, disabledReason: "对方已关闭私信", disabledReasonCode: "dm_closed", conversationID: 501))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        let viewModel = makeViewModel(accountUID: 42)

        await viewModel.open(api: api, cache: cache, store: store, isLoggedIn: true)
        viewModel.updateDraft("你好")

        XCTAssertFalse(viewModel.canSend)
        XCTAssertEqual(viewModel.disabledReason, "对方已关闭私信")
        XCTAssertFalse(viewModel.canSubmitDraft)

        await viewModel.send(api: api, cache: cache, isLoggedIn: true)

        XCTAssertTrue(api.sendDMCalls.isEmpty)
        XCTAssertEqual(viewModel.draft, "你好")
        XCTAssertFalse(viewModel.isSending)
    }

    func testThreadStateCanDMFalseWithoutReasonUsesFallback() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: false, disabledReason: nil, disabledReasonCode: nil, conversationID: nil))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let viewModel = makeViewModel(accountUID: 42)

        await viewModel.open(api: api, cache: MessageCache(), store: MessageUnreadStore(cache: MessageCache()), isLoggedIn: true)

        XCTAssertFalse(viewModel.canSend)
        XCTAssertEqual(viewModel.disabledReason, "对方暂时无法接收私信")
    }

    func testSendSuccessAppendsMessageClearsDraftAndInvalidatesDMCNCache() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(
                items: [DMMessage(id: 1, conversationID: 501, senderUID: 7, content: "旧消息", time: Date(timeIntervalSince1970: 1_000))],
                page: 1,
                hasMore: false,
                total: 1
            ))
        ]
        let sentTime = Date(timeIntervalSince1970: 5_000)
        api.sendDMResponses = [
            .success(DMMessage(id: 900, conversationID: 501, senderUID: 42, content: "你好", time: sentTime, isMine: true))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        let viewModel = makeViewModel(accountUID: 42)
        await viewModel.open(api: api, cache: cache, store: store, isLoggedIn: true)
        await cache.storeDMConversationPage(
            DMPage(items: [makeConversation(peerUID: 77, lastMessage: "旧消息")], page: 1, hasMore: false, total: 1),
            accountUID: 42,
            page: 1,
            pageSize: 20
        )
        viewModel.updateDraft("  你好  ")

        await viewModel.send(api: api, cache: cache, isLoggedIn: true)

        XCTAssertEqual(api.sendDMCalls, [FakeAPIClient.DMSendCall(peerUID: 77, content: "你好")])
        XCTAssertEqual(viewModel.draft, "")
        XCTAssertFalse(viewModel.isSending)
        XCTAssertNil(viewModel.sendErrorMessage)
        XCTAssertEqual(viewModel.messages.map(\.id), [1, 900])
        XCTAssertEqual(viewModel.messages.last?.isMine, true)
        XCTAssertEqual(viewModel.messages.last?.content, "你好")
        let cachedMessages = await cache.dmMessagePage(accountUID: 42, peerUID: 77, page: 1, pageSize: 20)
        let cachedConversations = await cache.dmConversationPage(accountUID: 42, page: 1, pageSize: 20)
        XCTAssertNil(cachedMessages, "发送成功后应清除该会话的 30 秒消息缓存")
        XCTAssertNil(cachedConversations, "发送成功后应清除会话列表缓存")
    }

    func testSendWithoutReturnedMessageFallsBackToLocalMessage() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [], page: 1, hasMore: false, total: 0))
        ]
        api.sendDMResponses = [.success(nil)]
        let cache = MessageCache()
        let viewModel = makeViewModel(accountUID: 42)
        await viewModel.open(api: api, cache: cache, store: MessageUnreadStore(cache: cache), isLoggedIn: true)
        viewModel.updateDraft("本地消息")

        await viewModel.send(api: api, cache: cache, isLoggedIn: true)

        XCTAssertEqual(viewModel.messages.count, 1)
        XCTAssertEqual(viewModel.messages.first?.content, "本地消息")
        XCTAssertEqual(viewModel.messages.first?.isMine, true)
        XCTAssertLessThan(viewModel.messages.first?.id ?? 0, 0)
        XCTAssertEqual(viewModel.draft, "")
        XCTAssertNil(viewModel.sendErrorMessage)
    }

    func testSendFailurePreservesInputAndRetrySucceeds() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [], page: 1, hasMore: false, total: 0))
        ]
        api.sendDMResponses = [
            .failure(APIError.network("断网")),
            .success(DMMessage(id: 901, conversationID: 501, senderUID: 42, content: "保留输入", time: Date(), isMine: true))
        ]
        let cache = MessageCache()
        let viewModel = makeViewModel(accountUID: 42)
        await viewModel.open(api: api, cache: cache, store: MessageUnreadStore(cache: cache), isLoggedIn: true)
        viewModel.updateDraft("保留输入")

        await viewModel.send(api: api, cache: cache, isLoggedIn: true)

        XCTAssertEqual(viewModel.draft, "保留输入")
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(viewModel.sendErrorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertFalse(viewModel.isSending)

        await viewModel.send(api: api, cache: cache, isLoggedIn: true)

        XCTAssertEqual(api.sendDMCalls.map(\.content), ["保留输入", "保留输入"])
        XCTAssertEqual(viewModel.draft, "")
        XCTAssertNil(viewModel.sendErrorMessage)
        XCTAssertEqual(viewModel.messages.map(\.id), [901])
    }

    func testSendUnauthorizedNotifiesSessionAndPreservesInput() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [], page: 1, hasMore: false, total: 0))
        ]
        api.sendDMResponses = [.failure(APIError.unauthorized)]
        let cache = MessageCache()
        let viewModel = makeViewModel(accountUID: 42)
        await viewModel.open(api: api, cache: cache, store: MessageUnreadStore(cache: cache), isLoggedIn: true)
        viewModel.updateDraft("需要重登")
        var expired = false

        await viewModel.send(
            api: api,
            cache: cache,
            isLoggedIn: true,
            onUnauthorized: { expired = true }
        )

        XCTAssertTrue(expired)
        XCTAssertEqual(viewModel.draft, "需要重登")
        XCTAssertEqual(viewModel.sendErrorMessage, APIError.unauthorized.userMessage)
        XCTAssertFalse(viewModel.isSending)
        XCTAssertTrue(viewModel.messages.isEmpty)
    }

    func testLoadMoreOlderMessagesPrependsSortsAndHandlesFailureRetry() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.dmMessageResponses = [
            .success(DMMessagePage(
                items: [
                    DMMessage(id: 20, senderUID: 7, content: "最新", time: Date(timeIntervalSince1970: 3_000)),
                    DMMessage(id: 19, senderUID: 7, content: "次新", time: Date(timeIntervalSince1970: 2_000))
                ],
                page: 1,
                hasMore: true,
                total: 3
            )),
            .failure(APIError.timeout),
            .success(DMMessagePage(
                items: [DMMessage(id: 11, senderUID: 7, content: "更早", time: Date(timeIntervalSince1970: 1_000))],
                page: 2,
                hasMore: false,
                total: 3
            ))
        ]
        let cache = MessageCache()
        let viewModel = makeViewModel(accountUID: 42)
        await viewModel.open(api: api, cache: cache, store: MessageUnreadStore(cache: cache), isLoggedIn: true)
        XCTAssertEqual(viewModel.messages.map(\.id), [19, 20])

        await viewModel.loadMoreMessages(api: api, cache: cache)
        XCTAssertEqual(viewModel.messages.map(\.id), [19, 20])
        XCTAssertEqual(viewModel.loadMoreErrorMessage, "请求超时，请稍后重试")
        XCTAssertFalse(viewModel.isLoadingMore)
        XCTAssertTrue(viewModel.hasMore)

        await viewModel.retryLoadMoreMessages(api: api, cache: cache)
        XCTAssertEqual(viewModel.messages.map(\.id), [11, 19, 20])
        XCTAssertNil(viewModel.loadMoreErrorMessage)
        XCTAssertFalse(viewModel.hasMore)
        XCTAssertEqual(api.dmMessageCalls.map(\.page), [1, 2, 2])

        await viewModel.loadMoreMessages(api: api, cache: cache)
        XCTAssertEqual(api.dmMessageCalls.count, 3)
    }

    func testLoadMessagesFailureShowsErrorAndRetryRecovers() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.dmMessageResponses = [
            .failure(APIError.network("断网")),
            .success(DMMessagePage(
                items: [DMMessage(id: 30, senderUID: 7, content: "恢复", time: Date(timeIntervalSince1970: 1_000))],
                page: 1,
                hasMore: false,
                total: 1
            ))
        ]
        let cache = MessageCache()
        let store = MessageUnreadStore(cache: cache)
        let viewModel = makeViewModel(accountUID: 42)

        await viewModel.open(api: api, cache: cache, store: store, isLoggedIn: true)
        XCTAssertEqual(viewModel.phase, .failed("网络连接失败，请检查网络后重试"))
        XCTAssertTrue(viewModel.messages.isEmpty)
        XCTAssertEqual(api.markDMReadCallCount, 1)

        await viewModel.retry(api: api, cache: cache)
        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.messages.map(\.id), [30])
        XCTAssertEqual(api.dmThreadStateCalls.count, 1)
    }

    func testThreadStateFailureShowsErrorAndSendRechecksBeforeSending() async {
        let api = FakeAPIClient()
        api.dmThreadStateResponses = [.failure(APIError.network("断网"))]
        api.dmMessageResponses = [
            .success(DMMessagePage(items: [], page: 1, hasMore: false, total: 0))
        ]
        let cache = MessageCache()
        let viewModel = makeViewModel(accountUID: 42)
        await viewModel.open(api: api, cache: cache, store: MessageUnreadStore(cache: cache), isLoggedIn: true)

        XCTAssertEqual(viewModel.phase, .loaded)
        XCTAssertEqual(viewModel.threadStateErrorMessage, "网络连接失败，请检查网络后重试")
        XCTAssertTrue(viewModel.canSend)
        viewModel.updateDraft("你好")

        api.dmThreadStateResponses = [
            .success(DMThreadState(canDM: true, disabledReason: nil, disabledReasonCode: nil, conversationID: 501))
        ]
        api.sendDMResponses = [
            .success(DMMessage(id: 950, conversationID: 501, senderUID: 42, content: "你好", time: Date(), isMine: true))
        ]
        await viewModel.send(api: api, cache: cache, isLoggedIn: true)

        XCTAssertEqual(api.dmThreadStateCalls, [77, 77])
        XCTAssertEqual(api.sendDMCalls.count, 1)
        XCTAssertEqual(viewModel.messages.map(\.id), [950])
        XCTAssertNil(viewModel.threadStateErrorMessage)
        XCTAssertEqual(viewModel.draft, "")
    }

    private func makeViewModel(accountUID: Int) -> DMConversationViewModel {
        let viewModel = DMConversationViewModel(peerUID: 77, peerName: "星野")
        viewModel.configure(accountUID: accountUID)
        return viewModel
    }
}
