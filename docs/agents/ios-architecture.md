# 浮页 iOS 工程架构

本文件是实现的契约。所有 feature 代码依赖这里定义的领域类型与协议，不直接依赖 BFF 的 snake_case 字段。

## 目标与平台

- App 名：浮页（Fuyue）。Bundle ID：`app.fuyue.reader`。
- iOS 26.0+，iPhone 竖屏，Swift 6，SwiftUI。
- 个人侧载，不公开分发。
- 数据来源：`https://www.lightnovel.fun/api/pc-proxy` 的 Web BFF。

## 目录

```text
Fuyue/
  App/                 组合根、入口、根 Tab
  Core/
    Domain/            领域模型与值对象
    Networking/        APIClient 协议与 BFF 实现
    Persistence/       Keychain、会话、书架/进度/书签/设置/缓存
    DesignSystem/      颜色、字体、封面、卡片、状态视图、玻璃辅助
    ReaderEngine/      章节文档、锚点、分页
  Features/
    Discover/          发现与排行
    Search/            搜索
    BookDetail/        书籍详情与目录
    Reader/            阅读器
    Library/           书架与历史
    Account/           我的、关于、缓存管理
    Login/             登录
  Resources/           Assets
FuyueTests/
FuyueUITests/
project.yml
```

Feature 目录只写自己的文件。共享类型放 `Core`，修改前先确认不会破坏其他 feature。

## 领域模型

所有类型 `Sendable`、`Hashable`（除特别说明），值语义。外部 JSON 在 `Core/Networking` 解析为这些类型，feature 不解析 JSON。

```swift
enum WorkType: Hashable, Sendable {
    case lightnovel, original, fanfic, epub, unknown(String)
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
    let tags: [String]
    let alternateVersions: [Book]
    let volumes: [Volume]
    let isCompleted: Bool?
}

struct Volume: Identifiable, Hashable, Sendable {
    let id: Int
    let title: String
    let chapterCount: Int
    let chapters: [ChapterSummary]
}

enum ChapterAccess: Hashable, Sendable {
    case publicAccess
    case braveRequired
    case coin(price: Int, unlocked: Bool)
    case unknown(String)

    var isReadable: Bool
    var lockLabel: String?   // 「勇者题」「20 轻币」等
}

struct ChapterSummary: Identifiable, Hashable, Sendable {
    let id: Int
    let bookID: Int
    let volumeID: Int
    let title: String
    let chapterNo: Int
    let wordCount: Int
    let access: ChapterAccess
}

struct ChapterDetail: Identifiable, Hashable, Sendable {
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

struct ChapterBody: Hashable, Sendable {
    let bodyVersion: Int
    let charCount: Int
    let bodyText: String
    let bodyHTML: String
    let readingAnchor: ReadingAnchor?
    let paragraphs: [RawParagraph]
}

struct RawParagraph: Hashable, Sendable {
    let number: Int
    let blockType: String
    let text: String
    let firstLineIndent: Int
}

struct ReadingAnchor: Hashable, Sendable {
    let coordinateVersion: String  // "reading-text-v1"
    let bodyVersion: Int
    let text: String
    let textSha256: String
    let charCount: Int
}

struct ChapterDocument: Identifiable, Hashable, Sendable {
    let id: Int
    let bookID: Int
    let volumeID: Int
    let title: String
    let chapterNo: Int
    let bodyVersion: Int
    let blocks: [ReaderBlock]
    let anchor: ReadingAnchor?
    let anchorQuality: AnchorQuality

    enum AnchorQuality: Hashable, Sendable { case exact, paragraphOnly, none }
}

enum ReaderBlock: Hashable, Sendable {
    case paragraph(ParagraphBlock)
    case image(ImageBlock)
}

struct ParagraphBlock: Hashable, Sendable {
    let number: Int
    let text: String
    let indentEm: Int
    let spacingBefore: Double
    let spacingAfter: Double
    let anchorRange: Range<Int>?
}

struct ImageBlock: Hashable, Sendable {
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
    var fontSize: Double      // 14...24, default 18
    var lineHeight: Double    // 1.2...2.2, default 2.0
    var theme: ReaderTheme
    var contentWidth: ReaderWidth
    var traditionalChinese: Bool
}
```

```swift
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
}

struct UserProfile: Hashable, Sendable {
    let uid: Int
    let nickname: String
    let avatarURL: URL?
    let coinBalance: Int?
}

struct Session: Hashable, Sendable {
    let uid: Int
    let securityKey: String
    let profile: UserProfile
}
```

