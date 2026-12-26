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
            HStack(spacing: 4) {
                if isSelected, differentiateWithoutColor {
                    Image(systemName: "checkmark")
                        .font(.caption2.weight(.bold))
                }
                Text(title)
                    .font(.footnote.weight(.medium))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .foregroundStyle(isSelected ? .white : .primary)
            .background(
                Capsule().fill(isSelected ? FuyueColor.accent : Color(uiColor: .secondarySystemFill))
            )
            .overlay {
                if contrast == .increased {
                    Capsule().stroke(isSelected ? .primary : .secondary, lineWidth: isSelected ? 1.5 : 1)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel ?? title)
        .accessibilityIdentifier(accessibilityIdentifier ?? title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
