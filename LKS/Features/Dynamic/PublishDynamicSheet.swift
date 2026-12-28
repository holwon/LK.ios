import PhotosUI
import SwiftUI
import UIKit

struct PublishDynamicSheet: View {
    let api: any APIClient
    let cache: CommunityCache
    var imageCache: ImageCache?
    var onPublished: (PublishedDynamic) -> Void = { _ in }

    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel = PublishDynamicViewModel()
    @State private var selectedPhotoItems: [PhotosPickerItem] = []
    @State private var showsLoginSheet = false
    @State private var showsPollConfig = false
    @FocusState private var isContentFocused: Bool

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.xl) {
                    contentSection
                    topicSection
                    imageSection
                    bookSection
                    pollSection
                    if let errorMessage = viewModel.errorMessage {
                        errorRow(errorMessage)
                    }
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.lg)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(LKSColor.surface)
            .navigationTitle("发布动态")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .disabled(viewModel.isSending)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("publish-dynamic-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        submit()
                    } label: {
                        if viewModel.isSending {
                            ProgressView()
                        } else {
                            Text("发布")
                        }
                    }
                    .disabled(!viewModel.canSubmit)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("publish-dynamic-submit")
                }
            }
            .interactiveDismissDisabled(viewModel.isSending)
        }
        .presentationDetents([.medium, .large])
        .sheet(isPresented: $showsLoginSheet) {
            LoginView()
        }
        .sheet(isPresented: $showsPollConfig) {
            DynamicPollConfigSheet(api: api) { draft in
                viewModel.setPoll(draft)
            }
        }
        .onChange(of: sessionManager.state) { _, state in
            if case .authenticated = state {
                viewModel.clearError()
            }
        }
        .task {
            await viewModel.loadTopicTags(api: api)
        }
    }

    private var contentSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("正文")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            TextEditor(
                text: Binding(
                    get: { viewModel.content },
                    set: { viewModel.updateContent($0) }
                )
            )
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
                if viewModel.content.isEmpty {
                    Text("分享你的想法…")
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .padding(.top, LKSSpacing.md + 8)
                        .padding(.leading, LKSSpacing.md + 5)
                        .allowsHitTesting(false)
                }
            }
            .disabled(viewModel.isSending)
            .focused($isContentFocused)
            .accessibilityIdentifier("publish-dynamic-content")

            if viewModel.trimmedContent.isEmpty {
                Text("正文不能为空")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .accessibilityIdentifier("publish-dynamic-content-hint")
            }
        }
    }

    private var topicSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("话题")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            TextField(
                "搜索话题",
                text: Binding(
                    get: { viewModel.topicQuery },
                    set: { viewModel.setTopicQuery($0) }
                )
            )
            .font(LKSFont.body)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .submitLabel(.search)
            .onSubmit {
                Task {
                    await viewModel.searchTopics(api: api)
                }
            }
            .onChange(of: viewModel.topicQuery) { _, newValue in
                guard newValue.isEmpty else {
                    return
                }
                Task {
                    await viewModel.loadTopicTags(api: api)
                }
            }
            .padding(.horizontal, LKSSpacing.md)
            .frame(minHeight: LKSSize.searchHeight)
            .background(LKSColor.surfaceContainer, in: Capsule())
            .disabled(viewModel.isSending)
            .accessibilityIdentifier("publish-dynamic-topic-search")

            if !viewModel.selectedTopics.isEmpty {
                DynamicFlowLayout(spacing: LKSSpacing.sm) {
                    ForEach(viewModel.selectedTopics, id: \.self) { topic in
                        FilterChip(
                            title: "#\(topic)",
                            isSelected: true,
                            accessibilityLabel: "移除话题 \(topic)",
                            accessibilityIdentifier: "publish-dynamic-topic-selected-\(topic)"
                        ) {
                            viewModel.toggleTopic(topic)
                        }
                    }
                }
            }

            if viewModel.isLoadingTopics, viewModel.topicOptions.isEmpty {
                HStack(spacing: LKSSpacing.sm) {
                    ProgressView()
                        .controlSize(.small)
                    Text("正在加载话题…")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .accessibilityIdentifier("publish-dynamic-topic-loading")
            } else if let topicError = viewModel.topicError {
                HStack(spacing: LKSSpacing.sm) {
                    Text(topicError)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.error)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    Button("重试") {
                        Task {
                            await viewModel.searchTopics(api: api)
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("publish-dynamic-topic-retry")
                }
                .accessibilityIdentifier("publish-dynamic-topic-error")
            } else if !viewModel.candidateTopicOptions.isEmpty {
                DynamicFlowLayout(spacing: LKSSpacing.sm) {
                    ForEach(viewModel.candidateTopicOptions) { topic in
                        FilterChip(
                            title: "#\(topic.name)",
                            isSelected: false,
                            accessibilityLabel: "选择话题 \(topic.name)",
                            accessibilityIdentifier: "publish-dynamic-topic-option-\(topic.name)"
                        ) {
                            viewModel.toggleTopic(topic.name)
                        }
                    }
                }
            }
        }
    }

    private var imageSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
                Text("图片")
                    .font(LKSFont.headline)
                    .foregroundStyle(LKSColor.onSurface)
                Spacer(minLength: 0)
                if !viewModel.attachments.isEmpty {
                    Text("\(viewModel.attachments.count)/\(PublishDynamicViewModel.maxImageCount)")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .monospacedDigit()
                        .accessibilityIdentifier("publish-dynamic-image-count")
                }
            }

            if !viewModel.attachments.isEmpty {
                ComposerAttachmentGridView(
                    attachments: viewModel.attachments,
                    isSending: viewModel.isSending,
                    onRetry: { id in
                        Task {
                            await viewModel.retryAttachment(id: id, api: api)
                        }
                    },
                    onRemove: { id in
                        viewModel.removeAttachment(id: id)
                    }
                )
            }

            PhotosPicker(
                selection: $selectedPhotoItems,
                maxSelectionCount: max(viewModel.remainingImageSlots, 1),
                selectionBehavior: .ordered,
                matching: .images
            ) {
                HStack(spacing: LKSSpacing.sm) {
                    Image(systemName: "photo.on.rectangle")
                    Text(
                        viewModel.remainingImageSlots == 0
                            ? "已达 \(PublishDynamicViewModel.maxImageCount) 张上限"
                            : "添加图片"
                    )
                }
                .font(LKSFont.bodyMedium)
                .foregroundStyle(
                    viewModel.remainingImageSlots > 0 ? LKSColor.primary : LKSColor.outline
                )
                .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
                .background(LKSColor.primaryContainer, in: Capsule())
                .contentShape(Rectangle())
            }
            .disabled(viewModel.remainingImageSlots == 0 || viewModel.isSending)
            .accessibilityLabel(
                viewModel.remainingImageSlots == 0
                    ? "图片已达 \(PublishDynamicViewModel.maxImageCount) 张上限"
                    : "添加图片"
            )
            .accessibilityIdentifier("publish-dynamic-image-picker")
            .onChange(of: selectedPhotoItems) { _, items in
                handlePhotoSelection(items)
            }

            if let blocker = viewModel.attachmentBlockerMessage {
                Text(blocker)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.error)
                    .accessibilityIdentifier("publish-dynamic-attachment-hint")
            }
        }
    }

    private var pollSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("投票（可选）")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            if let poll = viewModel.poll {
                HStack(spacing: LKSSpacing.sm) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(poll.title)
                            .font(LKSFont.bodyMedium)
                            .foregroundStyle(LKSColor.onSurface)
                        Text("\(poll.options.count) 个选项 · \(poll.allowsMultiple ? "多选" : "单选")")
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    Spacer()
                    Button("修改") { showsPollConfig = true }
                        .accessibilityIdentifier("publish-dynamic-edit-poll")
                    Button(role: .destructive) {
                        viewModel.setPoll(nil)
                    } label: {
                        Image(systemName: "trash")
                    }
                    .accessibilityLabel("移除投票")
                }
                .padding(LKSSpacing.md)
                .background(LKSColor.primaryContainer.opacity(0.4), in: RoundedRectangle(cornerRadius: LKSRadius.card))
            } else {
                Button {
                    showsPollConfig = true
                } label: {
                    Label("添加投票", systemImage: "chart.bar")
                        .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("publish-dynamic-add-poll")
            }
        }
    }

    private var bookSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("关联书籍（可选）")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)

            if let book = viewModel.linkedBook {
                linkedBookRow(book)
            } else {
                HStack(spacing: LKSSpacing.sm) {
                    TextField(
                        "搜索书名或作者",
                        text: Binding(
                            get: { viewModel.bookQuery },
                            set: { viewModel.setBookQuery($0) }
                        )
                    )
                    .font(LKSFont.body)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit {
                        Task {
                            await viewModel.searchBooks(api: api)
                        }
                    }
                    .padding(.horizontal, LKSSpacing.md)
                    .frame(minHeight: LKSSize.searchHeight)
                    .background(LKSColor.surfaceContainer, in: Capsule())
                    .disabled(viewModel.isSending)
                    .accessibilityIdentifier("publish-dynamic-book-search")

                    Button {
                        Task {
                            await viewModel.searchBooks(api: api)
                        }
                    } label: {
                        Image(systemName: "magnifyingglass")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(LKSColor.primary)
                            .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isSending)
                    .accessibilityLabel("搜索书籍")
                    .accessibilityIdentifier("publish-dynamic-book-search-button")
                }

                if viewModel.isSearchingBooks {
                    HStack(spacing: LKSSpacing.sm) {
                        ProgressView()
                            .controlSize(.small)
                        Text("正在搜索书籍…")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    .accessibilityIdentifier("publish-dynamic-book-loading")
                } else if let error = viewModel.bookSearchError {
                    HStack(spacing: LKSSpacing.sm) {
                        Text(error)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .fixedSize(horizontal: false, vertical: true)
                        Spacer(minLength: 0)
                        Button("重试") {
                            Task {
                                await viewModel.searchBooks(api: api)
                            }
                        }
                        .font(LKSFont.captionMedium)
                        .foregroundStyle(LKSColor.primary)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .contentShape(Rectangle())
                        .accessibilityIdentifier("publish-dynamic-book-retry")
                    }
                    .accessibilityIdentifier("publish-dynamic-book-error")
                } else if !viewModel.bookResults.isEmpty {
                    bookResultsList
                }
            }
        }
    }

    private var bookResultsList: some View {
        VStack(spacing: 0) {
            ForEach(Array(viewModel.bookResults.enumerated()), id: \.element.id) { index, book in
                Button {
                    viewModel.selectBook(book)
                } label: {
                    HStack(spacing: LKSSpacing.md) {
                        BookCoverView(url: book.coverURL)
                            .frame(width: 36)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(book.title)
                                .font(LKSFont.bodyMedium)
                                .foregroundStyle(LKSColor.onSurface)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                            Text(book.authorName)
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 0)
                        Image(systemName: "plus.circle")
                            .foregroundStyle(LKSColor.primary)
                    }
                    .padding(.horizontal, LKSSpacing.md)
                    .padding(.vertical, LKSSpacing.xs)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(viewModel.isSending)
                .accessibilityLabel("选择关联书籍 \(book.title)，作者 \(book.authorName)")
                .accessibilityIdentifier("publish-dynamic-book-option-\(book.id)")

                if index < viewModel.bookResults.count - 1 {
                    Rectangle()
                        .fill(LKSColor.outlineVariant)
                        .frame(height: 0.5)
                        .padding(.leading, LKSSpacing.md)
                }
            }
        }
        .background(
            LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
    }

    private func linkedBookRow(_ book: DynamicPublishBook) -> some View {
        HStack(spacing: LKSSpacing.md) {
            BookCoverView(url: book.coverURL)
                .frame(width: 36)
            VStack(alignment: .leading, spacing: 2) {
                Text("关联书籍")
                    .font(LKSFont.badge)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Text(book.title.isEmpty ? "关联书籍" : book.title)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            Spacer(minLength: 0)
            Button {
                viewModel.removeLinkedBook()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 20))
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(viewModel.isSending)
            .accessibilityLabel("移除关联书籍")
            .accessibilityIdentifier("publish-dynamic-book-remove")
        }
        .padding(.horizontal, LKSSpacing.md)
        .padding(.vertical, LKSSpacing.sm)
        .background(
            LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
        )
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("publish-dynamic-book-selected")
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
            if viewModel.canSubmit {
                Button("重试") {
                    submit()
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .accessibilityIdentifier("publish-dynamic-retry")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("publish-dynamic-error")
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
            await viewModel.addImages(images, api: api)
        }
    }

    private func submit() {
        guard viewModel.canSubmit else {
            Task {
                await submitAndHandleLogin()
            }
            return
        }
        isContentFocused = false
        Task {
            await submitAndHandleLogin()
            if let published = viewModel.publishedDynamic {
                onPublished(published)
                dismiss()
            }
        }
    }

    private func submitAndHandleLogin() async {
        await viewModel.submit(api: api, cache: cache)
        if viewModel.requiresLogin {
            showsLoginSheet = true
        }
    }
}
