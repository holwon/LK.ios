import SwiftUI

struct DynamicPollEntryRow: View {
    let poll: DynamicPoll
    let onOpen: () -> Void

    private var statusText: String {
        if poll.isEnded(now: Date()) {
            return "已到期 · 查看投票"
        }
        return poll.voted ? "已参与 · 查看结果" : "参与"
    }

    var body: some View {
        Button(action: onOpen) {
            HStack(spacing: LKSSpacing.sm) {
                Image(systemName: "chart.bar.fill")
                    .foregroundStyle(LKSColor.primary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(poll.title)
                        .font(LKSFont.bodyMedium)
                        .foregroundStyle(LKSColor.onSurface)
                        .lineLimit(1)
                    Text("\(poll.participantCount) 人参与")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                }
                Spacer(minLength: 4)
                Text(statusText)
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.primary)
            }
            .padding(LKSSpacing.sm)
            .frame(minHeight: LKSSize.touchTarget)
            .background(LKSColor.primaryContainer.opacity(0.45), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("投票：\(poll.title)，\(poll.participantCount) 人参与，\(statusText)")
        .accessibilityIdentifier("dynamic-poll-entry-\(poll.id)")
    }
}

struct DynamicPollSheet: View {
    let authorName: String
    let isGuest: Bool
    let onSubmit: (Set<String>) async -> Result<DynamicPoll, Error>

    @Environment(\.dismiss) private var dismiss
    @State private var poll: DynamicPoll
    @State private var selection: Set<String> = []
    @State private var isSubmitting = false
    @State private var errorMessage: String?

    init(
        poll: DynamicPoll,
        authorName: String,
        isGuest: Bool,
        onSubmit: @escaping (Set<String>) async -> Result<DynamicPoll, Error>
    ) {
        _poll = State(initialValue: poll)
        _selection = State(initialValue: poll.selectedOptionIDs)
        self.authorName = authorName
        self.isGuest = isGuest
        self.onSubmit = onSubmit
    }

    private var isReadOnly: Bool {
        poll.voted || poll.isEnded(now: Date())
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.lg) {
                    VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                        Text(authorName.isEmpty ? "投票" : "\(authorName) 发起的投票")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Text(poll.title)
                            .font(LKSFont.sectionTitle)
                            .foregroundStyle(LKSColor.onSurface)
                        if !poll.description.isEmpty {
                            Text(poll.description)
                                .font(LKSFont.bodyMedium)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                        }
                        HStack(spacing: LKSSpacing.sm) {
                            Text("\(poll.participantCount) 人参与")
                            Text(poll.allowsMultiple ? "多选" : "单选")
                            if poll.isEnded(now: Date()) {
                                Text("已到期")
                            } else if poll.voted {
                                Text("已参与")
                            }
                        }
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    }

                    ForEach(poll.options) { option in
                        optionRow(option)
                    }

                    if let errorMessage {
                        Text(errorMessage)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .accessibilityIdentifier("dynamic-poll-error")
                    }
                }
                .padding(LKSSpacing.screenMargin)
            }
            .background(LKSColor.surface)
            .navigationTitle("投票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                        .accessibilityIdentifier("dynamic-poll-close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(isSubmitting ? "提交中…" : "提交") {
                        Task {
                            await submitVote()
                        }
                    }
                    .disabled(isReadOnly || isSubmitting || selection.isEmpty || isGuest)
                    .accessibilityIdentifier("dynamic-poll-submit")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("dynamic-poll-sheet")
    }

    private func optionRow(_ option: DynamicPollOption) -> some View {
        let selected = selection.contains(option.id)
        let percent = poll.percent(for: option) ?? 0
        return Button {
            guard !isReadOnly else { return }
            if poll.allowsMultiple {
                if selected {
                    selection.remove(option.id)
                } else {
                    selection.insert(option.id)
                }
            } else {
                selection = [option.id]
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: LKSSpacing.sm) {
                    if !isReadOnly {
                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(selected ? LKSColor.primary : LKSColor.onSurfaceVariant)
                    }
                    if let url = option.imageURL {
                        CachedAsyncImage(url: url, cache: nil, contentMode: .fill)
                            .frame(width: 36, height: 36)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                    }
                    Text(option.text)
                        .font(LKSFont.bodyMedium)
                        .foregroundStyle(LKSColor.onSurface)
                    Spacer(minLength: 4)
                    if isReadOnly {
                        Text("\(Int(percent.rounded()))% · \(option.voteCount) 票")
                            .font(LKSFont.badge)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                }
                if isReadOnly {
                    GeometryReader { proxy in
                        ZStack(alignment: .leading) {
                            Capsule().fill(LKSColor.surfaceContainer)
                            Capsule()
                                .fill(selected ? LKSColor.primary : LKSColor.primary.opacity(0.45))
                                .frame(width: proxy.size.width * min(max(percent / 100, 0), 1))
                        }
                    }
                    .frame(height: 6)
                }
            }
            .padding(LKSSpacing.md)
            .background(
                selected ? LKSColor.primaryContainer.opacity(0.55) : LKSColor.surfaceContainer,
                in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(isReadOnly)
        .accessibilityIdentifier("dynamic-poll-option-\(option.id)")
    }

    private func submitVote() async {
        guard !selection.isEmpty, !isSubmitting else {
            return
        }
        isSubmitting = true
        errorMessage = nil
        let result = await onSubmit(selection)
        isSubmitting = false
        switch result {
        case .success(let updated):
            poll = updated
            selection = updated.selectedOptionIDs
            dismiss()
        case .failure(let error):
            errorMessage = (error as? APIError)?.userMessage ?? "投票失败，请重试"
        }
    }
}
