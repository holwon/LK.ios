import AVFoundation
import Foundation
import Testing
@testable import LKS

private final class FakeSpeechEngine: SpeechEngine {
    private weak var delegate: (any SpeechEngineDelegate)?
    private(set) var utterances: [AVSpeechUtterance] = []
    private(set) var stopCount = 0
    var isSpeaking: Bool = false
    let voices: [AVSpeechSynthesisVoice]

    init(voices: [AVSpeechSynthesisVoice] = []) {
        self.voices = voices
    }

    func setDelegate(_ delegate: (any SpeechEngineDelegate)?) {
        self.delegate = delegate
    }

    func speak(_ utterance: AVSpeechUtterance) {
        utterances.append(utterance)
        isSpeaking = true
        delegate?.speechEngineDidStart(self)
    }

    func stop() {
        stopCount += 1
        isSpeaking = false
    }

    func finishCurrent() {
        isSpeaking = false
        delegate?.speechEngineDidFinish(self)
    }

    func cancelCurrent() {
        isSpeaking = false
        delegate?.speechEngineDidCancel(self)
    }

    func flushCallbacks() async {
        await Task.yield()
    }
}

@MainActor
struct ReadAloudTests {
    private func makeDocument(_ paragraphs: [String]) -> ChapterDocument {
        ChapterDocument(
            id: 1,
            bookID: 1,
            volumeID: 1,
            title: "第一章",
            chapterNo: 1,
            bodyVersion: 1,
            blocks: paragraphs.enumerated().map { index, text in
                .paragraph(
                    ParagraphBlock(
                        number: index + 1,
                        text: text,
                        indentEm: 0,
                        spacingBefore: 0,
                        spacingAfter: 0,
                        anchorRange: nil
                    )
                )
            },
            anchor: nil,
            anchorQuality: .none
        )
    }

