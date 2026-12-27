import SwiftUI

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)

            Text("加载失败")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)

            Text(message)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)

            Button("重试", action: retry)
                .buttonStyle(LKSPrimaryButtonStyle())
                .fixedSize()
                .padding(.top, LKSSpacing.xs)
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
