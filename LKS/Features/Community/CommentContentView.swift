import SwiftUI
import UIKit

struct CommentTextView: View {
    let content: String
    let emojis: [String: CommentEmoji]
    var imageCache: ImageCache?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var emojiSize: CGFloat = 20
    @State private var emojiImages: [String: UIImage] = [:]

    var body: some View {
        let parsed = CommentContentParser.parse(content, emojis: emojis)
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
            CommentImageViewer(media: media, initialIndex: selection.index, imageCache: imageCache)
        }
    }

    private struct ViewerSelection: Identifiable {
        let index: Int
        var id: Int { index }
    }
}

struct CommentImageViewer: View {
    let media: [CommentMedia]
    let initialIndex: Int
    var imageCache: ImageCache?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index: Int
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    init(media: [CommentMedia], initialIndex: Int, imageCache: ImageCache? = nil) {
        self.media = media
        self.initialIndex = initialIndex
        self.imageCache = imageCache
        _index = State(initialValue: initialIndex)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if media.indices.contains(index) {
                CachedAsyncImage(url: media[index].url, cache: imageCache, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(magnificationGesture)
                    .simultaneousGesture(dragGesture)
                    .onTapGesture(count: 2) {
                        toggleDoubleTapZoom()
                    }
                    .accessibilityLabel("评论图片 \(index + 1)，共 \(media.count) 张，可双指缩放")
                    .accessibilityIdentifier("comment-image-viewer-image")
            }
        }
        .overlay(alignment: .topLeading) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    .background(.black.opacity(0.45), in: Circle())
            }
            .padding(LKSSpacing.lg)
            .accessibilityLabel("关闭评论图片")
            .accessibilityIdentifier("comment-image-viewer-close")
        }
        .overlay(alignment: .bottom) {
            if media.count > 1 {
                HStack(spacing: LKSSpacing.lg) {
                    Button {
                        show(index - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    }
                    .disabled(index <= 0)
                    .accessibilityLabel("上一张")
                    Text("\(index + 1) / \(media.count)")
                        .font(LKSFont.caption)
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Button {
                        show(index + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    }
                    .disabled(index >= media.count - 1)
                    .accessibilityLabel("下一张")
                }
                .foregroundStyle(.white)
                .padding(.bottom, LKSSpacing.xl)
            }
        }
        .statusBarHidden(true)
    }

    private var magnificationGesture: some Gesture {
        MagnifyGesture()
            .onChanged { value in
                let next = min(max(lastScale * value.magnification, 1), 6)
                scale = next
                if next <= 1 {
                    offset = .zero
                }
            }
            .onEnded { _ in
                lastScale = scale
                lastOffset = offset
            }
    }

    private var dragGesture: some Gesture {
        DragGesture()
            .onChanged { value in
                guard scale > 1.01 else {
                    return
                }
                offset = CGSize(
                    width: lastOffset.width + value.translation.width,
                    height: lastOffset.height + value.translation.height
                )
            }
            .onEnded { _ in
                guard scale > 1.01 else {
                    return
                }
                clampOffset()
                lastOffset = offset
            }
    }

    private func show(_ nextIndex: Int) {
        guard media.indices.contains(nextIndex) else {
            return
        }
        index = nextIndex
        resetZoom()
    }

    private func toggleDoubleTapZoom() {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            if scale > 1.01 {
                resetZoom()
            } else {
                scale = 2.5
                lastScale = 2.5
            }
        }
    }

    private func resetZoom() {
        scale = 1
        lastScale = 1
        offset = .zero
        lastOffset = .zero
    }

    private func clampOffset() {
        let maxOffset = max(0, (scale - 1) * 180)
        offset.width = min(max(offset.width, -maxOffset), maxOffset)
        offset.height = min(max(offset.height, -maxOffset), maxOffset)
    }
}
