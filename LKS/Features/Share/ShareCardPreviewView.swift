import SwiftUI
import UIKit

struct ShareCardPreviewView: View {
    let content: ShareCardContent
    var coverURL: URL? = nil
    var imageCache: ImageCache? = nil

    @Environment(\.dismiss) private var dismiss
    @State private var cover: UIImage?
    @State private var renderedImage: UIImage?
    @State private var isRendering = true

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: LKSSpacing.lg) {
                    if let renderedImage {
                        Image(uiImage: renderedImage)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 300, height: 400)
                            .clipShape(RoundedRectangle(cornerRadius: LKSRadius.card))
                            .shadow(radius: 8, y: 4)
                    } else {
                        ShareCardView(content: content, cover: cover)
                            .frame(width: 300, height: 400)
                            .scaleEffect(300 / ShareCardRenderer.size.width)
                            .frame(width: 300, height: 400)
                    }
                    if isRendering {
                        ProgressView("正在生成卡片…")
                            .font(LKSFont.caption)
                    }
                    HStack(spacing: LKSSpacing.md) {
                        Button {
                            share()
                        } label: {
                            Label("分享卡片", systemImage: "square.and.arrow.up")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(LKSColor.primary)
                        .disabled(renderedImage == nil)
                        .accessibilityIdentifier("share-card-share")

                        Button {
                            UIPasteboard.general.string = content.link.absoluteString
                        } label: {
                            Label("复制链接", systemImage: "link")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                        .accessibilityIdentifier("share-card-copy-link")
                    }
                }
                .padding(LKSSpacing.screenMargin)
            }
            .background(LKSColor.surface)
            .navigationTitle("分享卡片")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("share-card-done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("share-card-preview")
        .task(id: content) {
            await loadCover()
            await render()
        }
    }

    private func loadCover() async {
        guard case .book = content, let coverURL else {
            return
        }
        if let cached = ImageMemoryCache.shared.image(for: coverURL) {
            cover = cached
            return
        }
        if let imageCache, let data = try? await imageCache.data(for: coverURL) {
            cover = UIImage(data: data)
            return
        }
        let timeout = Task {
            try? await Task.sleep(for: .seconds(3))
        }
        let download = Task {
            try? await URLSession.shared.data(from: coverURL)
        }
        let result = await withTaskGroup(of: Data?.self) { group in
            group.addTask {
                let data = try? await download.value?.0
                return data
            }
            group.addTask {
                await timeout.value
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
        if let result, let image = UIImage(data: result) {
            ImageMemoryCache.shared.store(image, for: coverURL)
            cover = image
        }
    }

    @MainActor
    private func render() {
        isRendering = true
        let image = ShareCardRenderer.render(content, cover: cover)
        renderedImage = image
        isRendering = false
    }

    @MainActor
    private func share() {
        var items: [Any] = [content.link.absoluteString]
        if let renderedImage, let url = ShareCardRenderer.writePNG(renderedImage) {
            items.insert(url, at: 0)
        }
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow }),
              let root = window.rootViewController else {
            return
        }
        root.present(controller, animated: true)
    }
}
