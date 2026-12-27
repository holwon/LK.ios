Status: ready-for-agent

# LK iOS 客户端 — 开发规格

## Problem Statement

轻之国度（lightnovel.fun）目前只有 Android 官方客户端，没有 iOS 客户端。用户希望在 iPhone 上阅读站点内容，但网页版在移动端的阅读体验、书架管理、进度同步和排版控制都不如原生 App。用户希望做一个「套壳」客户端：界面用 Swift + SwiftUI 原生实现，遵循 iOS 26 的 Liquid Glass 设计，交互参考 Google Play Books；数据全部来自站点现有的公开 Web BFF 接口，不修改站点后端。

站点内容包含用户上传的轻小说翻译/原创，含成人向作品，且没有面向第三方客户端的公开 API 使用条款。因此本规格的定位是**个人自用/侧载**，不公开分发 IPA、不做 App Store 上架。

## Solution

做一个原生 iOS 阅读客户端：

- 三 Tab 信息架构：发现、书架、我的；搜索作为全局入口。
- 支持账号密码登录、会话恢复、游客态浏览；书架与阅读进度在登录后与站点同步。
- 发现页支持热门、最近更新、原创、同人、EPUB、轻小说频道与排行榜；搜索支持关键词、频道与标签筛选。
- 书籍详情展示封面、标题、作者、标签、简介、评分、同书其他版本、分卷与章节目录。
- 阅读器支持左右翻页与上下滚动两种模式，字号、行高、主题、内容宽度、简繁转换可调；阅读进度按站点 `reading-text-v1` 协议同步。
- 书架支持加入/移出、阅读历史、缓存状态过滤；已读章节可离线打开。
- 界面使用 Liquid Glass 系统组件与少量自定义玻璃控制条；内容层保持无玻璃，保证可读性与性能。
- 轻币章节只显示锁定状态与价格，引导用户到站点网页解锁，不在 App 内做支付或绕过。

## User Stories

1. As a 游客, I want 浏览发现页的热门/最近更新/原创/同人/EPUB/轻小说频道, so that 我不用登录就能找到想看的书。
2. As a 游客, I want 查看排行榜（周榜/日榜）, so that 我能快速发现热门作品。
3. As a 游客, I want 搜索书名、作者、关键词, so that 我能找到特定的书。
4. As a 游客, I want 按频道和标签筛选搜索结果, so that 我能缩小范围。
5. As a 游客, I want 查看书籍详情（封面、作者、标签、简介、评分、其他版本）, so that 我能判断是否要读。
6. As a 游客, I want 查看分卷与章节目录, so that 我能了解书的长度和结构。
7. As a 游客, I want 阅读公开章节, so that 我不登录也能试读。
8. As a 游客, I want 在本地保存阅读进度和阅读设置, so that 下次打开能继续。
9. As a 游客, I want 看到轻币章节的锁定状态和价格, so that 我知道需要去网页解锁。
10. As a 登录用户, I want 用用户名/邮箱和密码登录, so that 我能同步书架和进度。
11. As a 登录用户, I want 注册/改密时跳转站点网页, so that 我不需要在 App 内重复实现验证码流程。
12. As a 登录用户, I want 重启 App 后自动恢复会话, so that 我不用每次重新登录。
13. As a 登录用户, I want 会话失效时被引导重新登录, so that 我不会卡在错误状态。
14. As a 登录用户, I want 加入/移出书架, so that 我能管理收藏。
15. As a 登录用户, I want 查看我的书架并按在读/已读/已缓存过滤, so that 我能快速找到书。
16. As a 登录用户, I want 查看阅读历史, so that 我能回到最近读过的书。
17. As a 登录用户, I want 书架和阅读进度与站点同步, so that 我在网页和 App 之间切换不丢进度。
18. As a 登录用户, I want 阅读设置与站点同步, so that 我在不同设备上保持一致。
19. As a 读者, I want 点击中间显示/隐藏阅读器控制条, so that 我能沉浸阅读。
20. As a 读者, I want 点击左右区域或横向滑动翻页, so that 我能用熟悉的方式翻页。
21. As a 读者, I want 切换到上下滚动模式, so that 我能按网文习惯阅读。
22. As a 读者, I want 跨章连续翻页, so that 我不用每次回到目录。
23. As a 读者, I want 调整字号、行高、内容宽度, so that 我能找到舒适的排版。
24. As a 读者, I want 切换白色/米黄/灰色/深色主题, so that 我在不同光线下都能读。
25. As a 读者, I want 切换简体/繁体显示, so that 我能读不同版本。
26. As a 读者, I want 屏幕常亮, so that 阅读时不会自动锁屏。
27. As a 读者, I want 查看阅读进度和页码, so that 我知道读到哪了。
28. As a 读者, I want 拖动进度滑杆跳转, so that 我能快速定位。
29. As a 读者, I want 添加/删除本地书签, so that 我能标记重要位置。
30. As a 读者, I want 阅读进度自动保存, so that 退出后能继续。
31. As a 读者, I want 已读章节离线打开, so that 我在没网时也能读。
32. As a 读者, I want 清除缓存, so that 我能管理存储空间。
33. As a 读者, I want 正文插图按原顺序显示, so that 我不会错过插图。
34. As a 读者, I want 加载失败时看到明确提示和重试, so that 我知道发生了什么。
35. As a 读者, I want 弱网下保留已加载内容, so that 我不会因为刷新丢内容。
36. As a 读者, I want 支持 Dynamic Type 和 VoiceOver, so that 我能用辅助功能阅读。
37. As a 读者, I want 支持 Reduce Transparency / Reduce Motion, so that 玻璃效果不会影响可读性。
38. As a 读者, I want 深色模式下界面和阅读器都舒适, so that 我晚上也能用。
39. As a 用户, I want 在「我的」查看账号信息、版本号和免责声明, so that 我知道这是非官方客户端。
40. As a 用户, I want App 名称为 LKS 并使用改蓝色的 LK logo, so that 一眼认出这是 LK 的 iOS 客户端。
41. As a 用户, I want 不公开分发签名后的 IPA, so that 不违反 Apple 开发者协议。
42. As a 用户, I want 不内置整本内容、不做 EPUB 导出, so that 降低版权风险。

