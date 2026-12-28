import PhotosUI
import SwiftUI

enum ProfileEditValidator {
    static let nicknameRange = 2...16
    static let signatureLimit = 48

    static func validate(nickname: String, signature: String) -> String? {
        let trimmedNickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmedNickname.count < nicknameRange.lowerBound {
            return "昵称至少需要 \(nicknameRange.lowerBound) 个字"
        }
        if trimmedNickname.count > nicknameRange.upperBound {
            return "昵称不能超过 \(nicknameRange.upperBound) 个字"
        }
        if signature.count > signatureLimit {
            return "签名不能超过 \(signatureLimit) 个字"
        }
        return nil
    }

    static func message(for error: Error) -> String {
        if let apiError = error as? APIError {
            switch apiError {
            case .business(let code, let message):
                switch code {
                case 1006: return "昵称包含不允许的字符或已被占用"
                case 1007: return "签名内容不符合要求"
                case 1009: return "资料修改过于频繁，请稍后再试"
                default: return message.isEmpty ? apiError.userMessage : message
                }
            default:
                return apiError.userMessage
            }
        }
        return "保存失败，请稍后重试"
    }
}

struct ProfileEditView: View {
    @Environment(AppEnvironment.self) private var environment
    @Environment(SessionManager.self) private var sessionManager
    @Environment(\.dismiss) private var dismiss

    @State private var nickname = ""
    @State private var signature = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var avatarData: Data?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var feedback: String?
    @State private var showsLogin = false

    private var validationError: String? {
        ProfileEditValidator.validate(nickname: nickname, signature: signature)
    }

    var body: some View {
        Form {
            Section("头像") {
                HStack {
                    if let avatarData, let image = UIImage(data: avatarData) {
                        Image(uiImage: image)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 72, height: 72)
                            .clipShape(Circle())
                    } else if let url = sessionManager.session?.profile.avatarURL {
                        CachedAsyncImage(url: url, cache: environment.imageCache, contentMode: .fill)
                            .frame(width: 72, height: 72)
                            .clipShape(Circle())
                    } else {
                        Circle().fill(LKSColor.surfaceContainer)
                            .frame(width: 72, height: 72)
                            .overlay {
                                Image(systemName: "person.fill")
                                    .foregroundStyle(LKSColor.onSurfaceVariant)
                            }
                    }
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Text("选择头像")
                            .font(LKSFont.bodyMedium)
                            .foregroundStyle(LKSColor.primary)
                    }
                    .accessibilityIdentifier("profile-edit-avatar")
                }
                Text("自动裁剪为正方形并压缩为 1024×1024 JPEG")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }

            Section("昵称与签名") {
                TextField("昵称（2–16 字）", text: $nickname)
                    .accessibilityIdentifier("profile-edit-nickname")
                TextField("签名（≤48 字）", text: $signature)
                    .accessibilityIdentifier("profile-edit-signature")
            }

            if let validationError {
                Section {
                    Text(validationError)
                        .foregroundStyle(LKSColor.error)
                        .accessibilityIdentifier("profile-edit-validation")
                }
            }
            if let errorMessage {
                Section {
                    Text(errorMessage)
                        .foregroundStyle(LKSColor.error)
                        .accessibilityIdentifier("profile-edit-error")
                }
            }
            if let feedback {
                Section {
                    Text(feedback)
                        .foregroundStyle(LKSColor.primary)
                }
            }
        }
        .navigationTitle("编辑资料")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(isSaving ? "保存中…" : "保存") {
                    Task { await save() }
                }
                .disabled(isSaving || validationError != nil)
                .accessibilityIdentifier("profile-edit-save")
            }
        }
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .task {
            if let profile = sessionManager.session?.profile {
                nickname = profile.nickname
            } else {
                showsLogin = true
            }
        }
        .onChange(of: selectedPhoto) { _, newValue in
            guard let newValue else { return }
            Task {
                do {
                    guard let data = try await newValue.loadTransferable(type: Data.self),
                          let image = UIImage(data: data),
                          let processed = ImageCompressor.squareJPEGData(from: image, size: 1024) else {
                        errorMessage = "无法读取所选图片"
                        return
                    }
                    avatarData = processed
                    errorMessage = nil
                } catch {
                    errorMessage = "读取图片失败"
                }
            }
        }
        .accessibilityIdentifier("profile-edit-screen")
    }

    private func save() async {
        guard !isSaving, validationError == nil else { return }
        isSaving = true
        errorMessage = nil
        feedback = nil
        do {
            if let avatarData {
                let uploaded = try await environment.api.uploadMyAvatar(
                    ImageUploadRequest(data: avatarData, scene: .dynamic)
                )
                _ = uploaded
            }
            let trimmedNickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
            let result = try await environment.api.updateMyProfile(
                nickname: trimmedNickname,
                signature: signature
            )
            if let current = sessionManager.session {
                let updated = UserProfile(
                    uid: current.profile.uid,
                    nickname: result.nickname ?? trimmedNickname,
                    avatarURL: result.avatarURL ?? current.profile.avatarURL,
                    coinBalance: current.profile.coinBalance
                )
                sessionManager.apply(session: Session(
                    uid: current.uid,
                    securityKey: current.securityKey,
                    profile: updated
                ))
            }
            await environment.communityCache.invalidateDynamic(dynamicID: sessionManager.session?.uid ?? 0)
            feedback = "资料已保存"
        } catch APIError.unauthorized {
            showsLogin = true
        } catch {
            errorMessage = ProfileEditValidator.message(for: error)
        }
        isSaving = false
    }
}
