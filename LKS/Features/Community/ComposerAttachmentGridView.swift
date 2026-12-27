import SwiftUI
import UIKit

struct ComposerAttachmentGridView: View {
    let attachments: [ComposerImageAttachment]
    let isSending: Bool
    let onRetry: (UUID) -> Void
    let onRemove: (UUID) -> Void

    private let columns = [
        GridItem(.flexible(), spacing: LKSSpacing.sm),
        GridItem(.flexible(), spacing: LKSSpacing.sm),
        GridItem(.flexible(), spacing: LKSSpacing.sm)
    ]

    var body: some View {
        LazyVGrid(columns: columns, alignment: .leading, spacing: LKSSpacing.sm) {
            ForEach(Array(attachments.enumerated()), id: \.element.id) { index, attachment in
                cell(attachment, index: index)
            }
        }
        .accessibilityIdentifier("comment-composer-attachments")
    }

    private func cell(_ attachment: ComposerImageAttachment, index: Int) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            ZStack(alignment: .topTrailing) {
                Group {
                    if let image = UIImage(data: attachment.data) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                    } else {
                        Image(systemName: "photo")
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(LKSColor.surfaceContainer)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityLabel("第 \(index + 1) 张图片")
                .accessibilityIdentifier("comment-composer-attachment-\(index)")

                Button {
                    onRemove(attachment.id)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(LKSColor.onPrimary, LKSColor.onSurface.opacity(0.55))
                        .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(isSending)
                .accessibilityLabel("移除第 \(index + 1) 张图片")
                .accessibilityIdentifier("comment-composer-attachment-remove-\(index)")
            }
            statusRow(attachment, index: index)
        }
    }

    @ViewBuilder
    private func statusRow(_ attachment: ComposerImageAttachment, index: Int) -> some View {
        switch attachment.status {
        case .uploading:
            HStack(spacing: LKSSpacing.xs) {
                ProgressView()
                    .controlSize(.small)
                Text("上传中…")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(1)
            }
            .frame(minHeight: 20)
            .accessibilityLabel("第 \(index + 1) 张图片上传中")
            .accessibilityIdentifier("comment-composer-attachment-uploading-\(index)")
        case .uploaded:
            HStack(spacing: LKSSpacing.xs) {
                Image(systemName: "checkmark.circle.fill")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.primary)
                Text("已上传")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(1)
            }
            .frame(minHeight: 20)
            .accessibilityLabel("第 \(index + 1) 张图片已上传")
            .accessibilityIdentifier("comment-composer-attachment-uploaded-\(index)")
        case .failed(let message):
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: LKSSpacing.xs) {
                    Image(systemName: "exclamationmark.circle.fill")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.error)
                    Text("上传失败")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.error)
                        .lineLimit(1)
                }
                Button("重试") {
                    onRetry(attachment.id)
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minHeight: LKSSize.touchTarget, alignment: .leading)
                .contentShape(Rectangle())
                .disabled(isSending)
                .accessibilityLabel("重试上传第 \(index + 1) 张图片")
                .accessibilityIdentifier("comment-composer-attachment-retry-\(index)")
            }
            .accessibilityHint(message)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("comment-composer-attachment-failed-\(index)")
        }
    }
}
