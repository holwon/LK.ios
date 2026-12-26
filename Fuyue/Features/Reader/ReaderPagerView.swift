import SwiftUI
import UIKit

enum ReaderChapterDirection: Sendable {
    case previous
    case next
}

struct ReaderPagerView: UIViewControllerRepresentable {
    let chapterID: Int
    let layoutVersion: Int
    let pages: [ReaderPage]
    let currentPageIndex: Int
    let settings: ReaderSettings
    let theme: ReaderTheme
    let canGoPreviousChapter: Bool
    let canGoNextChapter: Bool
    let imageCache: ImageCache?
    let onPageChanged: (Int) -> Void
    let onBoundary: (ReaderChapterDirection) -> Void
    let onToggleChrome: () -> Void

    func makeUIViewController(context: Context) -> ReaderPagerController {
        let controller = ReaderPagerController()
        controller.onPageChanged = onPageChanged
        controller.onBoundary = onBoundary
        controller.onToggleChrome = onToggleChrome
        controller.apply(
            chapterID: chapterID,
            layoutVersion: layoutVersion,
            pages: pages,
            currentPageIndex: currentPageIndex,
            settings: settings,
            theme: theme,
            canGoPreviousChapter: canGoPreviousChapter,
            canGoNextChapter: canGoNextChapter,
            imageCache: imageCache
        )
        return controller
    }

    func updateUIViewController(_ controller: ReaderPagerController, context: Context) {
        controller.onPageChanged = onPageChanged
        controller.onBoundary = onBoundary
        controller.onToggleChrome = onToggleChrome
        controller.apply(
            chapterID: chapterID,
            layoutVersion: layoutVersion,
            pages: pages,
            currentPageIndex: currentPageIndex,
            settings: settings,
            theme: theme,
            canGoPreviousChapter: canGoPreviousChapter,
            canGoNextChapter: canGoNextChapter,
            imageCache: imageCache
        )
    }
}

final class ReaderPagerController: UIPageViewController {
    private enum Item: Hashable {
        case page(Int)
        case previousChapter
        case nextChapter
    }

    private var chapterID: Int?
    private var layoutVersion = -1
    private var pages: [ReaderPage] = []
    private var settings = ReaderSettings()
    private var theme: ReaderTheme = .white
    private var imageCache: ImageCache?
    private var canGoPreviousChapter = false
    private var canGoNextChapter = false
    private var displayedPageIndex = 0
    private var isAnimating = false

    var onPageChanged: ((Int) -> Void)?
    var onBoundary: ((ReaderChapterDirection) -> Void)?
    var onToggleChrome: (() -> Void)?

    init() {
        super.init(transitionStyle: .scroll, navigationOrientation: .horizontal, options: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        dataSource = self
        delegate = self
        view.backgroundColor = theme.uiBackgroundColor
        view.accessibilityIdentifier = "reader-pager"
        view.addGestureRecognizer(
            UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        )
    }

    func apply(
        chapterID: Int,
        layoutVersion: Int,
        pages: [ReaderPage],
        currentPageIndex: Int,
        settings: ReaderSettings,
        theme: ReaderTheme,
        canGoPreviousChapter: Bool,
        canGoNextChapter: Bool,
        imageCache: ImageCache?
    ) {
        let needsReload = self.chapterID != chapterID || self.layoutVersion != layoutVersion
        self.chapterID = chapterID
        self.layoutVersion = layoutVersion
        self.pages = pages
        self.settings = settings
        self.theme = theme
        self.canGoPreviousChapter = canGoPreviousChapter
        self.canGoNextChapter = canGoNextChapter
        self.imageCache = imageCache
        view.backgroundColor = theme.uiBackgroundColor
        view.accessibilityIdentifier = "reader-pager"

        guard !pages.isEmpty else {
            return
        }

        let target = min(max(0, currentPageIndex), pages.count - 1)
        if needsReload || viewControllers?.isEmpty != false {
            displayedPageIndex = target
            setViewControllers(
                [makeViewController(for: .page(target))],
                direction: .forward,
                animated: false
            )
        } else if target != displayedPageIndex, !isAnimating {
            let direction: UIPageViewController.NavigationDirection =
                target > displayedPageIndex ? .forward : .reverse
            let animated = abs(target - displayedPageIndex) == 1 && !UIAccessibility.isReduceMotionEnabled
            displayedPageIndex = target
            setViewControllers(
                [makeViewController(for: .page(target))],
                direction: direction,
                animated: animated
            )
        }
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let width = view.bounds.width
        guard width > 0 else {
            return
        }
        let x = recognizer.location(in: view).x
        if x < width * 0.3 {
            turnPage(forward: false)
        } else if x > width * 0.7 {
            turnPage(forward: true)
        } else {
            onToggleChrome?()
        }
    }

    private func turnPage(forward: Bool) {
        guard !pages.isEmpty, !isAnimating else {
            return
        }
        let target = forward ? displayedPageIndex + 1 : displayedPageIndex - 1
        if pages.indices.contains(target) {
            isAnimating = true
            displayedPageIndex = target
            setViewControllers(
                [makeViewController(for: .page(target))],
                direction: forward ? .forward : .reverse,
                animated: !UIAccessibility.isReduceMotionEnabled
            ) { [weak self] _ in
                self?.isAnimating = false
            }
            onPageChanged?(target)
        } else if forward, canGoNextChapter {
            onBoundary?(.next)
        } else if !forward, canGoPreviousChapter {
            onBoundary?(.previous)
        }
    }

    private func makeViewController(for item: Item) -> UIViewController {
        switch item {
        case .page(let index):
            guard pages.indices.contains(index) else {
                return ReaderBoundaryPageViewController(
                    message: "正在排版…",
                    theme: theme,
                    direction: nil
                )
            }
            let controller = ReaderPageViewController(
                page: pages[index],
                settings: settings,
                theme: theme,
                imageCache: imageCache
            )
            controller.onPreviousPage = { [weak self] in self?.turnPage(forward: false) }
            controller.onNextPage = { [weak self] in self?.turnPage(forward: true) }
            controller.onToggleChrome = { [weak self] in self?.onToggleChrome?() }
            return controller
        case .previousChapter:
            return ReaderBoundaryPageViewController(
                message: "正在进入上一章…",
                theme: theme,
                direction: .previous
            )
        case .nextChapter:
            return ReaderBoundaryPageViewController(
                message: "正在进入下一章…",
                theme: theme,
                direction: .next
            )
        }
    }

    private func item(for viewController: UIViewController) -> Item? {
        if let pageController = viewController as? ReaderPageViewController {
            return .page(pageController.pageIndex)
        }
        if let boundary = viewController as? ReaderBoundaryPageViewController,
           let direction = boundary.direction {
            return direction == .previous ? .previousChapter : .nextChapter
        }
        return nil
    }
}

extension ReaderPagerController: UIPageViewControllerDataSource {
    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerBefore viewController: UIViewController
    ) -> UIViewController? {
        guard let item = item(for: viewController) else {
            return nil
        }
        switch item {
        case .page(let index):
            if index > 0 {
                return makeViewController(for: .page(index - 1))
            }
            return canGoPreviousChapter ? makeViewController(for: .previousChapter) : nil
        case .previousChapter, .nextChapter:
            return nil
        }
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        viewControllerAfter viewController: UIViewController
    ) -> UIViewController? {
        guard let item = item(for: viewController) else {
            return nil
        }
        switch item {
        case .page(let index):
            if index + 1 < pages.count {
                return makeViewController(for: .page(index + 1))
            }
            return canGoNextChapter ? makeViewController(for: .nextChapter) : nil
        case .previousChapter, .nextChapter:
            return nil
        }
    }
}