书架与历史用本地快照，避免每次打开都依赖网络：

```swift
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
```

分页与搜索结果：

```swift
struct BookPage: Sendable {
    let books: [Book]
    let page: Int
    let pageSize: Int
    let hasNext: Bool
    let total: Int?
}

struct VolumePage: Sendable { let volumes: [Volume]; let hasNext: Bool }
struct ChapterPage: Sendable { let chapters: [ChapterSummary]; let hasNext: Bool }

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
```

## 网络边界

```swift
protocol APIClient: Sendable {
    func homeFeed(channel: HomeChannel, page: Int, pageSize: Int) async throws -> BookPage
    func rankList(scene: RankScene, page: Int, pageSize: Int) async throws -> BookPage
    func search(query: String, page: Int, pageSize: Int, channelCode: String?, primaryTag: String?) async throws -> BookPage
    func searchTaxonomy() async throws -> SearchTaxonomy
    func bookDetail(bookID: Int) async throws -> Book
    func bookVolumes(bookID: Int, page: Int, pageSize: Int) async throws -> VolumePage
    func volumeChapters(volumeID: Int, page: Int, pageSize: Int) async throws -> ChapterPage
    func chapterDetail(bookID: Int, chapterID: Int) async throws -> ChapterDetail
    func chapterParagraphs(bookID: Int, chapterID: Int) async throws -> ChapterDocument
    func readerBootstrap(bookID: Int) async throws -> ReaderBootstrap
    func bookLibraryState(bookID: Int) async throws -> LibraryState
    func login(username: String, password: String) async throws -> Session
    func restoreSession(securityKey: String) async throws -> Session?
    func logout(securityKey: String) async throws
    func bookshelf(page: Int, pageSize: Int) async throws -> BookPage
    func history(page: Int, pageSize: Int) async throws -> BookPage
    func toggleShelf(bookID: Int, add: Bool) async throws
    func saveHistory(_ progress: ReadingProgress) async throws
    func deleteHistory(bookID: Int) async throws
    func readerSettings() async throws -> ReaderSettings?
    func saveReaderSettings(_ settings: ReaderSettings) async throws
}

enum HomeChannel: String, CaseIterable, Sendable {
    case hot, recentUpdates, original, fanfic, epub, lightnovel
    var displayName: String
    var pageBase: Int  // hot/original/fanfic/epub = 1; recentUpdates/lightnovel = 0
}

enum RankScene: String, CaseIterable, Sendable {
    case weeklyHot = "weekly_hot"
    case dailyFresh = "daily_fresh"
    var displayName: String
}

enum APIError: Error, Equatable, Sendable {
    case network(String)
    case timeout
    case unauthorized
    case business(code: Int, message: String)
    case decoding(String)
    case server(status: Int)
    case cancelled
    var userMessage: String
}
```

`BFFAPIClient` 是唯一实现。它持有 `SessionProviding`，需要登录的接口自动注入 `security_key`。所有请求 `POST application/json`，超时 30 秒，读请求失败最多重试 1 次。`code:8` 映射 `.unauthorized`。

`HomeChannel` 到路径的映射：`home-feed-v1`、`home-recent-updates-feed-v1`、`home-original-feed-v1`、`home-fanfic-feed-v1`、`home-epub-feed-v1`、`home-lightnovel-feed-v1`。

`Book`、`Volume`、`ChapterSummary` 的解析必须兼容 `list` / `cards` / `items` 三种容器与 `pagination` / `page_info` 两套分页。`cards` 缺字段用空值，封面缺失给 `nil`。

## 组合根

```swift
@MainActor @Observable
final class AppEnvironment {
    let api: APIClient
    let sessionStore: SessionStore
    let libraryStore: LibraryStore
    let progressStore: ProgressStore
    let bookmarkStore: BookmarkStore
    let settingsStore: ReaderSettingsStore
    let searchHistoryStore: SearchHistoryStore
    let chapterCache: ChapterCache
    let imageCache: ImageCache

    var session: Session? { sessionStore.session }
    var isGuest: Bool { session == nil }

    static func live() -> AppEnvironment
    static func preview() -> AppEnvironment
}
```

`SessionStore` 是 `@MainActor @Observable`，封装 Keychain 与 `auth-session-v1`。`security_key` 只存 Keychain。登录/恢复/退出都通过 `SessionStore`，feature 不直接读写 Keychain。

