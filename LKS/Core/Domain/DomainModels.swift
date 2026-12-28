import Foundation

enum WorkType: Hashable, Sendable {
    case lightnovel
    case original
    case fanfic
    case epub
    case unknown(String)
}

struct Book: Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let authorName: String
    let illustratorName: String?
    let coverURL: URL?
    let bannerURL: URL?
    let summary: String
    let wordCount: Int
    let volumeCount: Int
    let chapterCount: Int
    let defaultVolumeID: Int?
    let defaultChapterID: Int?
    let workType: WorkType
    let ratingScore: Double?
    let ratingStarsAverage: Double?
    let ratingCount: Int?
    let ratingDisplayable: Bool?
    let ratingStatus: String?
    let ratingMinCount: Int?
    let tags: [String]
    let alternateVersions: [Book]
    let volumes: [Volume]
    let isCompleted: Bool?

    init(
        id: Int,
        title: String,
        authorName: String,
        illustratorName: String? = nil,
        coverURL: URL? = nil,
        bannerURL: URL? = nil,
        summary: String = "",
        wordCount: Int = 0,
        volumeCount: Int = 0,
        chapterCount: Int = 0,
        defaultVolumeID: Int? = nil,
        defaultChapterID: Int? = nil,
        workType: WorkType = .unknown(""),
        ratingScore: Double? = nil,
        ratingStarsAverage: Double? = nil,
        ratingCount: Int? = nil,
        ratingDisplayable: Bool? = nil,
        ratingStatus: String? = nil,
        ratingMinCount: Int? = nil,
        tags: [String] = [],
        alternateVersions: [Book] = [],
        volumes: [Volume] = [],
        isCompleted: Bool? = nil
    ) {
        self.id = id
        self.title = title
        self.authorName = authorName
        self.illustratorName = illustratorName
        self.coverURL = coverURL
        self.bannerURL = bannerURL
        self.summary = summary
        self.wordCount = wordCount
        self.volumeCount = volumeCount
        self.chapterCount = chapterCount
        self.defaultVolumeID = defaultVolumeID
        self.defaultChapterID = defaultChapterID
        self.workType = workType
        self.ratingScore = ratingScore
        self.ratingStarsAverage = ratingStarsAverage
        self.ratingCount = ratingCount
        self.ratingDisplayable = ratingDisplayable
        self.ratingStatus = ratingStatus
        self.ratingMinCount = ratingMinCount
        self.tags = tags
        self.alternateVersions = alternateVersions
        self.volumes = volumes
        self.isCompleted = isCompleted
    }

    var hasDisplayableRating: Bool {
        guard let average = ratingStarsAverage, average > 0 else {
            return false
        }
        if ratingDisplayable == false {
            return false
        }
        if ratingStatus == "insufficient_rating_count" {
            return false
        }
        let count = ratingCount ?? 0
        if count <= 0 {
            return false
        }
        if let ratingMinCount, count < ratingMinCount {
            return false
        }
        return true
    }

    var ratingSummary: RatingSummary {
        RatingSummary(
            average: hasDisplayableRating ? ratingStarsAverage : nil,
            count: ratingCount ?? 0,
            displayable: hasDisplayableRating,
            status: ratingStatus
        )
    }
}

struct Volume: Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let chapterCount: Int
    let chapters: [ChapterSummary]

    init(id: Int, title: String, chapterCount: Int = 0, chapters: [ChapterSummary] = []) {
        self.id = id
        self.title = title
        self.chapterCount = chapterCount
        self.chapters = chapters
    }
}

enum ChapterAccess: Hashable, Sendable, Codable {
    case publicAccess
    case braveRequired
    case coin(price: Int, unlocked: Bool)
    case unknown(String)

    var isReadable: Bool {
        switch self {
        case .publicAccess:
            true
        case .coin(_, let unlocked):
            unlocked
        case .braveRequired, .unknown:
            false
        }
    }

