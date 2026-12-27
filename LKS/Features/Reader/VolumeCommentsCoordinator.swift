import Foundation
import Observation

@MainActor
@Observable
final class VolumeCommentsCoordinator {
    let bookID: Int
    private(set) var volumeID: Int?
    private(set) var volumeTitle: String = ""
    private(set) var currentViewModel: BookCommentsViewModel?
    private(set) var volumeTitles: [Int: String] = [:]
    private(set) var hasLoadedVolumeTitles = false
    private(set) var isLoadingVolumeTitles = false

    private var viewModels: [Int: BookCommentsViewModel] = [:]

    init(bookID: Int) {
        self.bookID = bookID
    }

    var displayTitle: String {
        let title = volumeTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        return title.isEmpty ? "本卷评论" : title
    }

    func selectVolume(_ volumeID: Int) {
        self.volumeID = volumeID
        currentViewModel = viewModel(for: volumeID)
        volumeTitle = volumeTitles[volumeID] ?? ""
    }

    func viewModel(for volumeID: Int) -> BookCommentsViewModel {
        if let existing = viewModels[volumeID] {
            return existing
        }
        let created = BookCommentsViewModel(bookID: bookID, scope: .volume(volumeID: volumeID))
        viewModels[volumeID] = created
        return created
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        guard let currentViewModel else {
            return
        }
        async let titlesLoaded: Void = loadVolumeTitlesIfNeeded(api: api)
        await currentViewModel.loadIfNeeded(api: api, cache: cache)
        await titlesLoaded
        if let volumeID {
            volumeTitle = volumeTitles[volumeID] ?? ""
        }
    }

    private func loadVolumeTitlesIfNeeded(api: any APIClient) async {
        guard !hasLoadedVolumeTitles, !isLoadingVolumeTitles else {
            return
        }
        isLoadingVolumeTitles = true
        defer { isLoadingVolumeTitles = false }
        var titles: [Int: String] = [:]
        var page = 1
        do {
            while page <= 20 {
                let response = try await api.bookVolumes(bookID: bookID, page: page, pageSize: 50)
                for volume in response.volumes {
                    titles[volume.id] = volume.title
                }
                guard response.hasNext else {
                    break
                }
                page += 1
            }
            volumeTitles = titles
            hasLoadedVolumeTitles = true
        } catch APIError.cancelled {
            return
        } catch {
            // Keep the fallback title and retry the volume list on the next open.
        }
    }
}