`LibraryStore`、`ProgressStore`、`BookmarkStore`、`ReaderSettingsStore`、`SearchHistoryStore` 都是 `actor`，文件存储在 `Application Support/Fuyue/<uid|guest>/`，按 uid 隔离。登录用户与站点同步时，以服务端数据为准；本地作为离线快照。

`ChapterCache` 存章节 JSON 与 `ChapterDocument`，TTL 7 天，容量 300 MB，LRU。`ImageCache` 存封面/插图，TTL 30 天。目录排除 iCloud 备份。

## 阅读器引擎

```swift
protocol ReaderLayoutEngine: Sendable {
    func paginate(document: ChapterDocument, settings: ReaderSettings, size: CGSize) -> [ReaderPage]
}

struct ReaderPage: Identifiable, Hashable, Sendable {
    var id: Int { index }
    let index: Int
    let lines: [ReaderLine]
    let images: [ReaderPageImage]
    let anchorRange: Range<Int>
    let text: String  // 无障碍朗读用
}
```

`ReaderLayoutEngine` 的实现是纯函数，不依赖 UIKit 视图。分页必须不丢字、不重复。`ChapterDocumentBuilder` 把 `ChapterDetail` 与 `ChapterParagraphs` 合成 `ChapterDocument`，优先 `selection_nodes` 顺序，校验 `reading_anchor` 的 `char_count` 与 SHA-256；失败时降级 `paragraphOnly`。

`absolute_text_offset` 是 `reading_anchor.text` 的 Unicode code point 偏移。所有转换集中在 `ReadingAnchorMap`：
- `anchorOffset(utf16Offset:in:) -> Int`
- `utf16Offset(forAnchorOffset:) -> Int`
- `pageIndex(forAnchorOffset:)`
- `anchorOffset(forPageIndex:)`

## 设计系统

设计方向：安静的书页感，不是通用卡片模板。参考 Google Play Books 的内容优先布局，用宋体标题建立文学气质，UI 控件保持系统无衬线。

- 颜色：背景 `#F5F6F2`（浅）/ `#121311`（深）；墨色 `#1B1A17` / `#F3F0E8`；次要墨色 `#6B6A65` / `#A8A49A`；强调色 `#1A73E8`；印章红 `#B23A2A` 仅用于评分、排名与锁定标记；分隔线 `#E2DED4` / `#2E2F2C`。
- 字体：标题用 `Songti SC`（宋体）承载书名、页面标题、分卷与排名；UI 与正文用系统无衬线（PingFang / SF）。标题使用 Dynamic Type 相对字号。
- 封面 2:3，圆角 6，细描边；封面阴影只用于详情页主封面。网格间距 20，页面水平边距 20。
- 发现页首本书是整页焦点（大封面 + 宋体书名 + 摘要），其余为安静网格；频道与筛选用文字索引/下划线，不用彩色胶囊堆叠。
- 玻璃只用于 TabBar、导航栏、工具栏、阅读器浮动条、设置 sheet。内容层不用玻璃。
- `GlassEffectContainer` 同屏最多 2 个玻璃簇。
- 支持 Reduce Transparency / Increase Contrast / Reduce Motion / Dynamic Type / VoiceOver。

## 导航

- 三 Tab：发现 / 书架 / 我的。每个 Tab 独立 `NavigationStack`。
- 搜索是发现页导航栏的全局入口，push `SearchView`。
- 书籍详情路由：`BookRoute(bookID:)`，由根 `NavigationStack` 的 `.navigationDestination(for: BookRoute.self)` 处理。
- 阅读器从详情页 `fullScreenCover` 打开，`ReaderTarget(bookID:chapterID:)`。
- 登录用 sheet。

## 测试 seam

1. `APIClient`：feature ViewModel 用假实现注入固定数据。
2. `ReaderLayoutEngine`：纯函数分页测试。
3. 文件存储 actor：临时目录测试。
4. UI 测试：启动、发现→详情→阅读、书架过滤、登录态、设置变更。

## 工程规则

- 新文件放对应 feature 目录；共享类型放 Core。
- 不引入第三方依赖；图片用 `AsyncImage` + `ImageCache`。
- 不打印 `security_key`、密码、正文。
- 所有用户可见文案中文。
- 每个 ticket 完成时运行 `xcodebuild build` 与相关测试。
