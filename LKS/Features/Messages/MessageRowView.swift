import SwiftUI

struct MessageRowView: View {
    let item: MessageItem
    let isLiked: Bool
    let isLiking: Bool
    let destination: AppRoute?
    var imageCache: ImageCache?
    let onUntargeted: () -> Void
    let onReply: () -> Void
    let onLike: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            if let destination {
                NavigationLink(value: destination) {
                    rowContent
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("message-row-\(item.id)")
            } else {
                Button(action: onUntargeted) {
                    rowContent
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("message-row-\(item.id)")
            }

            if item.supportsReply || item.supportsLike {
                actions
            }
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, LKSSpacing.md)
        .background(LKSColor.surface)
    }

    private var rowContent: some View {
        HStack(alignment: .top, spacing: LKSSpacing.md) {
            avatar
            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
                    Text(item.displaySourceName)
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.onSurface)
                        .lineLimit(1)
                    Spacer(minLength: LKSSpacing.sm)
                    if let time = CommentTimeFormatter.string(from: item.time) {
                        Text(time)
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    if item.unread {
                        Circle()
                            .fill(LKSColor.error)
                            .frame(width: 8, height: 8)
                            .accessibilityLabel("未读")
                    }
                }

                Text(item.title)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                if !item.content.isEmpty, item.content != item.title {
                    Text(item.content)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                if let quote = item.quoteText, !quote.isEmpty {
                    Text(quote)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .padding(.horizontal, LKSSpacing.sm)
                        .padding(.vertical, 6)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LKSColor.surfaceContainer,
                            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                        )
                }
            }
        }
        .contentShape(Rectangle())
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(LKSColor.surfaceContainer)
            if item.avatarURL != nil {
                CachedAsyncImage(url: item.avatarURL, cache: imageCache, contentMode: .fill)
                    .frame(width: 40, height: 40)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(width: 40, height: 40)
        .accessibilityHidden(true)
    }

    private var actions: some View {
        HStack(spacing: LKSSpacing.lg) {
            if item.supportsReply {
                Button(action: onReply) {
                    Label("回复", systemImage: "arrowshape.turn.up.left")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("message-reply-\(item.id)")
            }

            if item.supportsLike {
                Button(action: onLike) {
                    Label(isLiked ? "已赞" : "回赞", systemImage: isLiked ? "heart.fill" : "heart")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(isLiked ? LKSColor.primary : LKSColor.onSurfaceVariant)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isLiking)
                .accessibilityIdentifier("message-like-\(item.id)")
            }
            Spacer(minLength: 0)
        }
        .padding(.leading, 52)
    }
}