    var lockLabel: String? {
        switch self {
        case .publicAccess, .unknown:
            nil
        case .braveRequired:
            "勇者题"
        case .coin(let price, _):
            "\(price) 轻币"
        }
    }
}

struct ChapterSummary: Identifiable, Hashable, Sendable {
    let id: Int
    let bookID: Int
    let volumeID: Int
    let title: String
    let chapterNo: Int
    let wordCount: Int
    let access: ChapterAccess

    init(
        id: Int,
        bookID: Int,
        volumeID: Int,
        title: String,
        chapterNo: Int = 0,
        wordCount: Int = 0,
        access: ChapterAccess = .unknown("")
    ) {
        self.id = id
        self.bookID = bookID
        self.volumeID = volumeID
        self.title = title
        self.chapterNo = chapterNo
        self.wordCount = wordCount
        self.access = access
    }
}

struct ChapterDetail: Identifiable, Hashable, Sendable, Codable {
    let id: Int
    let bookID: Int
    let volumeID: Int
    let title: String
    let chapterNo: Int
    let access: ChapterAccess
    let wordCount: Int
    let body: ChapterBody
    let previousChapterID: Int?
    let nextChapterID: Int?
}

struct ChapterBody: Hashable, Sendable, Codable {
    let bodyVersion: Int
    let charCount: Int
    let bodyText: String
    let bodyHTML: String
    var selectionText: String = ""
    let readingAnchor: ReadingAnchor?
    let paragraphs: [RawParagraph]
}

struct RawParagraph: Hashable, Sendable, Codable {
    let number: Int
    let blockType: String
    let text: String
    let firstLineIndent: Int
}

struct ReadingAnchor: Hashable, Sendable, Codable {
    let coordinateVersion: String
    let bodyVersion: Int
    let text: String
    let textSha256: String
    let charCount: Int
}

struct ChapterDocument: Identifiable, Hashable, Sendable, Codable {
    let id: Int
    let bookID: Int
    let volumeID: Int
    let title: String
    let chapterNo: Int
    let bodyVersion: Int
    let selectionBodyVersion: Int
    let blocks: [ReaderBlock]
    let anchor: ReadingAnchor?
    let anchorQuality: AnchorQuality

    enum AnchorQuality: Hashable, Sendable, Codable {
        case exact
        case paragraphOnly
        case none
    }

    init(
        id: Int,
        bookID: Int,
        volumeID: Int,
        title: String,
        chapterNo: Int,
        bodyVersion: Int,
        selectionBodyVersion: Int? = nil,
        blocks: [ReaderBlock],
        anchor: ReadingAnchor?,
        anchorQuality: AnchorQuality
    ) {
        self.id = id
        self.bookID = bookID
        self.volumeID = volumeID
        self.title = title
        self.chapterNo = chapterNo
        self.bodyVersion = bodyVersion
        self.selectionBodyVersion = selectionBodyVersion ?? bodyVersion
        self.blocks = blocks
        self.anchor = anchor
        self.anchorQuality = anchorQuality
    }
}

