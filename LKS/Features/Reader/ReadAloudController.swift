import AVFoundation
import MediaPlayer
import UIKit
import Foundation

@MainActor
@Observable
final class ReadAloudController: NSObject {
    struct Snapshot: Equatable, Sendable {
        var state: ReadAloudPlaybackState = .idle
        var sentenceIndex: Int = 0
        var sentenceCount: Int = 0
        var chapterTitle: String = ""
        var bookTitle: String = ""
        var currentSentence: ReadAloudSentence? = nil
        var sleepTimer: ReadAloudSleepTimer = .off
        var sleepDeadline: Date? = nil
        var notice: String? = nil
        var isMiniBarVisible: Bool = false
    }

    private(set) var snapshot = Snapshot()

    func updateNotice(_ notice: String?) {
        snapshot.notice = notice
    }
    private(set) var settings = ReadAloudSettings()
    private(set) var sentences: [ReadAloudSentence] = []
    private var engine: any SpeechEngine
    private let clock: any ReadAloudClock
    private let settingsStore: ReadAloudSettingsStore
    private let audioSessionEnabled: Bool
    private var sleepTask: (any ReadAloudCancellable)?
    private var voiceCache: [AVSpeechSynthesisVoice] = []
    private var onChapterFinished: (() -> Void)?
    private var onSentenceChanged: ((ReadAloudSentence) -> Void)?

    init(
        engine: any SpeechEngine = SystemSpeechEngine(),
        clock: any ReadAloudClock = SystemReadAloudClock(),
        settingsStore: ReadAloudSettingsStore = ReadAloudSettingsStore(),
        audioSessionEnabled: Bool = true
    ) {
        self.engine = engine
        self.clock = clock
        self.settingsStore = settingsStore
        self.audioSessionEnabled = audioSessionEnabled
        super.init()
        voiceCache = engine.voices
        let initialSettings = settingsStore.load()
        settings = initialSettings
        snapshot.sleepTimer = initialSettings.sleepTimer
        engine.setDelegate(self)
    }

    var availableVoices: [AVSpeechSynthesisVoice] {
        ReadAloudVoiceCatalog.systemVoices(from: voiceCache)
    }

    var selectedVoice: AVSpeechSynthesisVoice? {
        if let identifier = settings.voiceIdentifier,
           let match = voiceCache.first(where: { $0.identifier == identifier }) {
            return match
        }
        return ReadAloudVoiceCatalog.defaultVoice(from: availableVoices)
    }

    func configure(
        bookTitle: String,
        chapterTitle: String,
        sentences: [ReadAloudSentence],
        startAt anchorOffset: Int? = nil,
        onChapterFinished: (() -> Void)? = nil,
        onSentenceChanged: ((ReadAloudSentence) -> Void)? = nil
    ) {
        self.onChapterFinished = onChapterFinished
        self.onSentenceChanged = onSentenceChanged
        snapshot.bookTitle = bookTitle
        snapshot.chapterTitle = chapterTitle
        self.sentences = sentences
        snapshot.sentenceCount = sentences.count
        if let anchorOffset, let index = firstSentenceIndex(atOrAfter: anchorOffset) {
            snapshot.sentenceIndex = index
        } else if snapshot.sentenceIndex >= sentences.count {
            snapshot.sentenceIndex = 0
        }
        snapshot.currentSentence = sentences.indices.contains(snapshot.sentenceIndex)
            ? sentences[snapshot.sentenceIndex]
            : nil
        snapshot.state = .idle
    }

    func setSettings(_ settings: ReadAloudSettings) {
        let normalized = ReadAloudSettings(
            rate: settings.clampedRate,
            voiceIdentifier: settings.voiceIdentifier,
            sleepTimer: settings.sleepTimer
        )
        self.settings = normalized
        snapshot.sleepTimer = normalized.sleepTimer
        if snapshot.state == .playing {
            scheduleSleepTimer()
        } else {
            clearSleepTimer()
            snapshot.sleepDeadline = nil
        }
        settingsStore.save(normalized)
    }

    func play() {
        guard !sentences.isEmpty else {
            return
        }
        if snapshot.state == .paused || snapshot.state == .interrupted {
            snapshot.state = .playing
            snapshot.isMiniBarVisible = true
            scheduleSleepTimer()
            speakCurrent()
            return
        }
        if snapshot.sentenceIndex >= sentences.count {
            snapshot.sentenceIndex = 0
        }
        activateAudioSession()
        snapshot.state = .playing
        snapshot.isMiniBarVisible = true
        snapshot.notice = nil
        scheduleSleepTimer()
        speakCurrent()
    }

    func pause() {
        guard snapshot.state == .playing else {
            return
        }
        engine.stop()
        snapshot.state = .paused
        clearSleepTimer()
        snapshot.sleepDeadline = nil
        deactivateAudioSession()
    }

    func stop() {
        engine.stop()
        clearSleepTimer()
        snapshot.state = .idle
        snapshot.sentenceIndex = 0
        snapshot.currentSentence = nil
        snapshot.sleepDeadline = nil
        snapshot.notice = nil
        snapshot.isMiniBarVisible = false
        deactivateAudioSession()
        updateNowPlaying()
    }

    func interrupt() {
        guard snapshot.state == .playing else {
            return
        }
        engine.stop()
        snapshot.state = .interrupted
        clearSleepTimer()
        snapshot.sleepDeadline = nil
        deactivateAudioSession()
        updateNowPlaying()
    }

    func previousSentence() {
        guard !sentences.isEmpty else {
            return
        }
        let wasPlaying = snapshot.state == .playing
        engine.stop()
        snapshot.sentenceIndex = max(0, snapshot.sentenceIndex - 1)
        snapshot.currentSentence = sentences[snapshot.sentenceIndex]
        snapshot.state = wasPlaying ? .playing : .paused
        snapshot.isMiniBarVisible = true
        onSentenceChanged?(snapshot.currentSentence!)
        if wasPlaying {
            scheduleSleepTimer()
            speakCurrent()
        }
    }

