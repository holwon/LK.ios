import Foundation
import Observation

@MainActor
@Observable
final class DiscoverViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    private(set) var phase: Phase = .idle
    private(set) var books: [Book] = []

    private let pageSize = 20
    private var hasLoaded = false

    func loadIfNeeded(api: any APIClient) async {
        guard !hasLoaded else {
            return
        }
        await load(api: api)
    }

    func load(api: any APIClient) async {
        phase = .loading
        do {
            let page = try await api.homeFeed(channel: .hot, page: 1, pageSize: pageSize)
            books = page.books
            hasLoaded = true
            phase = .loaded
        } catch APIError.cancelled {
            return
        } catch let error as APIError {
            phase = .failed(error.userMessage)
        } catch {
            phase = .failed("加载失败，请稍后重试")
        }
    }

    func retry(api: any APIClient) async {
        await load(api: api)
    }
}
