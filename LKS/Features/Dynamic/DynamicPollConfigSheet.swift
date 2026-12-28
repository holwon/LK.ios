import SwiftUI

struct DynamicPollConfigSheet: View {
    let api: any APIClient
    let onSave: (DynamicPollDraft) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var description = ""
    @State private var options: [String] = ["", ""]
    @State private var allowsMultiple = false
    @State private var deadline = Calendar.current.date(byAdding: .day, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
    @State private var showValidation = false
    @State private var errorMessage: String?

    private var draft: DynamicPollDraft {
        DynamicPollDraft(
            title: title,
            description: description,
            deadline: deadline,
            allowsMultiple: allowsMultiple,
            options: options.enumerated().map { index, text in
                DynamicPollOptionDraft(id: "opt-\(index + 1)", text: text)
            }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("投票标题") {
                    TextField("最多 32 字", text: $title)
                        .accessibilityIdentifier("dynamic-poll-title")
                }
                Section("说明（选填）") {
                    TextField("最多 80 字", text: $description)
                        .accessibilityIdentifier("dynamic-poll-description")
                }
                Section("选项") {
                    ForEach(options.indices, id: \.self) { index in
                        HStack {
                            TextField("选项 \(index + 1)", text: $options[index])
                                .accessibilityIdentifier("dynamic-poll-option-\(index)")
                            if options.count > 2 {
                                Button(role: .destructive) {
                                    options.remove(at: index)
                                } label: {
                                    Image(systemName: "minus.circle")
                                }
                                .accessibilityLabel("删除选项 \(index + 1)")
                            }
                        }
                    }
                    if options.count < 6 {
                        Button("添加选项") {
                            options.append("")
                        }
                        .accessibilityIdentifier("dynamic-poll-add-option")
                    }
                }
                Section("规则") {
                    Toggle("允许多选", isOn: $allowsMultiple)
                        .accessibilityIdentifier("dynamic-poll-multiple")
                    DatePicker(
                        "截止时间",
                        selection: $deadline,
                        in: Date().addingTimeInterval(DynamicPollDraft.minimumDeadlineOffset)...
                    )
                    .accessibilityIdentifier("dynamic-poll-deadline")
                }
                if showValidation, let error = draft.validationError {
                    Section {
                        Text(error)
                            .foregroundStyle(LKSColor.error)
                            .accessibilityIdentifier("dynamic-poll-config-error")
                    }
                }
                if let errorMessage {
                    Section {
                        Text(errorMessage)
                            .foregroundStyle(LKSColor.error)
                    }
                }
            }
            .navigationTitle("配置投票")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("保存") {
                        if let error = draft.validationError {
                            showValidation = true
                            errorMessage = error
                            return
                        }
                        onSave(draft)
                        dismiss()
                    }
                    .accessibilityIdentifier("dynamic-poll-save")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .accessibilityIdentifier("dynamic-poll-config-sheet")
    }
}
