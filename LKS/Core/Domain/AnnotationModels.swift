import Foundation
import SwiftUI
import UIKit

enum AnnotationColor: String, CaseIterable, Codable, Hashable, Sendable {
    case yellow
    case green
    case blue
    case pink

    var displayName: String {
        switch self {
        case .yellow: "黄色"
        case .green: "绿色"
        case .blue: "蓝色"
        case .pink: "粉色"
        }
    }

    var lightBackground: Color {
        switch self {
        case .yellow: Color(red: 1.0, green: 0.949, blue: 0.698).opacity(0.6)
        case .green: Color(red: 0.843, green: 0.949, blue: 0.847).opacity(0.6)
        case .blue: Color(red: 0.863, green: 0.922, blue: 1.0).opacity(0.65)
        case .pink: Color(red: 1.0, green: 0.867, blue: 0.902).opacity(0.6)
        }
    }

    var darkBackground: Color {
        switch self {
        case .yellow: Color(red: 0.42, green: 0.353, blue: 0.118).opacity(0.55)
        case .green: Color(red: 0.141, green: 0.325, blue: 0.176).opacity(0.55)
        case .blue: Color(red: 0.118, green: 0.247, blue: 0.4).opacity(0.55)
        case .pink: Color(red: 0.369, green: 0.153, blue: 0.251).opacity(0.55)
        }
    }

    var uiBackground: UIColor {
        switch self {
        case .yellow: return UIColor(red: 1.0, green: 0.949, blue: 0.698, alpha: 0.6)
        case .green: return UIColor(red: 0.843, green: 0.949, blue: 0.847, alpha: 0.6)
        case .blue: return UIColor(red: 0.863, green: 0.922, blue: 1.0, alpha: 0.65)
        case .pink: return UIColor(red: 1.0, green: 0.867, blue: 0.902, alpha: 0.6)
        }
    }

    var markerColor: Color {
        switch self {
        case .yellow: Color(red: 0.85, green: 0.72, blue: 0.15)
        case .green: Color(red: 0.25, green: 0.65, blue: 0.30)
        case .blue: Color(red: 0.20, green: 0.48, blue: 0.85)
        case .pink: Color(red: 0.85, green: 0.32, blue: 0.48)
        }
    }
}

struct Annotation: Identifiable, Codable, Hashable, Sendable {
    static let noteLimit = 500

    let id: UUID
    let bookID: Int
    let chapterID: Int
    let volumeID: Int
    let chapterTitle: String
    let bodyVersion: Int
    let paragraphNo: Int
    let paragraphHash: String?
    let anchorCoordinate: String?
    let anchorStart: Int
    let anchorEnd: Int
    let paragraphStartUTF16: Int
    let paragraphEndUTF16: Int
    let quote: String
    let note: String
    let color: AnnotationColor
    let createdAt: Date
    let updatedAt: Date
    let orphaned: Bool

    init(
        id: UUID = UUID(),
        bookID: Int,
        chapterID: Int,
        volumeID: Int = 0,
        chapterTitle: String = "",
        bodyVersion: Int = 0,
        paragraphNo: Int = 0,
        paragraphHash: String? = nil,
        anchorCoordinate: String? = nil,
        anchorStart: Int = 0,
        anchorEnd: Int = 0,
        paragraphStartUTF16: Int = 0,
        paragraphEndUTF16: Int = 0,
        quote: String,
        note: String = "",
        color: AnnotationColor = .yellow,
        createdAt: Date,
        updatedAt: Date? = nil,
        orphaned: Bool = false
    ) {
        self.id = id
        self.bookID = bookID
        self.chapterID = chapterID
        self.volumeID = volumeID
        self.chapterTitle = chapterTitle
        self.bodyVersion = bodyVersion
        self.paragraphNo = paragraphNo
        self.paragraphHash = paragraphHash
        self.anchorCoordinate = anchorCoordinate
        self.anchorStart = anchorStart
        self.anchorEnd = anchorEnd
        self.paragraphStartUTF16 = paragraphStartUTF16
        self.paragraphEndUTF16 = paragraphEndUTF16
        self.quote = quote
        self.note = note
        self.color = color
        self.createdAt = createdAt
        self.updatedAt = updatedAt ?? createdAt
        self.orphaned = orphaned
    }

    var hasNote: Bool {
        !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func withNote(_ text: String, color: AnnotationColor, orphaned: Bool? = nil) -> Annotation {
        Annotation(
            id: id,
            bookID: bookID,
            chapterID: chapterID,
            volumeID: volumeID,
            chapterTitle: chapterTitle,
            bodyVersion: bodyVersion,
            paragraphNo: paragraphNo,
            paragraphHash: paragraphHash,
            anchorCoordinate: anchorCoordinate,
            anchorStart: anchorStart,
            anchorEnd: anchorEnd,
            paragraphStartUTF16: paragraphStartUTF16,
            paragraphEndUTF16: paragraphEndUTF16,
            quote: quote,
            note: text,
            color: color,
            createdAt: createdAt,
            updatedAt: Date(),
            orphaned: orphaned ?? self.orphaned
        )
    }
}

struct AnnotationDraft: Hashable, Sendable {
    let quote: String
    let note: String
    let color: AnnotationColor

    var validationError: String? {
        if note.count > Annotation.noteLimit {
            return "笔记不能超过 \(Annotation.noteLimit) 字"
        }
        return nil
    }
}

enum AnnotationMarkdownExporter {
    static func export(_ annotations: [Annotation], bookTitle: String? = nil) -> String {
        let sorted = annotations.sorted { lhs, rhs in
            if lhs.bookID != rhs.bookID { return lhs.bookID < rhs.bookID }
            if lhs.chapterID != rhs.chapterID { return lhs.chapterID < rhs.chapterID }
            return lhs.anchorStart < rhs.anchorStart
        }
        var lines: [String] = []
        var currentBookID: Int?
        var currentChapterID: Int?
        for annotation in sorted {
            if annotation.bookID != currentBookID {
                currentBookID = annotation.bookID
                currentChapterID = nil
                lines.append("# \(bookTitle ?? "书籍 \(annotation.bookID)")")
                lines.append("")
            }
            if annotation.chapterID != currentChapterID {
                currentChapterID = annotation.chapterID
                lines.append("## \(annotation.chapterTitle.isEmpty ? "第 \(annotation.chapterID) 章" : annotation.chapterTitle)")
                lines.append("")
            }
            lines.append("> \(annotation.quote)")
            if annotation.hasNote {
                lines.append("")
                lines.append(annotation.note)
            }
            lines.append("")
        }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
