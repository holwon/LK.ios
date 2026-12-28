import SwiftUI
import UIKit

enum ShareCardRenderer {
    static let size = CGSize(width: 360, height: 480)
    static let scale: CGFloat = 3

    @MainActor
    static func render(_ content: ShareCardContent, cover: UIImage? = nil) -> UIImage? {
        let view = ShareCardView(content: content, cover: cover)
            .frame(width: size.width, height: size.height)
            .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: view)
        renderer.scale = scale
        return renderer.uiImage
    }

    @MainActor
    static func writePNG(_ image: UIImage) -> URL? {
        guard let data = image.pngData() else {
            return nil
        }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("ShareCards", isDirectory: true)
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent("share-card-\(UUID().uuidString).png")
        do {
            try data.write(to: url)
            return url
        } catch {
            return nil
        }
    }
}

struct ShareCardView: View {
    let content: ShareCardContent
    var cover: UIImage? = nil

    private static let paper = Color(red: 0.98, green: 0.97, blue: 0.93)
    private static let ink = Color(red: 0.14, green: 0.14, blue: 0.16)
    private static let muted = Color(red: 0.42, green: 0.41, blue: 0.38)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            switch content {
            case .book(let card):
                bookContent(card)
            case .excerpt(let card):
                excerptContent(card)
            }
            footer
        }
        .padding(28)
        .frame(width: ShareCardRenderer.size.width, height: ShareCardRenderer.size.height, alignment: .topLeading)
        .background(Self.paper)
        .foregroundColor(Self.ink)
        .environment(\.colorScheme, .light)
        .accessibilityLabel(content.accessibilityLabel)
    }

    private func bookContent(_ card: BookShareCard) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("书摘 · 阅读卡片")
                .font(.system(size: 12, weight: .medium))
                .tracking(2)
                .foregroundColor(Self.muted)
            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(LKSColor.coverPlaceholder.opacity(0.18))
                if let cover {
                    Image(uiImage: cover)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 132, height: 184)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                } else {
                    VStack(spacing: 8) {
                        Text(card.title.first.map(String.init) ?? "书")
                            .font(.system(size: 44, weight: .semibold))
                            .foregroundColor(Self.muted)
                        Text(card.title)
                            .font(.system(size: 13))
                            .foregroundColor(Self.muted)
                            .lineLimit(2)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 12)
                    }
                }
            }
            .frame(width: 132, height: 184)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(Self.ink.opacity(0.12), lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 6) {
                adaptiveTitle(card.title)
                if !card.author.isEmpty {
                    Text(card.author)
                        .font(.system(size: 14))
                        .foregroundColor(Self.muted)
                }
            }
            Spacer(minLength: 0)
        }
    }

    private func excerptContent(_ card: ExcerptShareCard) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("书摘")
                .font(.system(size: 13, weight: .semibold))
                .tracking(4)
                .foregroundColor(Self.muted)
            Rectangle()
                .fill(LKSColor.primary.opacity(0.75))
                .frame(width: 36, height: 3)
            Text(card.truncatedExcerpt)
                .font(.system(size: 20, weight: .medium))
                .lineSpacing(8)
                .fixedSize(horizontal: false, vertical: true)
                .foregroundColor(Self.ink)
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 6) {
                if !card.bookTitle.isEmpty {
                    adaptiveTitle(card.bookTitle)
                }
                if !card.author.isEmpty {
                    Text(card.author)
                        .font(.system(size: 13))
                        .foregroundColor(Self.muted)
                }
                if let chapterTitle = card.chapterTitle, !chapterTitle.isEmpty {
                    Text(chapterTitle)
                        .font(.system(size: 12))
                        .foregroundColor(Self.muted)
                        .lineLimit(2)
                }
            }
        }
    }

    private func adaptiveTitle(_ title: String) -> some View {
        let size: CGFloat = title.count > 28 ? 18 : (title.count > 16 ? 22 : 26)
        return Text(title)
            .font(.system(size: size, weight: .semibold))
            .lineLimit(3)
            .minimumScaleFactor(0.72)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var footer: some View {
        HStack {
            Text("LKS")
                .font(.system(size: 14, weight: .bold))
                .tracking(1.2)
                .foregroundColor(LKSColor.primary)
            Spacer()
            Text(content.link.host ?? "www.lightnovel.fun")
                .font(.system(size: 11))
                .foregroundColor(Self.muted)
                .lineLimit(1)
        }
        .padding(.top, 14)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Self.ink.opacity(0.12))
                .frame(height: 1)
        }
    }
}
