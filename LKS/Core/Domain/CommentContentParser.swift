import Foundation

struct ParsedCommentContent: Hashable, Sendable {
    enum Segment: Hashable, Sendable {
        case text(String)
        case emoji(CommentEmoji)
        case link(label: String, url: URL)
    }

    let segments: [Segment]

    var plainText: String {
        segments.map { segment in
            switch segment {
            case .text(let text): text
            case .emoji(let emoji): emoji.code
            case .link(let label, _): label
            }
        }.joined()
    }

    var links: [URL] {
        segments.compactMap { segment in
            if case .link(_, let url) = segment {
                return url
            }
            return nil
        }
    }
}

enum CommentContentParser {
    private static let linkPattern = try! NSRegularExpression(pattern: #"https?://[^\s<>"'　，。；：！？）】》」』、]+"#)
    private static let trailingPunctuation = CharacterSet(charactersIn: ".,;:!?)>，。；：！？）】》」』、…")

    static func parse(_ content: String, emojis: [String: CommentEmoji] = [:]) -> ParsedCommentContent {
        let normalized = content
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        guard !normalized.isEmpty else {
            return ParsedCommentContent(segments: [])
        }

        let links = linkRanges(in: normalized)
        let emojisByFirst: [Character: [(code: String, emoji: CommentEmoji)]] = {
            var grouped: [Character: [(code: String, emoji: CommentEmoji)]] = [:]
            for (code, emoji) in emojis where !code.isEmpty {
                if let first = code.first {
                    grouped[first, default: []].append((code, emoji))
                }
            }
            for key in grouped.keys {
                grouped[key]?.sort { $0.code.count > $1.code.count }
            }
            return grouped
        }()

        var segments: [ParsedCommentContent.Segment] = []
        var textBuffer = ""
        var index = normalized.startIndex
        var linkIndex = 0

        func flushText() {
            guard !textBuffer.isEmpty else { return }
            segments.append(.text(textBuffer))
            textBuffer = ""
        }

        while index < normalized.endIndex {
            while linkIndex < links.count, links[linkIndex].range.upperBound <= index {
                linkIndex += 1
            }
            if linkIndex < links.count, links[linkIndex].range.lowerBound == index {
                let link = links[linkIndex]
                flushText()
                segments.append(.link(label: link.label, url: link.url))
                index = link.range.upperBound
                linkIndex += 1
                continue
            }

            let character = normalized[index]
            if let candidates = emojisByFirst[character] {
                let remaining = normalized[index...]
                if let matched = candidates.first(where: { remaining.hasPrefix($0.code) }) {
                    flushText()
                    segments.append(.emoji(matched.emoji))
                    index = normalized.index(index, offsetBy: matched.code.count)
                    continue
                }
            }

            textBuffer.append(character)
            index = normalized.index(after: index)
        }
        flushText()
        return ParsedCommentContent(segments: segments)
    }

    private struct LinkMatch {
        let range: Range<String.Index>
        let label: String
        let url: URL
    }

    private static func linkRanges(in text: String) -> [LinkMatch] {
        let nsText = text as NSString
        let matches = linkPattern.matches(in: text, range: NSRange(location: 0, length: nsText.length))
        var results: [LinkMatch] = []
        for match in matches {
            var range = match.range
            while range.length > 0 {
                let last = nsText.character(at: range.location + range.length - 1)
                if let scalar = UnicodeScalar(last), trailingPunctuation.contains(scalar) {
                    range.length -= 1
                } else {
                    break
                }
            }
            guard range.length > 0,
                  let swiftRange = Range(range, in: text)
            else {
                continue
            }
            let label = String(text[swiftRange])
            guard let url = URL(string: label),
                  let scheme = url.scheme?.lowercased(),
                  scheme == "http" || scheme == "https"
            else {
                continue
            }
            results.append(LinkMatch(range: swiftRange, label: label, url: url))
        }
        return results
    }
}
