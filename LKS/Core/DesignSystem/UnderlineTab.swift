import SwiftUI

struct UnderlineTab: View {
    let title: String
    let isSelected: Bool
    var accessibilityLabel: String?
    var accessibilityIdentifier: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: LKSSpacing.sm) {
                Text(title)
                    .font(isSelected ? LKSFont.tab.weight(.semibold) : LKSFont.tab)
                    .foregroundStyle(isSelected ? LKSColor.primary : LKSColor.onSurfaceVariant)
                Rectangle()
                    .fill(isSelected ? LKSColor.primary : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize()
            .frame(minHeight: LKSSize.touchTarget, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityIdentifier(accessibilityIdentifier ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
