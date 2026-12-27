import SwiftUI
import UIKit

@MainActor
protocol CommentRowViewModel: AnyObject {
    var bookID: Int { get }
    var emojiCatalog: [String: CommentEmoji] { get }
    var loadingReplyIDs: Set<Int> { get }
    var replyErrors: [Int: String] { get }
    func displayedReplies(for comment: Comment) -> [Comment]
    func canExpandReplies(for comment: Comment) -> Bool
    func expandReplies(for comment: Comment, api: any APIClient, cache: CommunityCache) async
    func retryReplies(for comment: Comment, api: any APIClient, cache: CommunityCache) async
    func toggleLike(
        comment: Comment,
        rootCommentID: Int,
        isGuest: Bool,
        api: any APIClient,
        cache: CommunityCache
    ) async
    func openReply(to comment: Comment, rootCommentID: Int, isGuest: Bool)
    func requestDelete(comment: Comment, rootCommentID: Int, isGuest: Bool)
    func showFeedback(_ message: String)
}

struct CommentRowView: View {
    let comment: Comment
    let viewModel: any CommentRowViewModel
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    var isReply = false
    var rootCommentID: Int = 0
    var isGuest: Bool = false
    var showsWebActions = true
    var linkContext: CommentLinkContext?
    var onReport: ((Comment, Int) -> Void)?

    @Environment(\.openURL) private var openURL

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
        .id("comment-\(comment.id)")
    }

    private var authorRoute: AppRoute? {
        comment.author.uid > 0 ? .userProfile(uid: comment.author.uid) : nil
    }

    private var avatar: some View {
        Group {
            if let authorRoute {
                NavigationLink(value: authorRoute) {
                    avatarCircle
                        .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget, alignment: .topLeading)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("comment-author-avatar-\(comment.id)")
            } else {
                avatarCircle
            }
        }
    }

    private var avatarCircle: some View {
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
            nicknameLabel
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

    @ViewBuilder
    private var nicknameLabel: some View {
        if let authorRoute {
            NavigationLink(value: authorRoute) {
                Text(displayNickname)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(1)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(isReply ? "comment-reply-row-\(comment.id)" : "comment-row-\(comment.id)")
        } else {
            Text(displayNickname)
                .font(LKSFont.bodyMedium)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(1)
                .accessibilityIdentifier(isReply ? "comment-reply-row-\(comment.id)" : "comment-row-\(comment.id)")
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
            likeButton
            replyButton
            Spacer(minLength: 0)
            actionMenu
        }
        .font(LKSFont.caption)
        .foregroundStyle(LKSColor.onSurfaceVariant)
        .monospacedDigit()
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
    }

    private var likeButton: some View {
        Button {
            Task {
                await viewModel.toggleLike(
                    comment: comment,
                    rootCommentID: resolvedRootID,
                    isGuest: isGuest,
                    api: api,
                    cache: cache
                )
            }
        } label: {
            HStack(spacing: LKSSpacing.xs) {
                Image(systemName: comment.liked ? "heart.fill" : "heart")
                    .foregroundStyle(comment.liked ? LKSColor.primary : LKSColor.onSurfaceVariant)
                Text("\(comment.likeCount)")
            }
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(
            comment.liked
                ? "取消点赞，当前 \(comment.likeCount) 个赞"
                : "点赞，当前 \(comment.likeCount) 个赞"
        )
        .accessibilityIdentifier("comment-like-\(comment.id)")
    }

    private var replyButton: some View {
        Button {
            viewModel.openReply(to: comment, rootCommentID: resolvedRootID, isGuest: isGuest)
        } label: {
            HStack(spacing: LKSSpacing.xs) {
                Image(systemName: "bubble.right")
                Text("\(comment.replyCount)")
            }
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("回复，共 \(comment.replyCount) 条回复")
        .accessibilityIdentifier("comment-reply-\(comment.id)")
    }

    private var actionMenu: some View {
        Menu {
            ForEach(
                CommentActions.available(
                    for: comment,
                    showsReport: onReport != nil,
                    showsWebActions: showsWebActions
                ),
                id: \.self
            ) { action in
                menuButton(for: action)
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("评论操作")
        .accessibilityIdentifier("comment-menu-\(comment.id)")
    }

    @ViewBuilder
    private func menuButton(for action: CommentAction) -> some View {
        switch action {
        case .reply:
            Button {
                viewModel.openReply(to: comment, rootCommentID: resolvedRootID, isGuest: isGuest)
            } label: {
                Label("回复", systemImage: "arrowshape.turn.up.left")
            }
            .accessibilityIdentifier("comment-action-reply-\(comment.id)")
        case .like:
            Button {
                Task {
                    await viewModel.toggleLike(
                        comment: comment,
                        rootCommentID: resolvedRootID,
                        isGuest: isGuest,
                        api: api,
                        cache: cache
                    )
                }
            } label: {
                Label(comment.liked ? "取消点赞" : "点赞", systemImage: comment.liked ? "heart.slash" : "heart")
            }
            .accessibilityIdentifier("comment-action-like-\(comment.id)")
        case .copyLink:
            Button {
                copyLink()
            } label: {
                Label("复制链接", systemImage: "link")
            }
            .accessibilityIdentifier("comment-action-copy-\(comment.id)")
        case .openWeb:
            Button {
                openInWeb()
            } label: {
                Label("在网页打开", systemImage: "safari")
            }
            .accessibilityIdentifier("comment-action-open-web-\(comment.id)")
        case .delete:
            Button(role: .destructive) {
                viewModel.requestDelete(comment: comment, rootCommentID: resolvedRootID, isGuest: isGuest)
            } label: {
                Label("删除", systemImage: "trash")
            }
            .accessibilityIdentifier("comment-action-delete-\(comment.id)")
        case .report:
            Button(role: .destructive) {
                onReport?(comment, resolvedRootID)
            } label: {
                Label("举报", systemImage: "exclamationmark.bubble")
            }
            .accessibilityIdentifier("comment-action-report-\(comment.id)")
        }
    }

    private var resolvedRootID: Int {
        if rootCommentID > 0 {
            return rootCommentID
        }
        if isReply, comment.rootCommentID > 0 {
            return comment.rootCommentID
        }
        return comment.id
    }

    private var resolvedLinkContext: CommentLinkContext {
        linkContext ?? .book(bookID: viewModel.bookID)
    }

    private func copyLink() {
        guard let url = CommentLink.webURL(
            context: resolvedLinkContext,
            comment: comment,
            rootCommentID: resolvedRootID
        ) else {
            return
        }
        UIPasteboard.general.string = url.absoluteString
        viewModel.showFeedback("已复制评论链接")
    }

    private func openInWeb() {
        guard let url = CommentLink.webURL(
            context: resolvedLinkContext,
            comment: comment,
            rootCommentID: resolvedRootID
        ) else {
            return
        }
        openURL(url)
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
                                isReply: true,
                                rootCommentID: resolvedRootID,
                                isGuest: isGuest,
                                showsWebActions: showsWebActions,
                                linkContext: linkContext,
                                onReport: onReport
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
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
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
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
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
