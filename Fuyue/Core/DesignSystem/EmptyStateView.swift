import SwiftUI

struct EmptyStateView: View {
    let title: String
    let message: String
    var systemImage: String = "books.vertical"

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: systemImage)
                .font(.largeTitle)
                .foregroundStyle(.secondary)

            Text(title)
                .font(FuyueFont.sectionTitle)

            Text(message)
                .font(.subheadline)
                .foregroundStyle(FuyueColor.secondaryInk)
                .multilineTextAlignment(.center)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
