import Foundation
import Observation

@MainActor
@Observable
final class RatingViewModel {
    enum PendingAction: Equatable {
        case rate
    }

    enum SheetRoute: Identifiable, Equatable {
        case login
        case rating
        case list

        var id: String {
            switch self {
            case .login: "login"
            case .rating: "rating"
            case .list: "rating-list"
            }
        }
    }

    static let duplicateMessage = "你已经评分过了"

    let bookID: Int
    let comments: BookCommentsViewModel
    private(set) var sheetRoute: SheetRoute?
    private(set) var pendingAction: PendingAction?
    private(set) var selectedStars = 0
    private(set) var reviewText = ""
    private(set) var isSubmitting = false
    private(set) var errorMessage: String?
    private(set) var didAttemptSubmit = false
    private(set) var feedbackMessage: String?
    private(set) var ratingState: RatingState?
    private(set) var summary: RatingSummary?

    init(bookID: Int, pageSize: Int = 20) {
        self.bookID = bookID
        comments = BookCommentsViewModel(bookID: bookID, scope: .rating, pageSize: pageSize)
    }

    var hasPendingAction: Bool {
        pendingAction != nil
    }

    var hasRated: Bool {
        if ratingState?.hasRated == true {
            return true
        }
        if let stars = ratingState?.ratingStars, stars > 0 {
            return true
        }
        return false
    }

    var myStars: Int? {
        if let stars = ratingState?.ratingStars, stars > 0 {
            return stars
        }
        return myRatingComment?.ratingStars
    }

    var myRatingComment: Comment? {
        guard let id = ratingState?.commentID, id > 0 else {
            return nil
        }
        return comments.items.first { $0.id == id }
    }

    var validationMessage: String? {
        let trimmed = reviewText.trimmingCharacters(in: .whitespacesAndNewlines)
        if selectedStars < 1 || selectedStars > 5 {
            return trimmed.isEmpty ? "请选择星级并填写文字评价" : "请选择 1–5 星"
        }
        if trimmed.isEmpty {
            return "请填写文字评价"
        }
        if reviewText.count > CommentComposerLimits.maxLength {
            return "评价最多 \(CommentComposerLimits.maxLength) 字"
        }
        return nil
    }

    var canSubmit: Bool {
        !hasRated && !isSubmitting && validationMessage == nil
    }

    var phase: BookCommentsViewModel.Phase {
        comments.phase
    }

    var items: [Comment] {
        comments.items
    }

    var sort: CommentSort {
        comments.sort
    }

    var isEmpty: Bool {
        comments.isEmpty
    }

    var hasMore: Bool {
        comments.hasMore
    }

    var isLoadingMore: Bool {
        comments.isLoadingMore
    }

    var loadMoreErrorMessage: String? {
        comments.loadMoreErrorMessage
    }

    var refreshErrorMessage: String? {
        comments.refreshErrorMessage
    }

    func openRating(isGuest: Bool) {
        errorMessage = nil
        didAttemptSubmit = false
        feedbackMessage = nil
        if isGuest {
            pendingAction = .rate
            sheetRoute = .login
            return
        }
        sheetRoute = .rating
    }

    func openRatingList() {
        feedbackMessage = nil
        sheetRoute = .list
    }

    func setSheetRoute(_ route: SheetRoute?, isAuthenticated: Bool) {
        let previous = sheetRoute
        if previous == .login, route == nil, !isAuthenticated {
            pendingAction = nil
        }
        sheetRoute = route
    }

    func updateSelectedStars(_ stars: Int) {
        guard (1...5).contains(stars) else {
            return
        }
        selectedStars = stars
        errorMessage = nil
    }

    func updateReviewText(_ text: String) {
        reviewText = text
        errorMessage = nil
    }

    func showFeedback(_ message: String) {
        feedbackMessage = message
    }

    func clearFeedback() {
        feedbackMessage = nil
    }

    func loadIfNeeded(api: any APIClient, cache: CommunityCache) async {
        await comments.loadIfNeeded(api: api, cache: cache)
        syncServerStateIfAvailable()
    }

    func retry(api: any APIClient, cache: CommunityCache) async {
        await comments.retry(api: api, cache: cache)
        syncServerStateIfAvailable()
    }

    func refresh(api: any APIClient, cache: CommunityCache) async {
        await comments.refresh(api: api, cache: cache)
        syncServerStateIfAvailable()
    }

    func selectSort(_ sort: CommentSort, api: any APIClient, cache: CommunityCache) async {
        await comments.selectSort(sort, api: api, cache: cache)
        syncServerStateIfAvailable()
    }

    func loadMore(api: any APIClient, cache: CommunityCache) async {
        await comments.loadMore(api: api, cache: cache)
        syncServerStateIfAvailable()
    }

    func retryLoadMore(api: any APIClient, cache: CommunityCache) async {
        await loadMore(api: api, cache: cache)
    }

    func resumePendingAction(api: any APIClient, cache: CommunityCache) async {
        guard let action = pendingAction else {
            return
        }
        pendingAction = nil
        if sheetRoute == .login {
            sheetRoute = nil
        }
        switch action {
        case .rate:
            await comments.refresh(api: api, cache: cache)
            syncServerStateIfAvailable()
            errorMessage = nil
            sheetRoute = .rating
        }
    }

    func handleGuestState(api: any APIClient, cache: CommunityCache) async {
        guard pendingAction == nil, sheetRoute != .login else {
            return
        }
        ratingState = RatingState(hasRated: false, ratingStars: 0, commentID: 0)
        if let existing = summary {
            summary = RatingSummary(
                average: existing.average,
                count: existing.count,
                displayable: existing.displayable,
                status: existing.status,
                hasRated: false,
                myStars: nil,
                myCommentID: nil
            )
        }
        if sheetRoute == .rating {
            sheetRoute = nil
        }
        resetDraft()
        await refresh(api: api, cache: cache)
    }

