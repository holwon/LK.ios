import Foundation

struct FlexibleBool: Decodable, Sendable {
    let value: Bool

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let boolValue = try? container.decode(Bool.self) {
            value = boolValue
        } else if let intValue = try? container.decode(Int.self) {
            value = intValue != 0
        } else if let stringValue = try? container.decode(String.self) {
            value = ["1", "true", "yes"].contains(stringValue.lowercased())
        } else {
            throw DecodingError.typeMismatch(Bool.self, .init(codingPath: decoder.codingPath, debugDescription: "无法解析布尔值"))
        }
    }
}

struct FlexibleString: Decodable, Sendable {
    let value: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let stringValue = try? container.decode(String.self) {
            value = stringValue
        } else if let intValue = try? container.decode(Int.self) {
            value = String(intValue)
        } else {
            throw DecodingError.typeMismatch(String.self, .init(codingPath: decoder.codingPath, debugDescription: "无法解析字符串"))
        }
    }
}

struct TagDTO: Decodable, Sendable {
    let name: String?

    enum CodingKeys: String, CodingKey {
        case name, tagName, label, title
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if let value = try? container.decode(String.self) {
                name = value
                return
            }
            if let value = try? container.decode(Int.self) {
                name = String(value)
                return
            }
            if let value = try? container.decode(Double.self) {
                name = value == value.rounded() ? String(Int(value)) : String(value)
                return
            }
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        name = try container.decodeIfPresent(String.self, forKey: .name)
            ?? container.decodeIfPresent(String.self, forKey: .tagName)
            ?? container.decodeIfPresent(String.self, forKey: .label)
            ?? container.decodeIfPresent(String.self, forKey: .title)
    }
}

struct WorkTypeDTO: Decodable, Sendable {
    let code: String?
    let text: String?
}

struct FlexibleRating: Decodable, Sendable {
    let value: Double?

    private enum CodingKeys: String, CodingKey {
        case score
        case score10 = "score_10"
        case starsAverage = "stars_average"
    }

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer() {
            if container.decodeNil() {
                value = nil
                return
            }
            if let number = try? container.decode(Double.self) {
                value = number
                return
            }
        }
        guard let container = try? decoder.container(keyedBy: CodingKeys.self) else {
            value = nil
            return
        }
        let score = try? container.decodeIfPresent(Double.self, forKey: .score)
        let score10 = try? container.decodeIfPresent(Double.self, forKey: .score10)
        let starsAverage = try? container.decodeIfPresent(Double.self, forKey: .starsAverage)
        value = score ?? score10 ?? starsAverage ?? nil
    }
}

struct BookStatsDTO: Decodable, Sendable {
    let volumeCount: Int?
    let chapterCount: Int?
    let publishedChapterCount: Int?
    let wordCount: Int?
}

struct BookDTO: Decodable, Sendable {
    let bookId: Int?
    let title: String?
    let authorName: FlexibleString?
    let illustratorName: String?
    let coverUrl: String?
    let bannerUrl: String?
    let summary: String?
    let summaryShort: String?
    let wordCount: Int?
    let volumeCount: Int?
    let chapterCount: Int?
    let defaultVolumeId: Int?
    let defaultChapterId: Int?
    let workType: WorkTypeDTO?
    let ratingScore: Double?
    let ratingScore10: Double?
    let ratingStarsAverage: Double?
    let ratingCount: Int?
    let ratingDisplayable: FlexibleBool?
    let ratingStatus: String?
    let ratingMinCount: Int?
    let ratingMinWordCount: Int?
    let rating: FlexibleRating?
    let tags: [TagDTO]?
    let visibleTags: [TagDTO]?
    let alternateVersions: [BookDTO]?
    let volumes: [VolumeDTO]?
    let stats: BookStatsDTO?
    let isCompleted: FlexibleBool?
}

struct VolumeDTO: Decodable, Sendable {
    let volumeId: Int?
    let id: Int?
    let title: String?
    let volumeTitle: String?
    let chapterCount: Int?
    let chapters: [ChapterSummaryDTO]?
}

struct ChapterSummaryDTO: Decodable, Sendable {
    let chapterId: Int?
    let id: Int?
    let bookId: Int?
    let volumeId: Int?
    let title: String?
    let chapterNo: Int?
    let wordCount: Int?
    let accessType: String?
    let locked: FlexibleBool?
    let unlocked: FlexibleBool?
    let coinPrice: Int?
    let braveRequired: FlexibleBool?
}

