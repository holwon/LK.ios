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
    let interactions = DynamicInteractionCoordinator()
    private(set) var item: DynamicItem?
    private(set) var phase: Phase = .idle
    private(set) var refreshError: String?
    private(set) var emojiCatalog: [String: CommentEmoji] = [:]
    private(set) var deleteError: String?
    private(set) var isDeleting = false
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

    func toggleLike(isGuest: Bool, api: any APIClient, cache: CommunityCache) async {
        guard let item else {
            return
        }
        await interactions.toggleLike(
            item: item,
            isGuest: isGuest,
            api: api,
            cache: cache,
            itemForID: { [weak self] id in self?.item?.id == id ? self?.item : nil },
            apply: { [weak self] updated in self?.applyInteraction(updated) }
        )
    }

    func toggleFavorite(isGuest: Bool, api: any APIClient, cache: CommunityCache) async {
        guard let item else {
            return
        }
        await interactions.toggleFavorite(
            item: item,
            isGuest: isGuest,
            api: api,
            cache: cache,
            itemForID: { [weak self] id in self?.item?.id == id ? self?.item : nil },
            apply: { [weak self] updated in self?.applyInteraction(updated) }
        )
    }

    func resumePendingInteraction(
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache
    ) async {
        await interactions.resumePendingAction(
            isGuest: isGuest,
            api: api,
            cache: cache,
            itemForID: { [weak self] id in self?.item?.id == id ? self?.item : nil },
            apply: { [weak self] updated in self?.applyInteraction(updated) }
        )
    }

    func reportTarget() -> ReportTarget? {
        guard let item else {
            return nil
        }
        return .dynamic(dynamicID: item.id, contentSnapshot: item.content)
    }

    func delete(
        viewerUID: Int?,
        api: any APIClient,
        cache: CommunityCache
    ) async -> Bool {
        guard let current = item else {
            return false
        }
        guard current.isOwned(by: viewerUID) else {
            deleteError = "只能删除自己的动态"
            return false
        }
        guard !isDeleting else {
            return false
        }
        isDeleting = true
        deleteError = nil
        do {
            try await api.deleteDynamic(dynamicID: current.id)
            isDeleting = false
            item = nil
            await cache.invalidateDynamic(dynamicID: current.id)
            return true
        } catch APIError.cancelled {
            isDeleting = false
            return false
        } catch APIError.unauthorized {
            isDeleting = false
            deleteError = APIError.unauthorized.userMessage
            return false
        } catch {
            isDeleting = false
            if let apiError = error as? APIError {
                deleteError = apiError.userMessage
            } else {
                deleteError = "删除失败，请稍后重试"
            }
            return false
        }
    }

    func clearDeleteError() {
        deleteError = nil
    }

    func applyRepostCount(_ dynamicID: Int? = nil) {
        guard let item, item.id == dynamicID || dynamicID == nil else {
            return
        }
        self.item = item.copy(repostCount: item.repostCount + 1)
    }

    func applyPoll(_ poll: DynamicPoll, cache: CommunityCache) {
        guard let item else {
            return
        }
        self.item = item.copy(poll: poll)
        Task {
            await cache.storeDynamicDetail(item.copy(poll: poll))
        }
    }

    func updateCommentCount(_ count: Int) {
        guard let item, item.commentCount != count else {
            return
        }
        self.item = item.copy(commentCount: count)
    }

    private func applyInteraction(_ updated: DynamicItem) {
        guard let current = item else {
            item = updated
            return
        }
        item = updated.copy(commentCount: current.commentCount)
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
