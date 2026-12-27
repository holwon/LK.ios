import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String
    var systemImage: String = "books.vertical"

    var body: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)

            Text(title)
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)

            Text(message)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
