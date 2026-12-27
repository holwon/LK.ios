import SwiftUI

struct MediaViewerItem: Identifiable, Hashable, Sendable {
    let url: URL
    let width: Int?
    let height: Int?

    var id: String { url.absoluteString }

    init(url: URL, width: Int? = nil, height: Int? = nil) {
        self.url = url
        self.width = width
        self.height = height
    }
}

struct MediaImageViewer: View {
    let items: [MediaViewerItem]
    let initialIndex: Int
    var imageCache: ImageCache?
    var labelPrefix: String = "图片"
    var identifierPrefix: String = "media-image"

    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var index: Int
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero

    init(
        items: [MediaViewerItem],
        initialIndex: Int,
        imageCache: ImageCache? = nil,
        labelPrefix: String = "图片",
        identifierPrefix: String = "media-image"
    ) {
        self.items = items
        self.initialIndex = initialIndex
        self.imageCache = imageCache
        self.labelPrefix = labelPrefix
        self.identifierPrefix = identifierPrefix
        _index = State(initialValue: initialIndex)
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if items.indices.contains(index) {
                CachedAsyncImage(url: items[index].url, cache: imageCache, contentMode: .fit)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .scaleEffect(scale)
                    .offset(offset)
                    .gesture(magnificationGesture)
                    .simultaneousGesture(dragGesture)
                    .onTapGesture(count: 2) {
                        toggleDoubleTapZoom()
                    }
                    .accessibilityLabel("\(labelPrefix) \(index + 1)，共 \(items.count) 张，可双指缩放")
                    .accessibilityIdentifier("\(identifierPrefix)-viewer-image")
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
            .accessibilityLabel("关闭\(labelPrefix)")
            .accessibilityIdentifier("\(identifierPrefix)-viewer-close")
        }
        .overlay(alignment: .bottom) {
            if items.count > 1 {
                HStack(spacing: LKSSpacing.lg) {
                    Button {
                        show(index - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    }
                    .disabled(index <= 0)
                    .accessibilityLabel("上一张")
                    Text("\(index + 1) / \(items.count)")
                        .font(LKSFont.caption)
                        .foregroundStyle(.white)
                        .monospacedDigit()
                    Button {
                        show(index + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    }
                    .disabled(index >= items.count - 1)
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
        guard items.indices.contains(nextIndex) else {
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
