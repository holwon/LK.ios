import MediaPlayer
import SwiftUI

struct ReadAloudMiniBar: View {
    let snapshot: ReadAloudController.Snapshot
    let onPlayPause: () -> Void
    let onStop: () -> Void
    let onExpand: () -> Void

    var body: some View {
        HStack(spacing: LKSSpacing.md) {
            VStack(alignment: .leading, spacing: 2) {
                Text(snapshot.bookTitle.isEmpty ? "听书" : snapshot.bookTitle)
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(snapshot.chapterTitle.isEmpty ? "当前章节" : snapshot.chapterTitle)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            Button(action: onPlayPause) {
                Image(systemName: snapshot.state == .playing ? "pause.fill" : "play.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
            }
            .accessibilityLabel(snapshot.state == .playing ? "暂停朗读" : "继续朗读")
            .accessibilityIdentifier("read-aloud-mini-play")

            Button(action: onStop) {
                Image(systemName: "stop.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
            }
            .accessibilityLabel("停止朗读")
            .accessibilityIdentifier("read-aloud-mini-stop")

            Button(action: onExpand) {
                Image(systemName: "chevron.up")
                    .font(.body.weight(.semibold))
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
            }
            .accessibilityLabel("展开听书面板")
            .accessibilityIdentifier("read-aloud-mini-expand")
        }
        .padding(.horizontal, LKSSpacing.lg)
        .padding(.vertical, LKSSpacing.sm)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: LKSRadius.card, style: .continuous))
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.bottom, LKSSpacing.sm)
        .accessibilityIdentifier("read-aloud-mini-bar")
    }
}

struct ReadAloudSheet: View {
    @Bindable var controller: ReadAloudController
    let onStop: () -> Void

    @Environment(\.dismiss) private var dismiss

    private var rateBinding: Binding<Float> {
        Binding(
            get: { controller.settings.rate },
            set: {
                var settings = controller.settings
                settings.rate = $0
                controller.setSettings(settings)
            }
        )
    }

    private var timerBinding: Binding<ReadAloudSleepTimer> {
        Binding(
            get: { controller.settings.sleepTimer },
            set: {
                var settings = controller.settings
                settings.sleepTimer = $0
                controller.setSettings(settings)
            }
        )
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: LKSSpacing.xl) {
                    nowPlaying
                    transport
                    rateSection
                    voiceSection
                    sleepTimerSection
                    noticeSection
                }
                .padding(LKSSpacing.screenMargin)
            }
            .navigationTitle("听书")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("完成") {
                        dismiss()
                    }
                    .accessibilityIdentifier("read-aloud-done")
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("read-aloud-sheet")
    }

    private var nowPlaying: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            Text(controller.snapshot.bookTitle.isEmpty ? "听书" : controller.snapshot.bookTitle)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text(controller.snapshot.chapterTitle.isEmpty ? "当前章节" : controller.snapshot.chapterTitle)
                .font(LKSFont.sectionTitle)
                .foregroundStyle(LKSColor.onSurface)
            if let sentence = controller.snapshot.currentSentence {
                Text(sentence.trimmedText)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(3)
            }
            if controller.snapshot.sentenceCount > 0 {
                Text("第 \(controller.snapshot.sentenceIndex + 1) / \(controller.snapshot.sentenceCount) 句")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var transport: some View {
        HStack(spacing: LKSSpacing.lg) {
            Button {
                controller.previousSentence()
            } label: {
                Image(systemName: "backward.end.fill")
                    .font(.title2)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
            }
            .disabled(controller.snapshot.sentenceIndex <= 0)
            .accessibilityLabel("上一段")
            .accessibilityIdentifier("read-aloud-previous")

            Button {
                if controller.snapshot.state == .playing {
                    controller.pause()
                } else {
                    controller.play()
                }
            } label: {
                Image(systemName: controller.snapshot.state == .playing ? "pause.circle.fill" : "play.circle.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(LKSColor.primary)
            }
            .accessibilityLabel(controller.snapshot.state == .playing ? "暂停朗读" : "开始朗读")
            .accessibilityIdentifier("read-aloud-play-pause")

            Button {
                controller.nextSentence()
            } label: {
                Image(systemName: "forward.end.fill")
                    .font(.title2)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
            }
            .disabled(controller.snapshot.sentenceIndex + 1 >= controller.snapshot.sentenceCount)
            .accessibilityLabel("下一段")
            .accessibilityIdentifier("read-aloud-next")

            Button {
                onStop()
                dismiss()
            } label: {
                Image(systemName: "stop.circle")
                    .font(.title2)
                    .frame(width: LKSSize.touchTarget, height: LKSSize.touchTarget)
            }
            .accessibilityLabel("停止朗读")
            .accessibilityIdentifier("read-aloud-stop")
        }
        .frame(maxWidth: .infinity)
    }

    private var rateSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            HStack {
                Text("语速")
                    .font(LKSFont.bodyMedium)
                Spacer()
                Text(String(format: "%.2f×", controller.settings.rate))
                    .font(LKSFont.captionMedium)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            Slider(
                value: rateBinding,
                in: ReadAloudSettings.rateRange,
                step: 0.05
            )
            .tint(LKSColor.primary)
            .accessibilityLabel("朗读语速")
            .accessibilityIdentifier("read-aloud-rate")
        }
    }

    private var voiceSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("语音")
                .font(LKSFont.bodyMedium)
            if controller.availableVoices.isEmpty {
                Text("系统暂无可用语音")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            } else {
                Picker("语音", selection: Binding(
                    get: { controller.selectedVoice?.identifier ?? "" },
                    set: { identifier in
                        var settings = controller.settings
                        settings.voiceIdentifier = identifier.isEmpty ? nil : identifier
                        controller.setSettings(settings)
                    }
                )) {
                    ForEach(controller.availableVoices, id: \.identifier) { voice in
                        Text("\(voice.name)（\(voice.language)）").tag(voice.identifier)
                    }
                }
                .pickerStyle(.menu)
                .accessibilityIdentifier("read-aloud-voice")
            }
        }
    }

    private var sleepTimerSection: some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("定时关闭")
                .font(LKSFont.bodyMedium)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LKSSpacing.sm) {
                    ForEach(ReadAloudSleepTimer.options, id: \.label) { option in
                        Button {
                            var settings = controller.settings
                            settings.sleepTimer = option
                            controller.setSettings(settings)
                        } label: {
                            Text(option.label)
                                .font(LKSFont.captionMedium)
                                .padding(.horizontal, LKSSpacing.md)
                                .padding(.vertical, LKSSpacing.sm)
                                .background(
                                    controller.settings.sleepTimer == option
                                        ? LKSColor.primaryContainer
                                        : LKSColor.surfaceContainer,
                                    in: Capsule()
                                )
                                .foregroundStyle(
                                    controller.settings.sleepTimer == option
                                        ? LKSColor.primary
                                        : LKSColor.onSurfaceVariant
                                )
                        }
                        .accessibilityIdentifier("read-aloud-timer-\(option.label)")
                    }
                }
            }
            if let deadline = controller.snapshot.sleepDeadline {
                Text("将在 \(deadline.formatted(date: .omitted, time: .shortened)) 停止")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
        }
    }

    @ViewBuilder
    private var noticeSection: some View {
        if let notice = controller.snapshot.notice {
            Text(notice)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.star)
        }
    }
}
