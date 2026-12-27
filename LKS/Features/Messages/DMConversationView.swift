import SwiftUI

struct DMConversationView: View {
    let peerUID: Int
    let peerName: String
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var viewModel: DMConversationViewModel

    init(peerUID: Int, peerName: String) {
        self.peerUID = peerUID
        self.peerName = peerName
        _viewModel = State(initialValue: DMConversationViewModel(peerUID: peerUID, peerName: peerName))
    }

    var body: some View {
        messageList
            .background(LKSColor.surface)
            .navigationTitle(peerName.isEmpty ? "私信" : peerName)
            .navigationBarTitleDisplayMode(.inline)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                inputArea
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("dm-conversation-screen")
            .task(id: sessionManager.session?.uid) {
                await open()
            }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: LKSSpacing.sm) {
                    historyHeader
                    chatContent
                    ForEach(viewModel.messages) { message in
                        DMMessageBubbleView(message: message, peerName: viewModel.peerName)
                            .id(message.id)
                    }
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.md)
            }
            .accessibilityIdentifier("dm-message-list")
            .onChange(of: viewModel.phase) { _, phase in
                guard phase == .loaded, let lastID = viewModel.messages.last?.id else {
                    return
                }
                proxy.scrollTo(lastID, anchor: .bottom)
            }
            .onChange(of: viewModel.messages.last?.id) { _, lastID in
                guard viewModel.phase == .loaded, let lastID else {
                    return
                }
                if reduceMotion {
                    proxy.scrollTo(lastID, anchor: .bottom)
                } else {
                    withAnimation(.easeOut(duration: 0.2)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var chatContent: some View {
        switch viewModel.phase {
        case .idle, .loading:
            if viewModel.messages.isEmpty {
                ProgressView("正在加载消息…")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .padding(.top, 64)
                    .accessibilityIdentifier("dm-messages-loading")
            }
        case .failed(let message):
            ErrorStateView(message: message) {
                Task {
                    await retry()
                }
            }
            .frame(minHeight: 240)
            .accessibilityIdentifier("dm-messages-error")
        case .loaded:
            if viewModel.messages.isEmpty {
                Text("还没有消息，打个招呼吧")
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 64)
                    .accessibilityIdentifier("dm-messages-empty")
            }
        }
    }

    @ViewBuilder
    private var historyHeader: some View {
        if viewModel.phase == .loaded {
            if viewModel.isLoadingMore {
                HStack(spacing: LKSSpacing.sm) {
                    ProgressView()
                    Text("正在加载更早的消息…")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, LKSSpacing.sm)
                .accessibilityIdentifier("dm-loading-older")
            } else if let error = viewModel.loadMoreErrorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(error)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Button("重试") {
                        Task {
                            await retryLoadMore()
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("dm-load-more-retry")
                }
                .frame(maxWidth: .infinity)
            } else if viewModel.hasMore {
                Button("加载更早的消息") {
                    Task {
                        await loadMore()
                    }
                }
                .font(LKSFont.captionMedium)
                .foregroundStyle(LKSColor.primary)
                .frame(maxWidth: .infinity, minHeight: LKSSize.touchTarget)
                .contentShape(Rectangle())
                .buttonStyle(.plain)
                .accessibilityIdentifier("dm-load-more")
            }
        }
    }

    private var inputArea: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(height: 0.5)
            if let reason = viewModel.disabledReason {
                HStack(spacing: LKSSpacing.sm) {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Text(reason)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurface)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.sm)
                .background(LKSColor.surfaceContainer)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("dm-disabled-reason")
            } else if let stateError = viewModel.threadStateErrorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(stateError)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.error)
                    Spacer(minLength: 0)
                    Button("重试") {
                        Task {
                            await retryThreadState()
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .accessibilityIdentifier("dm-thread-state-retry")
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.xs)
            }
            if let error = viewModel.sendErrorMessage {
                HStack(spacing: LKSSpacing.sm) {
                    Text(error)
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.error)
                        .accessibilityIdentifier("dm-send-error")
                    Spacer(minLength: 0)
                    Button("重试") {
                        Task {
                            await send()
                        }
                    }
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .contentShape(Rectangle())
                    .disabled(viewModel.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || viewModel.isSending)
                    .accessibilityIdentifier("dm-send-retry")
                }
                .padding(.horizontal, LKSSpacing.screenMargin)
                .padding(.vertical, LKSSpacing.xs)
            }
            HStack(alignment: .bottom, spacing: LKSSpacing.sm) {
                TextField(
                    "输入私信…",
                    text: Binding(
                        get: { viewModel.draft },
                        set: { viewModel.updateDraft($0) }
                    ),
                    axis: .vertical
                )
                .lineLimit(1...5)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurface)
                .padding(.horizontal, LKSSpacing.md)
                .padding(.vertical, LKSSpacing.sm)
                .background(
                    LKSColor.surfaceContainer,
                    in: RoundedRectangle(cornerRadius: 20, style: .continuous)
                )
                .disabled(!viewModel.canSend || viewModel.isSending)
                .accessibilityIdentifier("dm-input")
                .accessibilityLabel("私信内容")

                Button {
                    Task {
                        await send()
                    }
                } label: {
                    Text("发送")
                        .font(LKSFont.button)
                        .foregroundStyle(LKSColor.onPrimary)
                        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                        .padding(.horizontal, LKSSpacing.md)
                        .background(
                            LKSColor.primary.opacity(viewModel.canSubmitDraft ? 1 : 0.4),
                            in: Capsule()
                        )
                }
                .buttonStyle(.plain)
                .disabled(!viewModel.canSubmitDraft)
                .accessibilityLabel("发送私信")
                .accessibilityIdentifier("dm-send-button")
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.vertical, LKSSpacing.sm)
        }
        .background {
            if reduceTransparency {
                LKSColor.surface
            } else {
                Rectangle().fill(.regularMaterial)
            }
        }
    }

    private func open() async {
        let uid = sessionManager.session?.uid
        viewModel.configure(accountUID: uid)
        guard sessionManager.isAuthenticated else {
            return
        }
        await viewModel.open(
            api: environment.api,
            cache: environment.messageStore.cache,
            store: environment.messageStore,
            isLoggedIn: true,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func retry() async {
        await viewModel.retry(
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func retryThreadState() async {
        await viewModel.retryThreadState(
            api: environment.api,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func loadMore() async {
        await viewModel.loadMoreMessages(
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func retryLoadMore() async {
        await viewModel.retryLoadMoreMessages(
            api: environment.api,
            cache: environment.messageStore.cache,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }

    private func send() async {
        await viewModel.send(
            api: environment.api,
            cache: environment.messageStore.cache,
            isLoggedIn: sessionManager.isAuthenticated,
            onUnauthorized: {
                await sessionManager.handleSessionExpired()
            }
        )
    }
}

private struct DMMessageBubbleView: View {
    let message: DMMessage
    let peerName: String

    var body: some View {
        HStack(alignment: .bottom, spacing: LKSSpacing.sm) {
            if message.isMine {
                Spacer(minLength: 56)
            }
            VStack(alignment: message.isMine ? .trailing : .leading, spacing: LKSSpacing.xs) {
                Text(message.content)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .multilineTextAlignment(message.isMine ? .trailing : .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(LKSSpacing.md)
                    .background(
                        bubbleColor,
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .accessibilityLabel(message.isMine ? "我：\(message.content)" : "\(displayPeerName)：\(message.content)")
                if let time = CommentTimeFormatter.string(from: message.time) {
                    Text(time)
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
            }
            if !message.isMine {
                Spacer(minLength: 56)
            }
        }
        .frame(maxWidth: .infinity, alignment: message.isMine ? .trailing : .leading)
    }

    private var bubbleColor: Color {
        message.isMine ? LKSColor.primaryContainer : LKSColor.surfaceContainer
    }

    private var displayPeerName: String {
        let trimmed = peerName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "对方" : trimmed
    }
}
