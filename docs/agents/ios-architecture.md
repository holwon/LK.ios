# LKS iOS 工程架构

本文件是实现的契约。所有 feature 代码依赖这里定义的领域类型与协议，不直接依赖 BFF 的 snake_case 字段。

## 目标与平台

- App 名：LKS（LK 的 iOS 端）。Bundle ID：`app.lks.reader`。
- iOS 26.0+，iPhone 竖屏，Swift 6，SwiftUI。
- 个人侧载，不公开分发。
- 数据来源：`https://www.lightnovel.fun/api/pc-proxy` 的 Web BFF；评论读取优先 `https://api.lightnovel.fun/pc-comment-proxy`，失败回退主 BFF。

## 目录

```text
LKS/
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
    Reader/            阅读器、本卷评论、段评面板
    Library/           书架与历史
    Community/         作品评论、评分、本卷/段评、举报、输入器
    Dynamic/           动态流、详情、发布、互动
    UserProfile/       用户主页、关注/粉丝列表
    Messages/          消息中心、私信会话
    Account/           我的、关于、缓存管理
    Login/             登录
  Resources/           Assets
LKSTests/
LKSUITests/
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

`BFFAPIClient` 是唯一实现。它持有 `SessionProviding`，需要登录的接口自动注入 `security_key`。所有请求 `POST application/json`，超时 30 秒，读请求失败最多重试 1 次。`code:8` 映射 `.unauthorized`，并在抛出前通知 `SessionManager.handleSessionExpired()` 清理会话/缓存、显示重新登录提示（统一覆盖读与写请求）。

第二版社区/消息扩展：
- 领域模型见 `Core/Domain/CommunityModels.swift`、`MessageModels.swift`、`DMModels.swift`、`DynamicModels.swift`、`UserModels.swift`、`ReportModels.swift`、`ParagraphCommentModels.swift`。
- 评论/评分/本卷/段评读取走评论代理，失败回退主 BFF 一次；写操作、举报、用户、消息、私信、动态、图片上传走主 BFF。
- 分页换算封装在网络层：书籍评论、段评、关注/粉丝为 1 起页；消息分类列表为 0 起页；`public-user-home-v1` 与 `public-user-bookshelf-v1` 实测为 1 起页；私信列表/消息默认发送 0 起页并按响应 `page_info.cur`/`pagination` 自动适配 1 起页服务端（若 0 起页被拒绝则回退 1 起页）。
- 缓存：`CommunityCache` 内存缓存评论/评分/段评/用户主页/动态详情 30 分钟、动态流 5 分钟；`MessageCache` 内存缓存消息与私信 30 秒，不写磁盘、不打印内容；登录、退出登录与会话失效清空全部社区/消息/私信缓存与未读徽标。
- 登录门禁：游客写操作弹 `LoginView`，登录后恢复草稿/上下文；举报草稿（原因、说明、拉黑选项）在会话失效重新登录后保留；发布动态在会话失效时在发布 sheet 上弹出登录并保留草稿。
- 评论内容解析 `CommentContentParser` 将表情码、链接、换行渲染为安全文本；`CommentTextView` 使用 `CommentParseMemo` 按正文与表情目录数量缓存解析结果，避免长列表滚动重复解析。图片九宫格使用 `LazyVGrid` + `CachedAsyncImage` + `MediaImageViewer` 全屏缩放。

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
    let communityCache: CommunityCache
    let dynamicUnreadStore: DynamicUnreadStore
    let messageStore: MessageUnreadStore

    var session: Session? { sessionStore.session }
    var isGuest: Bool { session == nil }

    static func live() -> AppEnvironment
    static func uiTesting() -> AppEnvironment
}
```

`SessionStore` 是 `@MainActor @Observable`，封装 Keychain 与 `auth-session-v1`。`security_key` 只存 Keychain。登录/恢复/退出都通过 `SessionStore`，feature 不直接读写 Keychain。

