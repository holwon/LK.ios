import Foundation
import Observation
import UIKit

@MainActor
@Observable
final class PublishDynamicViewModel {
    static let maxImageCount = CommentComposerLimits.maxImageCount
    static let topicLimit = 50
    static let maxTopicLength = 32

    private(set) var content = ""
    private(set) var topicQuery = ""
    private(set) var topicOptions: [TopicTag] = []
    private(set) var isLoadingTopics = false
    private(set) var topicError: String?
    private(set) var selectedTopics: [String] = []
    private(set) var attachments: [ComposerImageAttachment] = []
    private(set) var linkedBook: DynamicPublishBook?
    private(set) var poll: DynamicPollDraft?
    private(set) var bookQuery = ""
    private(set) var bookResults: [Book] = []
    private(set) var isSearchingBooks = false
    private(set) var bookSearchError: String?
    private(set) var isSending = false
    private(set) var errorMessage: String?
    private(set) var publishedDynamic: PublishedDynamic?
    private(set) var requiresLogin = false

    private let requestIDGenerator: () -> String
    private var topicGeneration = 0
    private var bookGeneration = 0

    init(requestIDGenerator: @escaping () -> String = PublishDynamicViewModel.defaultRequestID) {
        self.requestIDGenerator = requestIDGenerator
    }

    nonisolated static func defaultRequestID() -> String {
        "short-post-\(Int(Date().timeIntervalSince1970 * 1000))"
    }

    var trimmedContent: String {
        content.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var hasBlockingAttachments: Bool {
        attachments.contains { $0.isUploading || $0.failureMessage != nil }
    }

    var attachmentBlockerMessage: String? {
        if attachments.contains(where: \.isUploading) {
            return "图片正在上传，请稍候再发布"
        }
        if attachments.contains(where: { $0.failureMessage != nil }) {
            return "有图片上传失败，请重试或移除后再发布"
        }
        return nil
    }

    var canSubmit: Bool {
        !trimmedContent.isEmpty && !isSending && !hasBlockingAttachments && poll?.validationError == nil
    }

    var remainingImageSlots: Int {
        max(0, Self.maxImageCount - attachments.count)
    }

    var candidateTopicOptions: [TopicTag] {
        topicOptions.filter { !selectedTopics.contains($0.name) }
    }

    func updateContent(_ text: String) {
        content = text
        if errorMessage != nil {
            errorMessage = nil
        }
    }

    func setTopicQuery(_ query: String) {
        topicQuery = query
        topicError = nil
    }

    func loadTopicTags(api: any APIClient) async {
        await fetchTopicTags(query: "", api: api)
    }

    func searchTopics(api: any APIClient) async {
        await fetchTopicTags(query: topicQuery, api: api)
    }

    private func fetchTopicTags(query: String, api: any APIClient) async {
        topicGeneration += 1
        let current = topicGeneration
        isLoadingTopics = true
        topicError = nil
        do {
            let tags = try await api.dynamicTopicTags(
                query: query.trimmingCharacters(in: .whitespacesAndNewlines),
                limit: Self.topicLimit
            )
            guard current == topicGeneration else {
                return
            }
            topicOptions = tags
            isLoadingTopics = false
        } catch APIError.cancelled {
            if current == topicGeneration {
                isLoadingTopics = false
            }
        } catch {
            guard current == topicGeneration else {
                return
            }
            isLoadingTopics = false
            topicError = Self.userMessage(for: error, fallback: "话题加载失败，请稍后重试")
        }
    }

    func toggleTopic(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return
        }
        let topic = String(trimmed.prefix(Self.maxTopicLength))
        if let index = selectedTopics.firstIndex(of: topic) {
            selectedTopics.remove(at: index)
        } else {
            selectedTopics.append(topic)
        }
    }

    func addImages(_ images: [UIImage], api: any APIClient) async {
        guard !isSending, !images.isEmpty else {
            return
        }
        let remaining = remainingImageSlots
        guard remaining > 0 else {
            return
        }
        let newAttachments = images.prefix(remaining).compactMap { image -> ComposerImageAttachment? in
            guard let data = ImageCompressor.compressedJPEGData(from: image) else {
                return nil
            }
            return ComposerImageAttachment(data: data)
        }
        guard !newAttachments.isEmpty else {
            errorMessage = "图片处理失败，请重试"
            return
        }
        attachments.append(contentsOf: newAttachments)
        errorMessage = nil
        for attachment in newAttachments {
            await uploadAttachment(id: attachment.id, api: api)
        }
    }

