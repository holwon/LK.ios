import CoreGraphics
import Foundation

enum ReaderGeometryVariant: String, CaseIterable, Sendable {
    case legacy
    case compactFixed
    case reflowScaled
    case reflowFullBleed

    var label: String {
        switch self {
        case .legacy: "当前固定 86/136"
        case .compactFixed: "固定紧凑边距"
        case .reflowScaled: "隐藏回收全高 + 字号缩放边距"
        case .reflowFullBleed: "隐藏回收全高 + 零边距"
        }
    }

    var reflowsOnChromeToggle: Bool {
        self == .reflowScaled || self == .reflowFullBleed
    }

    var reservesChromeWhenHidden: Bool {
        self == .legacy || self == .compactFixed
    }
}

struct ReaderGeometryPrototypeConfig: Equatable, Sendable {
    var variant: ReaderGeometryVariant = .legacy
    var mode: ReaderDisplayMode = .paged
    var fontSize: Double = 24
    var lineHeight: Double = 1.8
    var chromeVisible: Bool = true
    var bookID: Int = 1338
    var chapterID: Int = 276838
    var usesFixture: Bool = false

    static func from(arguments: [String]) -> ReaderGeometryPrototypeConfig {
        var config = ReaderGeometryPrototypeConfig()
        if let raw = value(after: "-geometry-variant", in: arguments),
           let variant = ReaderGeometryVariant(rawValue: raw) {
            config.variant = variant
        }
        if let raw = value(after: "-geometry-mode", in: arguments),
           let mode = ReaderDisplayMode(rawValue: raw) {
            config.mode = mode
        }
        if let raw = value(after: "-geometry-font", in: arguments),
           let fontSize = Double(raw) {
            config.fontSize = fontSize
        }
        if let raw = value(after: "-geometry-line-height", in: arguments),
           let lineHeight = Double(raw) {
            config.lineHeight = lineHeight
        }
        if let raw = value(after: "-geometry-chrome", in: arguments) {
            config.chromeVisible = !["0", "false", "hidden"].contains(raw.lowercased())
        }
        if let raw = value(after: "-geometry-chapter", in: arguments) {
            let parts = raw.split(separator: ":")
            if parts.count == 2,
               let bookID = Int(parts[0]),
               let chapterID = Int(parts[1]) {
                config.bookID = bookID
                config.chapterID = chapterID
            }
        }
        if let raw = value(after: "-geometry-fixture", in: arguments) {
            config.usesFixture = ["1", "true", "yes"].contains(raw.lowercased())
        }
        return config
    }

    var summary: String {
        "variant=\(variant.rawValue);mode=\(mode.rawValue);font=\(fontSize);lineHeight=\(lineHeight);chrome=\(chromeVisible);chapter=\(bookID):\(chapterID)"
    }

    private static func value(after flag: String, in arguments: [String]) -> String? {
        guard let index = arguments.firstIndex(of: flag),
              arguments.indices.contains(index + 1)
        else {
            return nil
        }
        return arguments[index + 1]
    }
}
