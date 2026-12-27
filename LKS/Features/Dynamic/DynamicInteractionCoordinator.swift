import Foundation
import Observation

@MainActor
@Observable
final class DynamicInteractionCoordinator {
    enum Action: Equatable {
        case like(dynamicID: Int)
        case favorite(dynamicID: Int)
    }

    private(set) var showsLoginSheet = false
    private(set) var pendingAction: Action?
    private(set) var feedbackMessage: String?
    private var inFlightLikeIDs: Set<Int> = []
    private var inFlightFavoriteIDs: Set<Int> = []

    func toggleLike(
        item: DynamicItem,
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache,
        itemForID: @escaping @MainActor (Int) -> DynamicItem?,
        apply: @escaping @MainActor (DynamicItem) -> Void
    ) async {
        if isGuest {
            pendingAction = .like(dynamicID: item.id)
            showsLoginSheet = true
            return
        }
        guard inFlightLikeIDs.insert(item.id).inserted else {
            return
        }
        feedbackMessage = nil
        let previous = item
        let targetLiked = !previous.liked
        let optimisticCount = max(0, previous.likeCount + (targetLiked ? 1 : -1))
        let optimisticBase = itemForID(previous.id) ?? previous
        apply(optimisticBase.copy(likeCount: optimisticCount, liked: targetLiked))

        do {
            let result = try await api.toggleDynamicLike(dynamicID: previous.id, like: targetLiked)
            let latest = itemForID(previous.id) ?? previous
            apply(latest.copy(likeCount: result.likeCount ?? optimisticCount, liked: result.liked))
            inFlightLikeIDs.remove(previous.id)
            await cache.invalidateDynamic(dynamicID: previous.id)
        } catch APIError.cancelled {
            rollbackLike(previous, itemForID: itemForID, apply: apply)
        } catch APIError.unauthorized {
            rollbackLike(previous, itemForID: itemForID, apply: apply)
            pendingAction = .like(dynamicID: previous.id)
            showsLoginSheet = true
            feedbackMessage = APIError.unauthorized.userMessage
        } catch let error as APIError {
            rollbackLike(previous, itemForID: itemForID, apply: apply)
            feedbackMessage = error.userMessage
        } catch {
            rollbackLike(previous, itemForID: itemForID, apply: apply)
            feedbackMessage = "点赞失败，请稍后重试"
        }
    }

    func toggleFavorite(
        item: DynamicItem,
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache,
        itemForID: @escaping @MainActor (Int) -> DynamicItem?,
        apply: @escaping @MainActor (DynamicItem) -> Void
    ) async {
        if isGuest {
            pendingAction = .favorite(dynamicID: item.id)
            showsLoginSheet = true
            return
        }
        guard inFlightFavoriteIDs.insert(item.id).inserted else {
            return
        }
        feedbackMessage = nil
        let previous = item
        let targetFavorited = !previous.favorited
        let optimisticCount = max(0, previous.favoriteCount + (targetFavorited ? 1 : -1))
        let optimisticBase = itemForID(previous.id) ?? previous
        apply(optimisticBase.copy(favoriteCount: optimisticCount, favorited: targetFavorited))

        do {
            let result = try await api.toggleDynamicFavorite(dynamicID: previous.id, favorite: targetFavorited)
            let latest = itemForID(previous.id) ?? previous
            apply(latest.copy(favoriteCount: result.favoriteCount ?? optimisticCount, favorited: result.favorited))
            inFlightFavoriteIDs.remove(previous.id)
            await cache.invalidateDynamic(dynamicID: previous.id)
        } catch APIError.cancelled {
            rollbackFavorite(previous, itemForID: itemForID, apply: apply)
        } catch APIError.unauthorized {
            rollbackFavorite(previous, itemForID: itemForID, apply: apply)
            pendingAction = .favorite(dynamicID: previous.id)
            showsLoginSheet = true
            feedbackMessage = APIError.unauthorized.userMessage
        } catch let error as APIError {
            rollbackFavorite(previous, itemForID: itemForID, apply: apply)
            feedbackMessage = error.userMessage
        } catch {
            rollbackFavorite(previous, itemForID: itemForID, apply: apply)
            feedbackMessage = "收藏失败，请稍后重试"
        }
    }

    func dismissLogin(isAuthenticated: Bool) {
        showsLoginSheet = false
        if !isAuthenticated {
            pendingAction = nil
        }
    }

    func resumePendingAction(
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache,
        itemForID: @escaping @MainActor (Int) -> DynamicItem?,
        apply: @escaping @MainActor (DynamicItem) -> Void
    ) async {
        guard !isGuest, let action = pendingAction else {
            return
        }
        pendingAction = nil
        showsLoginSheet = false
        switch action {
        case .like(let dynamicID):
            guard let item = itemForID(dynamicID) else {
                return
            }
            await toggleLike(
                item: item,
                isGuest: false,
                api: api,
                cache: cache,
                itemForID: itemForID,
                apply: apply
            )
        case .favorite(let dynamicID):
            guard let item = itemForID(dynamicID) else {
                return
            }
            await toggleFavorite(
                item: item,
                isGuest: false,
                api: api,
                cache: cache,
                itemForID: itemForID,
                apply: apply
            )
        }
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    func showFeedback(_ message: String) {
        feedbackMessage = message
    }

    private func rollbackLike(
        _ previous: DynamicItem,
        itemForID: @MainActor (Int) -> DynamicItem?,
        apply: @MainActor (DynamicItem) -> Void
    ) {
        let latest = itemForID(previous.id) ?? previous
        apply(latest.copy(likeCount: previous.likeCount, liked: previous.liked))
        inFlightLikeIDs.remove(previous.id)
    }

    private func rollbackFavorite(
        _ previous: DynamicItem,
        itemForID: @MainActor (Int) -> DynamicItem?,
        apply: @MainActor (DynamicItem) -> Void
    ) {
        let latest = itemForID(previous.id) ?? previous
        apply(latest.copy(favoriteCount: previous.favoriteCount, favorited: previous.favorited))
        inFlightFavoriteIDs.remove(previous.id)
    }
}