    func retryAttachment(id: UUID, api: any APIClient) async {
        guard let attachment = attachments.first(where: { $0.id == id }),
              attachment.failureMessage != nil
        else {
            return
        }
        errorMessage = nil
        await uploadAttachment(id: id, api: api)
    }

    func removeAttachment(id: UUID) {
        guard !isSending else {
            return
        }
        attachments.removeAll { $0.id == id }
        errorMessage = nil
    }

    private func uploadAttachment(id: UUID, api: any APIClient) async {
        guard let index = attachments.firstIndex(where: { $0.id == id }) else {
            return
        }
        attachments[index].status = .uploading
        let data = attachments[index].data
        do {
            let media = try await api.uploadImage(ImageUploadRequest(data: data, scene: .dynamic))
            guard let updatedIndex = attachments.firstIndex(where: { $0.id == id }) else {
                return
            }
            attachments[updatedIndex].status = .uploaded(media)
        } catch APIError.cancelled {
            return
        } catch {
            guard let updatedIndex = attachments.firstIndex(where: { $0.id == id }) else {
                return
            }
            attachments[updatedIndex].status = .failed(
                Self.userMessage(for: error, fallback: "图片上传失败，请重试")
            )
        }
    }

    func setBookQuery(_ query: String) {
        bookQuery = query
        bookSearchError = nil
    }

    func searchBooks(api: any APIClient) async {
        let query = bookQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        bookGeneration += 1
        let current = bookGeneration
        guard !query.isEmpty else {
            bookResults = []
            bookSearchError = nil
            isSearchingBooks = false
            return
        }
        isSearchingBooks = true
        bookSearchError = nil
        do {
            let page = try await api.search(
                query: query,
                page: 1,
                pageSize: 20,
                channelCode: nil,
                primaryTag: nil
            )
            guard current == bookGeneration else {
                return
            }
            bookResults = page.books
            isSearchingBooks = false
        } catch APIError.cancelled {
            if current == bookGeneration {
                isSearchingBooks = false
            }
        } catch {
            guard current == bookGeneration else {
                return
            }
            bookResults = []
            isSearchingBooks = false
            bookSearchError = Self.userMessage(for: error, fallback: "书籍搜索失败，请稍后重试")
        }
    }

    func selectBook(_ book: Book) {
        linkedBook = DynamicPublishBook(book: book)
        bookResults = []
        bookQuery = ""
        bookSearchError = nil
    }

    func removeLinkedBook() {
        linkedBook = nil
    }

    func setPoll(_ poll: DynamicPollDraft?) {
        self.poll = poll
        errorMessage = nil
    }

    func clearError() {
        errorMessage = nil
    }

    func submit(
        api: any APIClient,
        cache: CommunityCache
    ) async {
        guard !isSending else {
            return
        }
        let content = trimmedContent
        guard !content.isEmpty else {
            errorMessage = "请输入正文内容"
            return
        }
        if let blocker = attachmentBlockerMessage {
            errorMessage = blocker
            return
        }
        isSending = true
        errorMessage = nil
        publishedDynamic = nil
        requiresLogin = false
        let uploadedMedia = attachments.compactMap(\.uploadedMedia)
        let mediaJSON = uploadedMedia.isEmpty
            ? "[]"
            : (DynamicCommentMediaJSON.encode(uploadedMedia) ?? "[]")
        let draft = DynamicPublishDraft(
            title: "",
            content: content,
            mediaJSON: mediaJSON,
            topicTags: selectedTopics,
            quoteBook: linkedBook,
            poll: poll,
            requestID: requestIDGenerator()
        )
        do {
            let published = try await api.publishShortPost(draft)
            publishedDynamic = published
            isSending = false
            await cache.invalidateDynamicFeeds()
        } catch APIError.cancelled {
            isSending = false
        } catch APIError.unauthorized {
            isSending = false
            errorMessage = APIError.unauthorized.userMessage
            requiresLogin = true
        } catch {
            isSending = false
            errorMessage = Self.userMessage(for: error, fallback: "发布失败，请稍后重试")
        }
    }

    private static func userMessage(for error: Error, fallback: String) -> String {
        if let apiError = error as? APIError {
            return apiError.userMessage
        }
        return fallback
    }
}
