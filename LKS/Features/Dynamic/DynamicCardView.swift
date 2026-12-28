import SwiftUI

struct DynamicAvatarView: View {
    let url: URL?
    var size: CGFloat = 40
    var cache: ImageCache?
    var accessibilityLabel: String = "头像"

    var body: some View {
        ZStack {
            Circle().fill(LKSColor.surface)
            if let url {
                CachedAsyncImage(url: url, cache: cache, contentMode: .fill)
                    .frame(width: size, height: size)
                    .clipShape(Circle())
            } else {
                Image(systemName: "person.fill")
                    .font(.system(size: size * 0.42))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(accessibilityLabel)
    }
}

struct DynamicAuthorHeader: View {
    let item: DynamicItem
    var identifierPrefix: String
    var avatarSize: CGFloat = 40
    var onDelete: (() -> Void)?
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        HStack(alignment: .center, spacing: LKSSpacing.sm) {
            if item.author.uid > 0 {
                NavigationLink(value: AppRoute.userProfile(uid: item.author.uid)) {
                    authorIdentity
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(item.author.displayName) 的头像和昵称，查看用户主页")
                .accessibilityIdentifier("\(identifierPrefix)-author")
            } else {
                authorIdentity
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            }
            Spacer(minLength: LKSSpacing.sm)
            if let time = CommentTimeFormatter.string(from: item.time) {
                Text(time)
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .accessibilityLabel("发布时间 \(time)")
            }
            if let onDelete {
                Menu {
                    Button(role: .destructive, action: onDelete) {
                        Label("删除动态", systemImage: "trash")
                    }
                    .accessibilityIdentifier("\(identifierPrefix)-delete")
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("动态操作")
                .accessibilityIdentifier("\(identifierPrefix)-menu")
            }
        }
    }

    private var authorIdentity: some View {
        HStack(spacing: LKSSpacing.sm) {
            DynamicAvatarView(
                url: item.author.avatarURL,
                size: avatarSize,
                cache: environment?.imageCache,
                accessibilityLabel: "\(item.author.displayName) 的头像"
            )
            VStack(alignment: .leading, spacing: 2) {
                Text(item.author.displayName)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(1)
                if let level = item.author.levelText {
                    Text(level)
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
            }
        }
    }
}

struct DynamicFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        layout(proposal: proposal, subviews: subviews).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let result = layout(
            proposal: ProposedViewSize(width: bounds.width, height: bounds.height),
            subviews: subviews
        )
        for (index, subview) in subviews.enumerated() where index < result.positions.count {
            let position = result.positions[index]
            subview.place(
                at: CGPoint(x: bounds.minX + position.x, y: bounds.minY + position.y),
                proposal: .unspecified
            )
        }
    }

    private func layout(
        proposal: ProposedViewSize,
        subviews: Subviews
    ) -> (size: CGSize, positions: [CGPoint]) {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var maxX: CGFloat = 0
        var positions: [CGPoint] = []

        for subview in subviews {
            let size = subview.sizeThatFits(.unspecified)
            if x > 0, x + size.width > maxWidth {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            positions.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            rowHeight = max(rowHeight, size.height)
            maxX = max(maxX, x - spacing)
        }
        return (CGSize(width: maxX, height: y + rowHeight), positions)
    }
}

struct DynamicTopicTagsView: View {
    let topics: [TopicTag]

    var body: some View {
        DynamicFlowLayout(spacing: 6) {
            ForEach(topics) { topic in
                Text("#\(topic.name)")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.primary)
                    .padding(.horizontal, LKSSpacing.sm)
                    .padding(.vertical, 5)
                    .background(LKSColor.primaryContainer, in: Capsule())
                    .accessibilityLabel("话题 \(topic.name)")
            }
        }
    }
}

struct DynamicImageGrid: View {
    let media: [DynamicMedia]
    var imageCache: ImageCache?
    var identifierPrefix: String = "dynamic-image"

    @State private var viewerIndex: Int?

    private let columns = [
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4),
        GridItem(.flexible(), spacing: 4)
    ]

    var body: some View {
        LazyVGrid(columns: columns, spacing: 4) {
            ForEach(Array(media.enumerated()), id: \.element.id) { index, item in
                Button {
                    viewerIndex = index
                } label: {
                    CachedAsyncImage(url: item.url, cache: imageCache, contentMode: .fill)
                        .frame(minWidth: 0, maxWidth: .infinity)
                        .aspectRatio(1, contentMode: .fit)
                        .background(LKSColor.surfaceContainer)
                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("动态图片 \(index + 1)，共 \(media.count) 张，轻点全屏查看")
                .accessibilityIdentifier("\(identifierPrefix)-\(index)")
            }
        }
        .fullScreenCover(item: Binding(
            get: { viewerIndex.map(ViewerSelection.init(index:)) },
            set: { viewerIndex = $0?.index }
        )) { selection in
            MediaImageViewer(
                items: media.map { MediaViewerItem(url: $0.url, width: $0.width, height: $0.height) },
                initialIndex: selection.index,
                imageCache: imageCache,
                labelPrefix: "动态图片",
                identifierPrefix: "dynamic-image"
            )
        }
    }

    private struct ViewerSelection: Identifiable {
        let index: Int
        var id: Int { index }
    }
}

struct DynamicBookCard: View {
    let book: DynamicBookReference
    var identifierPrefix: String = "dynamic-book"

    var body: some View {
        NavigationLink(value: AppRoute.bookDetail(bookID: book.bookID)) {
            HStack(spacing: LKSSpacing.md) {
                BookCoverView(url: book.coverURL)
                    .frame(width: 36)
                VStack(alignment: .leading, spacing: 2) {
                    Text("关联书籍")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Text(book.title.isEmpty ? "关联书籍" : book.title)
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.onSurface)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .padding(LKSSpacing.sm)
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .background(LKSColor.surface, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("关联书籍：\(book.title.isEmpty ? "未知书籍" : book.title)")
        .accessibilityIdentifier("\(identifierPrefix)-\(book.bookID)")
    }
}

struct DynamicInteractionBar: View {
    let item: DynamicItem
    var identifierPrefix: String = "dynamic"
    var onLike: (() -> Void)?
    var onFavorite: (() -> Void)?
    var commentLink: AppRoute?
    var onComment: (() -> Void)?
    var repostCount: Int? = nil
    var onRepost: (() -> Void)?

    var body: some View {
        HStack(spacing: LKSSpacing.lg) {
            actionView(
                systemImage: item.liked ? "heart.fill" : "heart",
                count: item.likeCount,
                label: "点赞",
                identifier: "\(identifierPrefix)-like",
                action: onLike
            )
            commentView
            actionView(
                systemImage: item.favorited ? "bookmark.fill" : "bookmark",
                count: item.favoriteCount,
                label: "收藏",
                identifier: "\(identifierPrefix)-favorite",
                action: onFavorite
            )
            if let onRepost {
                actionView(
                    systemImage: "arrow.2.squarepath",
                    count: repostCount ?? item.repostCount,
                    label: "转发",
                    identifier: "\(identifierPrefix)-repost",
                    action: onRepost
                )
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(LKSColor.onSurfaceVariant)
    }

    @ViewBuilder
    private func actionView(
        systemImage: String,
        count: Int,
        label: String,
        identifier: String,
        action: (() -> Void)?
    ) -> some View {
        let content = HStack(spacing: 4) {
            Image(systemName: systemImage)
                .font(.footnote.weight(.medium))
            Text("\(count)")
                .font(LKSFont.caption)
                .monospacedDigit()
        }
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)

        if let action {
            Button(action: action) {
                content.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(label) \(count)")
            .accessibilityIdentifier(identifier)
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("\(label) \(count)")
                .accessibilityIdentifier(identifier)
        }
    }

    @ViewBuilder
    private var commentView: some View {
        let content = HStack(spacing: 4) {
            Image(systemName: "bubble.left")
                .font(.footnote.weight(.medium))
            Text("\(item.commentCount)")
                .font(LKSFont.caption)
                .monospacedDigit()
        }
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)

        if let commentLink {
            NavigationLink(value: commentLink) {
                content.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("评论 \(item.commentCount)，查看动态详情")
            .accessibilityIdentifier("\(identifierPrefix)-comment")
        } else if let onComment {
            Button(action: onComment) {
                content.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("评论 \(item.commentCount)")
            .accessibilityIdentifier("\(identifierPrefix)-comment")
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("评论 \(item.commentCount)")
                .accessibilityIdentifier("\(identifierPrefix)-comment")
        }
    }
}

struct DynamicCardView: View {
    let item: DynamicItem
    var emojiCatalog: [String: CommentEmoji] = [:]
    var onLike: (() -> Void)?
    var onFavorite: (() -> Void)?
    var onDelete: (() -> Void)?
    var onOpenPoll: ((DynamicPoll) -> Void)?
    var onRepost: (() -> Void)?
    @Environment(AppEnvironment.self) private var environment: AppEnvironment?

    var body: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            DynamicAuthorHeader(
                item: item,
                identifierPrefix: "dynamic-\(item.id)",
                onDelete: onDelete
            )
            detailLink
            if !item.media.isEmpty {
                DynamicImageGrid(
                    media: item.media,
                    imageCache: environment?.imageCache,
                    identifierPrefix: "dynamic-\(item.id)-image"
                )
            }
            if !item.topics.isEmpty {
                DynamicTopicTagsView(topics: item.topics)
            }
            if let book = item.bookReference {
                DynamicBookCard(book: book, identifierPrefix: "dynamic-book-\(item.id)")
            }
            if let poll = item.poll {
                DynamicPollEntryRow(poll: poll) {
                    if let onOpenPoll {
                        onOpenPoll(poll)
                    }
                }
            }
            if let quote = item.quoteDynamic {
                DynamicQuoteCard(quote: quote) {
                    guard !quote.unavailable else { return }
                }
            }
            DynamicInteractionBar(
                item: item,
                identifierPrefix: "dynamic-\(item.id)",
                onLike: onLike,
                onFavorite: onFavorite,
                commentLink: AppRoute.dynamicDetail(dynamicID: item.id),
                onRepost: onRepost
            )
        }
        .padding(LKSSpacing.lg)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
    }

    private var detailLink: some View {
        NavigationLink(value: AppRoute.dynamicDetail(dynamicID: item.id)) {
            VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                if !item.title.isEmpty, item.title != item.content {
                    Text(item.title)
                        .font(LKSFont.headline)
                        .foregroundStyle(LKSColor.onSurface)
                        .multilineTextAlignment(.leading)
                }
                if !item.content.isEmpty {
                    CommentTextView(
                        content: item.content,
                        emojis: emojiCatalog,
                        imageCache: environment?.imageCache
                    )
                    .allowsHitTesting(false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("dynamic-card-\(item.id)")
        .accessibilityHint("查看动态详情")
    }
}
