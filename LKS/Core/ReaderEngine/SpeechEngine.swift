import AVFoundation
import Foundation

@MainActor protocol SpeechEngine {
    var isSpeaking: Bool { get }
    var voices: [AVSpeechSynthesisVoice] { get }
    func speak(_ utterance: AVSpeechUtterance)
    func stop()
    func setDelegate(_ delegate: (any SpeechEngineDelegate)?)
}

@MainActor protocol SpeechEngineDelegate: AnyObject {
    func speechEngineDidFinish(_ engine: any SpeechEngine)
    func speechEngineDidCancel(_ engine: any SpeechEngine)
    func speechEngineDidStart(_ engine: any SpeechEngine)
}

final class SystemSpeechEngine: NSObject, SpeechEngine, @unchecked Sendable {
    private let synthesizer = AVSpeechSynthesizer()
    fileprivate weak var clientDelegate: (any SpeechEngineDelegate)?
    private let bridge = SpeechDelegateBridge()

    var isSpeaking: Bool {
        synthesizer.isSpeaking
    }

    var voices: [AVSpeechSynthesisVoice] {
        AVSpeechSynthesisVoice.speechVoices()
    }

    override init() {
        super.init()
        bridge.owner = self
        synthesizer.delegate = bridge
    }

    func setDelegate(_ delegate: (any SpeechEngineDelegate)?) {
        Task { @MainActor in clientDelegate = delegate }
    }

    func speak(_ utterance: AVSpeechUtterance) {
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

}

private final class SpeechDelegateBridge: NSObject, AVSpeechSynthesizerDelegate {
    weak var owner: SystemSpeechEngine?

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didStart utterance: AVSpeechUtterance
    ) {
        guard let owner else { return }
        _ = utterance
        Task { @MainActor in owner.clientDelegate?.speechEngineDidStart(owner) }
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didFinish utterance: AVSpeechUtterance
    ) {
        guard let owner else { return }
        Task { @MainActor in owner.clientDelegate?.speechEngineDidFinish(owner) }
    }

    func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        didCancel utterance: AVSpeechUtterance
    ) {
        guard let owner else { return }
        Task { @MainActor in owner.clientDelegate?.speechEngineDidCancel(owner) }
    }
}
