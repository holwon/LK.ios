import SwiftUI

struct DynamicQuoteCard: View {
    let quote: QuoteDynamic
    var onOpen: (() -> Void)? = nil

    var body: some View {
        let content = VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: LKSSpacing.xs) {
                if !quote.authorName.isEmpty {
                    Text(quote.authorName)
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.onSurface)
                }
                if !quote.eventText.isEmpty {
                    Text(quote.eventText)
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                Spacer(minLength: 0)
            }
            Text(quote.displayText)
                .font(LKSFont.bodyMedium)
                .foregroundStyle(quote.unavailable ? LKSColor.onSurfaceVariant : LKSColor.onSurface)
                .lineLimit(3)
        }
        .padding(LKSSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LKSColor.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(LKSColor.outlineVariant, lineWidth: 1)
        )
        .contentShape(Rectangle())

        if let onOpen, !quote.unavailable {
            Button(action: onOpen) {
                content
            }
            .buttonStyle(.plain)
            .accessibilityLabel("引用动态：\(quote.displayText)")
            .accessibilityIdentifier("dynamic-quote-card-\(quote.id)")
        } else {
            content
                .accessibilityLabel("引用动态：\(quote.displayText)")
                .accessibilityIdentifier("dynamic-quote-card-\(quote.id)")
        }
    }
}