    @Test func splitsParagraphsIntoSentencesWithAnchorRanges() {
        let document = makeDocument(["今天天气很好。我们去散步吧！", "第二段。"])
        let sentences = ReadAloudSentenceParser.sentences(in: document, anchorMap: nil)
        #expect(sentences.count == 3)
        #expect(sentences.map(\.paragraphNumber) == [1, 1, 2])
        #expect(sentences[0].trimmedText == "今天天气很好。")
        #expect(sentences[0].anchorRange == 0..<7)
        #expect(sentences[1].anchorRange == 7..<14)
        #expect(sentences[2].anchorRange == 15..<19)    }

    @Test func playbackQueueAdvancesAndCompletes() async {
        let engine = FakeSpeechEngine()
        let store = ReadAloudSettingsStore(defaults: UserDefaults(suiteName: "read-aloud-\(UUID().uuidString)")!)
        let controller = ReadAloudController(engine: engine, settingsStore: store, audioSessionEnabled: false)
        let document = makeDocument(["第一句。第二句。", "第三句。"])
        controller.configure(
            bookTitle: "测试书",
            chapterTitle: "第一章",
            sentences: ReadAloudSentenceParser.sentences(in: document, anchorMap: nil)
        )
        #expect(controller.snapshot.state == .idle)
        controller.play()
        #expect(controller.snapshot.state == .playing)
        #expect(engine.utterances.count == 1)
        #expect(controller.snapshot.currentSentence?.trimmedText == "第一句。")

        engine.finishCurrent()
        await engine.flushCallbacks()
        #expect(controller.snapshot.sentenceIndex == 1)
        #expect(controller.snapshot.currentSentence?.trimmedText == "第二句。")
        engine.finishCurrent()
        await engine.flushCallbacks()
        #expect(controller.snapshot.sentenceIndex == 2)
        engine.finishCurrent()
        await engine.flushCallbacks()
        #expect(controller.snapshot.state == .finished)
        #expect(controller.snapshot.currentSentence == nil)
    }

    @Test func pauseResumePreviousNextAndInterruption() {
        let engine = FakeSpeechEngine()
        let store = ReadAloudSettingsStore(defaults: UserDefaults(suiteName: "read-aloud-\(UUID().uuidString)")!)
        let controller = ReadAloudController(engine: engine, settingsStore: store, audioSessionEnabled: false)
        let document = makeDocument(["第一句。第二句。第三句。"])
        controller.configure(
            bookTitle: "测试书",
            chapterTitle: "第一章",
            sentences: ReadAloudSentenceParser.sentences(in: document, anchorMap: nil)
        )
        controller.play()
        controller.nextSentence()
        #expect(controller.snapshot.sentenceIndex == 1)
        controller.previousSentence()
        #expect(controller.snapshot.sentenceIndex == 0)
        controller.pause()
        #expect(controller.snapshot.state == .paused)
        let spokenBeforeResume = engine.utterances.count
        controller.play()
        #expect(engine.utterances.count == spokenBeforeResume + 1)
        controller.handleInterruption()
        #expect(controller.snapshot.state == .interrupted)
        controller.play()
        #expect(controller.snapshot.state == .playing)
        controller.stop()
        #expect(controller.snapshot.state == .idle)
        #expect(controller.snapshot.isMiniBarVisible == false)
    }

    @Test func sleepTimerAndSettingsPersistence() async {
        let engine = FakeSpeechEngine()
        let clock = FakeReadAloudClock()
        let defaults = UserDefaults(suiteName: "read-aloud-\(UUID().uuidString)")!
        let store = ReadAloudSettingsStore(defaults: defaults)
        let controller = ReadAloudController(engine: engine, clock: clock, settingsStore: store, audioSessionEnabled: false)
        let document = makeDocument(["第一句。第二句。"])
        controller.configure(
            bookTitle: "测试书",
            chapterTitle: "第一章",
            sentences: ReadAloudSentenceParser.sentences(in: document, anchorMap: nil)
        )
        controller.setSettings(ReadAloudSettings(rate: 0.6, voiceIdentifier: nil, sleepTimer: .minutes(15)))
        controller.play()
        #expect(controller.snapshot.sleepDeadline != nil)
        clock.advance(by: 15 * 60)
        #expect(controller.snapshot.state == .paused)
        #expect(controller.snapshot.sleepDeadline == nil)

        let reloaded = await store.load()
        #expect(reloaded.rate == 0.6)
        #expect(reloaded.sleepTimer == .minutes(15))
    }

    @Test func endOfChapterTimerStopsBeforeNextChapter() async {
        let engine = FakeSpeechEngine()
        let store = ReadAloudSettingsStore(defaults: UserDefaults(suiteName: "read-aloud-\(UUID().uuidString)")!)
        let controller = ReadAloudController(engine: engine, settingsStore: store, audioSessionEnabled: false)
        var chapterAdvances = 0
        let document = makeDocument(["第一句。"])
        controller.configure(
            bookTitle: "测试书",
            chapterTitle: "第一章",
            sentences: ReadAloudSentenceParser.sentences(in: document, anchorMap: nil),
            onChapterFinished: { chapterAdvances += 1 }
        )
        controller.setSettings(ReadAloudSettings(rate: 0.48, voiceIdentifier: nil, sleepTimer: .endOfChapter))
        controller.play()
        engine.finishCurrent()
        await engine.flushCallbacks()
        #expect(controller.snapshot.state == .paused)
        #expect(chapterAdvances == 0)
    }

    @Test func chapterFinishedCallbackTriggersWhenTimerOff() async {
        let engine = FakeSpeechEngine()
        let store = ReadAloudSettingsStore(defaults: UserDefaults(suiteName: "read-aloud-\(UUID().uuidString)")!)
        let controller = ReadAloudController(engine: engine, settingsStore: store, audioSessionEnabled: false)
        var chapterAdvances = 0
        let document = makeDocument(["第一句。"])
        controller.configure(
            bookTitle: "测试书",
            chapterTitle: "第一章",
            sentences: ReadAloudSentenceParser.sentences(in: document, anchorMap: nil),
            onChapterFinished: { chapterAdvances += 1 }
        )
        controller.play()
        engine.finishCurrent()
        await engine.flushCallbacks()
        #expect(controller.snapshot.state == .finished)
        #expect(chapterAdvances == 1)
    }
}
