import SwiftUI

struct FuyuePrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FuyueFont.button)
            .foregroundStyle(FuyueColor.onPrimary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: FuyueSize.buttonHeight)
            .padding(.horizontal, FuyueSpacing.xl)
            .background(FuyueColor.primary.opacity(isEnabled ? 1 : 0.4), in: Capsule())
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct FuyueSecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FuyueFont.button)
            .foregroundStyle(FuyueColor.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: FuyueSize.buttonHeight)
            .padding(.horizontal, FuyueSpacing.xl)
            .background(FuyueColor.primaryContainer.opacity(isEnabled ? 1 : 0.5), in: Capsule())
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

struct FuyueOutlineButtonStyle: ButtonStyle {
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(FuyueFont.button)
            .foregroundStyle(FuyueColor.primary)
            .frame(maxWidth: .infinity)
            .frame(minHeight: FuyueSize.buttonHeight)
            .padding(.horizontal, FuyueSpacing.xl)
            .overlay {
                Capsule()
                    .stroke(FuyueColor.outline, lineWidth: contrast == .increased ? 1.5 : 1)
            }
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct FuyueIconButtonStyle: ButtonStyle {
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(FuyueColor.primary)
            .frame(width: FuyueSize.iconButton, height: FuyueSize.iconButton)
            .background(FuyueColor.primaryContainer, in: Circle())
            .overlay {
                if contrast == .increased {
                    Circle().stroke(FuyueColor.primary, lineWidth: 1)
                }
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}
