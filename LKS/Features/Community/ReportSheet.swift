import SwiftUI

struct ReportSheet: View {
    let api: any APIClient
    var onSubmitted: ((String) -> Void)?
    var onUnauthorized: @MainActor () async -> Void = {}
    var onDraftSnapshot: ((ReportDraftSnapshot) -> Void)?
    @State private var viewModel: ReportViewModel
    @FocusState private var isTextFocused: Bool

    @Environment(\.dismiss) private var dismiss

    init(
        target: ReportTarget,
        api: any APIClient,
        initialSnapshot: ReportDraftSnapshot? = nil,
        onSubmitted: ((String) -> Void)? = nil,
        onDraftSnapshot: ((ReportDraftSnapshot) -> Void)? = nil,
        onUnauthorized: @escaping @MainActor () async -> Void = {}
    ) {
        self.api = api
        self.onSubmitted = onSubmitted
        self.onDraftSnapshot = onDraftSnapshot
        self.onUnauthorized = onUnauthorized
        _viewModel = State(initialValue: ReportViewModel(target: target, snapshot: initialSnapshot))
    }

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.didSubmit {
                    successView
                } else {
                    switch viewModel.phase {
                    case .idle, .loading:
                        loadingView
                    case .failed(let message):
                        failedView(message)
                    case .loaded:
                        if viewModel.availableReasons.isEmpty {
                            emptyView
                        } else {
                            formView
                        }
                    }
                }
            }
            .background(LKSColor.surface)
            .navigationTitle("举报")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .disabled(viewModel.isSubmitting)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("report-cancel")
                }
            }
            .interactiveDismissDisabled(viewModel.isSubmitting || viewModel.didSubmit)
        }
        .presentationDetents([.large])
        .task {
            await viewModel.load(api: api)
        }
        .task(id: viewModel.didSubmit) {
            guard viewModel.didSubmit else {
                return
            }
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else {
                return
            }
            onSubmitted?(viewModel.successMessage ?? "举报已提交")
            dismiss()
        }
    }

    private var loadingView: some View {
        VStack(spacing: LKSSpacing.md) {
            ProgressView()
            Text("正在加载举报原因…")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("report-loading")
    }

    private func failedView(_ message: String) -> some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
            Text("举报原因加载失败")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Text(message)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button("重试") {
                Task {
                    await viewModel.retry(api: api)
                }
            }
            .buttonStyle(LKSSecondaryButtonStyle())
            .fixedSize()
            .accessibilityIdentifier("report-load-retry")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("report-load-error")
    }

    private var emptyView: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "exclamationmark.bubble")
                .font(.system(size: 40, weight: .regular))
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityHidden(true)
            Text("暂无可选的举报原因")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            Button("重试") {
                Task {
                    await viewModel.retry(api: api)
                }
            }
            .buttonStyle(LKSSecondaryButtonStyle())
            .fixedSize()
            .accessibilityIdentifier("report-load-retry")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("report-empty")
    }

    private var formView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LKSSpacing.xl) {
                reasonSection
                explanationSection
                if viewModel.supportsBlockUser {
                    blockUserSection
                }
                if let errorMessage = viewModel.errorMessage {
                    submitErrorRow(errorMessage)
                }
            }
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.vertical, LKSSpacing.lg)
        }
        .scrollDismissesKeyboard(.interactively)
        .safeAreaInset(edge: .bottom) {
            submitBar
        }
    }

    private var reasonSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("举报原因")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)
            VStack(spacing: 0) {
                ForEach(Array(viewModel.availableReasons.enumerated()), id: \.element.id) { index, reason in
                    reasonRow(reason)
                    if index < viewModel.availableReasons.count - 1 {
                        Rectangle()
                            .fill(LKSColor.outlineVariant)
                            .frame(height: 0.5)
                    }
                }
            }
            .background(
                LKSColor.surfaceContainer,
                in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
            )
            .clipShape(RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
        }
    }

    private func reasonRow(_ reason: ReportReason) -> some View {
        let isSelected = viewModel.selectedReasonCode == reason.code
        return Button {
            viewModel.selectReason(reason.code)
        } label: {
            HStack(spacing: LKSSpacing.md) {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(isSelected ? LKSColor.primary : LKSColor.onSurfaceVariant)
                Text(reason.text)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, LKSSpacing.md)
            .padding(.vertical, LKSSpacing.sm)
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(viewModel.isSubmitting)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("report-reason-\(reason.code)")
    }

    private var explanationSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("具体问题说明\(viewModel.reasonTextRequired ? "（必填）" : "")")
                .font(LKSFont.headline)
                .foregroundStyle(LKSColor.onSurface)

            ZStack(alignment: .topLeading) {
                if viewModel.reasonText.isEmpty {
                    Text(viewModel.placeholder)
                        .font(LKSFont.body)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                        .padding(.top, LKSSpacing.md + 8)
                        .padding(.leading, LKSSpacing.md + 5)
                        .allowsHitTesting(false)
                }
                TextEditor(text: reasonTextBinding)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 132)
                    .padding(LKSSpacing.md)
                    .disabled(viewModel.isSubmitting)
                    .focused($isTextFocused)
                    .accessibilityIdentifier("report-reason-text")
            }
            .background(
                LKSColor.surfaceContainer,
                in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    .stroke(LKSColor.outline, lineWidth: 1)
            }

            HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
                Text("至少 \(viewModel.reasonTextMinLength) 个有效文字，最多 \(viewModel.reasonTextMaxLength) 字")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("report-reason-text-hint")
                Spacer(minLength: 0)
                Text("\(viewModel.effectiveTextLength)")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .monospacedDigit()
                    .accessibilityIdentifier("report-reason-text-count")
            }

            if viewModel.showsValidationMessage, let message = viewModel.validationMessage {
                Text(message)
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.error)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("report-validation-error")
            }
        }
    }

    private var blockUserSection: some View {
        Toggle(isOn: blockUserBinding) {
            VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                Text("同时拉黑对方")
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                Text("对方将无法回复或私信你")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .tint(LKSColor.primary)
        .padding(LKSSpacing.md)
        .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
        .background(
            LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
        )
        .disabled(viewModel.isSubmitting)
        .accessibilityIdentifier("report-block-user")
    }

    private func submitErrorRow(_ message: String) -> some View {
        HStack(spacing: LKSSpacing.sm) {
            Image(systemName: "exclamationmark.circle")
                .foregroundStyle(LKSColor.error)
            Text(message)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.error)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Button("重试") {
                submit()
            }
            .font(LKSFont.captionMedium)
            .foregroundStyle(LKSColor.primary)
            .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
            .contentShape(Rectangle())
            .accessibilityIdentifier("report-submit-retry")
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("report-submit-error")
    }

    private var submitBar: some View {
        VStack(spacing: 0) {
            Rectangle()
                .fill(LKSColor.outlineVariant)
                .frame(height: 0.5)
            Button {
                submit()
            } label: {
                Group {
                    if viewModel.isSubmitting {
                        ProgressView()
                            .tint(LKSColor.onPrimary)
                    } else {
                        Text("提交举报")
                    }
                }
            }
            .buttonStyle(LKSPrimaryButtonStyle())
            .disabled(!viewModel.canSubmit)
            .accessibilityIdentifier("report-submit")
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.vertical, LKSSpacing.md)
        }
        .background(LKSColor.surface)
    }

    private var successView: some View {
        VStack(spacing: LKSSpacing.md) {
            Image(systemName: "checkmark.circle.fill")
                .font(.system(size: 52, weight: .regular))
                .foregroundStyle(LKSColor.primary)
                .accessibilityHidden(true)
            Text("举报已提交")
                .font(LKSFont.sectionTitle)
                .foregroundStyle(LKSColor.onSurface)
            Text("感谢你的反馈，我们会尽快处理")
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .multilineTextAlignment(.center)
            Button("完成") {
                dismiss()
            }
            .buttonStyle(LKSSecondaryButtonStyle())
            .fixedSize()
            .padding(.top, LKSSpacing.sm)
            .accessibilityIdentifier("report-done")
        }
        .padding(LKSSpacing.xl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("report-success")
    }

    private var reasonTextBinding: Binding<String> {
        Binding(
            get: { viewModel.reasonText },
            set: { viewModel.updateReasonText($0) }
        )
    }

    private var blockUserBinding: Binding<Bool> {
        Binding(
            get: { viewModel.blockUser },
            set: { viewModel.setBlockUser($0) }
        )
    }

    private func submit() {
        isTextFocused = false
        Task {
            await viewModel.submit(api: api, onUnauthorized: {
                onDraftSnapshot?(viewModel.snapshot)
                await onUnauthorized()
            })
        }
    }
}
