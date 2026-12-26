import SwiftUI

struct ReaderSettingsSheet: View {
    let settings: ReaderSettings
    let onChange: (ReaderSettings) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        Text("字号")
                        Slider(
                            value: binding(\.fontSize),
                            in: 14...24,
                            step: 1
                        )
                        .accessibilityLabel("字号")
                        .accessibilityValue("\(Int(settings.fontSize)) 磅")
                        .accessibilityIdentifier("reader-font-size-slider")
                        Text("\(Int(settings.fontSize))")
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 28, alignment: .trailing)
                            .accessibilityIdentifier("reader-font-size-value")
                    }
                } header: {
                    Text("字体")
                }

                Section {
                    HStack {
                        Text("行高")
                        Slider(
                            value: binding(\.lineHeight),
                            in: 1.2...2.2,
                            step: 0.1
                        )
                        .accessibilityLabel("行高")
                        .accessibilityValue(String(format: "%.1f 倍", settings.lineHeight))
                        .accessibilityIdentifier("reader-line-height-slider")
                        Text(String(format: "%.1f", settings.lineHeight))
                            .font(.footnote.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .frame(width: 32, alignment: .trailing)
                    }
                } header: {
                    Text("行距")
                }

                Section {
                    Picker("主题", selection: binding(\.theme)) {
                        Text("白色").tag(ReaderTheme.white)
                        Text("纸张").tag(ReaderTheme.paper)
                        Text("灰色").tag(ReaderTheme.gray)
                        Text("深色").tag(ReaderTheme.dark)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("阅读主题")
                    .accessibilityIdentifier("reader-theme-picker")
                } header: {
                    Text("主题")
                }

                Section {
                    Picker("内容宽度", selection: binding(\.contentWidth)) {
                        Text("窄").tag(ReaderWidth.narrow)
                        Text("标准").tag(ReaderWidth.standard)
                        Text("宽").tag(ReaderWidth.wide)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityLabel("内容宽度")
                    .accessibilityIdentifier("reader-width-picker")
                } header: {
                    Text("内容宽度")
                }

                Section {
                    Toggle("繁体中文", isOn: binding(\.traditionalChinese))
                        .accessibilityHint("仅影响显示，不修改缓存原文")
                        .accessibilityIdentifier("reader-traditional-toggle")
                } footer: {
                    Text("仅影响显示，不修改缓存原文。")
                }
            }
            .navigationTitle("阅读设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .accessibilityIdentifier("reader-settings-done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("reader-settings-sheet")
    }

    private func binding<Value>(
        _ keyPath: WritableKeyPath<ReaderSettings, Value>
    ) -> Binding<Value> {
        Binding(
            get: { settings[keyPath: keyPath] },
            set: { newValue in
                var copy = settings
                copy[keyPath: keyPath] = newValue
                onChange(copy)
            }
        )
    }
}
