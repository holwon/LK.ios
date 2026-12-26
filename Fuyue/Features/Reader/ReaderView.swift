import SwiftUI

struct ReaderView: View {
    let target: ReaderTarget
    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var viewModel: ReaderViewModel

    init(target: ReaderTarget) {
        self.target = target
        _viewModel = State(initialValue: ReaderViewModel(target: target))
    }

    var body: some View {
        VStack(spacing: 0) {
            topBar
            Divider()
            content
        }
        .background(theme.backgroundColor.ignoresSafeArea())
        .preferredColorScheme(theme == .dark ? .dark : .light)
        .task {
            await viewModel.loadIfNeeded(api: environment.api)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("reader-screen")
    }

    private var theme: ReaderTheme {
        viewModel.settings.theme
    }

    private var topBar: some View {
        HStack(spacing: 12) {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.body.weight(.semibold))
            }
            .accessibilityLabel("关闭")

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.bookTitle.isEmpty ? "阅读" : viewModel.bookTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(viewModel.chapterTitle.isEmpty ? "加载中…" : viewModel.chapterTitle)
                    .font(.headline)
                    .lineLimit(1)
                    .accessibilityIdentifier("reader-chapter-title")
            }

            Spacer(minLength: 8)

            Button {
                Task {
                    await viewModel.goToPrevious(api: environment.api)
                }
            } label: {
                Image(systemName: "chevron.up")
                    .font(.body.weight(.semibold))
                    .frame(width: 32, height: 32)
            }
            .disabled(!viewModel.canGoPrevious)
            .accessibilityLabel("上一章")
            .accessibilityIdentifier("reader-prev-button")

            Button {
                Task {
                    await viewModel.goToNext(api: environment.api)
                }
            } label: {
                Image(systemName: "chevron.down")
                    .font(.body.weight(.semibold))
                    .frame(width: 32, height: 32)
            }
            .disabled(!viewModel.canGoNext)
            .accessibilityLabel("下一章")
            .accessibilityIdentifier("reader-next-button")
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(theme.backgroundColor)
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .idle, .loading:
            ProgressView("正在加载…")
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .failed(let message):
            ErrorStateView(message: message) {
                Task {
                    await viewModel.retry(api: environment.api)
                }
            }
        case .locked:
            lockedView
        case .loaded:
            documentView
        }
    }

    private var documentView: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array((viewModel.document?.blocks ?? []).enumerated()), id: \.offset) { _, block in
                    blockView(block)
                }
                footer
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .id(viewModel.currentChapterID)
    }

    @ViewBuilder
    private func blockView(_ block: ReaderBlock) -> some View {
        switch block {
        case .paragraph(let paragraph):
            if !paragraph.text.isEmpty {
                Text(displayText(paragraph))
                    .font(.system(size: viewModel.settings.fontSize))
                    .lineSpacing(max(0, (viewModel.settings.lineHeight - 1) * viewModel.settings.fontSize))
                    .foregroundStyle(theme.textColor)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.top, paragraph.spacingBefore)
                    .padding(.bottom, paragraph.spacingAfter)
                    .textSelection(.enabled)
            }
        case .image(let image):
            ReaderImageView(image: image)
                .padding(.vertical, 8)
        }
    }

    private func displayText(_ paragraph: ParagraphBlock) -> String {
        guard paragraph.indentEm > 0, !paragraph.text.hasPrefix("\u{3000}") else {
            return paragraph.text
        }
        return String(repeating: "\u{3000}", count: paragraph.indentEm) + paragraph.text
    }

    private var footer: some View {
        VStack(spacing: 12) {
            Divider()
                .padding(.top, 24)
            if viewModel.canGoNext {
                Button {
                    Task {
                        await viewModel.goToNext(api: environment.api)
                    }
                } label: {
                    Text("下一章")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(FuyueColor.accent)
                .accessibilityIdentifier("reader-bottom-next")
            } else {
                Text("已是最后一章")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.bottom, 16)
    }

    private var lockedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "lock.fill")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)

            Text(viewModel.chapterTitle.isEmpty ? "本章暂不可阅读" : viewModel.chapterTitle)
                .font(.title3.bold())
                .multilineTextAlignment(.center)

            if let lockLabel = viewModel.access.lockLabel {
                Text(lockLabel)
                    .font(.footnote.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.orange.opacity(0.15), in: Capsule())
                    .foregroundStyle(.orange)
            }

            Text(lockMessage)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Button("去网页解锁") {
                openBookPage()
            }
            .buttonStyle(.borderedProminent)
            .tint(FuyueColor.accent)
            .accessibilityIdentifier("reader-unlock-button")
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var lockMessage: String {
        switch viewModel.access {
        case .coin(let price, _):
            "本章需要 \(price) 轻币解锁。请前往网页版解锁后回到 App 阅读。"
        case .braveRequired:
            "本章需要完成勇者题后解锁。请前往网页版完成挑战后回到 App 阅读。"
        case .unknown:
            "本章暂不可阅读，请前往网页版查看。"
        case .publicAccess:
            "本章暂不可阅读。"
        }
    }

    private func openBookPage() {
        let bookID = viewModel.detail?.bookID ?? viewModel.bookID
        guard let url = URL(string: "https://www.lightnovel.fun/book/\(bookID)") else {
            return
        }
        openURL(url)
    }
}

private struct ReaderImageView: View {
    let image: ImageBlock

    var body: some View {
        ZStack {
            placeholder
            AsyncImage(url: imageURL) { phase in
                switch phase {
                case .success(let loaded):
                    loaded
                        .resizable()
                        .scaledToFit()
                case .failure:
                    EmptyView()
                case .empty:
                    ProgressView()
                @unknown default:
                    EmptyView()
                }
            }
        }
        .aspectRatio(aspectRatio, contentMode: .fit)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityLabel("插图")
    }

    private var placeholder: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(Color(uiColor: .secondarySystemFill))
            Image(systemName: "photo")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
    }

    private var aspectRatio: CGFloat {
        let value = image.aspectRatio
        guard value.isFinite, value > 0.1 else {
            return 2.0 / 3.0
        }
        return CGFloat(value)
    }

    private var imageURL: URL? {
        let string = image.sourceURL.absoluteString.replacingOccurrences(of: "&amp;", with: "&")
        return URL(string: string)
    }
}

private extension ReaderTheme {
    var backgroundColor: Color {
        switch self {
        case .white:
            .white
        case .paper:
            Color(red: 0.96, green: 0.93, blue: 0.86)
        case .gray:
            Color(uiColor: .systemGray6)
        case .dark:
            Color(red: 0.09, green: 0.09, blue: 0.10)
        }
    }

    var textColor: Color {
        switch self {
        case .white, .gray:
            Color(red: 0.12, green: 0.12, blue: 0.13)
        case .paper:
            Color(red: 0.20, green: 0.16, blue: 0.10)
        case .dark:
            Color(white: 0.90)
        }
    }
}