struct PaginationDTO: Decodable, Sendable {
    let page: Int?
    let pageSize: Int?
    let total: Int?
    let pageCount: Int?
}

struct PageInfoDTO: Decodable, Sendable {
    let count: Int?
    let size: Int?
    let cur: Int?
    let hasNext: FlexibleBool?
    let nextCursor: FlexibleString?
}

struct BookListDTO: Decodable, Sendable {
    let list: [BookDTO]?
    let cards: [BookDTO]?
    let items: [BookDTO]?
    let pagination: PaginationDTO?
    let pageInfo: PageInfoDTO?
    let total: Int?
    let hasNext: FlexibleBool?
}

struct VolumeListDTO: Decodable, Sendable {
    let list: [VolumeDTO]?
    let items: [VolumeDTO]?
    let pagination: PaginationDTO?
    let pageInfo: PageInfoDTO?
    let hasNext: FlexibleBool?
}

struct ChapterListDTO: Decodable, Sendable {
    let list: [ChapterSummaryDTO]?
    let items: [ChapterSummaryDTO]?
    let pagination: PaginationDTO?
    let pageInfo: PageInfoDTO?
    let hasNext: FlexibleBool?
}

struct ChapterRefDTO: Decodable, Sendable {
    let chapterId: Int?
}

struct FlexibleChapterRef: Decodable, Sendable {
    let chapterId: Int?

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if container.decodeNil() {
            chapterId = nil
        } else if let list = try? container.decode([ChapterRefDTO].self) {
            chapterId = list.first?.chapterId
        } else if let ref = try? container.decode(ChapterRefDTO.self) {
            chapterId = ref.chapterId
        } else {
            chapterId = nil
        }
    }
}

struct NavigationDTO: Decodable, Sendable {
    let prevChapter: FlexibleChapterRef?
    let nextChapter: FlexibleChapterRef?
}

struct ReadingAnchorDTO: Decodable, Sendable {
    let coordinateVersion: String?
    let bodyVersion: Int?
    let text: String?
    let textSha256: String?
    let charCount: Int?
}

struct ParagraphDTO: Decodable, Sendable {
    let paragraphNo: Int?
    let blockType: String?
    let text: String?
    let paragraphText: String?
    let firstLineIndent: Int?
    let paragraphHash: String?
    let selectionHash: String?
    let commentCount: FlexibleInt?
    let bodyVersion: Int?
    let selectionBodyVersion: Int?
}

struct BodySnapshotDTO: Decodable, Sendable {
    let bodyVersion: Int?
    let charCount: Int?
    let bodyText: String?
    let bodyHtml: String?
    let selectionText: String?
    let readingAnchor: ReadingAnchorDTO?
    let paragraphs: [ParagraphDTO]?
}

struct ChapterDetailDTO: Decodable, Sendable {
    let chapterId: Int?
    let bookId: Int?
    let volumeId: Int?
    let title: String?
    let chapterNo: Int?
    let accessType: String?
    let locked: FlexibleBool?
    let unlocked: FlexibleBool?
    let coinPrice: Int?
    let braveRequired: FlexibleBool?
    let wordCount: Int?
    let bodySnapshot: BodySnapshotDTO?
    let navigation: NavigationDTO?
}

struct RenderDTO: Decodable, Sendable {
    let blockSpacingBefore: Double?
    let blockSpacingAfter: Double?
    let textIndentEm: Double?
}

struct AssetDTO: Decodable, Sendable {
    let sourceUrl: String?
    let storedUrl: String?
    let width: Double?
    let height: Double?
}

struct SelectionNodeDTO: Decodable, Sendable {
    let nodeNo: Int?
    let nodeType: String?
    let selectionStartOffset: Int?
    let selectionEndOffset: Int?
    let textContent: String?
    let firstLineIndent: Int?
    let render: RenderDTO?
    let asset: AssetDTO?
    let assetId: Int?
    let paragraphHash: String?
    let selectionHash: String?
    let commentCount: FlexibleInt?
    let bodyVersion: Int?
    let selectionBodyVersion: Int?
}

struct ChapterParagraphsDTO: Decodable, Sendable {
    let chapterId: Int?
    let bookId: Int?
    let chapterNo: Int?
    let bodyVersion: Int?
    let selectionBodyVersion: Int?
    let selectionText: String?
    let paragraphs: [ParagraphDTO]?
    let selectionNodes: [SelectionNodeDTO]?
}

