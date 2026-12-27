import Foundation
import Observation

@MainActor
@Observable
final class DiscoverViewModel {
    private(set) var selectedChannel: HomeChannel = .hot
    private var channelStates: [HomeChannel: BookListState] = [:]
    private let pageSize: Int

    init(pageSize: Int = 20) {
        self.pageSize = pageSize
    }

    var state: BookListState {
        channelStates[selectedChannel] ?? BookListState()
    }

    var books: [Book] {
        state.books
    }

    var phase: BookListState.Phase {
        state.phase
    }

    var hasNext: Bool {
        state.hasNext
    }

    func loadIfNeeded(api: any APIClient) async {
        guard state.phase == .idle else {
            return
        }
        await loadFirstPage(api: api)
    }

    func select(_ channel: HomeChannel, api: any APIClient) async {
        guard channel != selectedChannel else {
            return
        }
        selectedChannel = channel
        switch state.phase {
        case .idle, .failed:
            await loadFirstPage(api: api)
        case .loading, .loaded:
            break
        }
    }

    func refresh(api: any APIClient) async {
        await loadFirstPage(api: api)
    }

    func retry(api: any APIClient) async {
        if state.books.isEmpty {
            await loadFirstPage(api: api)
        } else {
            await loadNextPage(api: api)
        }
    }

    func loadNextPage(api: any APIClient) async {
        let channel = selectedChannel
        var current = channelStates[channel] ?? BookListState()
        guard !current.isLoading, current.hasNext, !current.books.isEmpty else {
            return
        }
        current.startLoading()
        channelStates[channel] = current
        let pageNumber = current.nextPage

        do {
            let page = try await api.homeFeed(channel: channel, page: pageNumber, pageSize: pageSize)
            var updated = channelStates[channel] ?? BookListState()
            updated.apply(page, requestedPage: pageNumber)
            channelStates[channel] = updated
        } catch APIError.cancelled {
            var updated = channelStates[channel] ?? BookListState()
            updated.cancelLoading()
            channelStates[channel] = updated
        } catch {
            var updated = channelStates[channel] ?? BookListState()
            updated.fail(userMessage(for: error))
            channelStates[channel] = updated
        }
    }

    private func loadFirstPage(api: any APIClient) async {
        let channel = selectedChannel
        var current = channelStates[channel] ?? BookListState()
        guard !current.isLoading else {
            return
        }
        current.startLoading()
        channelStates[channel] = current

        do {
            let page = try await api.homeFeed(channel: channel, page: 1, pageSize: pageSize)
            var updated = channelStates[channel] ?? BookListState()
            updated.replace(with: page, requestedPage: 1)
            channelStates[channel] = updated
        } catch APIError.cancelled {
            var updated = channelStates[channel] ?? BookListState()
            updated.cancelLoading()
            channelStates[channel] = updated
        } catch {
            var updated = channelStates[channel] ?? BookListState()
            updated.fail(userMessage(for: error))
            channelStates[channel] = updated
        }
    }
}
