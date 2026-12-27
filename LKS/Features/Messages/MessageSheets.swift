import SwiftUI

struct MessageReplySheet: View {
    let item: MessageItem
    let viewModel: MessageCenterViewModel
    let onSend: () -> Void
    let onCancel: () -> Void
    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: LKSSpacing.md) {
                Text(item.title)
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(2)

                if let quote = item.quoteText, !quote.isEmpty {
                    Text(quote)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .lineLimit(3)
                        .padding(LKSSpacing.sm)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            LKSColor.surfaceContainer,
                            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                        )
                }

                TextEditor(
                    text: Binding(
                        get: { viewModel.replyText },
                        set: { viewModel.updateReplyText($0) }
                    )
                )
                .font(LKSFont.body)
                .scrollContentBackground(.hidden)
                .padding(LKSSpacing.sm)
                .frame(minHeight: 120)
                .background(
                    LKSColor.surfaceContainer,
                    in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                )
                .focused($isInputFocused)
                .accessibilityIdentifier("message-reply-input")

                if let error = viewModel.replyErrorMessage {
                    Text(error)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.error)
                        .accessibilityIdentifier("message-reply-error")
                }

                Spacer(minLength: 0)
            }
            .padding(LKSSpacing.screenMargin)
            .navigationTitle("回复")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消", action: onCancel)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .accessibilityIdentifier("message-reply-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(viewModel.isSendingReply ? "发送中…" : "发送", action: onSend)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .disabled(
                            viewModel.replyText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                || viewModel.isSendingReply
                        )
                        .accessibilityIdentifier("message-reply-send")
                }
            }
            .onAppear {
                isInputFocused = true
            }
        }
    }
}

struct MessageDetailSheet: View {
    let item: MessageItem
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.md) {
                    Text(item.title)
                        .font(LKSFont.sectionTitle)
                        .foregroundStyle(LKSColor.onSurface)

                    HStack(spacing: LKSSpacing.sm) {
                        Text(item.displaySourceName)
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.onSurface)
                        if let time = CommentTimeFormatter.string(from: item.time) {
                            Text(time)
                                .font(LKSFont.badge)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                        }
                    }

                    Text(item.content)
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurface)
                        .textSelection(.enabled)

                    if let quote = item.quoteText, !quote.isEmpty {
                        Text(quote)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                            .padding(LKSSpacing.sm)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LKSColor.surfaceContainer,
                                in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                            )
                    }

                    if let url = item.primaryWebURL,
                       let scheme = url.scheme?.lowercased(),
                       scheme == "http" || scheme == "https" {
                        Button("打开链接") {
                            openURL(url)
                        }
                        .buttonStyle(LKSSecondaryButtonStyle())
                        .accessibilityIdentifier("message-detail-open-link")
                    }
                }
                .padding(LKSSpacing.screenMargin)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(LKSColor.surface)
            .navigationTitle("消息详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") {
                        dismiss()
                    }
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("message-detail-close")
                }
            }
            .accessibilityIdentifier("message-detail-sheet")
        }
    }
}
