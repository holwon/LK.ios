import SwiftUI
import UIKit

@MainActor
final class CommentParseMemo {
    private struct Key: Equatable {
        let content: String
        let emojiCount: Int
    }

    private let parse: (String, [String: CommentEmoji]) -> ParsedCommentContent
    private var key: Key?
    private var value: ParsedCommentContent?

    init(parse: @escaping (String, [String: CommentEmoji]) -> ParsedCommentContent = {
        CommentContentParser.parse($0, emojis: $1)
    }) {
        self.parse = parse
    }

    func parsed(content: String, emojis: [String: CommentEmoji]) -> ParsedCommentContent {
        let newKey = Key(content: content, emojiCount: emojis.count)
        if newKey == key, let value {
            return value
        }
        let parsed = parse(content, emojis)
        key = newKey
        value = parsed
        return parsed
    }
}

struct CommentTextView: View {
    let content: String
    let emojis: [String: CommentEmoji]
    var imageCache: ImageCache?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var emojiSize: CGFloat = 20
    @State private var emojiImages: [String: UIImage] = [:]
    @State private var memo = CommentParseMemo()

    var body: some View {
        let parsed = memo.parsed(content: content, emojis: emojis)
        text(for: parsed.segments)
            .font(LKSFont.body)
            .foregroundStyle(LKSColor.onSurface)
            .lineSpacing(3)
            .fixedSize(horizontal: false, vertical: true)
            .textSelection(.enabled)
            .environment(\.openURL, OpenURLAction { url in
                guard let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" else {
                    return .discarded
                }
                UIApplication.shared.open(url)
                return .handled
            })
            .task(id: emojiTaskKey(for: parsed)) {
                await loadEmojiImages(for: parsed)
            }
    }

    private func text(for segments: [ParsedCommentContent.Segment]) -> Text {
        var result = Text("")
        for segment in segments {
            switch segment {
            case .text(let string):
                result = result + Text(string)
            case .emoji(let emoji):
                if let image = emojiImages[emoji.code] {
                    result = result + Text(Image(uiImage: image)).baselineOffset(-2)
                } else {
                    result = result + Text(emoji.code)
                }
            case .link(let label, let url):
                var attributed = AttributedString(label)
                attributed.link = url
                attributed.foregroundColor = LKSColor.primary
                result = result + Text(attributed)
            }
        }
        return result
    }

    private func emojiTaskKey(for parsed: ParsedCommentContent) -> String {
        let codes = parsed.segments.compactMap { segment -> String? in
            if case .emoji(let emoji) = segment {
                return emoji.code
            }
            return nil
        }
        return codes.joined(separator: "|") + "|\(Int(emojiSize))"
    }

    @MainActor
    private func loadEmojiImages(for parsed: ParsedCommentContent) async {
        let emojisNeeded = parsed.segments.compactMap { segment -> CommentEmoji? in
            if case .emoji(let emoji) = segment {
                return emoji
            }
            return nil
        }
        guard !emojisNeeded.isEmpty else {
            return
        }
        let targetSize = max(emojiSize * (dynamicTypeSize.isAccessibilitySize ? 1.4 : 1), 16)
        for emoji in emojisNeeded where emojiImages[emoji.code] == nil {
            if let cached = ImageMemoryCache.shared.image(for: emoji.url) {
                emojiImages[emoji.code] = Self.resized(cached, height: targetSize)
                continue
            }
            if let cache = imageCache, let data = try? await cache.data(for: emoji.url), let image = UIImage(data: data) {
                ImageMemoryCache.shared.store(image, for: emoji.url)
                emojiImages[emoji.code] = Self.resized(image, height: targetSize)
                continue
            }
            if let (data, _) = try? await URLSession.shared.data(from: emoji.url),
               let image = UIImage(data: data),
               !Task.isCancelled {
                if let cache = imageCache {
                    try? await cache.store(data, for: emoji.url)
                }
                ImageMemoryCache.shared.store(image, for: emoji.url)
                emojiImages[emoji.code] = Self.resized(image, height: targetSize)
            }
        }
    }

    private static func resized(_ image: UIImage, height: CGFloat) -> UIImage {
        let ratio = image.size.height > 0 ? height / image.size.height : 1
        let size = CGSize(width: image.size.width * ratio, height: height)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: size))
        }
    }
}

struct CommentImageGrid: View {
    let media: [CommentMedia]
    var imageCache: ImageCache?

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
                .accessibilityLabel("评论图片 \(index + 1)，共 \(media.count) 张，轻点全屏查看")
                .accessibilityIdentifier("comment-image-\(index)")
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
                labelPrefix: "评论图片",
                identifierPrefix: "comment-image"
            )
        }
    }

    private struct ViewerSelection: Identifiable {
        let index: Int
        var id: Int { index }
    }
}
