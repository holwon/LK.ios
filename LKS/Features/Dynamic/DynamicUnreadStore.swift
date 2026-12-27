import Foundation
import Observation

@MainActor
@Observable
final class DynamicUnreadStore {
    private(set) var unread = DynamicUnread.zero
    private(set) var isRefreshing = false

    var hasUnread: Bool {
        unread.hasUnread
    }

    func refresh(api: any APIClient, isLoggedIn: Bool) async {
        guard isLoggedIn else {
            unread = .zero
            return
        }
        guard !isRefreshing else {
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            unread = try await api.dynamicUnread()
        } catch APIError.cancelled {
        } catch {
            // Keep the last known unread state until the next refresh.
        }
    }

    func markOpened(
        api: any APIClient,
        isLoggedIn: Bool,
        tab: DynamicFeedTab,
        firstItem: DynamicItem?
    ) async {
        guard isLoggedIn else {
            return
        }
        unread = .zero
        do {
            try await api.markDynamicRead(
                tab: tab,
                lastReadDynamicID: firstItem?.id ?? 0,
                lastReadFeedTime: firstItem?.feedTimeText ?? ""
            )
        } catch {
            // Local red dot stays cleared; the next unread refresh reconciles with the server.
        }
    }

    func reset() {
        unread = .zero
    }
}
