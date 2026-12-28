import Foundation

struct BookmarkServerDTO: Decodable, Sendable {
    let id: FlexibleInt?
    let rawId: FlexibleString?
    let chapterId: FlexibleInt?
    let chapter_id: FlexibleInt?
    let chapterTitle: FlexibleString?
    let chapter_title: FlexibleString?
    let position: FlexibleInt?
    let label: FlexibleString?
    let createdAt: FlexibleDate?
    let created_at: FlexibleDate?

    var resolvedID: String? {
        if let identifier = id?.value, identifier > 0 {
            return String(identifier)
        }
        let raw = rawId?.value.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }

    var resolvedChapterID: Int {
        chapterId?.value ?? chapter_id?.value ?? 0
    }

    var resolvedChapterTitle: String {
        (chapterTitle?.value ?? chapter_title?.value) ?? ""
    }

    var resolvedPosition: Int {
        position?.value ?? 0
    }

    var resolvedLabel: String {
        label?.value ?? ""
    }
}

struct ServerBookmarkListDTO: Decodable, Sendable {
    let list: [BookmarkServerDTO]?
    let items: [BookmarkServerDTO]?
    let bookmarks: [BookmarkServerDTO]?

    init(from decoder: Decoder) throws {
        if let container = try? decoder.singleValueContainer(),
           let array = try? container.decode([BookmarkServerDTO].self) {
            list = array
            items = nil
            bookmarks = nil
            return
        }
        let container = try decoder.container(keyedBy: CodingKeys.self)
        list = try? container.decodeIfPresent([BookmarkServerDTO].self, forKey: .list)
        items = try? container.decodeIfPresent([BookmarkServerDTO].self, forKey: .items)
        bookmarks = try? container.decodeIfPresent([BookmarkServerDTO].self, forKey: .bookmarks)
    }

    private enum CodingKeys: String, CodingKey {
        case list, items, bookmarks
    }

    var resolvedItems: [BookmarkServerDTO] {
        list ?? items ?? bookmarks ?? []
    }
}

struct AddedBookmarkDTO: Decodable, Sendable {
    let id: FlexibleInt?
    let rawId: FlexibleString?
    let bookmarkId: FlexibleInt?
    let bookmark_id: FlexibleInt?

    var resolvedID: String? {
        if let identifier = id?.value ?? bookmarkId?.value ?? bookmark_id?.value, identifier > 0 {
            return String(identifier)
        }
        let raw = rawId?.value.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return raw.isEmpty ? nil : raw
    }
}

struct HotSearchEnvelopeDTO: Decodable, Sendable {
    let list: [HotSearchItemDTO]?
    let items: [HotSearchItemDTO]?

    var resolvedItems: [HotSearchItemDTO] {
        list ?? items ?? []
    }
}

struct HotSearchItemDTO: Decodable, Sendable {
    let title: FlexibleString?
    let keyword: FlexibleString?
    let word: FlexibleString?
    let name: FlexibleString?
    let badge: FlexibleString?
    let tag: FlexibleString?
    let label: FlexibleString?
    let url: String?
    let link: String?

    var resolvedTitle: String {
        firstNonEmpty([title?.value, keyword?.value, word?.value, name?.value]) ?? ""
    }

    var resolvedBadge: String? {
        firstNonEmpty([badge?.value, tag?.value, label?.value])
    }

    var resolvedURL: URL? {
        CommunityMappers.url(firstNonEmpty([url, link]))
    }

    private func firstNonEmpty(_ values: [String?]) -> String? {
        values.compactMap { $0 }.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
    }
}
