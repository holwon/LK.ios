import Foundation
import Observation

@MainActor
@Observable
final class ReportViewModel {
    enum Phase: Equatable {
        case idle
        case loading
        case loaded
        case failed(String)
    }

    let target: ReportTarget
    private(set) var phase: Phase = .idle
    private(set) var reasons: ReportReasons?
    private(set) var selectedReasonCode: String?
    private(set) var reasonText = ""
    private(set) var blockUser = false
    private(set) var isSubmitting = false
    private(set) var errorMessage: String?
    private(set) var didAttemptSubmit = false
    private(set) var didSubmit = false
    private(set) var successMessage: String?

    init(target: ReportTarget, snapshot: ReportDraftSnapshot? = nil) {
        self.target = target
        selectedReasonCode = snapshot?.selectedReasonCode
        reasonText = snapshot?.reasonText ?? ""
        blockUser = snapshot?.blockUser ?? false
    }

    var snapshot: ReportDraftSnapshot {
        ReportDraftSnapshot(
            selectedReasonCode: selectedReasonCode,
            reasonText: reasonText,
            blockUser: blockUser
        )
    }

    var availableReasons: [ReportReason] {
        reasons?.reasons ?? []
    }

    var supportsBlockUser: Bool {
        reasons?.supportsBlockUser ?? false
    }

    var reasonTextRequired: Bool {
        reasons?.reasonTextRequired ?? true
    }

    var reasonTextMinLength: Int {
        reasons?.reasonTextMinLength ?? ReportReasons.defaultMinLength
    }

    var reasonTextMaxLength: Int {
        reasons?.reasonTextMaxLength ?? ReportReasons.defaultMaxLength
    }

    var placeholder: String {
        reasons?.reasonTextPlaceholder ?? ReportReasons.defaultPlaceholder
    }

    var effectiveTextLength: Int {
        reasons?.effectiveTextLength(reasonText) ?? 0
    }

    var validationMessage: String? {
        guard phase == .loaded, let reasons else {
            return nil
        }
        return reasons.validationMessage(reasonCode: selectedReasonCode, reasonText: reasonText)
    }

    var showsValidationMessage: Bool {
        guard phase == .loaded, validationMessage != nil else {
            return false
        }
        return didAttemptSubmit || !reasonText.isEmpty
    }

    var canSubmit: Bool {
        guard phase == .loaded, reasons != nil, !isSubmitting, !didSubmit else {
            return false
        }
        return validationMessage == nil
    }

    func load(api: any APIClient) async {
        if case .loaded = phase {
            return
        }
        guard phase != .loading else {
            return
        }
        phase = .loading
        errorMessage = nil
        do {
            let loaded = try await api.reportReasons()
            guard !Task.isCancelled else {
                phase = .idle
                return
            }
            reasons = loaded
            if selectedReasonCode == nil
                || !loaded.reasons.contains(where: { $0.code == selectedReasonCode }) {
                selectedReasonCode = loaded.reasons.first?.code
            }
            if !loaded.supportsBlockUser {
                blockUser = false
            }
            phase = .loaded
        } catch APIError.cancelled {
            phase = .idle
        } catch let error as APIError {
            phase = .failed(error.userMessage)
        } catch {
            phase = .failed("举报原因加载失败，请稍后重试")
        }
    }

    func retry(api: any APIClient) async {
        phase = .idle
        await load(api: api)
    }

    func selectReason(_ code: String) {
        guard availableReasons.contains(where: { $0.code == code }) else {
            return
        }
        selectedReasonCode = code
        errorMessage = nil
    }

    func updateReasonText(_ text: String) {
        reasonText = text
        errorMessage = nil
    }

    func setBlockUser(_ value: Bool) {
        blockUser = supportsBlockUser && value
    }

    func submit(
        api: any APIClient,
        onUnauthorized: @MainActor () async -> Void = {}
    ) async {
        didAttemptSubmit = true
        guard !isSubmitting, !didSubmit else {
            return
        }
        guard phase == .loaded,
              let reasons,
              let reasonCode = selectedReasonCode,
              reasons.validationMessage(reasonCode: reasonCode, reasonText: reasonText) == nil
        else {
            return
        }
        isSubmitting = true
        errorMessage = nil
        let draft = ReportDraft(
            target: target,
            reasonCode: reasonCode,
            reasonText: reasonText.trimmingCharacters(in: .whitespacesAndNewlines),
            blockUser: reasons.supportsBlockUser && blockUser
        )
        do {
            try await api.submitReport(draft)
            isSubmitting = false
            didSubmit = true
            successMessage = "举报已提交"
        } catch APIError.cancelled {
            isSubmitting = false
        } catch APIError.unauthorized {
            isSubmitting = false
            errorMessage = APIError.unauthorized.userMessage
            await onUnauthorized()
        } catch let error as APIError {
            isSubmitting = false
            errorMessage = error.userMessage
        } catch {
            isSubmitting = false
            errorMessage = "举报提交失败，请稍后重试"
        }
    }
}
