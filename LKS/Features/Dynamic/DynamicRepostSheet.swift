import SwiftUI

struct DynamicRepostSheet: View {
    let item: DynamicItem
    let api: any APIClient
    let onSubmitted: (RepostResult) async -> Void
    let onRequiresLogin: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var content = ""
    @State private var selectedTopics: [String] = []
    @State private var topicOptions: [TopicTag] = []
    @State private var isSending = false
    @State private var errorMessage: String?

    private var validationError: String? {
        if content.count > RepostDraft.contentLimit {
            return "附言不能超过 \(RepostDraft.contentLimit) 字"
        }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.lg) {
                    VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                        Text("引用动态")
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        HStack(spacing: LKSSpacing.sm) {
                            DynamicAvatarView(url: item.author.avatarURL, size: 32)
                            Text(item.author.displayName)
                                .font(LKSFont.bodyMedium)
                                .foregroundStyle(LKSColor.onSurface)
                        }
                        Text(item.content.isEmpty ? item.title : item.content)
                            .font(LKSFont.bodyMedium)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                            .lineLimit(4)
                    }
                    .padding(LKSSpacing.md)
                    .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))

                    VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                        HStack {
                            Text("附言（选填）")
                                .font(LKSFont.captionMedium)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                            Spacer()
                            Text("\(content.count)/\(RepostDraft.contentLimit)")
                                .font(LKSFont.badge)
                                .foregroundStyle(validationError == nil ? LKSColor.onSurfaceVariant : LKSColor.error)
                        }
                        TextEditor(text: $content)
                            .frame(minHeight: 120)
                            .padding(LKSSpacing.sm)
                            .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
                            .accessibilityIdentifier("dynamic-repost-content")
                        if let validationError {
                            Text(validationError)
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.error)
                        }
                    }

                    if !topicOptions.isEmpty {
                        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                            Text("话题（选填）")
                                .font(LKSFont.captionMedium)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                            DynamicFlowLayout(spacing: 6) {
                                ForEach(topicOptions) { tag in
                                    let selected = selectedTopics.contains(tag.name)
                                    Button {
                                        if selected {
                                            selectedTopics.removeAll { $0 == tag.name }
                                        } else {
                                            selectedTopics.append(tag.name)
                                        }
                                    } label: {
                                        Text("#\(tag.name)")
                                            .font(LKSFont.badge)
                                            .padding(.horizontal, LKSSpacing.sm)
                                            .padding(.vertical, 5)
                                            .background(
                                                selected ? LKSColor.primaryContainer : LKSColor.surfaceContainer,
                                                in: Capsule()
                                            )
                                            .foregroundStyle(selected ? LKSColor.primary : LKSColor.onSurfaceVariant)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .accessibilityIdentifier("dynamic-repost-error")
                    }
                }
                .padding(LKSSpacing.screenMargin)
            }
            .background(LKSColor.surface)
            .navigationTitle("转发动态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                        .accessibilityIdentifier("dynamic-repost-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSending ? "转发中…" : "转发") {
                        Task { await submit() }
                    }
                    .disabled(isSending || validationError != nil)
                    .accessibilityIdentifier("dynamic-repost-submit")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("dynamic-repost-sheet")
        .task {
            do {
                topicOptions = try await api.dynamicTopicTags(query: "", limit: 12)
            } catch {
                topicOptions = []
            }
        }
    }

    private func submit() async {
        guard !isSending, validationError == nil else {
            return
        }
        isSending = true
        errorMessage = nil
        let draft = RepostDraft(
            quoteDynamicID: item.id,
            content: content.trimmingCharacters(in: .whitespacesAndNewlines),
            topicTags: selectedTopics,
            requestID: "repost-\(item.id)-\(Int(Date().timeIntervalSince1970 * 1000))"
        )
        do {
            let result = try await api.publishRepost(draft)
            await onSubmitted(result)
            dismiss()
        } catch APIError.unauthorized {
            isSending = false
            onRequiresLogin()
        } catch let error as APIError {
            isSending = false
            errorMessage = error.userMessage
        } catch {
            isSending = false
            errorMessage = "转发失败，请稍后重试"
        }
    }
}
