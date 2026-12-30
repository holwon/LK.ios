import SwiftUI

struct ReaderSettingsPanel: View {
    let settings: ReaderSettings
    let theme: ReaderTheme
    let onChange: (ReaderSettings) -> Void
    let onClose: () -> Void

    var body: some View {
        AdaptiveGlassPanel(
            cornerRadius: 26,
            fallbackColor: Color(uiColor: theme.uiBackgroundColor)
        ) {
            VStack(spacing: 6) {
                headerRow
                fontSizeRow
                lineHeightRow
                themeRow
                widthRow
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 8)
    }

    private var headerRow: some View {
        HStack(spacing: 6) {
            Text("阅读设置")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("reader-settings-panel")
            Spacer(minLength: 4)
            Button {
                var copy = settings
                copy.traditionalChinese.toggle()
                onChange(copy)
            } label: {
                Text(settings.traditionalChinese ? "繁" : "简")
                    .font(.footnote.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("繁体中文")
            .accessibilityValue(settings.traditionalChinese ? "开启" : "关闭")
            .accessibilityHint("关闭时显示简体，开启时显示繁体；仅影响显示，不修改缓存原文")
            .accessibilityIdentifier("reader-traditional-toggle")
            Button("完成") {
                onClose()
            }
            .font(.footnote.weight(.semibold))
            .frame(minWidth: 44, minHeight: 44)
            .accessibilityIdentifier("reader-settings-done")
        }
        .frame(height: 44)
    }

    private var fontSizeRow: some View {
        HStack(spacing: 10) {
            Text("字号")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            Slider(value: binding(\.fontSize), in: 14...24, step: 1)
                .padding(.vertical, 7)
                .accessibilityLabel("字号")
                .accessibilityValue("\(Int(settings.fontSize)) 磅")
                .accessibilityIdentifier("reader-font-size-slider")
            Text("\(Int(settings.fontSize))")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 24, alignment: .trailing)
                .accessibilityIdentifier("reader-font-size-value")
        }
    }

    private var lineHeightRow: some View {
        HStack(spacing: 10) {
            Text("行距")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            Slider(value: binding(\.lineHeight), in: 1.2...2.2, step: 0.1)
                .padding(.vertical, 7)
                .accessibilityLabel("行高")
                .accessibilityValue(String(format: "%.1f 倍", settings.lineHeight))
                .accessibilityIdentifier("reader-line-height-slider")
            Text(String(format: "%.1f", settings.lineHeight))
                .font(.footnote.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 28, alignment: .trailing)
        }
    }

    private var themeRow: some View {
        HStack(spacing: 8) {
            Text("主题")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            Picker("主题", selection: binding(\.theme)) {
                Text("白色").tag(ReaderTheme.white)
                Text("纸张").tag(ReaderTheme.paper)
                Text("灰色").tag(ReaderTheme.gray)
                Text("深色").tag(ReaderTheme.dark)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("阅读主题")
            .accessibilityIdentifier("reader-theme-picker")
        }
        .frame(height: 44)
    }

    private var widthRow: some View {
        HStack(spacing: 8) {
            Text("宽度")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(width: 30, alignment: .leading)
            Picker("内容宽度", selection: binding(\.contentWidth)) {
                Text("窄").tag(ReaderWidth.narrow)
                Text("标准").tag(ReaderWidth.standard)
                Text("宽").tag(ReaderWidth.wide)
            }
            .pickerStyle(.segmented)
            .accessibilityLabel("内容宽度")
            .accessibilityIdentifier("reader-width-picker")
        }
        .frame(height: 44)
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