extension ReaderPagerController: UIPageViewControllerDelegate {
    func pageViewController(
        _ pageViewController: UIPageViewController,
        willTransitionTo pendingViewControllers: [UIViewController]
    ) {
        isAnimating = true
    }

    func pageViewController(
        _ pageViewController: UIPageViewController,
        didFinishAnimating finished: Bool,
        previousViewControllers: [UIViewController],
        transitionCompleted completed: Bool
    ) {
        isAnimating = false
        guard completed,
              let current = pageViewController.viewControllers?.first,
              let item = item(for: current) else {
            return
        }
        switch item {
        case .page(let index):
            displayedPageIndex = index
            onPageChanged?(index)
        case .previousChapter:
            onBoundary?(.previous)
        case .nextChapter:
            onBoundary?(.next)
        }
    }
}

final class ReaderPageViewController: UIViewController {
    let pageIndex: Int
    var onPreviousPage: (() -> Void)?
    var onNextPage: (() -> Void)?
    var onToggleChrome: (() -> Void)?
    private let page: ReaderPage
    private let settings: ReaderSettings
    private let theme: ReaderTheme
    private let imageCache: ImageCache?
    private let pageView = ReaderPageView()

    init(
        page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme,
        imageCache: ImageCache?
    ) {
        self.page = page
        pageIndex = page.index
        self.settings = settings
        self.theme = theme
        self.imageCache = imageCache
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = theme.uiBackgroundColor
        pageView.frame = view.bounds
        pageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        pageView.configure(
            page: page,
            settings: settings,
            theme: theme,
            imageCache: imageCache
        )
        pageView.accessibilityCustomActions = [
            UIAccessibilityCustomAction(name: "上一页") { [weak self] _ in
                self?.onPreviousPage?()
                return self?.onPreviousPage != nil
            },
            UIAccessibilityCustomAction(name: "下一页") { [weak self] _ in
                self?.onNextPage?()
                return self?.onNextPage != nil
            },
            UIAccessibilityCustomAction(name: "显示或隐藏控制栏") { [weak self] _ in
                self?.onToggleChrome?()
                return self?.onToggleChrome != nil
            }
        ]
        view.addSubview(pageView)
    }
}

final class ReaderBoundaryPageViewController: UIViewController {
    let direction: ReaderChapterDirection?
    private let message: String
    private let theme: ReaderTheme

    init(message: String, theme: ReaderTheme, direction: ReaderChapterDirection?) {
        self.message = message
        self.theme = theme
        self.direction = direction
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = theme.uiBackgroundColor

        let spinner = UIActivityIndicatorView(style: .medium)
        spinner.startAnimating()

        let label = UILabel()
        label.text = message
        label.font = .preferredFont(forTextStyle: .body)
        label.textColor = theme.uiTextColor
        label.textAlignment = .center

        let stack = UIStackView(arrangedSubviews: [spinner, label])
        stack.axis = .vertical
        stack.alignment = .center
        stack.spacing = 12
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor)
        ])
    }
}
