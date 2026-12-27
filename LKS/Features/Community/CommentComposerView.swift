import PhotosUI
import SwiftUI
import UIKit

@MainActor
protocol CommentComposerModel: AnyObject {
    var composer: CommentComposerState? { get }
    var emojiList: [CommentEmoji] { get }
    var isLoadingEmojis: Bool { get }
    func ensureEmojiCatalog(api: any APIClient, cache: CommunityCache) async
    func updateComposerText(_ text: String)
    func insertComposerEmoji(_ emoji: CommentEmoji)
    func insertComposerMentionTrigger()
    func selectComposerMention(_ user: FollowUser)
    func addComposerImages(_ images: [UIImage], api: any APIClient) async
    func retryComposerAttachment(id: UUID, api: any APIClient) async
    func removeComposerAttachment(id: UUID)
    func dismissComposer()
    func sendComposer(
        api: any APIClient,
        cache: CommunityCache,
        author: CommentAuthor,
        onUnauthorized: @MainActor () async -> Void
    ) async
}

struct CommentComposerView<ViewModel: CommentComposerModel>: View {
    let viewModel: ViewModel
    let api: any APIClient
    let cache: CommunityCache
    let author: CommentAuthor
    var imageCache: ImageCache?
    var onUnauthorized: @MainActor () async -> Void = {}
    var accessoryContent: AnyView?

    @FocusState private var isInputFocused: Bool
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var isEmojiPanelShown = false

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

                if !attachments.isEmpty || isEmojiPanelShown || mentionQuery != nil {
                    ScrollView {
                        VStack(alignment: .leading, spacing: LKSSpacing.md) {
                            if !attachments.isEmpty {
                                ComposerAttachmentGridView(
                                    attachments: attachments,
                                    isSending: isSending,
                                    onRetry: retryAttachment,
                                    onRemove: removeAttachment
                                )
                            }

                            if let mentionQuery {
                                MentionPickerView(
                                    uid: author.uid,
                                    query: mentionQuery,
                                    api: api,
                                    cache: cache,
                                    imageCache: imageCache,
                                    onSelect: { user in
                                        viewModel.selectComposerMention(user)
                                    }
                                )
                            } else if isEmojiPanelShown {
                                EmojiPickerView(
                                    emojis: viewModel.emojiList,
                                    isLoading: viewModel.isLoadingEmojis,
                                    imageCache: imageCache,
                                    onSelect: { emoji in
                                        viewModel.insertComposerEmoji(emoji)
                                    },
                                    onRetry: {
                                        Task {
                                            await viewModel.ensureEmojiCatalog(api: api, cache: cache)
                                        }
                                    }
                                )
                            }
                        }
                    }
                    .frame(maxHeight: 260)
                    .scrollDismissesKeyboard(.interactively)
                }

                composerToolbar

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
                    if remainingImageSlots == 0 {
                        Text("最多添加 \(CommentComposerLimits.maxImageCount) 张图片")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .accessibilityIdentifier("comment-composer-image-limit")
                    }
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
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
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
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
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

    private var composerToolbar: some View {
        HStack(spacing: LKSSpacing.xs) {
            Button {
                toggleEmojiPanel()
            } label: {
                Image(systemName: "face.smiling")
                    .foregroundStyle(isEmojiPanelShown ? LKSColor.primary : LKSColor.onSurfaceVariant)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isSending)
            .accessibilityLabel("表情")
            .accessibilityAddTraits(isEmojiPanelShown ? .isSelected : [])
            .accessibilityIdentifier("comment-composer-emoji-button")

            Button {
                isEmojiPanelShown = false
                viewModel.insertComposerMentionTrigger()
            } label: {
                Image(systemName: "at")
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isSending)
            .accessibilityLabel("提及用户")
            .accessibilityIdentifier("comment-composer-mention-button")

            PhotosPicker(
                selection: $selectedPhotoItems,
                maxSelectionCount: max(remainingImageSlots, 1),
                selectionBehavior: .ordered,
                matching: .images
            ) {
                Image(systemName: "photo.on.rectangle")
                    .foregroundStyle(remainingImageSlots > 0 ? LKSColor.onSurfaceVariant : LKSColor.outline)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    .contentShape(Rectangle())
            }
            .disabled(remainingImageSlots == 0 || isSending)
            .accessibilityLabel(remainingImageSlots == 0 ? "图片已达上限" : "添加图片")
            .accessibilityIdentifier("comment-composer-image-picker")
            .onChange(of: selectedPhotoItems) { _, items in
                handlePhotoSelection(items)
            }

            Spacer(minLength: 0)

            if !attachments.isEmpty {
                Text("\(attachments.count)/\(CommentComposerLimits.maxImageCount)")
                    .font(LKSFont.caption)
                    .foregroundStyle(
                        remainingImageSlots == 0 ? LKSColor.error : LKSColor.onSurfaceVariant
                    )
                    .monospacedDigit()
                    .accessibilityLabel(
                        "已添加 \(attachments.count) 张图片，最多 \(CommentComposerLimits.maxImageCount) 张"
                    )
                    .accessibilityIdentifier("comment-composer-image-count")
            }
        }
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
            if canRetrySend {
                Button("重试") {
                    send()
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("comment-composer-retry")
            }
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

    private var attachments: [ComposerImageAttachment] {
        viewModel.composer?.attachments ?? []
    }

    private var remainingImageSlots: Int {
        max(0, CommentComposerLimits.maxImageCount - attachments.count)
    }

    private var mentionQuery: String? {
        CommentMentionResolver.activeQuery(in: text)
    }

    private var isSending: Bool {
        viewModel.composer?.isSending ?? false
    }

    private var hasPendingAttachmentUpload: Bool {
        attachments.contains { $0.isUploading || $0.failureMessage != nil }
    }

    private var canRetrySend: Bool {
        !hasPendingAttachmentUpload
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

    private func toggleEmojiPanel() {
        isEmojiPanelShown.toggle()
        if isEmojiPanelShown {
            Task {
                await viewModel.ensureEmojiCatalog(api: api, cache: cache)
            }
        }
    }

    private func handlePhotoSelection(_ items: [PhotosPickerItem]) {
        guard !items.isEmpty else {
            return
        }
        Task {
            selectedPhotoItems = []
            var images: [UIImage] = []
            for item in items {
                if let data = try? await item.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    images.append(image)
                }
            }
            guard !images.isEmpty else {
                return
            }
            await viewModel.addComposerImages(images, api: api)
        }
    }

    private func retryAttachment(_ id: UUID) {
        Task {
            await viewModel.retryComposerAttachment(id: id, api: api)
        }
    }

    private func removeAttachment(_ id: UUID) {
        viewModel.removeComposerAttachment(id: id)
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
