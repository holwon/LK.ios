import SwiftUI

struct RatingSheetView: View {
    let viewModel: RatingViewModel
    let api: any APIClient
    let cache: CommunityCache
    var bookTitle: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(SessionManager.self) private var sessionManager
    @FocusState private var isTextFocused: Bool

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView {
                    if viewModel.hasRated {
                        alreadyRatedContent
                    } else {
                        formContent
                    }
                }
                .scrollDismissesKeyboard(.interactively)

                if !viewModel.hasRated {
                    submitBar
                }
            }
            .background(LKSColor.surface)
            .navigationTitle(viewModel.hasRated ? "我的评分" : "给本书评分")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(viewModel.hasRated ? "关闭" : "取消") {
                        dismiss()
                    }
                    .disabled(viewModel.isSubmitting)
                    .frame(minWidth: LKSSize.touchTarget, minHeight: LKSSize.touchTarget)
                    .accessibilityIdentifier("rating-cancel")
                }
            }
            .interactiveDismissDisabled(viewModel.isSubmitting)
            .task {
                if viewModel.phase == .idle {
                    await viewModel.loadIfNeeded(api: api, cache: cache)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var formContent: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.lg) {
            if let bookTitle, !bookTitle.isEmpty {
                Text(bookTitle)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }

            starPicker

            VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                Text("文字评价（必填）")
                    .font(LKSFont.headline)
                    .foregroundStyle(LKSColor.onSurface)

                inputArea

                HStack(alignment: .firstTextBaseline, spacing: LKSSpacing.sm) {
                    if let message = viewModel.validationMessage {
                        Text(message)
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.error)
                            .fixedSize(horizontal: false, vertical: true)
                            .accessibilityIdentifier("rating-validation-hint")
                    } else {
                        Text("每人每书仅可评分一次")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                    Spacer(minLength: LKSSpacing.sm)
                    Text("\(viewModel.reviewText.count) / \(CommentComposerLimits.maxLength)")
                        .font(LKSFont.caption)
                        .foregroundStyle(
                            viewModel.reviewText.count > CommentComposerLimits.maxLength
                                ? LKSColor.error
                                : LKSColor.onSurfaceVariant
                        )
                        .monospacedDigit()
                        .accessibilityIdentifier("rating-text-count")
                }
            }

            if let errorMessage = viewModel.errorMessage {
                errorRow(errorMessage)
            }
        }
        .padding(LKSSpacing.screenMargin)
    }

    private var starPicker: some View {
        VStack(spacing: LKSSpacing.sm) {
            HStack(spacing: LKSSpacing.sm) {
                ForEach(1...5, id: \.self) { star in
                    Button {
                        viewModel.updateSelectedStars(star)
                    } label: {
                        Image(systemName: star <= viewModel.selectedStars ? "star.fill" : "star")
                            .font(.system(size: 34, weight: .regular))
                            .foregroundStyle(star <= viewModel.selectedStars ? LKSColor.star : LKSColor.outline)
                            .frame(minWidth: LKSSize.iconButton, minHeight: LKSSize.iconButton)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(viewModel.isSubmitting)
                    .accessibilityLabel("\(star) 星")
                    .accessibilityAddTraits(star == viewModel.selectedStars ? .isSelected : [])
                    .accessibilityIdentifier("rating-star-\(star)")
                }
            }
            .frame(maxWidth: .infinity)

            Text(viewModel.selectedStars > 0 ? "已选 \(viewModel.selectedStars) 星" : "请选择 1–5 星")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityIdentifier("rating-selected-label")
        }
    }

    private var inputArea: some View {
        ZStack(alignment: .topLeading) {
            if viewModel.reviewText.isEmpty {
                Text("写下你的文字评价（必填）…")
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .padding(.top, LKSSpacing.md + 8)
                    .padding(.leading, LKSSpacing.md + 5)
                    .allowsHitTesting(false)
            }
            TextEditor(text: Binding(
                get: { viewModel.reviewText },
                set: { viewModel.updateReviewText($0) }
            ))
            .font(LKSFont.body)
            .foregroundStyle(LKSColor.onSurface)
            .scrollContentBackground(.hidden)
            .frame(minHeight: 140)
            .padding(LKSSpacing.md)
            .focused($isTextFocused)
            .disabled(viewModel.isSubmitting)
            .accessibilityIdentifier("rating-text-input")
        }
        .background(
            LKSColor.surfaceContainer,
            in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                .stroke(LKSColor.outline, lineWidth: 1)
        }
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
                .accessibilityIdentifier("rating-retry")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("rating-error")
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
                        Text("提交评分")
                    }
                }
            }
            .buttonStyle(LKSPrimaryButtonStyle())
            .disabled(!viewModel.canSubmit)
            .accessibilityIdentifier("rating-submit")
            .padding(.horizontal, LKSSpacing.screenMargin)
            .padding(.vertical, LKSSpacing.md)
        }
        .background(LKSColor.surface)
    }

    private var alreadyRatedContent: some View {
        VStack(spacing: LKSSpacing.lg) {
            VStack(spacing: LKSSpacing.sm) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 44))
                    .foregroundStyle(LKSColor.primary)
                    .accessibilityHidden(true)
                Text(RatingViewModel.duplicateMessage)
                    .font(LKSFont.sectionTitle)
                    .foregroundStyle(LKSColor.onSurface)
                    .multilineTextAlignment(.center)
                    .accessibilityIdentifier("rating-already-rated")
            }

            if let stars = viewModel.myStars, stars > 0 {
                HStack(spacing: LKSSpacing.xs) {
                    ForEach(1...5, id: \.self) { index in
                        Image(systemName: index <= stars ? "star.fill" : "star")
                            .font(.system(size: 28))
                            .foregroundStyle(index <= stars ? LKSColor.star : LKSColor.outline)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("我的评分 \(stars) 星")
                .accessibilityIdentifier("rating-my-stars")

                Text("你已给出 \(stars) 星评价，每人每书仅可评分一次。")
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .multilineTextAlignment(.center)
            }

            if let content = viewModel.myRatingComment?.content, !content.isEmpty {
                Text(content)
                    .font(LKSFont.body)
                    .foregroundStyle(LKSColor.onSurface)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(LKSSpacing.md)
                    .background(
                        LKSColor.surfaceContainer,
                        in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous)
                    )
                    .accessibilityIdentifier("rating-my-review-content")
            }

            Button("查看评分列表") {
                viewModel.openRatingList()
            }
            .buttonStyle(LKSOutlineButtonStyle())
            .accessibilityIdentifier("rating-sheet-view-list")

            Button("完成") {
                dismiss()
            }
            .buttonStyle(LKSSecondaryButtonStyle())
            .accessibilityIdentifier("rating-done")
        }
        .padding(LKSSpacing.lg)
        .frame(maxWidth: .infinity)
    }

    private func submit() {
        isTextFocused = false
        Task {
            await viewModel.submit(
                api: api,
                cache: cache,
                onUnauthorized: { await sessionManager.handleSessionExpired() }
            )
        }
    }
}
