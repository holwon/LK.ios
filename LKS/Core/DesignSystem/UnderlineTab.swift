import SwiftUI

struct UnderlineTab: View {
    let title: String
    let isSelected: Bool
    var accessibilityLabel: String?
    var accessibilityIdentifier: String?
    var badgeCount: Int = 0
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: LKSSpacing.sm) {
                HStack(spacing: 4) {
                    Text(title)
                        .font(isSelected ? LKSFont.tab.weight(.semibold) : LKSFont.tab)
                        .foregroundStyle(isSelected ? LKSColor.primary : LKSColor.onSurfaceVariant)
                    if badgeCount > 0 {
                        Text("\(badgeCount)")
                            .font(LKSFont.badge)
                            .foregroundStyle(isSelected ? LKSColor.primary : LKSColor.onSurfaceVariant)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(
                                isSelected ? LKSColor.primaryContainer : LKSColor.surfaceContainer,
                                in: Capsule()
                            )
                            .monospacedDigit()
                    }
                }
                Rectangle()
                    .fill(isSelected ? LKSColor.primary : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize()
            .frame(minHeight: LKSSize.touchTarget, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? (badgeCount > 0 ? "\(title)，\(badgeCount) 条未读" : title))
        .accessibilityIdentifier(accessibilityIdentifier ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