extension ChapterDocument {
    private enum CodingKeys: String, CodingKey {
        case id
        case bookID
        case volumeID
        case title
        case chapterNo
        case bodyVersion
        case selectionBodyVersion
        case blocks
        case anchor
        case anchorQuality
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let bodyVersion = try container.decode(Int.self, forKey: .bodyVersion)
        self.init(
            id: try container.decode(Int.self, forKey: .id),
            bookID: try container.decode(Int.self, forKey: .bookID),
            volumeID: try container.decode(Int.self, forKey: .volumeID),
            title: try container.decode(String.self, forKey: .title),
            chapterNo: try container.decode(Int.self, forKey: .chapterNo),
            bodyVersion: bodyVersion,
            selectionBodyVersion: try container.decodeIfPresent(Int.self, forKey: .selectionBodyVersion) ?? bodyVersion,
            blocks: try container.decode([ReaderBlock].self, forKey: .blocks),
            anchor: try container.decodeIfPresent(ReadingAnchor.self, forKey: .anchor),
            anchorQuality: try container.decode(AnchorQuality.self, forKey: .anchorQuality)
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(bookID, forKey: .bookID)
        try container.encode(volumeID, forKey: .volumeID)
        try container.encode(title, forKey: .title)
        try container.encode(chapterNo, forKey: .chapterNo)
        try container.encode(bodyVersion, forKey: .bodyVersion)
        try container.encode(selectionBodyVersion, forKey: .selectionBodyVersion)
        try container.encode(blocks, forKey: .blocks)
        try container.encodeIfPresent(anchor, forKey: .anchor)
        try container.encode(anchorQuality, forKey: .anchorQuality)
    }
}

enum ReaderBlock: Hashable, Sendable, Codable {
    case paragraph(ParagraphBlock)
    case image(ImageBlock)
}

struct ParagraphBlock: Hashable, Sendable, Codable {
    let number: Int
    let text: String
    let indentEm: Int
    let spacingBefore: Double
    let spacingAfter: Double
    let anchorRange: Range<Int>?
    var emphasisRanges: [Range<Int>] = []
    var paragraphHash: String? = nil
    var commentCount: Int = 0
}

extension ParagraphBlock {
    private enum CodingKeys: String, CodingKey {
        case number
        case text
        case indentEm
        case spacingBefore
        case spacingAfter
        case anchorRange
        case emphasisRanges
        case paragraphHash
        case commentCount
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            number: try container.decode(Int.self, forKey: .number),
            text: try container.decode(String.self, forKey: .text),
            indentEm: try container.decode(Int.self, forKey: .indentEm),
            spacingBefore: try container.decode(Double.self, forKey: .spacingBefore),
            spacingAfter: try container.decode(Double.self, forKey: .spacingAfter),
            anchorRange: try container.decodeIfPresent(Range<Int>.self, forKey: .anchorRange),
            emphasisRanges: try container.decodeIfPresent([Range<Int>].self, forKey: .emphasisRanges) ?? [],
            paragraphHash: try container.decodeIfPresent(String.self, forKey: .paragraphHash),
            commentCount: try container.decodeIfPresent(Int.self, forKey: .commentCount) ?? 0
        )
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(number, forKey: .number)
        try container.encode(text, forKey: .text)
        try container.encode(indentEm, forKey: .indentEm)
        try container.encode(spacingBefore, forKey: .spacingBefore)
        try container.encode(spacingAfter, forKey: .spacingAfter)
        try container.encodeIfPresent(anchorRange, forKey: .anchorRange)
        try container.encode(emphasisRanges, forKey: .emphasisRanges)
        try container.encodeIfPresent(paragraphHash, forKey: .paragraphHash)
        try container.encode(commentCount, forKey: .commentCount)
    }
}

struct ImageBlock: Hashable, Sendable, Codable {
    let assetID: Int
    let sourceURL: URL
    let aspectRatio: Double
    let anchorOffset: Int?
}

enum ReaderTheme: String, Codable, CaseIterable, Sendable {
    case white, paper, gray, dark
}

enum ReaderWidth: String, Codable, CaseIterable, Sendable {
    case narrow, standard, wide
}

struct ReaderSettings: Codable, Hashable, Sendable {
    var fontSize: Double
    var lineHeight: Double
    var theme: ReaderTheme
    var contentWidth: ReaderWidth
    var traditionalChinese: Bool

    init(
        fontSize: Double = 18,
        lineHeight: Double = 2.0,
        theme: ReaderTheme = .white,
        contentWidth: ReaderWidth = .standard,
        traditionalChinese: Bool = false
    ) {
        self.fontSize = fontSize
        self.lineHeight = lineHeight
        self.theme = theme
        self.contentWidth = contentWidth
        self.traditionalChinese = traditionalChinese
    }
}

struct ReadingProgress: Codable, Hashable, Sendable {
    let bookID: Int
    let chapterID: Int
    let volumeID: Int
    let coordinateVersion: String
    let bodyVersion: Int
    let textSha256: String
    let absoluteTextOffset: Int
    let progressPercent: Double
    let anchorAvailable: Bool
    let updatedAt: Date
}