struct LibraryHistoryDTO: Decodable, Sendable {
    let chapterId: Int?
    let volumeId: Int?
    let progressPercent: Double?
    let lastReadAt: String?
}

struct LibraryStateDTO: Decodable, Sendable {
    let inShelf: FlexibleBool?
    let history: LibraryHistoryDTO?
}

struct ReadTargetDTO: Decodable, Sendable {
    let chapterId: Int?
    let volumeId: Int?
}

struct ReaderBootstrapDTO: Decodable, Sendable {
    let book: BookDTO?
    let bookSummary: BookDTO?
    let libraryState: LibraryStateDTO?
    let defaultVolume: VolumeDTO?
    let readTarget: ReadTargetDTO?
}

struct AuthDTO: Decodable, Sendable {
    let uid: Int?
    let securityKey: String?
    let loginType: String?
}

struct UserWalletDTO: Decodable, Sendable {
    let coin: FlexibleInt?
    let balance: FlexibleInt?
    let todayCoin: FlexibleInt?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let value = try? container.decode(Int.self) {
            coin = FlexibleInt(value)
            balance = nil
            todayCoin = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        coin = try? container.decodeIfPresent(FlexibleInt.self, forKey: .coin)
        balance = try? container.decodeIfPresent(FlexibleInt.self, forKey: .balance)
        todayCoin = try? container.decodeIfPresent(FlexibleInt.self, forKey: .todayCoin)
    }

    private enum CodingKeys: String, CodingKey {
        case coin, balance, todayCoin
    }
}

struct UserDTO: Decodable, Sendable {
    let uid: Int?
    let nickname: String?
    let avatar: String?
    let avatarUrl: String?
    let sign: String?
    let signature: String?
    let coinBalance: FlexibleInt?
    let balance: UserWalletDTO?
    let level: LevelInfoDTO?
    let levelName: FlexibleString?
    let exp: FlexibleInt?
    let nextExp: FlexibleInt?
    let medals: [FlexibleTagDTO]?
    let followers: FlexibleInt?
    let following: FlexibleInt?
    let publishArticles: FlexibleInt?
    let passer: FlexibleBool?
    let isPasser: FlexibleBool?
    let isBrave: FlexibleBool?

    var resolvedCoinBalance: Int? {
        coinBalance?.value ?? balance?.coin?.value ?? balance?.balance?.value
    }

    var resolvedAvatar: String? {
        firstNonEmpty([avatar, avatarUrl])
    }

    var resolvedSignature: String? {
        firstNonEmpty([sign, signature]) ?? ""
    }

    var resolvedLevelName: String? {
        if let name = levelName?.value, !name.isEmpty {
            return name
        }
        if let name = level?.name, !name.isEmpty {
            return name
        }
        return nil
    }

    var resolvedExp: Int? {
        exp?.value ?? level?.exp
    }

    var resolvedNextExp: Int? {
        nextExp?.value ?? level?.nextExp
    }

    var resolvedIsBrave: Bool {
        passer?.value ?? isPasser?.value ?? isBrave?.value ?? false
    }

    private func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}

struct AuthResponseDTO: Decodable, Sendable {
    let loggedIn: FlexibleBool?
    let auth: AuthDTO?
    let user: UserDTO?
}

struct ReaderSettingsDTO: Decodable, Sendable {
    let fontSize: Double?
    let lineHeight: Double?
    let theme: String?
    let traditionalChinese: FlexibleBool?
    let contentWidth: String?
}

struct TaxonomyDTO: Decodable, Sendable {
    let id: FlexibleString?
    let code: FlexibleString?
    let tagId: Int?
    let tagCode: FlexibleString?
    let name: String?
    let label: String?
    let title: String?
    let tagName: String?

    var item: TaxonomyItem? {
        let candidates: [String?] = [
            id?.value,
            code?.value,
            tagId.map { String($0) },
            tagCode?.value,
            name,
            label,
            title,
            tagName
        ]
        guard let identifier = candidates.compactMap({ $0 }).first(where: { !$0.isEmpty }) else {
            return nil
        }
        let displayName = name ?? label ?? title ?? tagName ?? identifier
        return TaxonomyItem(id: identifier, name: displayName)
    }
}

struct SearchTaxonomyDTO: Decodable, Sendable {
    let channels: [TaxonomyDTO]?
    let tags: [TaxonomyDTO]?
}

