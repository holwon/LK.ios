import AVFoundation
import Foundation

enum ReadAloudPlaybackState: String, Equatable, Sendable {
    case idle
    case playing
    case paused
    case finished
    case interrupted
}

enum ReadAloudSleepTimer: Equatable, Sendable {
    case off
    case minutes(Int)
    case endOfChapter

    var label: String {
        switch self {
        case .off:
            "不定时"
        case .minutes(let value):
            "\(value) 分钟"
        case .endOfChapter:
            "本章结束"
        }
    }

    static let options: [ReadAloudSleepTimer] = [.off, .minutes(15), .minutes(30), .minutes(60), .endOfChapter]
}

struct ReadAloudSettings: Codable, Equatable, Sendable {
    var rate: Float = 0.48
    var voiceIdentifier: String? = nil
    var sleepTimer: ReadAloudSleepTimer = .off

    static let rateRange: ClosedRange<Float> = 0.25...0.75

    var clampedRate: Float {
        min(max(rate, Self.rateRange.lowerBound), Self.rateRange.upperBound)
    }

    init(rate: Float = 0.48, voiceIdentifier: String? = nil, sleepTimer: ReadAloudSleepTimer = .off) {
        self.rate = rate
        self.voiceIdentifier = voiceIdentifier
        self.sleepTimer = sleepTimer
    }

    enum CodingKeys: String, CodingKey {
        case rate, voiceIdentifier, sleepTimer
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        rate = try container.decodeIfPresent(Float.self, forKey: .rate) ?? 0.48
        voiceIdentifier = try container.decodeIfPresent(String.self, forKey: .voiceIdentifier)
        if let raw = try container.decodeIfPresent(String.self, forKey: .sleepTimer) {
            switch raw {
            case "off": sleepTimer = .off
            case "endOfChapter": sleepTimer = .endOfChapter
            default:
                let value = Int(raw.replacingOccurrences(of: "minutes", with: "")) ?? 0
                sleepTimer = value > 0 ? .minutes(value) : .off
            }
        } else {
            sleepTimer = .off
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(rate, forKey: .rate)
        try container.encodeIfPresent(voiceIdentifier, forKey: .voiceIdentifier)
        let raw: String
        switch sleepTimer {
        case .off: raw = "off"
        case .minutes(let value): raw = "minutes\(value)"
        case .endOfChapter: raw = "endOfChapter"
        }
        try container.encode(raw, forKey: .sleepTimer)
    }
}

struct ReadAloudSentence: Equatable, Sendable {
    let text: String
    let anchorRange: Range<Int>
    let blockIndex: Int
    let paragraphNumber: Int

    var trimmedText: String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

enum ReadAloudSentenceParser {
    static let sentenceDelimiters: Set<Character> = ["。", "！", "？", "…", ".", "!", "?", "\n"]

    static func split(paragraph: String, anchorRange: Range<Int>?, blockIndex: Int, paragraphNumber: Int) -> [ReadAloudSentence] {
        guard !paragraph.isEmpty else {
            return []
        }
        let base = anchorRange?.lowerBound ?? 0
        var sentences: [ReadAloudSentence] = []
        var start = paragraph.startIndex
        var cursor = start

        func flush(_ end: String.Index) {
            let raw = String(paragraph[start..<end])
            let leading = raw.prefix { $0.isWhitespace || $0 == "\u{3000}" }.count
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else {
                return
            }
            let lower = base + paragraph.distance(from: paragraph.startIndex, to: start) + leading
            let upper = lower + trimmed.unicodeScalars.count
            sentences.append(
                ReadAloudSentence(
                    text: trimmed,
                    anchorRange: lower..<upper,
                    blockIndex: blockIndex,
                    paragraphNumber: paragraphNumber
                )
            )
        }

        while cursor < paragraph.endIndex {
            if sentenceDelimiters.contains(paragraph[cursor]) {
                let end = paragraph.index(after: cursor)
                flush(end)
                start = end
                cursor = end
            } else {
                cursor = paragraph.index(after: cursor)
            }
        }
        if start < paragraph.endIndex {
            flush(paragraph.endIndex)
        }
        return sentences
    }

    static func sentences(
        in document: ChapterDocument,
        anchorMap: ReadingAnchorMap?
    ) -> [ReadAloudSentence] {
        var result: [ReadAloudSentence] = []
        var cursor = 0
        for (index, block) in document.blocks.enumerated() {
            guard case .paragraph(let paragraph) = block, !paragraph.text.isEmpty else {
                continue
            }
            let range = anchorMap?.block(at: index)?.anchorRange ?? paragraph.anchorRange
                ?? (cursor..<(cursor + paragraph.text.unicodeScalars.count))
            result.append(
                contentsOf: split(
                    paragraph: paragraph.text,
                    anchorRange: range,
                    blockIndex: index,
                    paragraphNumber: paragraph.number
                )
            )
            cursor = range.upperBound + 1
        }
        return result
    }
}

enum ReadAloudVoiceCatalog {
    static func systemVoices(from voices: [AVSpeechSynthesisVoice]) -> [AVSpeechSynthesisVoice] {
        let preferred: Set<String> = ["zh-CN", "zh-TW", "zh-HK"]
        return voices.sorted { lhs, rhs in
            let lhsPreferred = preferred.contains(lhs.language)
            let rhsPreferred = preferred.contains(rhs.language)
            if lhsPreferred != rhsPreferred {
                return lhsPreferred
            }
            if lhs.language != rhs.language {
                return lhs.language < rhs.language
            }
            return lhs.name < rhs.name
        }
    }

    static func defaultVoice(from voices: [AVSpeechSynthesisVoice]) -> AVSpeechSynthesisVoice? {
        let preferred = systemVoices(from: voices)
        return preferred.first { $0.language == "zh-CN" }
            ?? preferred.first { $0.language.hasPrefix("zh") }
            ?? preferred.first
    }
}
