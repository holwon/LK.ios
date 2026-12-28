import Foundation

struct DynamicPublishBook: Hashable, Sendable {
    let bookID: Int
    let title: String
    let coverURL: URL?
    let summary: String

    init(bookID: Int, title: String, coverURL: URL? = nil, summary: String = "") {
        self.bookID = bookID
        self.title = title
        self.coverURL = coverURL
        self.summary = summary
    }

    init(book: Book) {
        self.init(
            bookID: book.id,
            title: book.title,
            coverURL: book.coverURL,
            summary: book.summary
        )
    }
}

struct DynamicPublishDraft: Hashable, Sendable {
    let title: String
    let content: String
    let mediaJSON: String?
    let topicTags: [String]
    let quoteBook: DynamicPublishBook?
    let poll: DynamicPollDraft?
    let requestID: String

    init(
        title: String = "",
        content: String,
        mediaJSON: String? = nil,
        topicTags: [String] = [],
        quoteBook: DynamicPublishBook? = nil,
        poll: DynamicPollDraft? = nil,
        requestID: String
    ) {
        self.title = title
        self.content = content
        self.mediaJSON = mediaJSON
        self.topicTags = topicTags
        self.quoteBook = quoteBook
        self.poll = poll
        self.requestID = requestID
    }
}

struct PublishedDynamic: Hashable, Sendable {
    let dynamicID: Int?
    let item: DynamicItem?

    init(dynamicID: Int? = nil, item: DynamicItem? = nil) {
        self.dynamicID = dynamicID ?? item?.id
        self.item = item
    }
}

extension DynamicItem {
    func isOwned(by viewerUID: Int?) -> Bool {
        guard let viewerUID, viewerUID > 0 else {
            return false
        }
        return author.uid == viewerUID
    }
}
