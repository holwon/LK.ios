import Foundation
import Observation

@MainActor
@Observable
final class DynamicDetailViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let dynamicID: Int
    private(set) var item: DynamicItem?
    private(set) var phase: Phase = .idle
    private(set) var refreshError: String?
    private(set) var emojiCatalog: [String: CommentEmoji] = [:]
    private var generation = 0
    private var hasLoadedEmojiCatalog = false

    init(dynamicID: Int) {
        self.dynamicID = dynamicID
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        guard phase == .idle else {
            return
        }
        await load(api: api, cache: cache, forceRefresh: false)
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await load(api: api, cache: cache, forceRefresh: false)
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        await load(api: api, cache: cache, forceRefresh: true)
    }

    private func load(api: any APIClient, cache: CommunityCache, forceRefresh: Bool) async {
        generation += 1
        let current = generation
        phase = .loading
        refreshError = nil
        do {
            let loaded: DynamicItem
            if !forceRefresh, let cached = await cache.dynamicDetail(for: dynamicID) {
                loaded = cached
            } else {
                loaded = try await api.dynamicDetail(dynamicID: dynamicID)
                await cache.storeDynamicDetail(loaded)
            }
            guard current == generation else {
                return
            }
            item = loaded
            phase = .loaded
            if !hasLoadedEmojiCatalog {
                hasLoadedEmojiCatalog = true
                emojiCatalog = await DynamicEmojiCatalog.load(api: api, cache: cache)
            }
        } catch APIError.cancelled {
            guard current == generation else {
                return
            }
            phase = item == nil ? .idle : .loaded
        } catch {
            guard current == generation else {
                return
            }
            let message: String
            if let apiError = error as? APIError {
                message = apiError.userMessage
            } else {
                message = "动态详情加载失败，请稍后重试"
            }
            if item == nil {
                phase = .failed(message)
            } else {
                phase = .loaded
                refreshError = message
            }
        }
    }
}
