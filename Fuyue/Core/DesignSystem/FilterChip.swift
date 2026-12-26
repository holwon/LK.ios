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
            HStack(spacing: FuyueSpacing.xs) {
                if isSelected, differentiateWithoutColor {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .bold))
                }
                Text(title)
                    .font(.system(.footnote).weight(.medium))
            }
            .foregroundStyle(isSelected ? FuyueColor.onPrimary : FuyueColor.onSurface)
            .padding(.horizontal, FuyueSpacing.md)
            .frame(minHeight: FuyueSize.chipHeight)
            .background(
                Capsule().fill(isSelected ? FuyueColor.primary : FuyueColor.surfaceContainer)
            )
            .overlay {
                if contrast == .increased {
                    Capsule().stroke(isSelected ? FuyueColor.primary : FuyueColor.onSurfaceVariant, lineWidth: 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityIdentifier(accessibilityIdentifier ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