    func nextSentence() {
        guard !sentences.isEmpty else {
            return
        }
        let wasPlaying = snapshot.state == .playing
        engine.stop()
        let target = snapshot.sentenceIndex + 1
        if target >= sentences.count {
            snapshot.state = .finished
            snapshot.isMiniBarVisible = false
            snapshot.currentSentence = nil
            clearSleepTimer()
            snapshot.sleepDeadline = nil
            deactivateAudioSession()
            onChapterFinished?()
            return
        }
        snapshot.sentenceIndex = target
        snapshot.currentSentence = sentences[target]
        snapshot.state = wasPlaying ? .playing : .paused
        snapshot.isMiniBarVisible = true
        onSentenceChanged?(snapshot.currentSentence!)
        if wasPlaying {
            scheduleSleepTimer()
            speakCurrent()
        }
    }

    func skipToParagraph(_ paragraphNumber: Int) {
        guard let index = sentences.firstIndex(where: { $0.paragraphNumber == paragraphNumber }) else {
            return
        }
        let wasPlaying = snapshot.state == .playing
        engine.stop()
        snapshot.sentenceIndex = index
        snapshot.currentSentence = sentences[index]
        snapshot.state = wasPlaying ? .playing : .paused
        snapshot.isMiniBarVisible = true
        onSentenceChanged?(snapshot.currentSentence!)
        if wasPlaying {
            scheduleSleepTimer()
            speakCurrent()
        }
    }

    func firstSentenceIndex(atOrAfter anchorOffset: Int) -> Int? {
        sentences.firstIndex { $0.anchorRange.upperBound > anchorOffset }
    }

    func handleEngineFinish() {
        guard snapshot.state == .playing else {
            return
        }
        let next = snapshot.sentenceIndex + 1
        if next >= sentences.count {
            snapshot.state = .finished
            snapshot.isMiniBarVisible = false
            snapshot.currentSentence = nil
            clearSleepTimer()
            snapshot.sleepDeadline = nil
            if settings.sleepTimer == .endOfChapter {
                snapshot.state = .paused
                deactivateAudioSession()
                updateNowPlaying()
                return
            }
            deactivateAudioSession()
            updateNowPlaying()
            onChapterFinished?()
            return
        }
        snapshot.sentenceIndex = next
        snapshot.currentSentence = sentences[next]
        onSentenceChanged?(snapshot.currentSentence!)
        speakCurrent()
    }

    func handleEngineCancel() {
        guard snapshot.state == .playing else {
            return
        }
        snapshot.state = .paused
        clearSleepTimer()
        snapshot.sleepDeadline = nil
    }

    func handleInterruption() {
        interrupt()
    }

    func handleRouteChange() {
        interrupt()
    }

    func handleSleepTimerFired() {
        guard snapshot.state == .playing else {
            return
        }
        engine.stop()
        snapshot.state = .paused
        clearSleepTimer()
        snapshot.sleepDeadline = nil
        deactivateAudioSession()
        updateNowPlaying()
    }

    func handleEndOfChapterLimit() {
        guard snapshot.state == .playing, settings.sleepTimer == .endOfChapter else {
            return
        }
        handleSleepTimerFired()
    }

    private func speakCurrent() {
        guard let sentence = snapshot.currentSentence, snapshot.state == .playing else {
            return
        }
        let utterance = AVSpeechUtterance(string: sentence.trimmedText)
        utterance.rate = settings.clampedRate
        utterance.voice = selectedVoice
        engine.speak(utterance)
        onSentenceChanged?(sentence)
        updateNowPlaying()
    }

    private func scheduleSleepTimer() {
        clearSleepTimer()
        let deadline = ReadAloudSleepTimerCalculator.deadline(
            for: settings.sleepTimer,
            from: clock.now()
        )
        snapshot.sleepDeadline = deadline
        guard let deadline else {
            return
        }
        let remaining = max(0, deadline.timeIntervalSince(clock.now()))
        sleepTask = clock.schedule(after: remaining) { [weak self] in
            MainActor.assumeIsolated {
                self?.handleSleepTimerFired()
            }
        }
    }

    private func clearSleepTimer() {
        sleepTask?.cancel()
        sleepTask = nil
    }

    private func activateAudioSession() {
        guard audioSessionEnabled else { return }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
    }

    private func deactivateAudioSession() {
        guard audioSessionEnabled else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func updateNowPlaying() {
        guard audioSessionEnabled else { return }
        let center = MPNowPlayingInfoCenter.default()
        guard snapshot.state == .playing || snapshot.state == .paused else {
            center.nowPlayingInfo = nil
            return
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: snapshot.chapterTitle,
            MPMediaItemPropertyAlbumTitle: snapshot.bookTitle,
            MPNowPlayingInfoPropertyPlaybackRate: snapshot.state == .playing ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: Double(snapshot.sentenceIndex)
        ]
        if let image = UIImage(systemName: "book.closed") {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: image.size) { _ in image }
        }
        center.nowPlayingInfo = info
    }
}

extension ReadAloudController: SpeechEngineDelegate {
    nonisolated func speechEngineDidFinish(_ engine: any SpeechEngine) {
        Task { @MainActor in
            self.handleEngineFinish()
        }
    }

    nonisolated func speechEngineDidCancel(_ engine: any SpeechEngine) {
        Task { @MainActor in
            self.handleEngineCancel()
        }
    }

    nonisolated func speechEngineDidStart(_ engine: any SpeechEngine) {}
}