    func submit(
        api: any APIClient,
        cache: CommunityCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        didAttemptSubmit = true
        guard !hasRated, !isSubmitting else {
            errorMessage = hasRated ? Self.duplicateMessage : errorMessage
            return
        }
        guard validationMessage == nil else {
            return
        }
        isSubmitting = true
        errorMessage = nil
        let stars = selectedStars
        let draft = CommentDraft(
            bookID: bookID,
            scope: .rating,
            content: reviewText.trimmingCharacters(in: .whitespacesAndNewlines),
            rootCommentID: 0,
            replyCommentID: 0,
            ratingStars: stars
        )
        do {
            let published = try await api.publishBookComment(draft)
            isSubmitting = false
            applyRated(stars: stars, commentID: published.commentID)
            await cache.invalidateCommentPages()
            sheetRoute = nil
            showFeedback("评分已提交")
            await comments.refresh(api: api, cache: cache)
            syncServerStateIfAvailable()
        } catch APIError.cancelled {
            isSubmitting = false
        } catch APIError.unauthorized {
            isSubmitting = false
            errorMessage = APIError.unauthorized.userMessage
            pendingAction = .rate
            sheetRoute = .login
            await onUnauthorized()
        } catch let error as APIError {
            isSubmitting = false
            if Self.isDuplicateRatingError(error) {
                errorMessage = Self.duplicateMessage
                await cache.invalidateCommentPages()
                await comments.refresh(api: api, cache: cache)
                syncServerStateIfAvailable()
                if !hasRated {
                    ratingState = RatingState(
                        hasRated: true,
                        ratingStars: stars,
                        commentID: ratingState?.commentID
                    )
                }
            } else {
                errorMessage = error.userMessage
            }
        } catch {
            isSubmitting = false
            errorMessage = "评分提交失败，请稍后重试"
        }
    }

    func delete(
        _ request: BookCommentsViewModel.DeleteRequest,
        api: any APIClient,
        cache: CommunityCache,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        let isRootRating = request.rootCommentID == 0
        let previousSummary = summary
        await comments.delete(request, api: api, cache: cache, onUnauthorized: onUnauthorized)
        guard isRootRating, !commentExists(id: request.comment.id) else {
            return
        }
        let remainingCount = max(0, (previousSummary?.count ?? 1) - 1)
        ratingState = RatingState(hasRated: false, ratingStars: 0, commentID: 0)
        summary = RatingSummary(
            average: remainingCount > 0 ? previousSummary?.average : nil,
            count: remainingCount,
            displayable: remainingCount > 0 && (previousSummary?.displayable ?? false),
            status: remainingCount > 0 ? previousSummary?.status : "insufficient_rating_count",
            hasRated: false,
            myStars: nil,
            myCommentID: nil
        )
        resetDraft()
        await comments.refresh(api: api, cache: cache)
        syncServerStateIfAvailable()
    }

    static func isDuplicateRatingError(_ error: APIError) -> Bool {
        guard case .business(_, let message) = error else {
            return false
        }
        return message.contains("评分过")
            || message.contains("已评分")
            || message.contains("已评价")
            || message.contains("已经评分")
    }

    private func syncServerStateIfAvailable() {
        guard comments.refreshErrorMessage == nil else {
            return
        }
        if let state = comments.ratingState {
            applyServerState(state, summary: comments.ratingSummary)
        } else if let serverSummary = comments.ratingSummary {
            applyServerState(
                RatingState(
                    hasRated: serverSummary.hasRated,
                    ratingStars: serverSummary.myStars,
                    commentID: serverSummary.myCommentID
                ),
                summary: serverSummary
            )
        }
    }

    private func applyServerState(_ state: RatingState, summary serverSummary: RatingSummary?) {
        let hasRated = state.hasRated || (state.ratingStars ?? 0) > 0
        ratingState = state
        if let serverSummary {
            summary = RatingSummary(
                average: serverSummary.average,
                count: serverSummary.count,
                displayable: serverSummary.displayable,
                status: serverSummary.status,
                hasRated: hasRated,
                myStars: hasRated ? state.ratingStars : nil,
                myCommentID: hasRated ? state.commentID : nil
            )
        } else if let existing = summary {
            summary = RatingSummary(
                average: existing.average,
                count: existing.count,
                displayable: existing.displayable,
                status: existing.status,
                hasRated: hasRated,
                myStars: hasRated ? state.ratingStars : nil,
                myCommentID: hasRated ? state.commentID : nil
            )
        }
    }

    private func applyRated(stars: Int, commentID: Int?) {
        ratingState = RatingState(hasRated: true, ratingStars: stars, commentID: commentID)
        let base = summary
        let newCount = (base?.count ?? 0) + 1
        let average: Double?
        if let base, base.displayable, let currentAverage = base.average, base.count > 0 {
            average = (currentAverage * Double(base.count) + Double(stars)) / Double(newCount)
        } else {
            average = base?.average
        }
        summary = RatingSummary(
            average: average,
            count: newCount,
            displayable: base?.displayable ?? false,
            status: base?.status,
            hasRated: true,
            myStars: stars,
            myCommentID: commentID
        )
        resetDraft()
    }

    private func commentExists(id: Int) -> Bool {
        for root in comments.items {
            if root.id == id || root.replies.contains(where: { $0.id == id }) {
                return true
            }
        }
        for replies in comments.loadedReplies.values where replies.contains(where: { $0.id == id }) {
            return true
        }
        return false
    }

    private func resetDraft() {
        selectedStars = 0
        reviewText = ""
        errorMessage = nil
        didAttemptSubmit = false
    }
}
