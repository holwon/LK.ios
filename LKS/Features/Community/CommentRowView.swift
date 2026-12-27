import SwiftUI

struct CommentRowView: View {
    let comment: Comment
    let viewModel: BookCommentsViewModel
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    var isReply = false

    var body: some View {
        HStack(alignment: .top, spacing: LKSSpacing.md) {
            avatar
            VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                header
                if let stars = comment.ratingStars, stars > 0 {
                    ratingStars(stars)
                }
                if let replyTo = comment.replyToNickname, !replyTo.isEmpty {
                    Text("回复 @\(replyTo)")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.primary)
                }
                if !comment.content.isEmpty {
                    CommentTextView(
                        content: comment.content,
                        emojis: viewModel.emojiCatalog,
                        imageCache: imageCache
                    )
                }
                if !comment.media.isEmpty {
                    CommentImageGrid(media: comment.media, imageCache: imageCache)
                }
                metrics
                if !isReply {
                    repliesSection
                }
            }
        }
        .padding(.vertical, LKSSpacing.md)
    }

    private var avatar: some View {
        ZStack {
            Circle()
                .fill(LKSColor.surfaceContainer)
            if comment.author.avatarURL != nil {
                CachedAsyncImage(url: comment.author.avatarURL, cache: imageCache, contentMode: .fill)
                    .frame(width: 36, height: 36)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(width: 36, height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(displayNickname)的头像")
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
            Text(displayNickname)
                .font(LKSFont.bodyMedium)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(1)
                .accessibilityIdentifier(isReply ? "comment-reply-row-\(comment.id)" : "comment-row-\(comment.id)")
            if let level = comment.author.levelText {
                Text(level)
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.primary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(LKSColor.primaryContainer, in: Capsule())
            }
            Spacer(minLength: LKSSpacing.sm)
            if let time = CommentTimeFormatter.string(from: comment.publishedAt) {
                Text(time)
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
    }

    private func ratingStars(_ stars: Int) -> some View {
        HStack(spacing: 1) {
            ForEach(0..<5, id: \.self) { index in
                Image(systemName: index < stars ? "star.fill" : "star")
                    .font(LKSFont.badge)
                    .foregroundStyle(index < stars ? LKSColor.star : LKSColor.outline)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("评分 \(stars) 星")
    }

    private var metrics: some View {
        HStack(spacing: LKSSpacing.lg) {
            HStack(spacing: LKSSpacing.xs) {
                Image(systemName: comment.liked ? "heart.fill" : "heart")
                Text("\(comment.likeCount)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("点赞 \(comment.likeCount)")

            HStack(spacing: LKSSpacing.xs) {
                Image(systemName: "bubble.right")
                Text("\(comment.replyCount)")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("回复 \(comment.replyCount)")
        }
        .font(LKSFont.caption)
        .foregroundStyle(LKSColor.onSurfaceVariant)
        .monospacedDigit()
        .frame(minHeight: LKSSize.touchTarget, alignment: .leading)
    }

    @ViewBuilder
    private var repliesSection: some View {
        let replies = viewModel.displayedReplies(for: comment)
        let isLoading = viewModel.loadingReplyIDs.contains(comment.id)
        let errorMessage = viewModel.replyErrors[comment.id]
        if !replies.isEmpty || isLoading || errorMessage != nil || viewModel.canExpandReplies(for: comment) {
            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                if !replies.isEmpty {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(replies) { reply in
                            CommentRowView(
                                comment: reply,
                                viewModel: viewModel,
                                api: api,
                                cache: cache,
                                imageCache: imageCache,
                                isReply: true
                            )
                        }
                    }
                    .padding(.leading, LKSSpacing.sm)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill(LKSColor.outlineVariant)
                            .frame(width: 2)
                            .padding(.vertical, LKSSpacing.xs)
                    }
                }
                if isLoading {
                    HStack(spacing: LKSSpacing.sm) {
                        ProgressView()
                        Text("正在加载回复…")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    .frame(minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("comment-replies-loading-\(comment.id)")
                } else if let errorMessage {
                    HStack(spacing: LKSSpacing.sm) {
                        Text(errorMessage)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Button("重试") {
                            Task {
                                await viewModel.retryReplies(for: comment, api: api, cache: cache)
                            }
                        }
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .frame(minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("comment-replies-retry-\(comment.id)")
                    }
                } else if viewModel.canExpandReplies(for: comment) {
                    let total = max(comment.replyCount, comment.replies.count)
                    Button {
                        Task {
                            await viewModel.expandReplies(for: comment, api: api, cache: cache)
                        }
                    } label: {
                        Text("展开 \(total) 条回复")
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.primary)
                            .frame(minHeight: LKSSize.touchTarget, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("comment-expand-replies-\(comment.id)")
                }
            }
        }
    }

    private var displayNickname: String {
        let nickname = comment.author.nickname
        return nickname.isEmpty ? "匿名读者" : nickname
    }
}

enum CommentTimeFormatter {
    static func string(from date: Date?, now: Date = Date()) -> String? {
        guard let date else {
            return nil
        }
        let interval = now.timeIntervalSince(date)
        if interval < 60 {
            return "刚刚"
        }
        if interval < 3600 {
            return "\(Int(interval / 60)) 分钟前"
        }
        if interval < 86400 {
            return "\(Int(interval / 3600)) 小时前"
        }
        if interval < 7 * 86400 {
            return "\(Int(interval / 86400)) 天前"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