enum BFFMappers {
    static func url(_ string: String?) -> URL? {
        guard let string, !string.isEmpty else { return nil }
        return URL(string: string)
    }

    static func workType(_ dto: WorkTypeDTO?) -> WorkType {
        switch dto?.code?.lowercased() {
        case "lightnovel": .lightnovel
        case "original": .original
        case "fanfic": .fanfic
        case "epub": .epub
        case let code?: .unknown(code)
        case nil: .unknown("")
        }
    }

    static func book(_ dto: BookDTO) -> Book {
        Book(
            id: dto.bookId ?? 0,
            title: dto.title ?? "",
            authorName: dto.authorName?.value ?? "",
            illustratorName: dto.illustratorName,
            coverURL: url(dto.coverUrl),
            bannerURL: url(dto.bannerUrl),
            summary: dto.summary ?? dto.summaryShort ?? "",
            wordCount: dto.wordCount ?? dto.stats?.wordCount ?? 0,
            volumeCount: dto.volumeCount ?? dto.stats?.volumeCount ?? 0,
            chapterCount: dto.chapterCount ?? dto.stats?.chapterCount ?? dto.stats?.publishedChapterCount ?? 0,
            defaultVolumeID: dto.defaultVolumeId,
            defaultChapterID: dto.defaultChapterId,
            workType: workType(dto.workType),
            ratingScore: dto.ratingScore ?? dto.ratingScore10 ?? dto.ratingStarsAverage ?? dto.rating?.value,
            ratingStarsAverage: dto.ratingStarsAverage,
            ratingCount: dto.ratingCount,
            ratingDisplayable: dto.ratingDisplayable?.value,
            ratingStatus: dto.ratingStatus,
            ratingMinCount: dto.ratingMinCount,
            tags: (dto.tags ?? dto.visibleTags ?? []).compactMap(\.name),
            alternateVersions: (dto.alternateVersions ?? []).map { book($0) },
            volumes: (dto.volumes ?? []).map { volume($0) },
            isCompleted: dto.isCompleted?.value
        )
    }

    static func volume(_ dto: VolumeDTO) -> Volume {
        let identifier = dto.volumeId ?? dto.id ?? 0
        return Volume(
            id: identifier,
            title: dto.title ?? dto.volumeTitle ?? "",
            chapterCount: dto.chapterCount ?? dto.chapters?.count ?? 0,
            chapters: (dto.chapters ?? []).map { chapterSummary($0, fallbackBookID: 0, fallbackVolumeID: identifier) }
        )
    }

    static func chapterSummary(_ dto: ChapterSummaryDTO, fallbackBookID: Int, fallbackVolumeID: Int) -> ChapterSummary {
        ChapterSummary(
            id: dto.chapterId ?? dto.id ?? 0,
            bookID: dto.bookId ?? fallbackBookID,
            volumeID: dto.volumeId ?? fallbackVolumeID,
            title: dto.title ?? "",
            chapterNo: dto.chapterNo ?? 0,
            wordCount: dto.wordCount ?? 0,
            access: chapterAccess(
                accessType: dto.accessType,
                locked: dto.locked,
                unlocked: dto.unlocked,
                coinPrice: dto.coinPrice,
                braveRequired: dto.braveRequired
            )
        )
    }

    static func chapterAccess(
        accessType: String?,
        locked: FlexibleBool?,
        unlocked: FlexibleBool?,
        coinPrice: Int?,
        braveRequired: FlexibleBool?
    ) -> ChapterAccess {
        switch accessType?.lowercased() {
        case "public":
            return .publicAccess
        case "brave":
            return .braveRequired
        case "coin":
            return .coin(price: coinPrice ?? 0, unlocked: unlocked?.value ?? false)
        case let type?:
            return .unknown(type)
        case nil:
            if braveRequired?.value == true {
                return .braveRequired
            }
            if let coinPrice, coinPrice > 0 {
                return .coin(price: coinPrice, unlocked: unlocked?.value ?? false)
            }
            return locked?.value == true ? .unknown("") : .publicAccess
        }
    }

