import SwiftUI
import UIKit

final class ParagraphBadgeControl: UIControl {
    let paragraphNo: Int
    private(set) var count: Int
    private(set) var visualSize = CGSize(width: 18, height: 18)

    private let capsule = UIView()
    private let label = UILabel()

    init(paragraphNo: Int, count: Int) {
        self.paragraphNo = paragraphNo
        self.count = max(0, count)
        super.init(frame: CGRect(
            x: 0,
            y: 0,
            width: ParagraphBadgeLayout.hitSize,
            height: ParagraphBadgeLayout.hitSize
        ))
        isAccessibilityElement = true
        accessibilityTraits = .button
        accessibilityIdentifier = "paragraph-badge-\(paragraphNo)"
        capsule.isUserInteractionEnabled = false
        capsule.backgroundColor = UIColor(LKSColor.primary)
        capsule.layer.cornerCurve = .continuous
        label.isUserInteractionEnabled = false
        label.textAlignment = .center
        label.textColor = UIColor(LKSColor.onPrimary)
        capsule.addSubview(label)
        addSubview(capsule)
        update(count: count)
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func update(count: Int) {
        self.count = max(0, count)
        label.text = self.count > 99 ? "99+" : "\(self.count)"
        accessibilityLabel = "段评 \(self.count) 条"
        label.font = Self.badgeFont()
        let textSize = label.sizeThatFits(CGSize(
            width: CGFloat.greatestFiniteMagnitude,
            height: CGFloat.greatestFiniteMagnitude
        ))
        visualSize = CGSize(
            width: max(18, ceil(textSize.width) + 10),
            height: max(18, ceil(textSize.height) + 2)
        )
        setNeedsLayout()
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: ParagraphBadgeLayout.hitSize, height: ParagraphBadgeLayout.hitSize)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        capsule.frame = CGRect(
            x: (bounds.width - visualSize.width) / 2,
            y: (bounds.height - visualSize.height) / 2,
            width: visualSize.width,
            height: visualSize.height
        )
        capsule.layer.cornerRadius = visualSize.height / 2
        label.frame = CGRect(x: 5, y: 0, width: visualSize.width - 10, height: visualSize.height)
    }

    private static func badgeFont() -> UIFont {
        let base = UIFont.systemFont(ofSize: 11, weight: .semibold)
        return UIFontMetrics(forTextStyle: .caption2).scaledFont(for: base, maximumPointSize: 20)
    }
}

struct ParagraphBadgeLabel: View {
    let count: Int

    var body: some View {
        Text(count > 99 ? "99+" : "\(count)")
            .font(.system(.caption2).weight(.semibold))
            .foregroundStyle(LKSColor.onPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, 5)
            .frame(minWidth: 18, minHeight: 18)
            .background(LKSColor.primary, in: Capsule())
    }
}

struct ParagraphBadgeButton: View {
    let count: Int
    let paragraphNo: Int
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ParagraphBadgeLabel(count: count)
                .frame(width: ParagraphBadgeLayout.hitSize, height: ParagraphBadgeLayout.hitSize)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("段评 \(count) 条")
        .accessibilityIdentifier("paragraph-badge-\(paragraphNo)")
    }
}
