import SwiftUI

struct LKSToast: View {
    let message: String
    var bottomPadding: CGFloat = LKSSpacing.lg

    var body: some View {
        Text(message)
            .font(LKSFont.captionMedium)
            .foregroundStyle(LKSColor.surface)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(LKSColor.onSurface.opacity(0.92), in: Capsule())
            .padding(.bottom, bottomPadding)
    }
}
