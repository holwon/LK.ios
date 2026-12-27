import SwiftUI

struct CommentComposerView: View {
    let viewModel: BookCommentsViewModel
    let api: any APIClient
    let cache: CommunityCache
    let author: CommentAuthor
    var onUnauthorized: @MainActor () async -> Void = {}
    var accessoryContent: AnyView?

    @FocusState private var isInputFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: LKSSpacing.md) {
                if let replyNickname {
                    Text("回复 @\(replyNickname)")
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .accessibilityIdentifier("comment-composer-reply-to")
                }

                inputArea

                if let accessoryContent {
                    accessoryContent
                }

                HStack {
                    Text("\(characterCount) / \(CommentComposerLimits.maxLength)")
                        .font(LKSFont.caption)
                        .foregroundStyle(
                            characterCount > CommentComposerLimits.maxLength
                                ? LKSColor.error
                                : LKSColor.onSurfaceVariant
                        )
                        .monospacedDigit()
                        .accessibilityIdentifier("comment-composer-count")
                    Spacer()
                }

                if let errorMessage = viewModel.composer?.errorMessage {
                    errorRow(errorMessage)
                }

                Spacer(minLength: 0)
            }
            .padding(LKSSpacing.screenMargin)
            .background(LKSColor.surface)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        viewModel.dismissComposer()
                    }
                    .disabled(isSending)
                    .frame(minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("comment-composer-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        send()
                    } label: {
                        if isSending {
                            ProgressView()
                        } else {
                            Text("发送")
                        }
                    }
                    .disabled(!canSend)
                    .frame(minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("comment-composer-send")
                }
            }
            .interactiveDismissDisabled(isSending)
            .onAppear {
                isInputFocused = true
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var inputArea: some View {
        TextEditor(text: textBinding)
            .font(LKSFont.body)
            .foregroundStyle(LKSColor.onSurface)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 140)
            .padding(LKSSpacing.md)
            .background(
                LKSColor.surfaceContainer,
                in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
            )
            .overlay(alignment: .topLeading) {
                if characterCount == 0 {
                    Text(placeholder)
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .padding(.top, LKSSpacing.md + 8)
                        .padding(.leading, LKSSpacing.md + 5)
                        .allowsHitTesting(false)
                }
            }
            .disabled(isSending)
            .focused($isInputFocused)
            .accessibilityIdentifier("comment-composer-input")
    }

    private func errorRow(_ message: String) -> some View {
        HStack(spacing: LKSSpacing.sm) {
            Image(systemName: "exclamationmark.circle")
                .foregroundStyle(LKSColor.error)
            Text(message)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.error)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("重试") {
                send()
            }
            .font(LKSFont.captionMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .accessibilityIdentifier("comment-composer-retry")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("comment-composer-error")
    }

    private var textBinding: Binding<String> {
        Binding(
            get: { viewModel.composer?.text ?? "" },
            set: { viewModel.updateComposerText($0) }
        )
    }

    private var text: String {
        viewModel.composer?.text ?? ""
    }

    private var characterCount: Int {
        text.count
    }

    private var isSending: Bool {
        viewModel.composer?.isSending ?? false
    }

    private var canSend: Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty
            && characterCount <= CommentComposerLimits.maxLength
            && !isSending
    }

    private var replyNickname: String? {
        guard case .reply(let target) = viewModel.composer?.mode else {
            return nil
        }
        guard let nickname = target.replyToNickname, !nickname.isEmpty else {
            return nil
        }
        return nickname
    }

    private var title: String {
        switch viewModel.composer?.mode {
        case .reply:
            return "回复评论"
        case .newComment, nil:
            return "发表评论"
        }
    }

    private var placeholder: String {
        switch viewModel.composer?.mode {
        case .reply(let target):
            if let nickname = target.replyToNickname, !nickname.isEmpty {
                return "回复 @\(nickname)…"
            }
            return "写下你的回复…"
        case .newComment, nil:
            return "写下你的评论…"
        }
    }

    private func send() {
        guard canSend else {
            return
        }
        isInputFocused = false
        Task {
            await viewModel.sendComposer(
                api: api,
                cache: cache,
                author: author,
                onUnauthorized: onUnauthorized
            )
        }
    }
}
