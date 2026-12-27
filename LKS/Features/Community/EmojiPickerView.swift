import SwiftUI

struct EmojiPickerView: View {
    let emojis: [CommentEmoji]
    let isLoading: Bool
    var imageCache: ImageCache?
    let onSelect: (CommentEmoji) -> Void
    let onRetry: () -> Void

    private let columns = [
        GridItem(.adaptive(minimum: LKSSize.touchTarget), spacing: LKSSpacing.xs)
    ]

    var body: some View {
        Group {
            if emojis.isEmpty {
                emptyOrLoading
            } else {
                LazyVGrid(columns: columns, spacing: LKSSpacing.xs) {
                    ForEach(Array(emojis.enumerated()), id: \.offset) { index, emoji in
                        Button {
                            onSelect(emoji)
                        } label: {
                            CachedAsyncImage(url: emoji.url, cache: imageCache, contentMode: .fit)
                                .frame(width: 36, height: 36)
                                .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("表情 \(emoji.code)")
                        .accessibilityIdentifier("comment-composer-emoji-\(index)")
                    }
                }
                .padding(LKSSpacing.sm)
            }
        }
        .background(
            LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
        )
        .accessibilityIdentifier("comment-composer-emoji-panel")
    }

    @ViewBuilder
    private var emptyOrLoading: some View {
        if isLoading {
            HStack(spacing: LKSSpacing.sm) {
                ProgressView()
                Text("正在加载表情…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
            .padding(LKSSpacing.md)
            .accessibilityIdentifier("comment-composer-emoji-loading")
        } else {
            VStack(spacing: LKSSpacing.xs) {
                Text("暂无可用表情")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .accessibilityIdentifier("comment-composer-emoji-empty")
                Button("重试") {
                    onRetry()
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("comment-composer-emoji-retry")
            }
            .frame(maxWidth: .infinity)
            .padding(LKSSpacing.md)
        }
    }
}
