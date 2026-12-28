import SwiftUI

struct AnnotationEditorSheet: View {
    let annotation: Annotation
    let onSave: (String, AnnotationColor) -> Void
    let onDelete: () -> Void
    let onShare: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var note: String
    @State private var color: AnnotationColor

    init(
        annotation: Annotation,
        onSave: @escaping (String, AnnotationColor) -> Void,
        onDelete: @escaping () -> Void,
        onShare: @escaping () -> Void
    ) {
        self.annotation = annotation
        self.onSave = onSave
        self.onDelete = onDelete
        self.onShare = onShare
        _note = State(initialValue: annotation.note)
        _color = State(initialValue: annotation.color)
    }

    private var validationError: String? {
        AnnotationDraft(quote: annotation.quote, note: note, color: color).validationError
    }

    @State private var shareCardContent: ShareCardContent?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.lg) {
                    VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                        Text("摘录")
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        Text(annotation.quote)
                            .font(LKSFont.body)
                            .foregroundStyle(LKSColor.onSurface)
                            .padding(LKSSpacing.md)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(color.lightBackground, in: RoundedRectangle(cornerRadius: LKSRadius.card))
                    }

                    VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                        Text("颜色")
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                        HStack(spacing: LKSSpacing.md) {
                            ForEach(AnnotationColor.allCases, id: \.self) { option in
                                Button {
                                    color = option
                                } label: {
                                    Circle()
                                        .fill(option.markerColor)
                                        .frame(width: 32, height: 32)
                                        .overlay {
                                            if color == option {
                                                Circle().stroke(LKSColor.primary, lineWidth: 2.5)
                                            }
                                        }
                                }
                                .accessibilityLabel(option.displayName)
                                .accessibilityIdentifier("annotation-color-\\(option.rawValue)")
                            }
                        }
                    }

                    VStack(alignment: .leading, spacing: LKSSpacing.sm) {
                        HStack {
                            Text("笔记")
                                .font(LKSFont.captionMedium)
                                .foregroundStyle(LKSColor.onSurfaceVariant)
                            Spacer()
                            Text("\\(note.count)/\\(Annotation.noteLimit)")
                                .font(LKSFont.badge)
                                .foregroundStyle(note.count > Annotation.noteLimit ? LKSColor.error : LKSColor.onSurfaceVariant)
                        }
                        TextEditor(text: $note)
                            .frame(minHeight: 140)
                            .padding(LKSSpacing.sm)
                            .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
                            .accessibilityIdentifier("annotation-note-field")
                        if let validationError {
                            Text(validationError)
                                .font(LKSFont.caption)
                                .foregroundStyle(LKSColor.error)
                        }
                    }

                    if annotation.orphaned {
                        Text("正文已更新，原位置可能变化")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.star)
                    }
                }
                .padding(LKSSpacing.screenMargin)
            }
            .navigationTitle("笔记详情")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        onSave(note, color)
                        dismiss()
                    }
                    .disabled(validationError != nil)
                    .accessibilityIdentifier("annotation-save")
                }
                ToolbarItem(placement: .bottomBar) {
                    HStack {
                        Button(role: .destructive) {
                            onDelete()
                            dismiss()
                        } label: {
                            Label("删除", systemImage: "trash")
                        }
                        .accessibilityIdentifier("annotation-delete")
                        Spacer()
                        Button {
                            onShare()
                        } label: {
                            Label("分享", systemImage: "square.and.arrow.up")
                        }
                        .accessibilityIdentifier("annotation-share")
                    }
                }
            }
        }
        .sheet(item: $shareCardContent) { content in
            ShareCardPreviewView(content: content)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("annotation-editor-sheet")
    }
}