## Implementation Decisions

### 产品与范围

- 定位：个人自用/侧载；原生 SwiftUI 界面 + 站点 Web BFF 数据；不做 WKWebView 包壳。
- 平台：iOS 26.0+；iPhone 竖屏优先；Swift 6；Xcode 27.3。
- v1 范围：登录、发现/排行/搜索、书籍详情/目录、阅读器、书架/历史、阅读设置、已读章节缓存。
- 非目标：社区、消息、签到福利、整本离线、EPUB 导出、内购、iPad/横屏、多语言、App Store。

### 架构

- 采用 MVVM + Repository；单 App Target，按功能分目录；依赖注入通过 `AppEnvironment` 组合根。
- 网络层用 `URLSession` + async/await；`APIClient` 协议封装所有 BFF 请求；错误统一映射为 `APIError`。
- 图片用 Nuke 或 Kingfisher；本地数据用 SwiftData；会话用 Keychain。
- 阅读器分页用 CoreText 自定义布局；滚动模式用 TextKit 2 `UITextView`；翻页容器用 `UIPageViewController(.scroll)`。

### API 契约

- 基址：`https://www.lightnovel.fun/api/pc-proxy`；所有请求 `POST application/json`；成功响应 `{code:0,data,t}`。
- `security_key` 是请求体顶层字段，不是 `Authorization` header；登录后存 Keychain；会话恢复用 `auth-session-v1`。
- 分页：`pagination` 与 `page_info` 双格式；搜索/最近更新/轻小说频道为 0 起页，其余为 1 起页。
- 列表：`list` / `cards` / `items` 三种；首页 `cards` 是精简卡片，`list` 是完整书籍对象。
- 章节权限：`access_type`（public/brave/coin）、`coin_price`、`brave_required`、`locked`、`unlocked`；不能只看 `locked`。
- 正文：`body_text` 保留 `[res]` 占位；`body_html` 是带签名 `<img>` 的 HTML；`paragraphs` / `selection_nodes` 用于精确渲染与段评。
- 图片：`api.lightnovel.fun` / `res.lightnovel.fun`；`m` / `t` 参数由服务端生成，不自行拼接或修改。
- 错误码：`code:8` = 未登录/会话失效；`code:1000` = 无权限/内容删除；`code:1001` = 登录失败；`code:3` = 参数校验。
- 备用读代理：`https://api.lightnovel.fun/pc-comment-proxy`；默认主 BFF，代理作为可切换的 fallback。

### 数据与持久化

- SwiftData 存书架、阅读进度、阅读设置、书签；文件缓存存章节 JSON 与图片。
- 缓存按 `uid` 隔离；退出登录清理私有缓存；缓存目录排除 iCloud 备份。
- 容量 200–500 MB LRU；章节正文 TTL 7 天；封面/图片 30 天。
- 游客态：书架/历史/进度本地保存；登录后以站点数据为准，冲突以更新时间较晚者为准。

### 阅读器

