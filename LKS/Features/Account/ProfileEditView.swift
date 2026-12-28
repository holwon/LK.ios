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
                case 1006: return "昵称已被使用，请换一个"
                case 1007: return "昵称长度不符合要求"
                case 1009: return "签名长度不符合要求"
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

    @State private var nickname = ""
    @State private var signature = ""
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var avatarData: Data?
    @State private var cropImage: UIImage?
    @State private var isSaving = false
    @State private var errorMessage: String?
    @State private var feedback: String?
    @State private var showsLogin = false

    private var validationError: String? {
        ProfileEditValidator.validate(nickname: nickname, signature: signature)
    }

    private var initialNickname: String {
        sessionManager.session?.profile.nickname ?? ""
    }

    private var initialSignature: String {
        sessionManager.session?.profile.signature ?? ""
    }

    private var hasChanges: Bool {
        let trimmed = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
        return avatarData != nil || trimmed != initialNickname || signature != initialSignature
    }

    private var cropSheetBinding: Binding<Bool> {
        Binding(
            get: { cropImage != nil },
            set: { isPresented in
                if !isPresented {
                    cropImage = nil
                }
            }
        )
    }

    var body: some View {
        Form {
            Section("头像") {
                HStack {
                    avatarPreview
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Text("选择头像")
                            .font(LKSFont.bodyMedium)
                            .foregroundStyle(LKSColor.primary)
                    }
                    .accessibilityIdentifier("profile-edit-avatar")
                }
                Text("选择图片后可缩放与平移，上传为 512×512 PNG")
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
                        .accessibilityIdentifier("profile-edit-feedback")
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
                .disabled(isSaving || validationError != nil || !hasChanges)
                .accessibilityIdentifier("profile-edit-save")
            }
        }
        .sheet(isPresented: $showsLogin) {
            LoginView()
        }
        .sheet(isPresented: cropSheetBinding) {
            if let cropImage {
                AvatarCropView(image: cropImage) { data in
                    avatarData = data
                    errorMessage = nil
                    self.cropImage = nil
                }
            }
        }
        .task {
            if let profile = sessionManager.session?.profile {
                nickname = profile.nickname
                signature = profile.signature
            } else {
                showsLogin = true
            }
        }
        .onChange(of: selectedPhoto) { _, newValue in
            guard let newValue else { return }
            Task {
                do {
                    guard let data = try await newValue.loadTransferable(type: Data.self),
                          let image = UIImage(data: data) else {
                        errorMessage = "无法读取所选图片"
                        return
                    }
                    selectedPhoto = nil
                    cropImage = image
                    errorMessage = nil
                } catch {
                    errorMessage = "读取图片失败"
                }
            }
        }
        .accessibilityIdentifier("profile-edit-screen")
    }

    @ViewBuilder
    private var avatarPreview: some View {
        ZStack {
            Circle()
                .fill(LKSColor.surfaceContainer)
            Image(systemName: "person.fill")
                .foregroundStyle(LKSColor.onSurfaceVariant)
            if let avatarData, let image = UIImage(data: avatarData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
            } else if let url = sessionManager.session?.profile.avatarURL {
                CachedAsyncImage(url: url, cache: environment.imageCache, contentMode: .fill)
            }
        }
        .frame(width: 72, height: 72)
        .clipShape(Circle())
    }

    private func save() async {
        guard !isSaving, validationError == nil else { return }
        isSaving = true
        errorMessage = nil
        feedback = nil
        do {
            let trimmedNickname = nickname.trimmingCharacters(in: .whitespacesAndNewlines)
            let nicknameChanged = trimmedNickname != initialNickname
            let signatureChanged = signature != initialSignature

            var uploadedAvatarURL: URL?
            if let avatarData {
                uploadedAvatarURL = try await environment.api.uploadMyAvatar(
                    ImageUploadRequest(
                        data: avatarData,
                        filename: "avatar.png",
                        contentType: "image/png",
                        scene: .userAvatar
                    )
                )
            }

            if let uploadedAvatarURL, var profile = sessionManager.session?.profile {
                profile.avatarURL = uploadedAvatarURL
                sessionManager.updateProfile(profile)
            }

            if nicknameChanged || signatureChanged {
                let result = try await environment.api.updateMyProfile(
                    nickname: nicknameChanged ? trimmedNickname : nil,
                    signature: signatureChanged ? signature : nil
                )
                if var profile = sessionManager.session?.profile {
                    if nicknameChanged {
                        profile.nickname = result.nickname ?? trimmedNickname
                    }
                    if signatureChanged {
                        profile.signature = result.signature ?? signature
                    }
                    if let avatarURL = result.avatarURL {
                        profile.avatarURL = avatarURL
                    }
                    sessionManager.updateProfile(profile)
                }
            }

            await sessionManager.refreshProfile(api: environment.api)

            if let uid = sessionManager.session?.uid {
                await environment.communityCache.invalidateFollowState(for: uid)
                await environment.communityCache.invalidateDynamicFeeds()
            }
            avatarData = nil
            feedback = "资料已保存"
        } catch APIError.unauthorized {
            showsLogin = true
        } catch {
            errorMessage = ProfileEditValidator.message(for: error)
        }
        isSaving = false
    }
}

struct AvatarCropView: View {
    let image: UIImage
    let onConfirm: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var zoom: CGFloat = 1
    @State private var offset: CGSize = .zero
    @State private var dragStart: CGSize = .zero

    private let side = ImageCompressor.avatarCropViewSide

    var body: some View {
        NavigationStack {
            VStack(spacing: LKSSpacing.xl) {
                ZStack {
                    Color.white
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(width: side, height: side)
                        .scaleEffect(zoom)
                        .offset(offset)
                }
                .frame(width: side, height: side)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: LKSRadius.card))
                .overlay(
                    RoundedRectangle(cornerRadius: LKSRadius.card)
                        .stroke(LKSColor.outline, lineWidth: 1)
                )
                .contentShape(Rectangle())
                .gesture(
                    DragGesture()
                        .onChanged { value in
                            offset = CGSize(
                                width: dragStart.width + value.translation.width,
                                height: dragStart.height + value.translation.height
                            )
                        }
                        .onEnded { _ in
                            dragStart = offset
                        }
                )
                .accessibilityIdentifier("avatar-crop-canvas")

                VStack(alignment: .leading, spacing: LKSSpacing.xs) {
                    Text("缩放")
                        .font(LKSFont.caption)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Slider(value: $zoom, in: 1...3)
                        .accessibilityIdentifier("avatar-crop-zoom")
                }
                .padding(.horizontal, LKSSpacing.screenMargin)

                Text("拖动图片调整位置，滑块缩放")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            .padding(.top, LKSSpacing.lg)
            .navigationTitle("调整头像")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("取消") {
                        dismiss()
                    }
                    .accessibilityIdentifier("avatar-crop-cancel")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("使用") {
                        if let data = ImageCompressor.avatarPNGData(
                            from: image,
                            zoom: zoom,
                            offset: offset
                        ) {
                            onConfirm(data)
                            dismiss()
                        }
                    }
                    .accessibilityIdentifier("avatar-crop-confirm")
                }
            }
        }
        .accessibilityIdentifier("avatar-crop-screen")
    }
}
