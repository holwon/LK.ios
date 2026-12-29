import Foundation

struct ReaderCatalogProgress: Equatable, Sendable {
    struct VolumeSummary: Identifiable, Equatable, Sendable {
        let id: Int
        let title: String
        let totalCount: Int
        let readCount: Int
        let lockedCount: Int
        let containsCurrentChapter: Bool
    }

    enum ChapterState: Equatable, Sendable {
        case current
        case read
        case locked(ChapterAccess)
        case unread
    }

    let bookID: Int
    let currentChapterID: Int?
    let completedChapterIDs: Set<Int>
    let visitedChapterIDs: Set<Int>
    let volumes: [Volume]
    private let chapterOrder: [Int: Int]
    private let currentChapterIndex: Int?

    init(
        bookID: Int,
        currentChapterID: Int?,
        completedKeys: [String],
        volumes: [Volume],
        visitedKeys: [String] = []
    ) {
        self.bookID = bookID
        self.currentChapterID = currentChapterID
        self.volumes = volumes
        let prefix = "\(bookID):"
        completedChapterIDs = Self.parseKeys(completedKeys, prefix: prefix)
        visitedChapterIDs = Self.parseKeys(visitedKeys, prefix: prefix)
        var order: [Int: Int] = [:]
        var index = 0
        for volume in volumes {
            for chapter in volume.chapters {
                order[chapter.id] = index
                index += 1
            }
        }
        chapterOrder = order
        currentChapterIndex = currentChapterID.flatMap { order[$0] }
    }

    var chapters: [ChapterSummary] {
        volumes.flatMap(\.chapters)
    }

    var totalChapterCount: Int {
        volumes.reduce(0) { $0 + $1.chapters.count }
    }

    var readChapterCount: Int {
        chapters.filter(isRead).count
    }

    var inferredReadChapterIDs: [Int] {
        guard let currentChapterIndex else {
            return []
        }
        return chapters.enumerated().compactMap { index, chapter in
            guard index < currentChapterIndex,
                  chapter.access.isReadable,
                  !completedChapterIDs.contains(chapter.id),
                  !visitedChapterIDs.contains(chapter.id)
            else {
                return nil
            }
            return chapter.id
        }
    }

    var progressFraction: Double {
        guard totalChapterCount > 0 else {
            return 0
        }
        return Double(readChapterCount) / Double(totalChapterCount)
    }

    var progressPercent: Int {
        Int((progressFraction * 100).rounded())
    }

    var currentChapter: ChapterSummary? {
        guard let currentChapterID else {
            return nil
        }
        return chapters.first { $0.id == currentChapterID }
    }

    var currentVolumeID: Int? {
        currentChapter?.volumeID
    }

    var currentVolumeTitle: String? {
        guard let currentVolumeID else {
            return nil
        }
        return volumes.first { $0.id == currentVolumeID }?.title
    }

    func state(for chapter: ChapterSummary) -> ChapterState {
        if chapter.id == currentChapterID {
            return .current
        }
        if !chapter.access.isReadable {
            return .locked(chapter.access)
        }
        if isRead(chapter) {
            return .read
        }
        return .unread
    }

    func summary(for volume: Volume) -> VolumeSummary {
        VolumeSummary(
            id: volume.id,
            title: volume.title,
            totalCount: volume.chapters.count,
            readCount: volume.chapters.filter(isRead).count,
            lockedCount: volume.chapters.filter { !$0.access.isReadable }.count,
            containsCurrentChapter: volume.chapters.contains { $0.id == currentChapterID }
        )
    }

    private func isRead(_ chapter: ChapterSummary) -> Bool {
        guard chapter.access.isReadable else {
            return false
        }
        if completedChapterIDs.contains(chapter.id) {
            return true
        }
        guard chapter.id != currentChapterID else {
            return false
        }
        if visitedChapterIDs.contains(chapter.id) {
            return true
        }
        if let currentChapterIndex,
           let index = chapterOrder[chapter.id],
           index < currentChapterIndex {
            return true
        }
        return false
    }

    private static func parseKeys(_ keys: [String], prefix: String) -> Set<Int> {
        var ids = Set<Int>()
        for key in keys where key.hasPrefix(prefix) {
            if let id = Int(key.dropFirst(prefix.count)) {
                ids.insert(id)
            }
        }
        return ids
    }
}
