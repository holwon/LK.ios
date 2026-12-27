import SwiftUI
import UIKit

struct CoverViewerView: View {
    let url: URL?
    var title: String = ""
    let transitionID: String
    let transitionNamespace: Namespace.ID

    @Environment(AppEnvironment.self) private var environment: AppEnvironment?
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var image: UIImage?
    @State private var isLoading = false
    @State private var loadFailed = false
    @State private var scale: CGFloat = 1
    @State private var lastScale: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var lastOffset: CGSize = .zero
    @State private var toastMessage: String?

    init(
        url: URL?,
        title: String = "",
        initialImage: UIImage? = nil,
        transitionID: String,
        transitionNamespace: Namespace.ID
    ) {
        self.url = url
        self.title = title
        self.transitionID = transitionID
        self.transitionNamespace = transitionNamespace
        _image = State(initialValue: initialImage)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                Color.black.ignoresSafeArea()

                content(in: proxy.size)

                VStack {
                    HStack {
                        Spacer()
                        Button {
                            dismiss()
                        } label: {
                            Image(systemName: "xmark")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 40, height: 40)
                                .background(.black.opacity(0.45), in: Circle())
                        }
                        .accessibilityLabel("关闭封面预览")
                        .accessibilityIdentifier("cover-viewer-close")
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 12)

                    Spacer()

                    if image != nil {
                        Text("双指放大查看封面细节 · 双击放大或还原")
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.8))
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(.black.opacity(0.45), in: Capsule())
                            .padding(.bottom, 24)
                    }
                }
            }
        }
        .statusBarHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .toolbar(.hidden, for: .tabBar)
        .navigationTransition(.zoom(sourceID: transitionID, in: transitionNamespace))
        .task(id: url) {
            await loadImage()
        }
        .overlay(alignment: .top) {
            if let toastMessage {
                Text(toastMessage)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.black.opacity(0.7), in: Capsule())
                    .padding(.top, 64)
                    .accessibilityIdentifier("cover-save-toast")
                    .task(id: toastMessage) {
                        try? await Task.sleep(for: .seconds(1.6))
                        guard !Task.isCancelled else {
                            return
                        }
                        self.toastMessage = nil
                    }
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: toastMessage)
    }

    @ViewBuilder
    private func content(in size: CGSize) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: size.width, maxHeight: size.height)
                .scaleEffect(scale)
                .offset(offset)
                .gesture(magnificationGesture)
                .simultaneousGesture(dragGesture)
                .onTapGesture(count: 2) {
                    toggleDoubleTapZoom()
                }
                .accessibilityIdentifier("cover-viewer-image")
                .contextMenu {
                    Button {
                        saveCover()
                    } label: {
                        Label("保存到相册", systemImage: "square.and.arrow.down")
                    }
                }
        } else if isLoading {
            ProgressView()
                .tint(.white)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            VStack(spacing: 16) {
                Image(systemName: "photo")
                    .font(.largeTitle)
                    .foregroundStyle(.white.opacity(0.7))
                Text(loadFailed ? "封面加载失败" : "暂无封面大图")
                    .font(.body)
                    .foregroundStyle(.white.opacity(0.8))
                if loadFailed {
                    Button("重试") {
                        Task {
                            await loadImage()
                        }
                    }
                    .buttonStyle(.bordered)
                    .tint(.white)
                    .accessibilityIdentifier("cover-viewer-retry")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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
            .onEnded { value in
                if scale <= 1.01 {
                    if value.translation.height > 120 {
                        dismiss()
                    }
                    return
                }
                clampOffset()
                lastOffset = offset
            }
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

    @MainActor
    private func loadImage() async {
        guard image == nil else {
            return
        }
        resetZoom()
        loadFailed = false
        guard let url else {
            return
        }
        if let cached = ImageMemoryCache.shared.image(for: url) {
            image = cached
            return
        }
        isLoading = true
        defer { isLoading = false }

        let cache = environment?.imageCache
        if let cache, let data = try? await cache.data(for: url), let cached = UIImage(data: data) {
            ImageMemoryCache.shared.store(cached, for: url)
            image = cached
            return
        }

        guard let (data, _) = try? await URLSession.shared.data(from: url),
              let downloaded = UIImage(data: data),
              !Task.isCancelled else {
            loadFailed = true
            return
        }
        if let cache {
            try? await cache.store(data, for: url)
        }
        image = downloaded
    }

    private func saveCover() {
        guard let image else {
            return
        }
        UIImageWriteToSavedPhotosAlbum(image, nil, nil, nil)
        showToast("已保存到相册")
    }

    private func showToast(_ message: String) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            toastMessage = message
        }
    }
}