`LibraryStore`、`ProgressStore`、`BookmarkStore`、`ReaderSettingsStore`、`SearchHistoryStore` 都是 `actor`，文件存储在 `Application Support/LKS/<uid|guest>/`，按 uid 隔离。登录用户与站点同步时，以服务端数据为准；本地作为离线快照。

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

设计方向：Google Play Books 的布局与交互 + iOS 26 Liquid Glass 功能层。参考拆解与原型对比见 `.scratch/lk-ios-client/design-plan.md`。

- 颜色令牌（`LKSColor`）：`primary` `#1A73E8` / `#8AB4F8`，`primaryContainer` `#E8F0FE` / `#1A3A5C`，`onPrimary`，`surface` `#FFFFFF` / `#121212`，`surfaceContainer` `#F1F3F4` / `#2A2A2A`，`onSurface` `#202124` / `#E8EAED`，`onSurfaceVariant` `#5F6368` / `#9AA0A6`，`outline` `#DADCE0` / `#3C4043`，`outlineVariant`，`star` `#F9AB00`，`error` `#D93025`。
- 品牌资产：App 图标取站点 `lk-logo.svg`，原青绿色改为蓝色渐变（`#1A73E8`→`#0B57D0`）配浅蓝白底，并提供深色变体；`BrandLogo` 为模板矢量图，关于页用 `LKSColor.primary` 着色。
- 字号令牌（`LKSFont`，系统文本样式，自动支持 Dynamic Type）：T1 `.largeTitle` bold 34（页面大标题）；T2 `.title2` semibold 22（分组标题/详情书名）；T3 `.headline` 17（按钮、列表主标题）；T4 `.subheadline` 15（封面卡片书名、正文）；T5 `.footnote` 13（作者、元数据、chips）；T6 `.caption2` medium 11（徽章、进度）。
- 间距令牌（`LKSSpacing`）：4 / 8 / 12 / 16 / 24；页面边距 16；网格列距 12、行距 20。
- 圆角（`LKSRadius`）：封面 4，卡片 12，按钮/胶囊/芯片为胶囊；尺寸（`LKSSize`）：按钮高 48，chips 高 32，搜索胶囊高 48，触控目标 ≥44。
- 按钮（`LKSButtonStyles`）：主按钮 `LKSPrimaryButtonStyle`（primary 填充胶囊，一屏最多一个）；次按钮 `LKSSecondaryButtonStyle`（primaryContainer）或 `LKSOutlineButtonStyle`（描边）；图标按钮 `LKSIconButtonStyle`（48×48 圆形）。
- 导航：TabBar 用系统 `TabView`（自动 Liquid Glass）；页面用 `.navigationTitle` + `.navigationBarTitleDisplayMode(.large/.inline)`；频道/榜单/书架分段用 `UnderlineTab`（选中 primary 文字 + 2pt primary 下划线）。
- 内容网格：iPhone 竖屏 3 列 2:3 封面；无障碍大字号时降为 2 列。
- 玻璃只用于功能层：系统 TabBar/导航栏/工具栏/sheet；阅读器顶部与底部浮动条各一个 `GlassEffectContainer`（同屏 ≤ 2 簇，顶部在无障碍字号下收进「更多」菜单）。内容层（卡片、封面、列表、搜索胶囊、chips、详情按钮、评论/动态/消息/私信气泡、用户主页头部与输入器）一律不透明填充，不使用 `.glassEffect`。
- 支持 Reduce Transparency（`AdaptiveGlassPanel` 与私信输入栏回退不透明底色）、Increase Contrast（描边/边框）、Reduce Motion（关闭非必要动画）、Dynamic Type、VoiceOver；图标按钮均有中文 `accessibilityLabel`，交互命中区 ≥ 44pt。
- 反馈提示统一使用 `LKSToast`（`onSurface` 底 + `surface` 文字），不再硬编码 `.white`/`.black`。

## 导航

