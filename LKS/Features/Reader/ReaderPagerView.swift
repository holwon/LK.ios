import SwiftUI
import UIKit

enum ReaderChapterDirection: Sendable {
    case previous
    case next
}

enum ReaderTapZone: Equatable, Sendable {
    case previousPage
    case toggleChrome
    case nextPage

    static let leftFraction: CGFloat = 0.25
    static let rightFraction: CGFloat = 0.75

    static func zone(forX x: CGFloat, width: CGFloat) -> ReaderTapZone {
        guard width > 0 else {
            return .toggleChrome
        }
        let ratio = x / width
        if ratio < leftFraction {
            return .previousPage
        }
        if ratio > rightFraction {
            return .nextPage
        }
        return .toggleChrome
    }
}

struct ReaderPagerView: UIViewControllerRepresentable {
    let chapterID: Int
    let layoutVersion: Int
    let pages: [ReaderPage]
    let currentPageIndex: Int
    let settings: ReaderSettings
    let theme: ReaderTheme
    let pageMetrics: ReaderPageMetrics
    let canGoPreviousChapter: Bool
    let canGoNextChapter: Bool
    let imageCache: ImageCache?
    let paragraphs: [ReaderParagraphDescriptor]
    let hitFlash: ReaderHitFlash?
    let speechHighlight: ReadAloudSentence?
    let annotationHighlights: [AnnotationHighlight]
    let isSpread: Bool
    let onParagraphComment: (Int) -> Void
    let onAnnotationSelection: (NSRange) -> AnnotationSelection?
    let onAnnotationAction: (AnnotationSelection, ReaderAnnotationAction) -> Void
    let onAnnotationTap: (UUID) -> Void
    @Binding var isZoomed: Bool
    let onPageChanged: (Int) -> Void
    let onBoundary: (ReaderChapterDirection) -> Void
    let onToggleChrome: () -> Void

    func makeUIViewController(context: Context) -> ReaderPagerController {
        let controller = ReaderPagerController()
        controller.onPageChanged = onPageChanged
        controller.onBoundary = onBoundary
        controller.onToggleChrome = onToggleChrome
        controller.onParagraphComment = onParagraphComment
        controller.onAnnotationSelection = onAnnotationSelection
        controller.onAnnotationAction = onAnnotationAction
        controller.onAnnotationTap = onAnnotationTap
        controller.onZoomChanged = { isZoomed = $0 }
        controller.apply(
            chapterID: chapterID,
            layoutVersion: layoutVersion,
            pages: pages,
            currentPageIndex: currentPageIndex,
            settings: settings,
            theme: theme,
            pageMetrics: pageMetrics,
            canGoPreviousChapter: canGoPreviousChapter,
            canGoNextChapter: canGoNextChapter,
            imageCache: imageCache,
            paragraphs: paragraphs,
            hitFlash: hitFlash,
            speechHighlight: speechHighlight,
            annotationHighlights: annotationHighlights,
            isSpread: isSpread
        )
        return controller
    }

    func updateUIViewController(_ controller: ReaderPagerController, context: Context) {
        controller.onPageChanged = onPageChanged
        controller.onBoundary = onBoundary
        controller.onToggleChrome = onToggleChrome
        controller.onParagraphComment = onParagraphComment
        controller.onAnnotationSelection = onAnnotationSelection
        controller.onAnnotationAction = onAnnotationAction
        controller.onAnnotationTap = onAnnotationTap
        controller.onZoomChanged = { isZoomed = $0 }
        controller.apply(
            chapterID: chapterID,
            layoutVersion: layoutVersion,
            pages: pages,
            currentPageIndex: currentPageIndex,
            settings: settings,
            theme: theme,
            pageMetrics: pageMetrics,
            canGoPreviousChapter: canGoPreviousChapter,
            canGoNextChapter: canGoNextChapter,
            imageCache: imageCache,
            paragraphs: paragraphs,
            hitFlash: hitFlash,
            speechHighlight: speechHighlight,
            annotationHighlights: annotationHighlights,
            isSpread: isSpread
        )
    }
}

