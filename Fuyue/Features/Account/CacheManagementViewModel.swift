import Foundation
import Observation

@MainActor
@Observable
final class CacheManagementViewModel {
    private(set) var chapterStatistics = CacheStatistics()
    private(set) var imageStatistics = CacheStatistics()
    private(set) var isLoading = false
    private(set) var isClearing = false
    private(set) var feedback: String?
    private(set) var errorMessage: String?

    var totalBytes: Int {
        chapterStatistics.totalBytes + imageStatistics.totalBytes
    }

    var chapterCountText: String {
        "\(chapterStatistics.chapterCount) 章"
    }

    var imageCountText: String {
        "\(imageStatistics.imageCount) 张"
    }

    var chapterSizeText: String {
        Self.formatBytes(chapterStatistics.totalBytes)
    }

    var imageSizeText: String {
        Self.formatBytes(imageStatistics.totalBytes)
    }

    var totalSizeText: String {
        Self.formatBytes(totalBytes)
    }

    func load(chapterCache: ChapterCache, imageCache: ImageCache) async {
        isLoading = true
        do {
            chapterStatistics = try await chapterCache.statistics()
            imageStatistics = try await imageCache.statistics()
            errorMessage = nil
        } catch {
            errorMessage = "读取缓存信息失败"
        }
        isLoading = false
    }

    func clearAll(chapterCache: ChapterCache, imageCache: ImageCache) async {
        guard !isClearing else {
            return
        }
        isClearing = true
        feedback = nil
        do {
            try await chapterCache.clearAll()
            try await imageCache.clearAll()
            await load(chapterCache: chapterCache, imageCache: imageCache)
            feedback = "已清除全部缓存"
        } catch {
            await load(chapterCache: chapterCache, imageCache: imageCache)
            errorMessage = "清除缓存失败，请稍后重试"
        }
        isClearing = false
    }

    nonisolated static func formatBytes(_ bytes: Int) -> String {
        guard bytes > 0 else {
            return "0 MB"
        }
        let megabytes = Double(bytes) / 1_048_576
        if megabytes < 0.1 {
            return "<0.1 MB"
        }
        return String(format: "%.1f MB", megabytes)
    }
}