- 三 Tab：发现 / 书架 / 我的。每个 Tab 独立 `NavigationStack`。
- 所有页面跳转统一走值路由 `AppRoute`（`.bookDetail(bookID:)`、`.rankList`、`.search`、`.cacheManagement`、`.about`，以及第二版的 `.userProfile`、`.followList`、`.dynamicFeed`、`.dynamicDetail`、`.dynamicDetailComment`、`.messageCenter`、`.dmConversation`、`.bookDetailComment`、`.reader`），由根 `NavigationStack` 的 `.navigationDestination(for: AppRoute.self)` 处理；sheet 内的评分列表、本卷评论与段评面板各自用带 `path` 的 `NavigationStack` 并挂 `.appRoutes(environment:)`，使评论作者可继续 push 到用户主页等目标。
- 消息中心通过 `MessageRouteResolver` 把 `MessageTarget` 映射为 `AppRoute`：书评/评分定位到书籍详情根评论，本卷评论打开阅读器并弹出本卷评论 sheet，段评打开阅读器并定位段落面板，动态评论进入动态详情并高亮评论，用户/书籍进入对应页面。
- `.contextMenu` 与 `.contentShape(Rectangle())` 必须放在 `NavigationLink` 的 label 内部；放在外层会在 iOS 26 吞掉行中心的点击。
- 详情页 `load` 先并行发起 `bookDetail`、`bookVolumes`、`readerBootstrap`，`bookDetail` 一返回即展示页面，卷目录与收藏状态随后异步补齐；不要让首屏阻塞在多页目录请求上。
- 阅读器分页正文用可选中的 `UITextView`（支持长按选择复制）；纯图页居中按可用高度适配，双指缩放由 `UIPinchGestureRecognizer` 处理并提供「还原」按钮；`ReaderViewModel` 在加载当前章后后台预取前后相邻章节到 `ChapterCache`。分页器的顶部/底部控制栏用 `.overlay` 挂在内容上，不放进 `ZStack` 参与布局尺寸，避免切换控制栏触发重新分页与页视图重建；图片统一走 `ImageMemoryCache`（`NSCache`）同步命中，页视图重建时不会先画占位灰屏。
- 搜索与排行榜是发现页导航栏入口，push `SearchView` / `RankView`。
- 详情页封面可点击打开 `CoverViewerView`（push 到当前 `NavigationStack`）：封面视图加 `.matchedTransitionSource(id:in:)`，大图页加 `.navigationTransition(.zoom(sourceID:in:))` 做 Hero 放大展开，并传入已加载的 `coverImage` 避免二次加载闪白；隐藏导航栏与 TabBar、隐藏状态栏。支持双指缩放（1–6 倍）、放大后拖动平移、双击 2.5 倍切换、未放大时下拉关闭、右上角关闭按钮、长按保存到相册（`NSPhotoLibraryAddUsageDescription`）。
- 阅读器从详情页 push 到当前 `NavigationStack`（`navigationDestination(item: $viewModel.readerTarget)`），隐藏系统导航栏与 TabBar；为保留系统左边缘右滑返回，`ReaderNavigationPopGestureEnabler` 恢复 `interactivePopGestureRecognizer` 的 delegate，分页器在 `viewDidAppear` 让内部 scroll pan `require(toFail:)` 该系统返回手势。页面中部右滑仍翻页，双指放大时禁用边缘返回。
- 登录用 sheet。

## 测试 seam

1. `APIClient`：feature ViewModel 用假实现注入固定数据。
2. `ReaderLayoutEngine`：纯函数分页测试。
3. 文件存储 actor：临时目录测试。
4. UI 测试：启动、发现→详情→阅读、书架过滤、登录态、设置变更。

## 工程规则

- 新文件放对应 feature 目录；共享类型放 Core。
- 不引入第三方依赖；社区图片统一用 `CachedAsyncImage` + `ImageCache`/`ImageMemoryCache`。
- 不打印 `security_key`、密码、评论/动态/消息/私信正文；消息与私信仅内存缓存 30 秒，不写入磁盘。
- 社区写接口（发表、回复、点赞、删除、评分、段评、举报、关注、私信、发布动态、上传图片）仅由契约单元测试验证请求参数，真实账号手动验证待补。
- 所有用户可见文案中文。
- 每个 ticket 完成时运行 `xcodebuild build` 与相关测试。