final class ReaderPagerController: UIPageViewController, UIGestureRecognizerDelegate {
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
    private var pageMetrics = ReaderPageMetrics.legacy
    private var imageCache: ImageCache?
    private var canGoPreviousChapter = false
    private var canGoNextChapter = false
    private var paragraphs: [ReaderParagraphDescriptor] = []
    private var hitFlash: ReaderHitFlash?
    private var speechHighlight: ReadAloudSentence?
    private var annotationHighlights: [AnnotationHighlight] = []
    private var isSpread = false
    private var displayedPageIndex = 0
    private var isAnimating = false
    private var zoomScale: CGFloat = 1
    private var zoomOffset: CGPoint = .zero
    private var pinchStartScale: CGFloat = 1
    private var panStartOffset: CGPoint = .zero
    private var panGesture: UIPanGestureRecognizer?
    private lazy var zoomResetButton: UIButton = {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.filled()
        config.title = "还原"
        config.baseBackgroundColor = UIColor.secondarySystemBackground.withAlphaComponent(0.92)
        config.baseForegroundColor = .label
        config.cornerStyle = .capsule
        config.contentInsets = NSDirectionalEdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12)
        button.configuration = config
        button.isHidden = true
        button.accessibilityIdentifier = "reader-zoom-reset"
        button.addTarget(self, action: #selector(resetZoom), for: .touchUpInside)
        return button
    }()

    var onPageChanged: ((Int) -> Void)?
    var onBoundary: ((ReaderChapterDirection) -> Void)?
    var onToggleChrome: (() -> Void)?
    var onParagraphComment: ((Int) -> Void)?
    var onAnnotationSelection: ((NSRange) -> AnnotationSelection?)?
    var onAnnotationAction: ((AnnotationSelection, ReaderAnnotationAction) -> Void)?
    var onAnnotationTap: ((UUID) -> Void)?
    var onZoomChanged: ((Bool) -> Void)?
    private var zoomedState = false
    private weak var tapGesture: UITapGestureRecognizer?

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
        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        tap.delegate = self
        tap.cancelsTouchesInView = false
        view.addGestureRecognizer(tap)
        tapGesture = tap

        let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
        pinch.delegate = self
        pinch.cancelsTouchesInView = false
        view.addGestureRecognizer(pinch)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.delegate = self
        pan.isEnabled = false
        pan.cancelsTouchesInView = false
        pan.minimumNumberOfTouches = 1
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        panGesture = pan

