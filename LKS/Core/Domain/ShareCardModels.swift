import Foundation

enum ShareCardKind: Hashable, Sendable {
    case book
    case excerpt
}

enum ShareCardContent: Hashable, Sendable, Identifiable {
    var id: Self { self }
    case book(BookShareCard)
    case excerpt(ExcerptShareCard)

    var link: URL {
        switch self {
        case .book(let card): card.link
        case .excerpt(let card): card.link
        }
    }

    var accessibilityLabel: String {
        switch self {
        case .book(let card): return card.accessibilityLabel
        case .excerpt(let card): return card.accessibilityLabel
        }
    }
}

struct BookShareCard: Hashable, Sendable {
    static let siteBase = URL(string: "https://www.lightnovel.fun")!

    let bookID: Int
    let title: String
    let author: String
    let coverURL: URL?

    var link: URL {
        BookShareCard.siteBase.appendingPathComponent("book").appendingPathComponent("\(bookID)")
    }

    var accessibilityLabel: String {
        var text = "分享卡片：《\(title)》"
        if !author.isEmpty {
            text += "，作者 \(author)"
        }
        return text
    }
}

struct ExcerptShareCard: Hashable, Sendable {
    static let siteBase = URL(string: "https://www.lightnovel.fun")!
    static let excerptLimit = 160

    let bookID: Int?
    let bookTitle: String
    let author: String
    let excerpt: String
    let chapterTitle: String?

    var link: URL {
        guard let bookID else {
            return ExcerptShareCard.siteBase
        }
        return ExcerptShareCard.siteBase.appendingPathComponent("book").appendingPathComponent("\(bookID)")
    }

    var truncatedExcerpt: String {
        Self.truncate(excerpt, limit: Self.excerptLimit)
    }

    var accessibilityLabel: String {
        var text = "分享卡片：书摘"
        if !bookTitle.isEmpty {
            text += "，出自《\(bookTitle)》"
        }
        if !author.isEmpty {
            text += "，作者 \(author)"
        }
        return text
    }

    static func truncate(_ text: String, limit: Int) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > limit else {
            return trimmed
        }
        let index = trimmed.index(trimmed.startIndex, offsetBy: limit)
        return String(trimmed[..<index]).trimmingCharacters(in: .whitespacesAndNewlines) + "…"
    }
}

enum ShareCardContentBuilder {
    static func bookCard(for book: Book) -> ShareCardContent {
        .book(
            BookShareCard(
                bookID: book.id,
                title: book.title,
                author: book.authorName,
                coverURL: book.coverURL
            )
        )
    }

    static func excerptCard(
        bookID: Int?,
        bookTitle: String,
        author: String,
        excerpt: String,
        chapterTitle: String?
    ) -> ShareCardContent {
        .excerpt(
            ExcerptShareCard(
                bookID: bookID,
                bookTitle: bookTitle,
                author: author,
                excerpt: excerpt,
                chapterTitle: chapterTitle
            )
        )
    }
}
