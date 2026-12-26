import Foundation
import Observation

@MainActor
@Observable
final class RankViewModel {
    private(set) var selectedScene: RankScene = .weeklyHot
    private var sceneStates: [RankScene: BookListState] = [:]
    private let pageSize: Int

    init(pageSize: Int = 20) {
        self.pageSize = pageSize
    }

    var state: BookListState {
        sceneStates[selectedScene] ?? BookListState()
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

    func select(_ scene: RankScene, api: any APIClient) async {
        guard scene != selectedScene else {
            return
        }
        selectedScene = scene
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
        let scene = selectedScene
        var current = sceneStates[scene] ?? BookListState()
        guard !current.isLoading, current.hasNext, !current.books.isEmpty else {
            return
        }
        current.startLoading()
        sceneStates[scene] = current
        let pageNumber = current.nextPage

        do {
            let page = try await api.rankList(scene: scene, page: pageNumber, pageSize: pageSize)
            var updated = sceneStates[scene] ?? BookListState()
            updated.apply(page, requestedPage: pageNumber)
            sceneStates[scene] = updated
        } catch APIError.cancelled {
            var updated = sceneStates[scene] ?? BookListState()
            updated.cancelLoading()
            sceneStates[scene] = updated
        } catch {
            var updated = sceneStates[scene] ?? BookListState()
            updated.fail(userMessage(for: error))
            sceneStates[scene] = updated
        }
    }

    private func loadFirstPage(api: any APIClient) async {
        let scene = selectedScene
        var current = sceneStates[scene] ?? BookListState()
        guard !current.isLoading else {
            return
        }
        current.startLoading()
        sceneStates[scene] = current

        do {
            let page = try await api.rankList(scene: scene, page: 1, pageSize: pageSize)
            var updated = sceneStates[scene] ?? BookListState()
            updated.replace(with: page, requestedPage: 1)
            sceneStates[scene] = updated
        } catch APIError.cancelled {
            var updated = sceneStates[scene] ?? BookListState()
            updated.cancelLoading()
            sceneStates[scene] = updated
        } catch {
            var updated = sceneStates[scene] ?? BookListState()
            updated.fail(userMessage(for: error))
            sceneStates[scene] = updated
        }
    }
}
