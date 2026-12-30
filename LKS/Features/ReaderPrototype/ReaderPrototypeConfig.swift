import CoreGraphics
import Foundation

enum PrototypeTapLayout: String, CaseIterable, Sendable {
    case thirty = "30"
    case twentyFive = "25"
    case twenty = "20"

    var leftRatio: CGFloat {
        switch self {
        case .thirty: 0.30
        case .twentyFive: 0.25
        case .twenty: 0.20
        }
    }

    var centerRatio: CGFloat {
        switch self {
        case .thirty: 0.40
        case .twentyFive: 0.50
        case .twenty: 0.60
        }
    }

    var rightRatio: CGFloat { leftRatio }

    var label: String {
        switch self {
        case .thirty: "30 / 40 / 30"
        case .twentyFive: "25 / 50 / 25"
        case .twenty: "20 / 60 / 20"
        }
    }
}

enum PrototypeChromeLayout: String, CaseIterable, Sendable {
    case twoRowTopBottom
    case compactTopBottom
    case singleBottomPanel

    var label: String {
        switch self {
        case .twoRowTopBottom: "双行顶栏 + 底栏"
        case .compactTopBottom: "单行顶栏 + 底栏"
        case .singleBottomPanel: "单一底部面板"
        }
    }
}

enum PrototypeJumpStyle: String, CaseIterable, Sendable {
    case slider
    case grid
    case input

    var label: String {
        switch self {
        case .slider: "滑杆"
        case .grid: "页码网格"
        case .input: "输入页码"
        }
    }
}

enum PrototypeChapterEntry: String, CaseIterable, Sendable {
    case topBar
    case bottomPanel
    case boundaryOnly

    var label: String {
        switch self {
        case .topBar: "顶栏切章"
        case .bottomPanel: "底栏切章"
        case .boundaryOnly: "仅章末切章"
        }
    }
}

enum PrototypeSettingsEntry: String, CaseIterable, Sendable {
    case topBar
    case bottomPanel

    var label: String {
        switch self {
        case .topBar: "顶栏设置"
        case .bottomPanel: "底栏设置"
        }
    }
}

enum PrototypeReadingMode: String, CaseIterable, Sendable {
    case paged
    case scroll
}

struct ReaderPrototypeConfig: Equatable, Sendable {
    var tap: PrototypeTapLayout = .thirty
    var chrome: PrototypeChromeLayout = .twoRowTopBottom
    var jump: PrototypeJumpStyle = .slider
    var chapterEntry: PrototypeChapterEntry = .topBar
    var settingsEntry: PrototypeSettingsEntry = .topBar
    var mode: PrototypeReadingMode = .paged

    static func from(arguments: [String]) -> ReaderPrototypeConfig {
        var config = ReaderPrototypeConfig()
        if let raw = value(after: "-prototype-tap", in: arguments),
           let value = PrototypeTapLayout(rawValue: raw) {
            config.tap = value
        }
        if let raw = value(after: "-prototype-chrome", in: arguments),
           let value = PrototypeChromeLayout(rawValue: raw) {
            config.chrome = value
        }
        if let raw = value(after: "-prototype-jump", in: arguments),
           let value = PrototypeJumpStyle(rawValue: raw) {
            config.jump = value
        }
        if let raw = value(after: "-prototype-chapter", in: arguments),
           let value = PrototypeChapterEntry(rawValue: raw) {
            config.chapterEntry = value
        }
        if let raw = value(after: "-prototype-settings", in: arguments),
           let value = PrototypeSettingsEntry(rawValue: raw) {
            config.settingsEntry = value
        }
        if let raw = value(after: "-prototype-mode", in: arguments),
           let value = PrototypeReadingMode(rawValue: raw) {
            config.mode = value
        }
        return config
    }

    var summary: String {
        "tap=\(tap.rawValue);chrome=\(chrome.rawValue);jump=\(jump.rawValue);chapter=\(chapterEntry.rawValue);settings=\(settingsEntry.rawValue);mode=\(mode.rawValue)"
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1)
        else {
            return nil
        }
        return arguments[index + 1]
    }
}

struct PrototypeChapter: Identifiable, Equatable, Sendable {
    let id: Int
    let title: String
    let pages: [[String]]
}

struct PrototypeBook: Equatable, Sendable {
    let title: String
    let author: String
    let chapters: [PrototypeChapter]

