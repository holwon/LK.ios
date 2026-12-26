import SwiftUI

struct UnderlineTab: View {
    let title: String
    let isSelected: Bool
    var accessibilityLabel: String?
    var accessibilityIdentifier: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: FuyueSpacing.sm) {
                Text(title)
                    .font(isSelected ? FuyueFont.tab.weight(.semibold) : FuyueFont.tab)
                    .foregroundStyle(isSelected ? FuyueColor.primary : FuyueColor.onSurfaceVariant)
                Rectangle()
                    .fill(isSelected ? FuyueColor.primary : Color.clear)
                    .frame(height: 2)
            }
            .fixedSize()
            .frame(minHeight: FuyueSize.touchTarget, alignment: .bottom)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityIdentifier(accessibilityIdentifier ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
