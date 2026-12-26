import XCTest
@testable import Fuyue

@MainActor
final class ReaderPageViewTests: XCTestCase {
    func testDrawsPaginatedPageWithoutCrashing() {
        let page = ReaderPage(
            index: 0,
            lines: [
                ReaderLine(text: "\u{3000}\u{3000}第一行测试文本", anchorRange: 0..<6),
                ReaderLine(text: "第二行测试文本", anchorRange: 6..<12)
            ],
            images: [],
            anchorRange: 0..<12,
            text: "第一行测试文本\n第二行测试文本"
        )
        let view = ReaderPageView()
        view.frame = CGRect(x: 0, y: 0, width: 375, height: 700)
        view.configure(page: page, settings: ReaderSettings(), theme: .white, imageCache: nil)

        let renderer = UIGraphicsImageRenderer(size: view.bounds.size)
        let image = renderer.image { _ in
            view.draw(view.bounds)
        }

        XCTAssertEqual(image.size, view.bounds.size)
    }
}