- 布局 key：`chapterId + bodyVersion + textSha256 + fontSize + lineHeight + contentWidth + font + traditionalChinese + viewport + imageAspectVersion`。
- 进度锚点：站点 `reading-text-v1` 的 `absolute_text_offset` 是 `reading_anchor.text` 的 Unicode code point 偏移；Swift 侧必须显式做 code point ↔ UTF-16 转换。
- 两套坐标：`reading_anchor.text` 含字面 `U+3000` 缩进、图片为零宽空行；`selection_text` / `paragraph_text` 不含缩进、图片为 `[res]` 占位。不要混用。
- 排版变化时重建 `ChapterLayout`，用同一个 `absolute_text_offset` 重新映射；图片/字体加载完成后再恢复。
- 阅读设置默认：字号 18（14–24）、行高 2.0（1.2–2.2）、主题 white、内容宽度 standard、简繁 false。
- 进度保存：翻页/滚动 800ms 防抖；登录用户 `save-book-history`，游客本地。
- 轻币章节：显示锁定状态/价格/余额，跳站点网页解锁；不调用 `unlock-chapter`。

### 设计系统

- 三 Tab：发现 / 书架 / 我的；搜索作为全局入口。
- Liquid Glass 只用于功能层（TabBar、导航栏、工具栏、浮动控制条、设置面板、搜索栏、筛选 chips）；内容层（书架网格、书籍卡片、列表行、正文背景）不用玻璃。
- 系统组件自动玻璃；自定义玻璃控件放入 `GlassEffectContainer`，同屏玻璃簇 ≤ 2；`Glass.regular` 为主。
- 支持 Reduce Transparency / Increase Contrast / Reduce Motion / Dynamic Type；自定义玻璃按钮加 accessibilityLabel。
- 视觉参考 Google Play Books：内容优先、留白大、封面 2:3、卡片圆角 8–12pt、8pt 间距基准。

## Testing Decisions

- 好测试只验证外部行为，不验证实现细节：给定请求/文本/设置，断言输出、状态变化或 UI 可见结果。
- 首选一个最高层测试 seam：`AppEnvironment` + `APIClient` 协议。用假 `APIClient` 注入固定 JSON fixtures，覆盖发现、搜索、详情、书架、登录、错误码。
- 第二个纯 seam：`ReaderLayoutEngine` 协议。用固定中文文本、字体度量与视口，断言分页不丢字/不重复、页码稳定、`absolute_text_offset` 在 code point/UTF-16 之间正确映射。
- 测试模块：API client 与字段 normalizer、ReaderLayoutEngine、ProgressStore、CacheStore、各 Feature ViewModel。
- UI 测试：发现→详情→阅读→返回、书架过滤、登录态、阅读设置变更。
- 当前仓库是 greenfield，没有既有测试；本 spec 建立 XCTest/Swift Testing + XCUITest 基线。
- 需要用户确认的 seams：`APIClient`（网络）与 `ReaderLayoutEngine`（阅读器）两个协议是否足够；若希望更少 seam，可把 `ReaderLayoutEngine` 作为 `APIClient` fixture 的一部分，但阅读器纯函数测试会变弱。

## Out of Scope

- App Store 上架、公开 TestFlight、公开分发 IPA。
- 修改/搭建站点后端、绕过登录/付费/验证码/风控、批量抓取或分发站点内容。
- Android 与 Web 客户端。
- 内容创作、作者中心、管理后台。
- v1 的社区与消息：动态流、书评/段评写操作、私信、关注、签到福利、消息中心。
- 整本离线下载与 EPUB 导出。
- iPad 专属布局、横屏双栏、多窗口。
- 多语言 UI（仅中文）。
- 内购/轻币支付/章节解锁。

## Further Notes

- 研究依据：`.scratch/lk-ios-client/research/` 下的 6 份报告（API 契约、现有客户端、Google Play Books UI、Liquid Glass、阅读器工程、合规分发）。
- 地图：`.scratch/lk-ios-client/map.md`；领域语言：`GLOSSARY.md`。
- 本 spec 采用推荐默认值：个人侧载、原生 SwiftUI + Web BFF、v1 阅读核心、iOS 26+、左右翻页+可选滚动、全站内容、iPhone 竖屏、App 名「LKS」（LK 的 iOS 端）。若用户改选，先更新 spec 与地图。
- 合规结论：当前全站内容定位下 App Store 与外部 TestFlight 不可行；个人侧载是唯一稳妥路径；用户已确认使用 LKS 名称与 LK logo，关于页保留非官方声明。
- 风险：BFF 接口可能改版；Cloudflare/网络可能超时；会话失效；轻币章节权限；阅读器长章节性能；版权/商标风险。