    static func chapterBody(_ dto: BodySnapshotDTO?) -> ChapterBody {
        ChapterBody(
            bodyVersion: dto?.bodyVersion ?? 0,
            charCount: dto?.charCount ?? 0,
            bodyText: dto?.bodyText ?? "",
            bodyHTML: dto?.bodyHtml ?? "",
            selectionText: dto?.selectionText ?? "",
            readingAnchor: readingAnchor(dto?.readingAnchor),
            paragraphs: (dto?.paragraphs ?? []).map { paragraph in
                RawParagraph(
                    number: paragraph.paragraphNo ?? 0,
                    blockType: paragraph.blockType ?? "paragraph",
                    text: paragraph.text ?? paragraph.paragraphText ?? "",
                    firstLineIndent: paragraph.firstLineIndent ?? 0
                )
            }
        )
    }

    static func readingAnchor(_ dto: ReadingAnchorDTO?) -> ReadingAnchor? {
        guard let dto, let coordinateVersion = dto.coordinateVersion, let text = dto.text else {
            return nil
        }
        return ReadingAnchor(
            coordinateVersion: coordinateVersion,
            bodyVersion: dto.bodyVersion ?? 0,
            text: text,
            textSha256: dto.textSha256 ?? "",
            charCount: dto.charCount ?? 0
        )
    }

    static func chapterDetail(_ dto: ChapterDetailDTO, fallbackBookID: Int, fallbackChapterID: Int) -> ChapterDetail {
        ChapterDetail(
            id: dto.chapterId ?? fallbackChapterID,
            bookID: dto.bookId ?? fallbackBookID,
            volumeID: dto.volumeId ?? 0,
            title: dto.title ?? "",
            chapterNo: dto.chapterNo ?? 0,
            access: chapterAccess(
                accessType: dto.accessType,
                locked: dto.locked,
                unlocked: dto.unlocked,
                coinPrice: dto.coinPrice,
                braveRequired: dto.braveRequired
            ),
            wordCount: dto.wordCount ?? 0,
            body: chapterBody(dto.bodySnapshot),
            previousChapterID: dto.navigation?.prevChapter?.chapterId,
            nextChapterID: dto.navigation?.nextChapter?.chapterId
        )
    }

    static func blocks(_ dto: ChapterParagraphsDTO, anchorText: String? = nil) -> [ReaderBlock] {
        let paragraphCommentCounts = Dictionary(
            (dto.paragraphs ?? []).compactMap { paragraph -> (Int, Int)? in
                guard let number = paragraph.paragraphNo else { return nil }
                return (number, paragraph.commentCount?.value ?? 0)
            },
            uniquingKeysWith: { _, latest in latest }
        )
        guard let nodes = dto.selectionNodes, !nodes.isEmpty else {
            return (dto.paragraphs ?? []).map { paragraph in
                let raw = paragraph.paragraphText ?? paragraph.text ?? ""
                let parsed = ReaderHTMLParser.parse(raw)
                return .paragraph(ParagraphBlock(
                    number: paragraph.paragraphNo ?? 0,
                    text: parsed.text,
                    indentEm: paragraph.firstLineIndent ?? 0,
                    spacingBefore: 0,
                    spacingAfter: 12,
                    anchorRange: nil,
                    emphasisRanges: parsed.emphasisRanges,
                    paragraphHash: paragraph.paragraphHash ?? paragraph.selectionHash,
                    commentCount: paragraph.commentCount?.value ?? 0
                ))
            }
        }

        return nodes.compactMap { node in
            if node.nodeType == "image" {
                guard let asset = node.asset, let sourceURL = url(asset.sourceUrl ?? asset.storedUrl) else {
                    return nil
                }
                return .image(ImageBlock(
                    assetID: node.assetId ?? 0,
                    sourceURL: sourceURL,
                    aspectRatio: aspectRatio(asset),
                    anchorOffset: node.selectionStartOffset
                ))
            }

            let parsed = ReaderHTMLParser.parse(node.textContent ?? "")
            let start = node.selectionStartOffset
            let end = node.selectionEndOffset
            let range: Range<Int>? = {
                guard let start, let end, end >= start else { return nil }
                return start..<end
            }()
            let paragraphCommentCount = node.nodeNo.flatMap { paragraphCommentCounts[$0] } ?? 0
            return .paragraph(ParagraphBlock(
                number: node.nodeNo ?? 0,
                text: parsed.text,
                indentEm: Int(node.render?.textIndentEm ?? Double(node.firstLineIndent ?? 0)),
                spacingBefore: node.render?.blockSpacingBefore ?? 0,
                spacingAfter: node.render?.blockSpacingAfter ?? 0,
                anchorRange: range,
                emphasisRanges: parsed.emphasisRanges,
                paragraphHash: node.selectionHash ?? node.paragraphHash,
                commentCount: max(node.commentCount?.value ?? 0, paragraphCommentCount)
            ))
        }
    }