    static let sample: PrototypeBook = {
        let paragraphs = [
            "清晨的光从窗沿慢慢移进来，落在书页边缘。远处的街道还没有完全醒来，只有零星的脚步声经过楼下。",
            "她把昨夜的笔记翻到新的一页，先写下日期，又停了一会儿。那些没有说完的话，似乎更适合留在空白处。",
            "风从半开的窗缝里进来，带着一点潮湿的草木气味。桌上的纸页轻轻动了一下，又安静下来。",
            "楼下的邮差按了两声铃，接着是门轴转动的声音。新的一天就这样开始了，没有谁特意宣布。",
            "她沿着熟悉的路线走到街角，面包店刚刚亮灯。玻璃柜里还空着大半，空气里已经有温热的麦香。",
            "路口的信号灯由红转绿。人群向前移动，又在下一个街角散开，像一条被城市轻轻折叠的河流。",
            "午后的图书馆很安静。高处的窗户把光切成几块，落在长桌上，也落在摊开的书脊上。",
            "她读到一段熟悉的句子，忽然想起很久以前也有人这样说过。记忆没有声音，却让纸面变得很重。",
            "傍晚时分，云层压得很低。第一滴雨落在台阶上，留下一个深色的小圆点，随后是第二个、第三个。",
            "咖啡馆的玻璃蒙上一层薄雾。有人用指尖画了一道弧线，又很快把它擦掉，继续低头看自己的书。",
            "夜里的城市把声音收得很小。她合上书，确认书签还夹在原处，然后关掉台灯，让房间慢慢暗下来。",
            "第二天醒来时，昨夜折起的那一页仍在手边。故事没有结束，只是暂时停在一个可以回来的地方。"
        ]

        let chapters = (1...3).map { chapterIndex in
            let pages = (0..<12).map { pageIndex in
                let offset = (chapterIndex * 3 + pageIndex) % paragraphs.count
                return (0..<3).map { paragraphIndex in
                    let text = paragraphs[(offset + paragraphIndex) % paragraphs.count]
                    return "\(chapterIndex) 章 · \(pageIndex + 1) 页　\(text)"
                }
            }
            return PrototypeChapter(
                id: chapterIndex,
                title: chapterIndex == 1 ? "第一章 窗边的光" : (chapterIndex == 2 ? "第二章 雨后的街" : "第三章 留在书签处"),
                pages: pages
            )
        }
        return PrototypeBook(
            title: "长夜读本",
            author: "原型示例",
            chapters: chapters
        )
    }()
}

enum PrototypeSheet: String, Identifiable, Sendable {
    case contents
    case settings
    case readAloud
    case search
    case volumeComments
    case paragraphComments
    case pageGrid
    case pageInput
    case annotations

    var id: String { rawValue }
}

enum PrototypeTapOutcome: Equatable, Sendable {
    case previousPage
    case toggleChrome
    case nextPage
    case none
}

struct ReaderPrototypeState: Equatable, Sendable {
    let config: ReaderPrototypeConfig
    let book: PrototypeBook
    var chapterIndex = 0
    var pageIndex = 0
    var isChromeVisible = true
    var isBookmarked = false
    var mode: PrototypeReadingMode
    var activeSheet: PrototypeSheet?
    var selectionMenuVisible = false
    var toastMessage: String?
    var pageInput = ""

    init(config: ReaderPrototypeConfig, book: PrototypeBook = .sample) {
        self.config = config
        self.book = book
        self.mode = config.mode
    }

    var chapter: PrototypeChapter {
        book.chapters[chapterIndex]
    }

    var pageCount: Int {
        chapter.pages.count
    }

    var pageNumberText: String {
        "第 \(pageIndex + 1) / \(pageCount) 页"
    }

    var chapterProgress: Double {
        guard pageCount > 1 else { return 0 }
        return Double(pageIndex) / Double(pageCount - 1)
    }

    var canGoPreviousChapter: Bool {
        chapterIndex > 0
    }

    var canGoNextChapter: Bool {
        chapterIndex + 1 < book.chapters.count
    }

    mutating func tap(x: CGFloat, width: CGFloat) -> PrototypeTapOutcome {
        guard width > 0 else { return .none }
        let normalized = min(max(x / width, 0), 1)
        if mode == .scroll {
            if normalized >= config.tap.leftRatio, normalized <= 1 - config.tap.rightRatio {
                toggleChrome()
                return .toggleChrome
            }
            return .none
        }
        if normalized < config.tap.leftRatio {
            return previousPage() ? .previousPage : .none
        }
        if normalized > 1 - config.tap.rightRatio {
            return nextPage() ? .nextPage : .none
        }
        toggleChrome()
        return .toggleChrome
    }

    mutating func toggleChrome() {
        isChromeVisible.toggle()
    }

    mutating func nextPage() -> Bool {
        guard pageIndex + 1 < pageCount else {
            if canGoNextChapter {
                chapterIndex += 1
                pageIndex = 0
                return true
            }
            return false
        }
        pageIndex += 1
        return true
    }

    mutating func previousPage() -> Bool {
        guard pageIndex > 0 else {
            if canGoPreviousChapter {
                chapterIndex -= 1
                pageIndex = pageCount - 1
                return true
            }
            return false
        }
        pageIndex -= 1
        return true
    }

    mutating func nextChapter() -> Bool {
        guard canGoNextChapter else { return false }
        chapterIndex += 1
        pageIndex = 0
        return true
    }

    mutating func previousChapter() -> Bool {
        guard canGoPreviousChapter else { return false }
        chapterIndex -= 1
        pageIndex = 0
        return true
    }

    mutating func goToPage(_ index: Int) {
        pageIndex = min(max(0, index), pageCount - 1)
    }

    mutating func toggleBookmark() {
        isBookmarked.toggle()
        toastMessage = isBookmarked ? "已添加书签" : "已取消书签"
    }

    mutating func showSelectionMenu() {
        selectionMenuVisible = true
    }

    mutating func dismissSelectionMenu() {
        selectionMenuVisible = false
    }

    mutating func open(_ sheet: PrototypeSheet) {
        activeSheet = sheet
    }

    mutating func closeSheet() {
        activeSheet = nil
        pageInput = ""
    }

    mutating func switchMode() {
        mode = mode == .paged ? .scroll : .paged
        isChromeVisible = true
    }

    mutating func setPageFromInput() -> Bool {
        guard let number = Int(pageInput.trimmingCharacters(in: .whitespacesAndNewlines)),
              (1...pageCount).contains(number)
        else {
            toastMessage = "请输入 1 到 \(pageCount) 之间的页码"
            return false
        }
        goToPage(number - 1)
        return true
    }
}
