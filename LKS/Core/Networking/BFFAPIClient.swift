import Foundation

final class BFFAPIClient: APIClient, @unchecked Sendable {
    let baseURL: URL
    let commentBaseURL: URL
    let session: URLSession
    let sessionProvider: any SessionProviding
    private let unauthorizedHandler = UnauthorizedHandlerBox()
    let dmPaging = DMPagingState()

    init(
        baseURL: URL = URL(string: "https://www.lightnovel.fun/api/pc-proxy")!,
        commentBaseURL: URL = URL(string: "https://api.lightnovel.fun/pc-comment-proxy")!,
        session: URLSession = .shared,
        sessionProvider: any SessionProviding = StaticSessionProvider(key: nil)
    ) {
        self.baseURL = baseURL
        self.commentBaseURL = commentBaseURL
        self.session = session
        self.sessionProvider = sessionProvider
    }

    func setUnauthorizedHandler(_ handler: @escaping @Sendable () async -> Void) {
        unauthorizedHandler.set(handler)
    }

    func homeFeed(channel: HomeChannel, page: Int, pageSize: Int) async throws -> BookPage {
        let pageSize = clampedPageSize(pageSize)
        let requestPage = channel.pageBase + max(page - 1, 0)
        var body: [String: Any] = [
            "page": requestPage,
            "pageSize": pageSize,
            "page_size": pageSize
        ]
        if channel == .hot {
            body["channel"] = "hot"
        }
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: channel.path, body: body, retryable: true)
        let dto = try decode(BookListDTO.self, from: data)
        return BFFMappers.bookPage(dto, requestedPage: page, requestedPageSize: pageSize)
    }

    func rankList(scene: RankScene, page: Int, pageSize: Int) async throws -> BookPage {
        let pageSize = clampedPageSize(pageSize)
        var body: [String: Any] = [
            "rank_scene": scene.rawValue,
            "page": max(page, 1),
            "pageSize": pageSize,
            "page_size": pageSize
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/book-rank-list-v1", body: body, retryable: true)
        let dto = try decode(BookListDTO.self, from: data)
        return BFFMappers.bookPage(dto, requestedPage: page, requestedPageSize: pageSize)
    }

    func search(query: String, page: Int, pageSize: Int, channelCode: String?, primaryTag: String?) async throws -> BookPage {
        let pageSize = clampedPageSize(pageSize)
        var body: [String: Any] = [
            "q": query,
            "page": max(page - 1, 0),
            "pageSize": pageSize,
            "sort": "relevance",
            "primary_tag": primaryTag ?? "",
            "channel_code": channelCode ?? "",
            "work_type": "",
            "preset": "",
            "filters": "{}"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/apk-search-result-v1", body: body, retryable: true)
        let dto = try decode(BookListDTO.self, from: data)
        return BFFMappers.bookPage(dto, requestedPage: page, requestedPageSize: pageSize)
    }

    func searchTaxonomy() async throws -> SearchTaxonomy {
        let data = try await perform(path: "/api/bff/apk-search-taxonomy-v1", body: [:], retryable: true)
        let dto = try decode(SearchTaxonomyDTO.self, from: data)
        return SearchTaxonomy(
            channels: (dto.channels ?? []).compactMap(\.item),
            tags: (dto.tags ?? []).compactMap(\.item)
        )
    }

    func bookDetail(bookID: Int) async throws -> Book {
        var body: [String: Any] = ["book_id": bookID, "with_volumes": 1]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/new-content-read/get-book-detail", body: body, retryable: true)
        let dto = try decode(BookDTO.self, from: data)
        guard dto.bookId != nil else {
            throw APIError.decoding("书籍数据缺失")
        }
        return BFFMappers.book(dto)
    }

    func bookVolumes(bookID: Int, page: Int, pageSize: Int) async throws -> VolumePage {
        let pageSize = clampedPageSize(pageSize)
        var body: [String: Any] = [
            "book_id": bookID,
            "page": max(page, 1),
            "pageSize": pageSize,
            "page_size": pageSize
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/new-content-read/get-book-volumes", body: body, retryable: true)
        let dto = try decode(VolumeListDTO.self, from: data)
        return BFFMappers.volumePage(dto, requestedPageSize: pageSize)
    }

    func volumeChapters(volumeID: Int, page: Int, pageSize: Int) async throws -> ChapterPage {
        let pageSize = clampedPageSize(pageSize)
        var body: [String: Any] = [
            "volume_id": volumeID,
            "page": max(page, 1),
            "pageSize": pageSize,
            "page_size": pageSize
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/new-content-read/get-volume-chapters", body: body, retryable: true)
        let dto = try decode(ChapterListDTO.self, from: data)
        return BFFMappers.chapterPage(dto, requestedPageSize: pageSize)
    }

    func chapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetail {
        let dto = try await fetchChapterDetail(bookID: bookID, chapterID: chapterID)
        return BFFMappers.chapterDetail(dto, fallbackBookID: bookID, fallbackChapterID: chapterID)
    }

    func chapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterDocument {
        async let detail = fetchChapterDetail(bookID: bookID, chapterID: chapterID)
        async let paragraphs = fetchChapterParagraphs(bookID: bookID, chapterID: chapterID)
        let detailDTO = try await detail
        let paragraphsDTO = try await paragraphs
        return BFFMappers.chapterDocument(
            detail: detailDTO,
            paragraphs: paragraphsDTO,
            fallbackBookID: bookID,
            fallbackChapterID: chapterID
        )
    }

    func readerBootstrap(bookID: Int) async throws -> ReaderBootstrap {
        var body: [String: Any] = ["book_id": bookID]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/reader-bootstrap-v1", body: body, retryable: true)
        let dto = try decode(ReaderBootstrapDTO.self, from: data)
        let book = dto.book ?? dto.bookSummary
        return ReaderBootstrap(
            bookID: book?.bookId ?? bookID,
            defaultChapterID: positiveID(dto.readTarget?.chapterId ?? book?.defaultChapterId),
            defaultVolumeID: positiveID(dto.readTarget?.volumeId ?? book?.defaultVolumeId ?? dto.defaultVolume?.volumeId),
            inShelf: dto.libraryState?.inShelf?.value ?? false,
            lastChapterID: positiveID(dto.libraryState?.history?.chapterId),
            lastProgressPercent: dto.libraryState?.history?.progressPercent
        )
    }

    func bookLibraryState(bookID: Int) async throws -> LibraryState {
        var body: [String: Any] = ["book_id": bookID]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/new-content-read/get-book-library-state", body: body, retryable: true)
        let dto = try decode(LibraryStateDTO.self, from: data)
        return LibraryState(
            inShelf: dto.inShelf?.value ?? false,
            lastChapterID: positiveID(dto.history?.chapterId),
            lastProgressPercent: dto.history?.progressPercent
        )
    }

    func login(username: String, password: String) async throws -> Session {
        let data = try await perform(
            path: "/api/bff/auth-password-login-v1",
            body: ["username": username, "password": password],
            retryable: false
        )
        let dto = try decode(AuthResponseDTO.self, from: data)
        return try makeSession(from: dto)
    }

    func restoreSession(securityKey: String) async throws -> Session? {
        do {
            let data = try await perform(
                path: "/api/bff/auth-session-v1",
                body: ["security_key": securityKey],
                retryable: true
            )
            let dto = try decode(AuthResponseDTO.self, from: data)
            if dto.loggedIn?.value == false {
                return nil
            }
            guard dto.auth?.securityKey != nil else {
                return nil
            }
            return try makeSession(from: dto)
        } catch let error as APIError {
            if error == .unauthorized {
                return nil
            }
            throw error
        }
    }

    func logout(securityKey: String) async throws {
        _ = try await perform(
            path: "/api/bff/logout-v1",
            body: ["security_key": securityKey],
            retryable: false
        )
    }

    func bookshelf(page: Int, pageSize: Int) async throws -> BookPage {
        let pageSize = clampedPageSize(pageSize)
        var body: [String: Any] = [
            "page": max(page, 1),
            "pageSize": pageSize,
            "page_size": pageSize
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/bookshelf-v1", body: body, retryable: true)
        let dto = try decode(BookListDTO.self, from: data)
        return BFFMappers.bookPage(dto, requestedPage: page, requestedPageSize: pageSize)
    }

    func history(page: Int, pageSize: Int) async throws -> BookPage {
        let pageSize = clampedPageSize(pageSize)
        var body: [String: Any] = [
            "page": max(page, 1),
            "pageSize": pageSize,
            "page_size": pageSize
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/history-v1", body: body, retryable: true)
        let dto = try decode(BookListDTO.self, from: data)
        return BFFMappers.bookPage(dto, requestedPage: page, requestedPageSize: pageSize)
    }

    func toggleShelf(bookID: Int, add: Bool) async throws {
        var body: [String: Any] = [
            "book_id": bookID,
            "action": add ? "add" : "remove",
            "source": "pc_web"
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/new-content-read/toggle-book-shelf", body: body, retryable: false)
    }

    func saveHistory(_ progress: ReadingProgress) async throws {
        var body: [String: Any] = [
            "book_id": progress.bookID,
            "volume_id": progress.volumeID,
            "chapter_id": progress.chapterID,
            "progress_percent": progress.progressPercent,
            "resume_protocol": "reading-text-v1",
            "coordinate_version": progress.coordinateVersion,
            "body_version": progress.bodyVersion,
            "text_sha256": progress.textSha256,
            "absolute_text_offset": progress.absoluteTextOffset,
            "client_updated_at": ISO8601DateFormatter().string(from: progress.updatedAt)
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/new-content-read/save-book-history", body: body, retryable: false)
    }

    func deleteHistory(bookID: Int) async throws {
        var body: [String: Any] = ["book_id": bookID]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/new-content-read/delete-book-history", body: body, retryable: false)
    }

    func readerSettings() async throws -> ReaderSettings? {
        var body: [String: Any] = [:]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/bff/my-reader-settings-v1", body: body, retryable: true)
        let dto = try decode(ReaderSettingsDTO.self, from: data)
        return BFFMappers.readerSettings(dto)
    }

    func saveReaderSettings(_ settings: ReaderSettings) async throws {
        var body: [String: Any] = [
            "font_size": settings.fontSize,
            "line_height": settings.lineHeight,
            "theme": settings.theme.rawValue,
            "page_mode": "page",
            "traditional_chinese": settings.traditionalChinese ? 1 : 0,
            "content_width": settings.contentWidth.rawValue,
            "updated_at": Int(Date().timeIntervalSince1970)
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        _ = try await perform(path: "/api/bff/save-my-reader-settings-v1", body: body, retryable: false)
    }

    private func fetchChapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetailDTO {
        var body: [String: Any] = [
            "book_id": bookID,
            "chapter_id": chapterID,
            "with_render_preview": 1,
            "with_reader_metadata": 1
        ]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/new-content-read/get-chapter-detail", body: body, retryable: true)
        return try decode(ChapterDetailDTO.self, from: data)
    }

    private func fetchChapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterParagraphsDTO {
        var body: [String: Any] = ["book_id": bookID, "chapter_id": chapterID]
        if let key = await sessionProvider.securityKey() {
            body["security_key"] = key
        }
        let data = try await perform(path: "/api/new-content-read/get-chapter-paragraphs", body: body, retryable: true)
        return try decode(ChapterParagraphsDTO.self, from: data)
    }

    private func makeSession(from dto: AuthResponseDTO) throws -> Session {
        guard let auth = dto.auth,
              let uid = auth.uid ?? dto.user?.uid,
              let securityKey = auth.securityKey,
              !securityKey.isEmpty
        else {
            throw APIError.decoding("登录响应缺少会话信息")
        }
        let user = dto.user
        return Session(
            uid: uid,
            securityKey: securityKey,
            profile: UserProfile(
                uid: user?.uid ?? uid,
                nickname: user?.nickname ?? "",
                avatarURL: BFFMappers.url(user?.resolvedAvatar),
                coinBalance: user?.resolvedCoinBalance,
                signature: user?.resolvedSignature ?? "",
                levelName: user?.resolvedLevelName,
                level: user?.level?.level,
                exp: user?.resolvedExp,
                nextExp: user?.resolvedNextExp,
                isBrave: user?.resolvedIsBrave ?? false,
                medalBadges: UserMappers.medalBadges(from: user?.medals)
            )
        )
    }

    func perform(path: String, body: [String: Any], retryable: Bool, baseURL override: URL? = nil) async throws -> Data {
        let bodyData: Data
        do {
            bodyData = try JSONSerialization.data(withJSONObject: body)
        } catch {
            throw APIError.decoding("请求参数编码失败")
        }

        let targetBaseURL = override ?? baseURL
        var attempt = 0
        while true {
            do {
                return try await performOnce(baseURL: targetBaseURL, path: path, bodyData: bodyData)
            } catch let error as APIError {
                if attempt == 0, retryable, error.isTransient {
                    attempt += 1
                    continue
                }
                throw error
            }
        }
    }

    private func performOnce(baseURL: URL, path: String, bodyData: Data) async throws -> Data {
        guard let url = URL(string: baseURL.absoluteString + path) else {
            throw APIError.network("无效的请求地址")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("https://www.lightnovel.fun", forHTTPHeaderField: "Origin")
        request.setValue("https://www.lightnovel.fun/", forHTTPHeaderField: "Referer")
        request.setValue("LKS/1.0 (iOS)", forHTTPHeaderField: "User-Agent")
        request.httpBody = bodyData
        return try await execute(request)
    }

    func execute(_ request: URLRequest) async throws -> Data {
        do {
            let (data, response) = try await session.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            let jsonObject = try? JSONSerialization.jsonObject(with: data)
            let json = jsonObject as? [String: Any]

            if let json, let code = (json["code"] as? NSNumber)?.intValue {
                if code == 8 {
                    if let handler = unauthorizedHandler.current() {
                        await handler()
                    }
                    throw APIError.unauthorized
                }
                if code != 0 {
                    throw APIError.business(code: code, message: message(from: json))
                }
                if status != 0, !(200...299).contains(status) {
                    throw APIError.server(status: status)
                }
                let payload = json["data"] ?? json["d"] ?? [:]
                if payload is NSNull {
                    return Data("{}".utf8)
                }
                guard JSONSerialization.isValidJSONObject(payload) else {
                    throw APIError.decoding("响应数据无法解析")
                }
                return try JSONSerialization.data(withJSONObject: payload)
            }

            if status != 0, !(200...299).contains(status) {
                throw APIError.server(status: status)
            }
            throw APIError.decoding("响应格式不正确")
        } catch let error as APIError {
            throw error
        } catch let error as URLError {
            switch error.code {
            case .timedOut:
                throw APIError.timeout
            case .cancelled:
                throw APIError.cancelled
            default:
                throw APIError.network(error.localizedDescription)
            }
        } catch is CancellationError {
            throw APIError.cancelled
        } catch {
            throw APIError.network(error.localizedDescription)
        }
    }

    private func positiveID(_ value: Int?) -> Int? {
        guard let value, value > 0 else {
            return nil
        }
        return value
    }

    func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        do {
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            return try decoder.decode(T.self, from: data)
        } catch {
            throw APIError.decoding(error.localizedDescription)
        }
    }

    private func message(from json: [String: Any]) -> String {
        if let message = json["message"] as? String, !message.isEmpty {
            return message
        }
        if let message = json["msg"] as? String, !message.isEmpty {
            return message
        }
        for key in ["error", "error_code", "reason"] {
            if let value = json[key] as? String, !value.isEmpty {
                return value
            }
        }
        if let data = json["data"] as? [String: Any] {
            if let message = data["message"] as? String, !message.isEmpty {
                return message
            }
            for key in ["error", "error_code", "reason"] {
                if let value = data[key] as? String, !value.isEmpty {
                    return value
                }
            }
        }
        return ""
    }

    func clampedPageSize(_ value: Int) -> Int {
        min(max(value, 1), 50)
    }
}

private final class UnauthorizedHandlerBox: @unchecked Sendable {
    private let lock = NSLock()
    private var handler: (@Sendable () async -> Void)?

    func set(_ handler: (@Sendable () async -> Void)?) {
        lock.lock()
        self.handler = handler
        lock.unlock()
    }

    func current() -> (@Sendable () async -> Void)? {
        lock.lock()
        defer { lock.unlock() }
        return handler
    }
}

private extension APIError {
    var isTransient: Bool {
        switch self {
        case .network, .timeout, .server:
            true
        default:
            false
        }
    }
}