        view.addSubview(zoomResetButton)
        zoomResetButton.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            zoomResetButton.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            zoomResetButton.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16)
        ])
    }

    func apply(
        chapterID: Int,
        layoutVersion: Int,
        pages: [ReaderPage],
        currentPageIndex: Int,
        settings: ReaderSettings,
        theme: ReaderTheme,
        pageMetrics: ReaderPageMetrics,
        canGoPreviousChapter: Bool,
        canGoNextChapter: Bool,
        imageCache: ImageCache?,
        paragraphs: [ReaderParagraphDescriptor],
        hitFlash: ReaderHitFlash? = nil,
        speechHighlight: ReadAloudSentence? = nil,
        annotationHighlights: [AnnotationHighlight] = [],
        isSpread: Bool = false
    ) {
        let needsReload = self.chapterID != chapterID || self.layoutVersion != layoutVersion
        self.chapterID = chapterID
        self.layoutVersion = layoutVersion
        self.pages = pages
        self.settings = settings
        self.theme = theme
        self.pageMetrics = pageMetrics
        self.canGoPreviousChapter = canGoPreviousChapter
        self.canGoNextChapter = canGoNextChapter
        self.imageCache = imageCache
        self.paragraphs = paragraphs
        self.hitFlash = hitFlash
        self.speechHighlight = speechHighlight
        self.annotationHighlights = annotationHighlights
        self.isSpread = isSpread
        view.backgroundColor = theme.uiBackgroundColor
        view.accessibilityIdentifier = "reader-pager"

        guard !pages.isEmpty else {
            return
        }

        let target = min(max(0, currentPageIndex), pages.count - 1)
        let spreadTarget = isSpread ? AdaptiveLayoutMetrics.spreadIndex(forPageIndex: target) : target
        let previousSpread = isSpread ? AdaptiveLayoutMetrics.spreadIndex(forPageIndex: displayedPageIndex) : displayedPageIndex
        if needsReload || viewControllers?.isEmpty != false {
            displayedPageIndex = target
            resetZoom()
            setViewControllers(
                [makeViewController(for: .page(target))],
                direction: .forward,
                animated: false
            )
        } else if spreadTarget != previousSpread, !isAnimating {
            let direction: UIPageViewController.NavigationDirection =
                spreadTarget > previousSpread ? .forward : .reverse
            let animated = abs(spreadTarget - previousSpread) == 1 && !UIAccessibility.isReduceMotionEnabled
            displayedPageIndex = target
            resetZoom()
            setViewControllers(
                [makeViewController(for: .page(target))],
                direction: direction,
                animated: animated
            )
        } else {
            for controller in viewControllers ?? [] {
                guard let pageController = controller as? ReaderPageViewController else {
                    continue
                }
                pageController.updateLayout(
                    settings: settings,
                    theme: theme,
                    pageMetrics: pageMetrics
                )
                pageController.updateParagraphs(
                    paragraphs,
                    onParagraphComment: onParagraphComment
                )
                pageController.applyHitFlash(hitFlash)
                pageController.applySpeechHighlight(speechHighlight)
                pageController.applyAnnotationHighlights(annotationHighlights)
                pageController.updateCanGoNextChapter(canGoNextChapter)
            }
            for controller in viewControllers ?? [] {
                if let spread = controller as? ReaderSpreadPageViewController {
                    spread.updateLayout(
                        settings: settings,
                        theme: theme,
                        pageMetrics: pageMetrics
                    )
                    spread.updateCanGoNextChapter(canGoNextChapter)
                }
            }
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if let pop = navigationController?.interactivePopGestureRecognizer,
           let scrollPan = pagingScrollView?.panGestureRecognizer,
           scrollPan !== pop {
            scrollPan.require(toFail: pop)
        }
    }

    private var currentPageView: UIView? {
        viewControllers?.first?.view
    }

    private var pagingScrollView: UIScrollView? {
        view.subviews.compactMap { $0 as? UIScrollView }.first
    }

    @objc private func handlePinch(_ recognizer: UIPinchGestureRecognizer) {
        guard let pageView = currentPageView else {
            return
        }
        switch recognizer.state {
        case .began:
            pinchStartScale = zoomScale
        case .changed:
            let scale = min(max(pinchStartScale * recognizer.scale, 1), 4)
            zoomScale = scale
            if scale > 1.05 {
                panGesture?.isEnabled = true
                pagingScrollView?.isScrollEnabled = false
            }
            applyZoomTransform(to: pageView)
        case .ended, .cancelled, .failed:
            if zoomScale < 1.1 {
                resetZoom()
            } else {
                zoomResetButton.isHidden = false
                notifyZoomChanged()
            }
        default:
            break
        }
    }

    private func notifyZoomChanged() {
        let zoomed = zoomScale > 1.05
        guard zoomed != zoomedState else {
            return
        }
        zoomedState = zoomed
        DispatchQueue.main.async { [weak self] in
            self?.onZoomChanged?(zoomed)
        }
    }

    @objc private func handlePan(_ recognizer: UIPanGestureRecognizer) {
        guard zoomScale > 1, let pageView = currentPageView else {
            return
        }
        switch recognizer.state {
        case .began:
            panStartOffset = zoomOffset
        case .changed:
            let translation = recognizer.translation(in: view)
            zoomOffset = clampedOffset(
                CGPoint(
                    x: panStartOffset.x + translation.x,
                    y: panStartOffset.y + translation.y
                ),
                scale: zoomScale
            )
            applyZoomTransform(to: pageView)
        default:
            break
        }
    }

    private func applyZoomTransform(to pageView: UIView) {
        pageView.transform = CGAffineTransform(translationX: zoomOffset.x, y: zoomOffset.y)
            .scaledBy(x: zoomScale, y: zoomScale)
    }

    private func clampedOffset(_ offset: CGPoint, scale: CGFloat) -> CGPoint {
        let maxX = max(0, view.bounds.width * (scale - 1) / 2)
        let maxY = max(0, view.bounds.height * (scale - 1) / 2)
        return CGPoint(
            x: min(max(offset.x, -maxX), maxX),
            y: min(max(offset.y, -maxY), maxY)
        )
    }

    @objc private func resetZoom() {
        zoomScale = 1
        zoomOffset = .zero
        panStartOffset = .zero
        panGesture?.isEnabled = false
        pagingScrollView?.isScrollEnabled = true
        zoomResetButton.isHidden = true
        currentPageView?.transform = .identity
        notifyZoomChanged()
    }

    @objc private func handleTap(_ recognizer: UITapGestureRecognizer) {
        let width = view.bounds.width
        guard width > 0 else {
            return
        }
        let x = recognizer.location(in: view).x
        switch ReaderTapZone.zone(forX: x, width: width) {
        case .previousPage:
            turnPage(forward: false)
        case .nextPage:
            turnPage(forward: true)
        case .toggleChrome:
            onToggleChrome?()
        }
    }

    private func turnPage(forward: Bool) {
        guard !pages.isEmpty, !isAnimating, zoomScale <= 1.01 else {
            return
        }
        let step = isSpread ? 2 : 1
        let target = displayedPageIndex + (forward ? step : -step)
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
            if isSpread {
                let spreadIndex = AdaptiveLayoutMetrics.spreadIndex(forPageIndex: index)
                let indices = AdaptiveLayoutMetrics.pairedIndices(for: spreadIndex, pageCount: pages.count)
                guard let first = indices.first else {
                    return ReaderBoundaryPageViewController(
                        message: "正在排版…",
                        theme: theme,
                        direction: nil
                    )
                }
                return ReaderSpreadPageViewController(
                    indices: indices,
                    pages: pages,
                    settings: settings,
                    theme: theme,
                    pageMetrics: pageMetrics,
                    imageCache: imageCache,
                    paragraphs: paragraphs,
                    hitFlash: hitFlash,
                    speechHighlight: speechHighlight,
                    annotationHighlights: annotationHighlights,
                    canGoNextChapter: canGoNextChapter,
                    onParagraphComment: onParagraphComment,
                    onAnnotationSelection: onAnnotationSelection,
                    onAnnotationAction: onAnnotationAction,
                    onAnnotationTap: onAnnotationTap
                )
            }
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
                pageMetrics: pageMetrics,
                imageCache: imageCache,
                paragraphs: paragraphs,
                hitFlash: hitFlash,
                speechHighlight: speechHighlight,
                annotationHighlights: annotationHighlights,
                isLastPage: index == pages.count - 1,
                canGoNextChapter: canGoNextChapter,
                onParagraphComment: onParagraphComment
            )
            controller.onPreviousPage = { [weak self] in self?.turnPage(forward: false) }
            controller.onNextPage = { [weak self] in self?.turnPage(forward: true) }
            controller.onToggleChrome = { [weak self] in self?.onToggleChrome?() }
            controller.onAnnotationSelection = onAnnotationSelection
            controller.onAnnotationAction = onAnnotationAction
            controller.onAnnotationTap = onAnnotationTap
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

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldReceive touch: UITouch
    ) -> Bool {
        guard gestureRecognizer === tapGesture else {
            return true
        }
        var view = touch.view
        while let current = view {
            if current is ParagraphBadgeControl || current is UIButton {
                return false
            }
            view = current.superview
        }
        return true
    }

    private func item(for viewController: UIViewController) -> Item? {
        if let spread = viewController as? ReaderSpreadPageViewController,
           let first = spread.indices.first {
            return .page(first)
        }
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

final class ReaderPageViewController: UIViewController, UIGestureRecognizerDelegate {
    let pageIndex: Int
    var onPreviousPage: (() -> Void)?
    var onNextPage: (() -> Void)?
    var onToggleChrome: (() -> Void)?
    private let page: ReaderPage
    private var settings: ReaderSettings
    private var theme: ReaderTheme
    private var pageMetrics: ReaderPageMetrics
    private let imageCache: ImageCache?
    private let usesTextView: Bool
    private var paragraphs: [ReaderParagraphDescriptor]
    private var hitFlash: ReaderHitFlash?
    private var speechHighlight: ReadAloudSentence?
    private var annotationHighlights: [AnnotationHighlight] = []
    private var onParagraphComment: ((Int) -> Void)?
    fileprivate var onAnnotationSelection: ((NSRange) -> AnnotationSelection?)?
    fileprivate var onAnnotationAction: ((AnnotationSelection, ReaderAnnotationAction) -> Void)?
    fileprivate var onAnnotationTap: ((UUID) -> Void)?
    private let pageView = ReaderPageView()
    private let textPageView = ReaderTextPageView()
    private let isLastPage: Bool
    private var canGoNextChapter: Bool
    private var nextChapterButton: UIButton?

    init(
        page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme,
        pageMetrics: ReaderPageMetrics = .legacy,
        imageCache: ImageCache?,
        paragraphs: [ReaderParagraphDescriptor],
        hitFlash: ReaderHitFlash?,
        speechHighlight: ReadAloudSentence?,
        annotationHighlights: [AnnotationHighlight],
        isLastPage: Bool,
        canGoNextChapter: Bool,
        onParagraphComment: ((Int) -> Void)?
    ) {
        self.page = page
        pageIndex = page.index
        self.settings = settings
        self.theme = theme
        self.pageMetrics = pageMetrics
        self.imageCache = imageCache
        self.paragraphs = paragraphs
        self.hitFlash = hitFlash
        self.speechHighlight = speechHighlight
        self.annotationHighlights = annotationHighlights
        self.isLastPage = isLastPage
        self.canGoNextChapter = canGoNextChapter
        self.onParagraphComment = onParagraphComment
        usesTextView = page.images.isEmpty && !page.lines.isEmpty
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = theme.uiBackgroundColor
        let contentView: UIView
        if usesTextView {
            textPageView.frame = view.bounds
            textPageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            textPageView.onParagraphComment = onParagraphComment
            textPageView.configure(
                page: page,
                settings: settings,
                theme: theme,
                paragraphs: paragraphs,
                pageMetrics: pageMetrics
            )
            textPageView.applyHitFlash(hitFlash)
            textPageView.applySpeechHighlight(speechHighlight)
            textPageView.onAnnotationSelection = onAnnotationSelection
            textPageView.onAnnotationAction = onAnnotationAction
            textPageView.onAnnotationTap = onAnnotationTap
            textPageView.applyAnnotationHighlights(
                annotationHighlights.map { ($0.range, $0.color) },
                ids: annotationHighlights.map(\.id)
            )
            contentView = textPageView
        } else {
            pageView.frame = view.bounds
            pageView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            pageView.onParagraphComment = onParagraphComment
            pageView.configure(
                page: page,
                settings: settings,
                theme: theme,
                imageCache: imageCache,
                paragraphs: paragraphs,
                pageMetrics: pageMetrics
            )
            pageView.applyHitFlash(hitFlash)
            pageView.applySpeechHighlight(speechHighlight)
            contentView = pageView
        }
        if !usesTextView {
            contentView.accessibilityCustomActions = [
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
        }
        view.addSubview(contentView)
        updateNextChapterEntry()
    }

    func updateCanGoNextChapter(_ canGoNextChapter: Bool) {
        guard self.canGoNextChapter != canGoNextChapter else {
            return
        }
        self.canGoNextChapter = canGoNextChapter
        updateNextChapterEntry()
    }

    private func updateNextChapterEntry() {
        if isLastPage, canGoNextChapter {
            guard nextChapterButton == nil else {
                return
            }
            let button = UIButton(type: .system)
            var config = UIButton.Configuration.filled()
            config.title = "下一章"
            config.image = UIImage(systemName: "chevron.right")
            config.imagePlacement = .trailing
            config.imagePadding = 4
            config.baseBackgroundColor = theme.uiTextColor.withAlphaComponent(0.08)
            config.baseForegroundColor = theme.uiTextColor
            config.cornerStyle = .capsule
            config.contentInsets = NSDirectionalEdgeInsets(top: 8, leading: 14, bottom: 8, trailing: 12)
            button.configuration = config
            button.accessibilityIdentifier = "reader-next-chapter-entry"
            button.accessibilityLabel = "下一章"
            button.addTarget(self, action: #selector(handleNextChapter), for: .touchUpInside)
            view.addSubview(button)
            nextChapterButton = button
            view.setNeedsLayout()
        } else if let button = nextChapterButton {
            button.removeFromSuperview()
            nextChapterButton = nil
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        guard let button = nextChapterButton else {
            return
        }
        let bounds = view.bounds
        let maxWidth = max(44, bounds.width - 40)
        let fitting = button.sizeThatFits(CGSize(width: maxWidth, height: 44))
        let height = max(44, fitting.height)
        let width = min(maxWidth, max(96, fitting.width))
        let bottomInset = pageMetrics.bottom
        let y = bounds.height - bottomInset + max(0, (bottomInset - height) / 2)
        button.frame = CGRect(
            x: bounds.midX - width / 2,
            y: min(y, bounds.height - height - 2),
            width: width,
            height: height
        )
    }

    @objc private func handleNextChapter() {
        onNextPage?()
    }

    func updateLayout(
        settings: ReaderSettings,
        theme: ReaderTheme,
        pageMetrics: ReaderPageMetrics
    ) {
        guard self.settings != settings
            || self.theme != theme
            || self.pageMetrics != pageMetrics
        else {
            return
        }
        self.settings = settings
        self.theme = theme
        self.pageMetrics = pageMetrics
        view.backgroundColor = theme.uiBackgroundColor
        if usesTextView {
            textPageView.configure(
                page: page,
                settings: settings,
                theme: theme,
                paragraphs: paragraphs,
                pageMetrics: pageMetrics
            )
        } else {
            pageView.configure(
                page: page,
                settings: settings,
                theme: theme,
                imageCache: imageCache,
                paragraphs: paragraphs,
                pageMetrics: pageMetrics
            )
        }
        view.setNeedsLayout()
    }

    func updateParagraphs(
        _ paragraphs: [ReaderParagraphDescriptor],
        onParagraphComment: ((Int) -> Void)?
    ) {
        self.paragraphs = paragraphs
        self.onParagraphComment = onParagraphComment
        textPageView.onParagraphComment = onParagraphComment
        pageView.onParagraphComment = onParagraphComment
        textPageView.update(paragraphs: paragraphs)
        pageView.update(paragraphs: paragraphs)
    }

    func applyHitFlash(_ flash: ReaderHitFlash?) {
        guard hitFlash != flash else {
            return
        }
        hitFlash = flash
        textPageView.applyHitFlash(flash)
        pageView.applyHitFlash(flash)
    }

    func applySpeechHighlight(_ sentence: ReadAloudSentence?) {
        guard speechHighlight != sentence else {
            return
        }
        speechHighlight = sentence
        textPageView.applySpeechHighlight(sentence)
        pageView.applySpeechHighlight(sentence)
    }

    func applyAnnotationHighlights(_ highlights: [AnnotationHighlight]) {
        guard annotationHighlights != highlights else {
            return
        }
        annotationHighlights = highlights
        textPageView.onAnnotationSelection = onAnnotationSelection
        textPageView.onAnnotationAction = onAnnotationAction
        textPageView.onAnnotationTap = onAnnotationTap
        textPageView.applyAnnotationHighlights(
            highlights.map { ($0.range, $0.color) },
            ids: highlights.map(\.id)
        )
    }

}

final class ReaderSpreadPageViewController: UIViewController {
    private let stack = UIStackView()
    private var pageControllers: [ReaderPageViewController] = []
    let indices: [Int]
    private let onAnnotationTap: ((UUID) -> Void)?

    init(
        indices: [Int],
        pages: [ReaderPage],
        settings: ReaderSettings,
        theme: ReaderTheme,
        pageMetrics: ReaderPageMetrics,
        imageCache: ImageCache?,
        paragraphs: [ReaderParagraphDescriptor],
        hitFlash: ReaderHitFlash?,
        speechHighlight: ReadAloudSentence?,
        annotationHighlights: [AnnotationHighlight],
        canGoNextChapter: Bool,
        onParagraphComment: ((Int) -> Void)?,
        onAnnotationSelection: ((NSRange) -> AnnotationSelection?)?,
        onAnnotationAction: ((AnnotationSelection, ReaderAnnotationAction) -> Void)?,
        onAnnotationTap: ((UUID) -> Void)?
    ) {
        self.indices = indices
        self.onAnnotationTap = onAnnotationTap
        super.init(nibName: nil, bundle: nil)
        stack.axis = .horizontal
        stack.spacing = AdaptiveLayoutMetrics.spreadGutter
        stack.distribution = .fillEqually
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            stack.topAnchor.constraint(equalTo: view.topAnchor),
            stack.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
        for index in indices {
            guard pages.indices.contains(index) else { continue }
            let pageController = ReaderPageViewController(
                page: pages[index],
                settings: settings,
                theme: theme,
                pageMetrics: pageMetrics,
                imageCache: imageCache,
                paragraphs: paragraphs,
                hitFlash: hitFlash,
                speechHighlight: speechHighlight,
                annotationHighlights: annotationHighlights,
                isLastPage: index == pages.count - 1,
                canGoNextChapter: canGoNextChapter,
                onParagraphComment: onParagraphComment
            )
            pageController.onAnnotationSelection = onAnnotationSelection
            pageController.onAnnotationAction = onAnnotationAction
            pageController.onAnnotationTap = onAnnotationTap
            pageControllers.append(pageController)
            addChild(pageController)
            stack.addArrangedSubview(pageController.view)
            pageController.didMove(toParent: self)
        }
    }

    func updateLayout(
        settings: ReaderSettings,
        theme: ReaderTheme,
        pageMetrics: ReaderPageMetrics
    ) {
        for pageController in pageControllers {
            pageController.updateLayout(
                settings: settings,
                theme: theme,
                pageMetrics: pageMetrics
            )
        }
    }

    func updateCanGoNextChapter(_ canGoNextChapter: Bool) {
        for pageController in pageControllers {
            pageController.updateCanGoNextChapter(canGoNextChapter)
        }
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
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
