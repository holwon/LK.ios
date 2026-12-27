import Foundation

struct ParsedReaderText: Sendable, Equatable {
    let text: String
    let emphasisRanges: [Range<Int>]
}

enum ReaderHTMLParser {
    private static let emphasisAnnotations: Set<String> = ["•", "·", "・", "●", "‧", "."]

    static func parse(_ html: String) -> ParsedReaderText {
        let characters = Array(html)
        var text = ""
        var scalarCount = 0
        var emphasisRanges: [Range<Int>] = []
        var stack: [(name: String, emphasisStart: Int?, annotation: String)] = []
        var index = 0

        while index < characters.count {
            let char = characters[index]
            if char == "<" {
                var scan = index + 1
                let closing = scan < characters.count && characters[scan] == "/"
                if closing {
                    scan += 1
                }
                var tagName = ""
                while scan < characters.count, characters[scan].isLetter {
                    tagName.append(characters[scan])
                    scan += 1
                }
                let lower = tagName.lowercased()
                let selfClosing = scan < characters.count && characters[scan] == "/"
                while scan < characters.count, characters[scan] != ">" {
                    scan += 1
                }
                index = min(scan + 1, characters.count)

                if closing {
                    closeTag(lower, stack: &stack, scalarCount: scalarCount, ranges: &emphasisRanges)
                } else if !selfClosing {
                    openTag(lower, scalarCount: scalarCount, stack: &stack)
                }
                continue
            }

            let current = stack.last
            if current?.name == "rt" {
                if let annotation = decodeEntity(from: characters, at: index) {
                    stack[stack.count - 1].annotation += String(annotation.character)
                    index += annotation.length
                } else {
                    stack[stack.count - 1].annotation.append(char)
                    index += 1
                }
                continue
            }
            if current?.name == "script" || current?.name == "style" {
                index += 1
                continue
            }

            if let decoded = decodeEntity(from: characters, at: index) {
                text.append(decoded.character)
                scalarCount += decoded.character.unicodeScalars.count
                index += decoded.length
            } else {
                text.append(char)
                scalarCount += char.unicodeScalars.count
                index += 1
            }
        }

        while let entry = stack.popLast() {
            finishTag(entry, scalarCount: scalarCount, ranges: &emphasisRanges)
        }

        return ParsedReaderText(
            text: text,
            emphasisRanges: merge(emphasisRanges, limit: scalarCount)
        )
    }

    private static func openTag(_ name: String, scalarCount: Int, stack: inout [(name: String, emphasisStart: Int?, annotation: String)]) {
        switch name {
        case "ruby", "strong", "b", "em", "i":
            stack.append((name: name, emphasisStart: scalarCount, annotation: ""))
        case "rt", "span", "a", "u", "s", "small", "big", "sup", "sub", "font", "script", "style":
            stack.append((name: name, emphasisStart: nil, annotation: ""))
        default:
            break
        }
    }

    private static func closeTag(_ name: String, stack: inout [(name: String, emphasisStart: Int?, annotation: String)], scalarCount: Int, ranges: inout [Range<Int>]) {
        guard let position = stack.lastIndex(where: { $0.name == name }) else {
            return
        }
        let entry = stack.remove(at: position)
        finishTag(entry, scalarCount: scalarCount, ranges: &ranges)
    }

    private static func finishTag(_ entry: (name: String, emphasisStart: Int?, annotation: String), scalarCount: Int, ranges: inout [Range<Int>]) {
        guard let start = entry.emphasisStart, scalarCount > start else {
            return
        }
        switch entry.name {
        case "ruby", "strong", "b", "em", "i":
            ranges.append(start..<scalarCount)
        default:
            break
        }
    }

    private static func merge(_ ranges: [Range<Int>], limit: Int) -> [Range<Int>] {
        let clamped = ranges
            .map { max(0, $0.lowerBound)..<min(limit, $0.upperBound) }
            .filter { $0.lowerBound < $0.upperBound }
            .sorted { $0.lowerBound < $1.lowerBound }
        guard var current = clamped.first else {
            return []
        }
        var merged: [Range<Int>] = []
        for range in clamped.dropFirst() {
            if range.lowerBound <= current.upperBound {
                current = current.lowerBound..<max(current.upperBound, range.upperBound)
            } else {
                merged.append(current)
                current = range
            }
        }
        merged.append(current)
        return merged
    }

    static func plainText(from html: String) -> String {
        parse(html).text
    }

    private static func decodeEntity(from characters: [Character], at index: Int) -> (character: Character, length: Int)? {
        guard characters[index] == "&", index + 1 < characters.count else {
            return nil
        }
        var entity = ""
        var scan = index + 1
        while scan < characters.count, scan < index + 12, characters[scan] != ";" {
            entity.append(characters[scan])
            scan += 1
        }
        guard scan < characters.count, characters[scan] == ";" else {
            return nil
        }
        switch entity.lowercased() {
        case "amp": return ("&", scan - index + 1)
        case "lt": return ("<", scan - index + 1)
        case "gt": return (">", scan - index + 1)
        case "quot": return ("\"", scan - index + 1)
        case "apos": return ("'", scan - index + 1)
        case "nbsp": return ("\u{00A0}", scan - index + 1)
        default: return nil
        }
    }
}
