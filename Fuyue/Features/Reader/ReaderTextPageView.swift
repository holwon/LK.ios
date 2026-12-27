import SwiftUI
import UIKit

final class ReaderTextPageView: UIView {
    private let textView = UITextView()
    private var page: ReaderPage?
    private var settings = ReaderSettings()
    private var theme: ReaderTheme = .white

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        textView.backgroundColor = .clear
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = false
        textView.textContainer.lineFragmentPadding = 0
        textView.textContainerInset = .zero
        textView.dataDetectorTypes = []
        textView.adjustsFontForContentSizeCategory = false
        textView.textDragInteraction?.isEnabled = true
        addSubview(textView)
        textView.translatesAutoresizingMaskIntoConstraints = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(
        page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme
    ) {
        let needsReload = self.page != page || self.settings != settings || self.theme != theme
        self.page = page
        self.settings = settings
        self.theme = theme
        backgroundColor = theme.uiBackgroundColor
        textView.textColor = theme.uiTextColor
        guard needsReload else {
            return
        }
        textView.attributedText = Self.attributedText(for: page, settings: settings, theme: theme)
        textView.accessibilityLabel = page.text
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        let contentRect = bounds.inset(by: ReaderPageMetrics.contentInsets(for: settings.contentWidth))
        textView.frame = CGRect(
            x: contentRect.minX,
            y: contentRect.minY + min(page?.topOffset ?? 0, max(0, contentRect.height - 1)),
            width: contentRect.width,
            height: max(0, contentRect.height - (page?.topOffset ?? 0))
        )
    }

    static func attributedText(
        for page: ReaderPage,
        settings: ReaderSettings,
        theme: ReaderTheme
    ) -> NSAttributedString {
        let font = ReaderTypography.font(size: CGFloat(settings.fontSize))
        let baseLineHeight = ReaderTypography.lineHeight(settings: settings, font: font)
        let naturalLineHeight = CTFontGetAscent(font) + CTFontGetDescent(font) + CTFontGetLeading(font)
        let result = NSMutableAttributedString()
        for (index, line) in page.lines.enumerated() {
            let lineHeight = line.lineHeight ?? baseLineHeight
            let paragraph = NSMutableParagraphStyle()
            paragraph.lineSpacing = 0
            paragraph.paragraphSpacingBefore = 0
            paragraph.paragraphSpacing = max(0, lineHeight - naturalLineHeight)
            paragraph.lineBreakMode = .byWordWrapping
            paragraph.alignment = line.isJustified ? .justified : .left

            let attributed = NSMutableAttributedString(
                attributedString: ReaderTypography.attributedString(
                    line.text,
                    font: font,
                    emphasisRanges: line.emphasisRanges
                )
            )
            attributed.addAttributes(
                [
                    .paragraphStyle: paragraph,
                    .foregroundColor: theme.uiTextColor
                ],
                range: NSRange(location: 0, length: attributed.length)
            )
            if index < page.lines.count - 1 {
                attributed.append(NSAttributedString(string: "\n", attributes: [.paragraphStyle: paragraph]))
            }
            result.append(attributed)
        }
        return result
    }
}
