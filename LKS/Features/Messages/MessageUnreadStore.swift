import Foundation
import Observation

@MainActor
@Observable
final class MessageUnreadStore {
    private(set) var summary: MessageSummary = .zero
    private(set) var isRefreshing = false
    let cache: MessageCache

    init(cache: MessageCache = MessageCache()) {
        self.cache = cache
    }

    var totalUnread: Int {
        summary.totalUnread
    }

    var hasUnread: Bool {
        totalUnread > 0
    }

    func unreadCount(for category: MessageCategory) -> Int {
        summary.unreadCount(for: category)
    }

    func refresh(api: any APIClient, isLoggedIn: Bool, force: Bool = false) async {
        guard isLoggedIn else {
            reset()
            await cache.clear()
            return
        }
        if !force, let cached = await cache.cachedSummary() {
            summary = cached
            return
        }
        guard !isRefreshing else {
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let latest = try await api.messageUnreadSummary()
            summary = latest
            await cache.storeSummary(latest)
        } catch APIError.cancelled {
        } catch {
            // Keep the last known unread state until the next refresh.
        }
    }

    func markCategoryRead(
        _ category: MessageCategory,
        api: any APIClient,
        isLoggedIn: Bool
    ) async {
        guard isLoggedIn else {
            return
        }
        let previous = summary
        let updated = previous.clearing(category)
        summary = updated
        await cache.storeSummary(updated)
        await cache.markCategoryRead(category)
        do {
            if category == .dm {
                try await api.markDMRead()
            } else {
                try await api.markMessagesRead(scope: .category(category))
            }
        } catch {
            // Local badge stays cleared; the next unread refresh reconciles with the server.
        }
    }

    func markAllRead(api: any APIClient, isLoggedIn: Bool) async {
        guard isLoggedIn else {
            return
        }
        summary = .zero
        await cache.storeSummary(.zero)
        await cache.markAllRead()
        do {
            try await api.markMessagesRead(scope: .all)
        } catch {
            // Local badges stay cleared; the next unread refresh reconciles with the server.
        }
        do {
            try await api.markDMRead()
        } catch {
            // Local badges stay cleared; the next unread refresh reconciles with the server.
        }
    }

    func reset() {
        summary = .zero
    }

    func signOut() async {
        summary = .zero
        await cache.clear()
    }
}