    static func chapterDocument(
        detail: ChapterDetailDTO,
        paragraphs: ChapterParagraphsDTO,
        fallbackBookID: Int,
        fallbackChapterID: Int
    ) -> ChapterDocument {
        let chapter = chapterDetail(detail, fallbackBookID: fallbackBookID, fallbackChapterID: fallbackChapterID)
        let anchor = chapter.body.readingAnchor
        return ChapterDocument(
            id: chapter.id,
            bookID: chapter.bookID,
            volumeID: chapter.volumeID,
            title: chapter.title,
            chapterNo: paragraphs.chapterNo ?? chapter.chapterNo,
            bodyVersion: paragraphs.bodyVersion ?? chapter.body.bodyVersion,
            selectionBodyVersion: paragraphs.selectionBodyVersion
                ?? paragraphs.bodyVersion
                ?? chapter.body.bodyVersion,
            blocks: blocks(paragraphs),
            anchor: anchor,
            anchorQuality: anchor == nil ? .none : .paragraphOnly
        )
    }

    static func bookPage(_ dto: BookListDTO, requestedPage: Int, requestedPageSize: Int) -> BookPage {
        let rawBooks = dto.list ?? dto.cards ?? dto.items ?? []
        let books = rawBooks.map { book($0) }
        let page = dto.pageInfo?.cur ?? dto.pagination?.page ?? requestedPage
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let total = dto.pageInfo?.count ?? dto.pagination?.total ?? dto.total

        let hasNext: Bool
        if let value = dto.pageInfo?.hasNext?.value {
            hasNext = value
        } else if let value = dto.hasNext?.value {
            hasNext = value
        } else if let pageCount = dto.pagination?.pageCount {
            hasNext = page < pageCount
        } else if let total, pageSize > 0 {
            hasNext = page * pageSize < total
        } else {
            hasNext = books.count >= pageSize
        }

        return BookPage(books: books, page: page, pageSize: pageSize, hasNext: hasNext, total: total)
    }

    static func volumePage(_ dto: VolumeListDTO, requestedPageSize: Int) -> VolumePage {
        let volumes = (dto.list ?? dto.items ?? []).map { volume($0) }
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let hasNext = dto.pageInfo?.hasNext?.value
            ?? dto.hasNext?.value
            ?? (dto.pagination?.pageCount.map { (dto.pageInfo?.cur ?? dto.pagination?.page ?? 1) < $0 } ?? (volumes.count >= pageSize))
        return VolumePage(volumes: volumes, hasNext: hasNext)
    }

    static func chapterPage(_ dto: ChapterListDTO, requestedPageSize: Int) -> ChapterPage {
        let chapters = (dto.list ?? dto.items ?? []).map {
            chapterSummary($0, fallbackBookID: 0, fallbackVolumeID: 0)
        }
        let pageSize = dto.pageInfo?.size ?? dto.pagination?.pageSize ?? requestedPageSize
        let hasNext = dto.pageInfo?.hasNext?.value
            ?? dto.hasNext?.value
            ?? (dto.pagination?.pageCount.map { (dto.pageInfo?.cur ?? dto.pagination?.page ?? 1) < $0 } ?? (chapters.count >= pageSize))
        return ChapterPage(chapters: chapters, hasNext: hasNext)
    }

    static func readerSettings(_ dto: ReaderSettingsDTO) -> ReaderSettings? {
        guard dto.fontSize != nil
            || dto.lineHeight != nil
            || dto.theme != nil
            || dto.traditionalChinese != nil
            || dto.contentWidth != nil
        else {
            return nil
        }
        return ReaderSettings(
            fontSize: dto.fontSize ?? 18,
            lineHeight: dto.lineHeight ?? 2.0,
            theme: ReaderTheme(rawValue: dto.theme?.lowercased() ?? "") ?? .white,
            contentWidth: ReaderWidth(rawValue: dto.contentWidth?.lowercased() ?? "") ?? .standard,
            traditionalChinese: dto.traditionalChinese?.value ?? false
        )
    }

    private static func aspectRatio(_ asset: AssetDTO) -> Double {
        guard let width = asset.width, let height = asset.height, width > 0, height > 0 else {
            return 2.0 / 3.0
        }
        return width / height
    }
}
