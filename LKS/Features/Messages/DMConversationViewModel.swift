import Foundation
import Observation

@MainActor
@Observable
final class DMConversationViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    enum ThreadStatePhase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let peerUID: Int
    let peerName: String
    let pageSize: Int

    private(set) var phase: Phase = .idle
    private(set) var messages: [DMMessage] = []
    private(set) var page = 0
    private(set) var hasMore = false
    private(set) var total: Int?
    private(set) var isLoadingMore = false
    private(set) var loadMoreErrorMessage: String?
    private(set) var hasLoaded = false

    private(set) var threadState: DMThreadState?
    private(set) var threadStatePhase: ThreadStatePhase = .idle
    private(set) var threadStateErrorMessage: String?

    private(set) var draft = ""
    private(set) var isSending = false
    private(set) var sendErrorMessage: String?
    private(set) var accountUID: Int?

    private var loadedAccountUID: Int?
    private var generation = 0
    private var nextLocalMessageID = -1

    init(peerUID: Int, peerName: String, pageSize: Int = 20) {
        self.peerUID = peerUID
        self.peerName = peerName
        self.pageSize = pageSize
    }

    var canSend: Bool {
        threadState?.canDM != false
    }

    var disabledReason: String? {
        guard let threadState, !threadState.canDM else {
            return nil
        }
        return threadState.resolvedDisabledReason
    }

    var canSubmitDraft: Bool {
        canSend && !isSending && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func configure(accountUID newUID: Int?) {
        if let loadedAccountUID, loadedAccountUID != newUID {
            resetContent()
            self.loadedAccountUID = nil
        }
        accountUID = newUID
    }

    func reset() {
        resetContent()
        accountUID = nil
        loadedAccountUID = nil
    }

    func updateDraft(_ text: String) {
        draft = text
        if sendErrorMessage != nil {
            sendErrorMessage = nil
        }
    }

    func open(
        api: any APIClient,
        cache: MessageCache,
        store: MessageUnreadStore,
        isLoggedIn: Bool,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        await loadIfNeeded(api: api, cache: cache, onUnauthorized: onUnauthorized)
        await markRead(api: api, store: store, isLoggedIn: isLoggedIn)
    }

    func loadIfNeeded(
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        prepareAccount()
        guard !hasLoaded, phase != .loading else {
            return
        }
        await loadThreadState(api: api, onUnauthorized: onUnauthorized)
        await loadMessages(api: api, cache: cache, forceRefresh: false, onUnauthorized: onUnauthorized)
    }

    func retry(
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        prepareAccount()
        if threadState == nil || threadStatePhase != .loaded {
            await loadThreadState(api: api, onUnauthorized: onUnauthorized)
        }
        await loadMessages(api: api, cache: cache, forceRefresh: false, onUnauthorized: onUnauthorized)
    }

    func retryThreadState(
        api: any APIClient,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        await loadThreadState(api: api, onUnauthorized: onUnauthorized)
    }

    func markRead(api: any APIClient, store: MessageUnreadStore, isLoggedIn: Bool) async {
        guard isLoggedIn else {
            return
        }
        await store.markCategoryRead(.dm, api: api, isLoggedIn: true)
    }

    func loadMoreMessages(
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard phase == .loaded, hasMore, !isLoadingMore else {
            return
        }
        let nextPage = max(page, 0) + 1
        let currentGeneration = generation
        isLoadingMore = true
        loadMoreErrorMessage = nil
        do {
            let result = try await fetchMessagePage(page: nextPage, api: api, cache: cache, forceRefresh: false)
            guard currentGeneration == generation else {
                return
            }
            let older = result.items.map { $0.resolvingMine(currentUID: accountUID) }
            messages = Self.merge(messages: messages, older: older)
            page = max(result.page, nextPage)
            hasMore = result.hasMore
            if let total = result.total {
                self.total = total
            }
            isLoadingMore = false
        } catch APIError.cancelled {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
        } catch APIError.unauthorized {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = error.userMessage
        } catch {
            guard currentGeneration == generation else {
                return
            }
            isLoadingMore = false
            loadMoreErrorMessage = "加载更早的消息失败，请重试"
        }
    }

    func retryLoadMoreMessages(
        api: any APIClient,
        cache: MessageCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        await loadMoreMessages(api: api, cache: cache, onUnauthorized: onUnauthorized)
    }

    func send(
        api: any APIClient,
        cache: MessageCache,
        isLoggedIn: Bool,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        guard isLoggedIn else {
            sendErrorMessage = "请先登录后再发送私信"
            return
        }
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            sendErrorMessage = "请输入私信内容"
            return
        }
        guard !isSending else {
            return
        }
        isSending = true
        sendErrorMessage = nil
        defer {
            isSending = false
        }
        if threadState == nil {
            await loadThreadState(api: api, onUnauthorized: onUnauthorized)
            if threadState == nil {
                sendErrorMessage = threadStateErrorMessage ?? "无法确认私信状态，请稍后重试"
                return
            }
        }
        if let state = threadState, !state.canDM {
            return
        }
        do {
            let returned = try await api.sendDM(peerUID: peerUID, content: text)
            let sent: DMMessage
            if let returned {
                sent = DMMessage(
                    id: returned.id,
                    conversationID: returned.conversationID,
                    senderUID: returned.senderUID > 0 ? returned.senderUID : (accountUID ?? 0),
                    content: returned.content.isEmpty ? text : returned.content,
                    time: returned.time ?? Date(),
                    isMine: true,
                    messageType: returned.messageType
                ).markingMine()
            } else {
                sent = DMMessage(
                    id: nextLocalMessageID,
                    conversationID: threadState?.conversationID,
                    senderUID: accountUID ?? 0,
                    content: text,
                    time: Date(),
                    isMine: true
                )
                nextLocalMessageID -= 1
            }
            if !messages.contains(where: { $0.id == sent.id }) {
                messages.append(sent)
                messages.sort(by: DMMappers.messageOrder)
            }
            draft = ""
            sendErrorMessage = nil
            let cacheAccount = accountUID ?? 0
            await cache.invalidateDMMessagePages(accountUID: cacheAccount, peerUID: peerUID)
            await cache.invalidateDMConversationPages(accountUID: cacheAccount)
        } catch APIError.cancelled {
        } catch APIError.unauthorized {
            sendErrorMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            sendErrorMessage = error.userMessage
        } catch {
            sendErrorMessage = "私信发送失败，请稍后重试"
        }
    }

    private func prepareAccount() {
        guard loadedAccountUID != accountUID else {
            return
        }
        resetContent()
        loadedAccountUID = accountUID
    }

    private func resetContent() {
        generation += 1
        phase = .idle
        messages = []
        page = 0
        hasMore = false
        total = nil
        isLoadingMore = false
        loadMoreErrorMessage = nil
        hasLoaded = false
        threadState = nil
        threadStatePhase = .idle
        threadStateErrorMessage = nil
        draft = ""
        isSending = false
        sendErrorMessage = nil
        nextLocalMessageID = -1
    }

    private func loadThreadState(
        api: any APIClient,
        onUnauthorized: @MainActor () async -> Void
    ) async {
        threadStatePhase = .loading
        threadStateErrorMessage = nil
        do {
            threadState = try await api.dmThreadState(peerUID: peerUID)
            threadStatePhase = .loaded
        } catch APIError.cancelled {
            threadStatePhase = threadState == nil ? .idle : .loaded
        } catch APIError.unauthorized {
            threadStatePhase = .failed(APIError.unauthorized.userMessage)
            threadStateErrorMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            threadStatePhase = .failed(error.userMessage)
            threadStateErrorMessage = error.userMessage
        } catch {
            threadStatePhase = .failed("私信状态加载失败，请稍后重试")
            threadStateErrorMessage = "私信状态加载失败，请稍后重试"
        }
    }

    private func loadMessages(
        api: any APIClient,
        cache: MessageCache,
        forceRefresh: Bool,
        onUnauthorized: @MainActor () async -> Void
    ) async {
        let currentGeneration = nextGeneration()
        phase = .loading
        loadMoreErrorMessage = nil
        do {
            let result = try await fetchMessagePage(page: 1, api: api, cache: cache, forceRefresh: forceRefresh)
            guard currentGeneration == generation else {
                return
            }
            let resolved = result.items
                .map { $0.resolvingMine(currentUID: accountUID) }
                .sorted(by: DMMappers.messageOrder)
            messages = resolved
            page = result.page
            hasMore = result.hasMore
            total = result.total
            phase = .loaded
            hasLoaded = true
            isLoadingMore = false
        } catch APIError.cancelled {
        } catch APIError.unauthorized {
            guard currentGeneration == generation else {
                return
            }
            phase = .failed(APIError.unauthorized.userMessage)
            await onUnauthorized()
        } catch let error as APIError {
            guard currentGeneration == generation else {
                return
            }
            phase = .failed(error.userMessage)
        } catch {
            guard currentGeneration == generation else {
                return
            }
            phase = .failed("消息加载失败，请稍后重试")
        }
    }

    private func fetchMessagePage(
        page: Int,
        api: any APIClient,
        cache: MessageCache,
        forceRefresh: Bool
    ) async throws -> DMMessagePage {
        let cacheAccount = accountUID ?? 0
        if !forceRefresh,
           let cached = await cache.dmMessagePage(
            accountUID: cacheAccount,
            peerUID: peerUID,
            page: page,
            pageSize: pageSize
           ) {
            return cached
        }
        let result = try await api.dmMessages(peerUID: peerUID, page: page, pageSize: pageSize)
        let normalized = DMMessagePage(
            items: result.items.sorted(by: DMMappers.messageOrder),
            page: result.page,
            hasMore: result.hasMore,
            total: result.total
        )
        await cache.storeDMMessagePage(
            normalized,
            accountUID: cacheAccount,
            peerUID: peerUID,
            page: page,
            pageSize: pageSize
        )
        return normalized
    }

    private func nextGeneration() -> Int {
        generation += 1
        return generation
    }

    private static func merge(messages: [DMMessage], older: [DMMessage]) -> [DMMessage] {
        var seen = Set(messages.map(\.id))
        var merged = messages
        for message in older where seen.insert(message.id).inserted {
            merged.append(message)
        }
        return merged.sorted(by: DMMappers.messageOrder)
    }
}
