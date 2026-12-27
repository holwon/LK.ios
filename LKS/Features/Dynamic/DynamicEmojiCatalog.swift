import Foundation

enum DynamicEmojiCatalog {
    static func load(api: any APIClient, cache: CommunityCache) async -> [String: CommentEmoji] {
        if let cached = await cache.emojiCatalog(), !cached.isEmpty {
            return dictionary(cached)
        }
        guard let list = try? await api.commentEmojiList(), !list.isEmpty else {
            return [:]
        }
        await cache.storeEmojiCatalog(list)
        return dictionary(list)
    }

    static func dictionary(_ emojis: [CommentEmoji]) -> [String: CommentEmoji] {
        Dictionary(emojis.map { ($0.code, $0) }, uniquingKeysWith: { first, _ in first })
    }
}
