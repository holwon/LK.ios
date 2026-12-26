import SwiftUI

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text("加载失败")
                .font(FuyueFont.sectionTitle)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(FuyueColor.secondaryInk)
                .multilineTextAlignment(.center)

            Button("重试", action: retry)
                .buttonStyle(.borderedProminent)
                .tint(FuyueColor.accent)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
