import SwiftUI
import UIKit

struct AnnotationsView: View {
    let bookID: Int?
    let bookTitle: String
    var onSelect: ((Annotation) -> Void)? = nil

    @Environment(AppEnvironment.self) private var environment
    @Environment(\.dismiss) private var dismiss
    @State private var annotations: [Annotation] = []
    @State private var grouped: [(bookID: Int, title: String, annotations: [Annotation])] = []
    @State private var selectedAnnotation: Annotation?
    @State private var isLoaded = false
    @State private var shareCardContent: ShareCardContent?

    private var isBookScoped: Bool {
        bookID != nil
    }

    var body: some View {
        Group {
            if !isLoaded {
                ProgressView("正在加载…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if isBookScoped {
                bookList
            } else {
                globalList
            }
        }
        .navigationTitle(isBookScoped ? "笔记与书摘" : "全部笔记与书摘")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if isLoaded, !annotations.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        exportMarkdown()
                    } label: {
                        Image(systemName: "square.and.arrow.up")
                    }
                    .accessibilityLabel("导出笔记")
                    .accessibilityIdentifier("annotations-export")
                }
            }
            if onSelect != nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("关闭") { dismiss() }
                }
            }
        }
        .sheet(item: $shareCardContent) { content in
            ShareCardPreviewView(content: content)
        }
        .sheet(item: $selectedAnnotation) { annotation in
            AnnotationEditorSheet(
                annotation: annotation,
                onSave: { note, color in
                    Task {
                        await save(annotation.withNote(note, color: color))
                    }
                },
                onDelete: {
                    Task {
                        await delete(annotation.id)
                    }
                },
                onShare: {
                    shareCardContent = ShareCardContentBuilder.excerptCard(
                        bookID: annotation.bookID,
                        bookTitle: bookTitle,
                        author: "",
                        excerpt: annotation.quote,
                        chapterTitle: annotation.chapterTitle.isEmpty ? nil : annotation.chapterTitle
                    )
                }
            )
        }
        .task {
            await load()
        }
        .accessibilityIdentifier("annotations-screen")
    }

    private var bookList: some View {
        List {
            ForEach(annotations) { annotation in
                row(annotation)
                    .swipeActions(edge: .trailing) {
                        Button(role: .destructive) {
                            Task { await delete(annotation.id) }
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                    }
            }
        }
        .listStyle(.plain)
        .overlay {
            if annotations.isEmpty {
                EmptyStateView(
                    title: "还没有笔记",
                    message: "在阅读时选中文字，即可写笔记或发表段评",
                    systemImage: "highlighter"
                )
            }
        }
    }

    private var globalList: some View {
        List {
            ForEach(grouped, id: \.bookID) { group in
                NavigationLink(value: AppRoute.annotations(bookID: group.bookID, bookTitle: group.title)) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(group.title.isEmpty ? "书籍 \(group.bookID)" : group.title)
                            .font(LKSFont.bodyMedium)
                        Text("\\(group.annotations.count) 条笔记与书摘")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                    }
                }
                .accessibilityIdentifier("annotations-book-\\(group.bookID)")
            }
        }
        .listStyle(.plain)
        .overlay {
            if grouped.isEmpty {
                EmptyStateView(
                    title: "还没有笔记",
                    message: "在阅读时选中文字，即可写笔记或发表段评",
                    systemImage: "highlighter"
                )
            }
        }
    }

    private func row(_ annotation: Annotation) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(annotation.chapterTitle.isEmpty ? "第 \\(annotation.chapterID) 章" : annotation.chapterTitle)
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                Spacer()
                if annotation.orphaned {
                    Text("正文已更新")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.star)
                } else if annotation.hasNote {
                    Circle()
                        .fill(annotation.color.markerColor)
                        .frame(width: 8, height: 8)
                }
            }
            Text(annotation.quote)
                .font(LKSFont.body)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(3)
                .padding(.vertical, 4)
                .padding(.horizontal, 8)
                .background(annotation.color.lightBackground, in: RoundedRectangle(cornerRadius: 6))
            if annotation.hasNote {
                Text(annotation.note)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(2)
            }
        }
        .padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .onTapGesture {
            if let onSelect {
                onSelect(annotation)
            } else {
                selectedAnnotation = annotation
            }
        }
        .accessibilityIdentifier("annotation-row-\\(annotation.id.uuidString)")
    }

    private func load() async {
        do {
            if let bookID {
                annotations = try await environment.annotationStore.annotations(bookID: bookID)
            } else {
                annotations = try await environment.annotationStore.all()
                grouped = try await environment.annotationStore.groupedByBook()
            }
        } catch {
            annotations = []
            grouped = []
        }
        isLoaded = true
    }

    private func save(_ annotation: Annotation) async {
        try? await environment.annotationStore.save(annotation)
        await load()
    }

    private func delete(_ id: UUID) async {
        try? await environment.annotationStore.remove(id: id)
        await load()
    }

    private func exportMarkdown() {
        let text = AnnotationMarkdownExporter.export(annotations, bookTitle: bookID == nil ? nil : bookTitle)
        let controller = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        guard let window = UIApplication.shared.connectedScenes
            .compactMap({ $0 as? UIWindowScene })
            .flatMap({ $0.windows })
            .first(where: { $0.isKeyWindow }),
              let root = window.rootViewController else {
            return
        }
        root.present(controller, animated: true)
    }

    private func share(_ items: [Annotation]) {
        guard let first = items.first else { return }
        shareCardContent = ShareCardContentBuilder.excerptCard(
            bookID: first.bookID,
            bookTitle: bookTitle,
            author: "",
            excerpt: first.quote,
            chapterTitle: first.chapterTitle.isEmpty ? nil : first.chapterTitle
        )
    }
}
