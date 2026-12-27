import SwiftUI

struct FilterChip: View {
    let title: String
    let isSelected: Bool
    var accessibilityLabel: String?
    var accessibilityIdentifier: String?
    let action: () -> Void

    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Button(action: action) {
            HStack(spacing: LKSSpacing.xs) {
                if isSelected, differentiateWithoutColor {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                }
                Text(title)
                    .font(.system(.footnote).weight(.medium))
            }
            .foregroundStyle(isSelected ? LKSColor.onPrimary : LKSColor.onSurface)
            .padding(.horizontal, LKSSpacing.md)
            .frame(minHeight: LKSSize.chipHeight)
            .background(
                Capsule().fill(isSelected ? LKSColor.primary : LKSColor.surfaceContainer)
            )
            .overlay {
                if contrast == .increased {
                    Capsule().stroke(isSelected ? LKSColor.primary : LKSColor.onSurfaceVariant, lineWidth: 1)
                }
            }
            .frame(minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityIdentifier(accessibilityIdentifier ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
