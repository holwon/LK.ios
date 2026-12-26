import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String
    var systemImage: String = "books.vertical"

    var body: some View {
        VStack(spacing: FuyueSpacing.md) {
            Image(systemName: systemImage)
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(FuyueColor.onSurfaceVariant)

            Text(title)
                .font(FuyueFont.headline)
                .foregroundStyle(FuyueColor.onSurface)

            Text(message)
                .font(FuyueFont.body)
                .foregroundStyle(FuyueColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
        }
        .padding(FuyueSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
