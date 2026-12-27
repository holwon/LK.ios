import CoreGraphics

protocol ReaderLayoutEngine: Sendable {
    func paginate(document: ChapterDocument, settings: ReaderSettings, size: CGSize) -> [ReaderPage]
}
