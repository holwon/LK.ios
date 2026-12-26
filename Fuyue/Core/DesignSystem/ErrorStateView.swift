import SwiftUI

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: FuyueSpacing.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(FuyueColor.onSurfaceVariant)

            Text("加载失败")
                .font(FuyueFont.headline)
                .foregroundStyle(FuyueColor.onSurface)

            Text(message)
                .font(FuyueFont.body)
                .foregroundStyle(FuyueColor.onSurfaceVariant)
                .multilineTextAlignment(.center)

            Button("重试", action: retry)
                .buttonStyle(FuyuePrimaryButtonStyle())
                .fixedSize()
                .padding(.top, FuyueSpacing.xs)
        }
        .padding(FuyueSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