struct Bookmark: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let bookID: Int
    let chapterID: Int
    let chapterTitle: String
    let volumeTitle: String
    let absoluteTextOffset: Int
    let progressPercent: Double
    let createdAt: Date
    var serverID: String? = nil
    var label: String? = nil

    var displayTitle: String {
        guard let label, !label.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return chapterTitle
        }
        return label
    }
}

struct UserProfile: Hashable, Sendable {
    let uid: Int
    var nickname: String
    var avatarURL: URL?
    var coinBalance: Int?
    var signature: String
    var levelName: String?
    var level: Int?
    var exp: Int?
    var nextExp: Int?
    var isBrave: Bool
    var medalBadges: [MedalBadge]

    init(
        uid: Int,
        nickname: String,
        avatarURL: URL? = nil,
        coinBalance: Int? = nil,
        signature: String = "",
        levelName: String? = nil,
        level: Int? = nil,
        exp: Int? = nil,
        nextExp: Int? = nil,
        isBrave: Bool = false,
        medalBadges: [MedalBadge] = []
    ) {
        self.uid = uid
        self.nickname = nickname
        self.avatarURL = avatarURL
        self.coinBalance = coinBalance
        self.signature = signature
        self.levelName = levelName
        self.level = level
        self.exp = exp
        self.nextExp = nextExp
        self.isBrave = isBrave
        self.medalBadges = medalBadges
    }
}

struct Session: Hashable, Sendable {
    let uid: Int
    let securityKey: String
    let profile: UserProfile
}

struct ShelfRecord: Identifiable, Codable, Hashable, Sendable {
    var id: Int { bookID }
    let bookID: Int
    let title: String
    let authorName: String
    let coverURL: URL?
    var addedAt: Date
    var lastReadAt: Date?
    var progressPercent: Double
    var isFinished: Bool
    var isCached: Bool
}

struct HistoryRecord: Identifiable, Codable, Hashable, Sendable {
    var id: Int { bookID }
    let bookID: Int
    let title: String
    let authorName: String
    let coverURL: URL?
    let chapterID: Int
    let chapterTitle: String
    var lastReadAt: Date
    var progressPercent: Double
}

struct BookPage: Sendable {
    let books: [Book]
    let page: Int
    let pageSize: Int
    let hasNext: Bool
    let total: Int?
}

struct VolumePage: Sendable {
    let volumes: [Volume]
    let hasNext: Bool
}

struct ChapterPage: Sendable {
    let chapters: [ChapterSummary]
    let hasNext: Bool
}

struct SearchTaxonomy: Hashable, Sendable {
    let channels: [TaxonomyItem]
    let tags: [TaxonomyItem]
}

struct TaxonomyItem: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
}

struct ReaderBootstrap: Hashable, Sendable {
    let bookID: Int
    let defaultChapterID: Int?
    let defaultVolumeID: Int?
    let inShelf: Bool
    let lastChapterID: Int?
    let lastProgressPercent: Double?
}

struct LibraryState: Hashable, Sendable {
    let inShelf: Bool
    let lastChapterID: Int?
    let lastProgressPercent: Double?
}

struct ReaderLine: Hashable, Sendable {
    let text: String
    let anchorRange: Range<Int>
    var lineHeight: CGFloat?
    var isJustified: Bool = false
    var emphasisRanges: [Range<Int>] = []
}

struct ReaderPageImage: Identifiable, Hashable, Sendable {
    let assetID: Int
    let sourceURL: URL
    let aspectRatio: Double
    let anchorOffset: Int?

    var id: Int { assetID }
}

struct ReaderPage: Identifiable, Hashable, Sendable {
    var id: Int { index }
    let index: Int
    let lines: [ReaderLine]
    let images: [ReaderPageImage]
    let anchorRange: Range<Int>
    let text: String
    var topOffset: CGFloat = 0
}
