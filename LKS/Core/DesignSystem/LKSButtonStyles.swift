import SwiftUI

struct LKSPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(LKSFont.button)
            .foregroundStyle(LKSColor.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: LKSSize.buttonHeight)
            .padding(.horizontal, LKSSpacing.xl)
            .background(LKSColor.primary.opacity(isEnabled ? 1 : 0.4), in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct LKSSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(LKSFont.button)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: LKSSize.buttonHeight)
            .padding(.horizontal, LKSSpacing.xl)
            .background(LKSColor.primaryContainer.opacity(isEnabled ? 1 : 0.5), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct LKSOutlineButtonStyle: ButtonStyle {
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(LKSFont.button)
            .foregroundStyle(LKSColor.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: LKSSize.buttonHeight)
            .padding(.horizontal, LKSSpacing.xl)
            .overlay {
                Capsule()
                    .stroke(LKSColor.outline, lineWidth: contrast == .increased ? 1.5 : 1)
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct LKSIconButtonStyle: ButtonStyle {
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(LKSColor.primary)
            .frame(width: LKSSize.iconButton, height: LKSSize.iconButton)
            .background(LKSColor.primaryContainer, in: Circle())
            .overlay {
                if contrast == .increased {
                    Circle().stroke(LKSColor.primary, lineWidth: 1)
                }
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
