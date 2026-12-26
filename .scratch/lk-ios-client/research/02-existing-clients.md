# 02 — 现有第三方客户端实现与可复用经验

> 调研日期：2026-12-26。仓库与版本：`jiangyuyi/lightnovel-android`（https://github.com/jiangyuyi/lightnovel-android）@ `0009b79`（v1.9.0，2026-12-16）、`hesitation-snow/Yomiru`（https://github.com/hesitation-snow/Yomiru）@ `bde17a7`（v1.7.0+15，2026-12-08）、`lllll081926i/lnfdler`（https://github.com/lllll081926i/lnfdler）@ `b0ca942`（2026-12-21）、`xvex1/xvexi`（https://github.com/xvex1/xvexi）@ `bbd0efa`（2026-11-21）。
>
> 引用约定：`path:line` 均相对对应仓库根目录；为控制篇幅，同一文件后续可用短名。短名完整前缀：Android 源码 `lightnovel-android/app/src/main/java/io/github/jiangyuyi/lightnovel/`；Yomiru Dart 源码 `Yomiru/lib/`（`pages/`、`api/`、`reader/`、`services/` 均在此下）；iOS 平台文件 `Yomiru/ios/Runner/`。另用 2026-12-26 对公开 Web BFF 的只读 curl 复核（未登录、未调用写接口），原始样本见 `.scratch/lk-ios-client/research/.raw/curl/`。
>
> 结论范围：只讨论客户端代码与公开接口事实；站点正文、插图和商标不属于任何客户端代码许可证。

## 0. 核心结论（先看这里）

1. **`lightnovel-android` 是“阅读核心”最完整的参考**：Kotlin/Compose、MIT；覆盖登录/注册、发现/排行/搜索、书籍/分卷/章节、分页+滚动阅读、简繁转换、`body_html` 插图、书架、进度与阅读设置同步、只读评论/消息。它明确不做整本 EPUB 导出，也不做原生轻币支付（`lightnovel-android/README.md:20-47`、`:183-193`）。
2. **`Yomiru` 是唯一带 iOS 构建的参考**：Flutter、MIT；功能比 Android 更宽（社区动态、私信、勋章、勇者答题、TTS、EPUB 制作），但 iOS 平台细节没有公开的真机验证记录，且其网络层是 Dart `http`/`dart:io`，不是原生 `URLSession`（`Yomiru/pubspec.yaml:4`、`Yomiru/lib/api/lk_client.dart:59-90`）。
3. **对 iOS v1 最关键的四件事**：`security_key` 放 Keychain；正文同时利用 `body_snapshot.paragraphs`（含 `block_type=image`）与 `body_html`（真实 `<img>`）；用 `locked/access_type/unlocked/coin_price` 而非单一 `locked` 判断权限；进度同时覆盖 `save-book-history`（章节内位置）与 `report-reading-progress`（阅读时长/百分比）（`lightnovel-android/docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:24-47`、`lightnovel-android/docs/CACHE_AND_REFRESH_PLAN.md:54-65`、`Yomiru/lib/api/lk_api.dart:581-614`）。
4. **网络层不能照搬 Android 的 Cronet 假设**：Android 用嵌入式 Cronet + HTTP/3/QUIC hints、12 秒/路由超时、按 Chromium 错误码重试、只读接口备用域名（`lightnovel-android/app/src/main/java/io/github/jiangyuyi/lightnovel/core/network/CronetHttpTransport.kt:49-64`、`:77-116`、`:199-216`、`LightNovelApi.kt:59-83`）。iOS 的 `URLSession` 没有同样的 QUIC hint/协议切换 API，必须重新验证超时、重试、代理、DNS/CDN 与备用域行为。
5. **可复用边界**：`lightnovel-android` 与 `Yomiru` 均为 MIT，代码可翻译/改写并保留版权声明；`lnfdler` 与 `xvexi` **没有 LICENSE 文件**，默认保留所有权利，只能借鉴事实与思路，不能复制代码（`lnfdler/README.md:127-129`；`xvexi` 仓库仅 `README.md`）。
6. **Android 已验证 ≠ iOS 可假设**：完整差异清单见 §6.5，重点包括 Keychain/卸载残留、后台挂起、字体度量、iOS 边缘返回手势、AVSpeechSynthesizer、无签名 IPA、Universal Links、备份排除等。

## 1. 功能矩阵

| 能力 | lightnovel-android | Yomiru | lnfdler | xvexi |
|---|---|---|---|---|
| 密码登录 | ✅ 用户名/邮箱 | ✅ 邮箱/用户名 | ✅ | —（明确不登录） |
| 邮箱注册/改密 | ✅ 注册；改密跳网页 | ✅ 注册 + 重置密码 | — | — |
| 会话恢复 | ✅ 启动时 `auth-session-v1` | ⚠️ 有接口但未在启动时调用 | ⚠️ 本地恢复，后台同步 | — |
| 首页/排行/搜索 | ✅ | ✅（频道更多） | ✅ | ✅ |
| 书籍详情/分卷/章节 | ✅ | ✅ | ✅ | ⚠️ README 声称 |
| 左右分页 | ✅ 默认 | ✅（默认滚动） | —（滚动阅读器） | ✅ 翻页动画 |
| 上下滚动 | ✅ | ✅ | ✅ | ⚠️ |
| 简繁转换 | ✅ opencc4j | ✅ flutter_open_chinese_convert | — | — |
| `body_html` 插图 | ✅ | ✅ | ✅（paragraphs + body_html 配对） | ⚠️ |
| 锁定/轻币章节 | ⚠️ 只读 + 网页解锁 | ✅ 原生 `unlock-chapter` | ⚠️ 登录态可读 | —（不绕过付费墙） |
| 书架 | ✅ | ✅ | ✅ | ✅ |
| 阅读进度 | ✅ `save-book-history` | ✅ `save-book-history` + `report-reading-progress` | ⚠️ 仅本地 | ✅ 声称同步 |
| 阅读设置服务端同步 | ✅ `save-my-reader-settings-v1` | ❌ 仅本地 | ❌ 本地 | ❌ |
| 评论 | ✅ 只读 | ✅ 读 + 写 | — | — |
| 消息/私信 | ✅ 只读 | ✅ 读 + 写 | ✅ 站内信 | — |
| 社区动态 | — | ✅ | — | — |
| TTS/听书 | — | ✅ Android + iOS | — | — |
| EPUB 批量导出 | —（仅单链接） | ✅ EPUB 3 | ✅ EPUB 3 | — |
| 缓存 | ✅ SQLite 96 MiB + TTL | ✅ 响应缓存 + 章节缓存 | ✅ 本地缓存 | ⚠️ 清理缓存 |
| 网络诊断 | — | ✅ DNS/百度/Google/LK/Cloudflare | ✅ 链路自检 | ✅ |
| 深链接管 | ✅ 1.9.0 | — | — | — |

依据：`lightnovel-android/README.md:20-47`、`:183-193`；`Yomiru/README.md:29-51`、`Yomiru/lib/api/lk_api.dart`（端点全表）；`lnfdler/README.md:7-34`；`xvexi/README.md:12-16`、`:42`。

## 2. jiangyuyi/lightnovel-android

### 2.1 定位、版本、许可证

- Kotlin + Jetpack Compose + Material 3，单 Activity + Navigation Compose，Coroutines/Flow，嵌入式 Cronet（`org.chromium.net:cronet-embedded:143.7445.0`），Coil 图片，DataStore 偏好，Android Keystore 会话（`lightnovel-android/app/build.gradle.kts:115-118`、`docs/IMPLEMENTATION_PLAN.md:101-109`）。
- 最新版本 `1.9.0`（versionCode 15），minSdk 26 / target 35（`app/build.gradle.kts:33-41`）。
- MIT License，Copyright (c) 2026 jiangyuyi（`LICENSE:1-3`；`README.md:195-197`）。

### 2.2 功能清单

- 账号：用户名/邮箱密码登录、邮箱验证码注册、会话恢复、退出（`README.md:20-22`）。
- 发现：热门、排行、新书、原创、同人、EPUB、最近更新；搜索分类、标签筛选、书籍跳转（`README.md:22-24`）。
- 书籍：详情、同书其他版本、分卷、章节目录（`README.md:25`）。
- 书架与个人：加入/移出书架、我的书架、个人概览、关注/粉丝、阅读记录、发布管理（`README.md:26-30`）。
- 消息中心：私信、回复、@、点赞、新粉丝、系统通知、未读徽标、分类分页、显式已读；私信只读、不发送（`README.md:31-33`；`docs/ACCOUNT_AND_MESSAGES_PLAN.md:18-66`）。
- 阅读器：正文、上一/下一章、目录返回、进度保存、沉浸式栏、电量/时间/页码、点击/滑动翻页、上下滚动、字体字号行高页边距背景、简繁转换、插图、轻币章节、正文链接、分享（`README.md:34-46`）。
- 深链：1.9.0 支持 `www.lightnovel.fun` / `lightnovel.fun` 的书籍、章节、搜索、排行等链接（`README.md:9-18`；`CHANGELOG.md:5-20`）。
- 明确不做：整本 EPUB 导出、原生轻币扣款、评论写入、私信发送、社区动态、TTS（`README.md:183-193`）。

### 2.3 接口清单与调用方式

`docs/IMPLEMENTATION_PLAN.md:32-62` 给出完整 API 表，核心如下（均相对 `https://www.lightnovel.fun/api/pc-proxy/`）：

| 能力 | 路径 | 关键点 |
|---|---|---|
| 密码登录 | `api/bff/auth-password-login-v1` | `username`、`password`；返回 `auth.security_key`、`auth.uid`、`user` |
| 会话恢复 | `api/bff/auth-session-v1` | `security_key`；返回 `logged_in` |
| 注册 | `auth-email-status-v1`、`auth-email-register-captcha-send-v1`、`auth-email-register-v1` | 邮箱、验证码、昵称、密码 |
| 首页频道 | `home-feed-v1`、`home-original-feed-v1`、`home-fanfic-feed-v1`、`home-epub-feed-v1`、`home-recent-updates-feed-v1` | `page`、`page_size`/`pageSize`、过滤字段 |
| 排行 | `book-rank-list-v1` | `rank_scene=weekly_hot/daily_fresh` |
| 搜索 | `apk-search-taxonomy-v1`、`apk-search-result-v1`、旧 `search/get-article-by-cate` | `page` 0 起、`pageSize` |
| 书籍详情 | `new-content-read/get-book-detail` | `book_id`、`with_volumes:0`、可选 `security_key` |
| 阅读入口 | `bff/reader-bootstrap-v1` | `book_id`；返回 `effective_read_target`/`read_target`、`library_state` |
| 分卷/章节 | `new-content-read/get-book-volumes`、`get-volume-chapters` | 分页 50/页 |
| 章节正文 | `new-content-read/get-chapter-detail` | `body_snapshot.body_text/body_html`、`navigation` |
| 书架 | `get-book-library-state`、`toggle-book-shelf`、`bff/bookshelf-v1` | `action: add/remove`、`source: pc_web` |
| 进度/设置 | `save-book-history`、`save-my-reader-settings-v1` | `progress_percent`、`last_position`、`read_finished`；字体/行高/主题/`traditional_chinese` |
| 评论 | `new-content-read/get-book-comments`（评论代理） | 匿名只读 |
| 账户/消息 | `my-home-v1`、`user-following-v1`、`user-followers-v1`、`toggle-user-follow-v1`、`history-v1`、`delete-book-history`、`longform-book-list-v1`、`message-*-v1`、`dm-*-v1` | 见 `docs/ACCOUNT_AND_MESSAGES_PLAN.md:31-66` |

- 实际调用处：`LightNovelRepository.kt:59-111`（登录/注册/恢复/退出）、`:336-410`（发现/搜索）、`:420-478`（阅读入口/章节）、`:695-765`（书架/进度/设置）、`:767-793`（评论）（`lightnovel-android/app/src/main/java/io/github/jiangyuyi/lightnovel/core/data/LightNovelRepository.kt`）。
- 响应统一 `{code,data,message?,t}`；`code == 0` 才算成功，HTTP 200 但业务码非 0 也抛错（`LightNovelApi.kt:28-56`；`docs/IMPLEMENTATION_PLAN.md:26-28`）。
- 旧字段兼容：`data.list/cards/items`、`pagination/page_info/pageInfo`、`page_size/pageSize` 等（`docs/ACCOUNT_AND_MESSAGES_PLAN.md:43-50`；`JsonExt.kt:461` 附近）。

### 2.4 登录、会话与安全存储

- `SessionStore` 使用 AndroidKeyStore 生成 AES/GCM 密钥，把 `security_key` 加密后存 SharedPreferences；`uid/nickname/avatar` 明文存；不保存密码/验证码（`core/session/SessionStore.kt:34-111`；`README.md:47`）。
- 启动 `restoreSession()` 调 `auth-session-v1`；`logged_in != true` 才清本地会话；**网络失败保留已加密会话**，不误清（`LightNovelRepository.kt:59-74`）。
- 登录成功后 `parseAndSaveSession` 从 `auth.security_key` 取 token，fallback 顶层字段（`:795-806`）。
- 退出登录：先清 `user:*` 私有缓存，再清会话；没有发现服务端注销端点（`LightNovelRepository.kt:105-111`；`docs/IMPLEMENTATION_PLAN.md:149-150`）。
- 日志脱敏：Debug 拦截器永久屏蔽 `password`、`captcha`、`code`、`security_key`（`docs/IMPLEMENTATION_PLAN.md:142`）。

### 2.5 缓存：stale-while-revalidate + 两级 + 96 MiB LRU

- 数据流：有新鲜缓存立即展示、不请求；过期缓存先展示再后台刷新；失败保留旧内容并提示（`docs/CACHE_AND_REFRESH_PLAN.md:11-26`）。
- 内存 `ConcurrentHashMap` + 磁盘 `SQLiteOpenHelper`；字段含 scope、key、JSON、savedAt、lastAccess、bytes；总上限 96 MiB，按 last_access 淘汰（`docs/CACHE_AND_REFRESH_PLAN.md:28-42`；`core/cache/SqliteCacheStore.kt:13`、`:111-140`、`:147-172`）。
- 作用域 `public` / `user:{uid}`；私信/通知正文只放内存；章节正文允许落盘；退出登录删除全部 `user:*`（`docs/CACHE_AND_REFRESH_PLAN.md:44-52`）。
- TTL：发现/排行/搜索 5 分钟、搜索分类 24 小时、书籍/目录/评论 30 分钟、章节正文 7 天、书架/历史 1 分钟、个人资料/关注 2 分钟、消息 30 秒仅内存（`docs/CACHE_AND_REFRESH_PLAN.md:54-65`；`core/cache/CacheModels.kt:42-52`）。
- `CachedDataSource.updates()` 先发缓存，再网络；网络失败时用最新缓存兜底并附带 error；同 key 用 Mutex 合并请求（`core/cache/CachedDataSource.kt:20-100`）。
- 数据库 `content_cache.db` 被 `backup_rules.xml` / `data_extraction_rules.xml` 排除在云备份和设备迁移之外（`app/src/main/res/xml/backup_rules.xml`、`data_extraction_rules.xml`；`docs/CACHE_AND_REFRESH_PLAN.md:52`）。

### 2.6 阅读进度与阅读设置

- 本地进度：DataStore 按 `progress_$bookId` 存 `chapterId:paragraphIndex:percent`（`core/preferences/ReaderPreferencesStore.kt:45-58`）。
- `ReaderViewModel.saveProgress()`：页码/段落变化后 **800 ms 防抖**，先写本地，再 `save-book-history`；`progress_percent = paragraphIndex/(totalParagraphs-1)*100`，`last_position = paragraphIndex`，`percent >= 98` 时 `read_finished=1`；网络失败被 `runCatching` 吞掉（`feature/reader/ReaderViewModel.kt:162-184`；`LightNovelRepository.kt:726-749`）。
- 恢复：进入章节时按 `chapterId` 匹配本地 `LocalReadingProgress.paragraphIndex`，再交给分页器定位（`ReaderViewModel.kt:78-100`；`ReaderPreferencesStore.kt:45-53`）。
- 阅读设置：本地 DataStore 即时持久化；登录后 700 ms 防抖同步 `save-my-reader-settings-v1`；**简繁三态仅本地**，不会因为只改简繁而覆盖服务端 `traditional_chinese`（`ReaderViewModel.kt:148-160`；`LightNovelRepository.kt:750-765`）。
- 服务端 `traditional_chinese` 只发 0（布尔语义），因为站点只有“是否繁体”一个布尔值（`LightNovelRepository.kt:750-765`；`docs/READER_HEADER_AND_CHINESE_CONVERSION.md:5-7`）。

### 2.7 阅读器实现

#### 2.7.1 分页与翻页

- `HorizontalPager` + `userScrollEnabled=false`；`beyondViewportPageCount=1` 预取相邻页；自定义 `pointerInput`：
  - 横向滑动超过屏宽 10% 且横向位移大于纵向 → 上一/下一页；到章边界时切上一/下一章；
  - 点击左 0–30% → 上一页、右 70–100% → 下一页、中间 → 呼出/隐藏菜单（`feature/reader/ReaderScreen.kt:449-495`）。
- 分页算法：用 Compose `TextMeasurer` 按当前字号/行高/页宽测量段落行，按行高累加填满页；标题/段落/链接按文本流切分；插图作为独立块，宽高比优先 `img-width/img-height`，否则默认 0.72，高度不超过页高（`feature/reader/ReaderPagination.kt:35-145`）。
- 页锚点：每页记录 `firstBlockIndex/lastBlockIndex`；重排版后 `readerPageForAnchor` 找包含该段、且离旧页码最近的页（`ReaderPagination.kt:18-33`）。
- 页数只统计当前章节，不预加载整本书（`README.md:184`）。

#### 2.7.2 简繁转换

- 使用 `opencc4j 1.14.0` 的 `ZhConverterUtil.toSimple/toTraditional`，词组级转换，不自己维护映射表（`docs/READER_HEADER_AND_CHINESE_CONVERSION.md:9-13`；`feature/reader/ReaderChineseConverter.kt:1-45`）。
- 只转换“显示模型”（标题、段落、链接文字），不改缓存原文、图片 URL、链接目标；每次从源章节转换，避免二次转换污染（`ReaderChineseConverter.kt:10-42`）。
- 转换在 `Dispatchers.Default` 后台执行，块间检查取消；重新排版按块索引保留位置，不保证页码完全一致（`ReaderChineseConverter.kt:14-30`；`docs/READER_HEADER_AND_CHINESE_CONVERSION.md:15-21`）。

#### 2.7.3 插图与 `[res]`

- `ReaderContentParser` 优先解析 `body_html`：`<p>` 段落、`<img>` 插图、`<a>` 链接；无 `body_html` 时退回 `body_text`，把 `[res]...[/res]` 替换成“插图暂时无法加载”占位（`feature/reader/ReaderContentParser.kt:10-40`；`docs/IMPLEMENTATION_PLAN.md:174`）。
- `<img>` 只接受 `https://`，宽高读取 `img-width/img-height` 或 `width/height`（`ReaderContentParser.kt:88-100`）。
- 站点事实：`body_html` 已把 `[res]` 展开成带签名参数的 `<img src="...">`；`body_text` 仍保留 `[res]`，客户端**不能自行拼接资源 URL**（`docs/IMPLEMENTATION_PLAN.md:30`）。
- 图片下载统一走 Cronet：`CronetImageFetcher` 只接管 `*.lightnovel.fun` 的 HTTPS 图片，经 `LightNovelApi.getBytes` 加 Origin/Referer，再交 Coil 解码（`core/network/CronetImageFetcher.kt:13-33`；`CronetHttpTransport.kt:183-192`）。

#### 2.7.4 锁定章节

- 旧实现用 `clickable(enabled = !chapter.locked)` 直接禁用目录点击，导致“开始/继续阅读”能进、目录不能进；根因是 `locked` 被当成客户端禁用条件（`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:24-32`）。
- 站点语义：`locked=true` 不等于不可读；公开章 `accessType=public, locked=false, unlocked=true`，轻币章 `accessType=coin, locked=true, unlocked=false, coinPrice=20`；目录里的锁只是“进入后需解锁”（`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:45-47`）。
- 数据模型保留 `locked`、`accessType`、`unlocked`、`coinPrice`；`ReaderAccessPolicy`：
  - `accessType == "coin" && unlocked != true` → 显示解锁卡片；
  - 非 coin 且 `bodyHtml/bodyText` 都为空 → “没有权限访问该章节，或内容已删除”（`feature/reader/ReaderAccessPolicy.kt:1-15`）。
- 目录所有有效 `chapter_id` 都可点击；点击后由 `get-chapter-detail` 的实际响应决定（`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:97-112`）。
- 轻币支付**不在 App 内扣款**：显示价格和余额，用户点“前往网页解锁”打开 `https://www.lightnovel.fun/reader/{bookId}/{chapterId}`；返回后 `refreshAfterWebUnlock()` 强制刷新章节和余额（`ReaderScreen.kt:279-337`；`ReaderViewModel.kt:121-137`；`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:169-199`）。
- 解析兼容：`access_type` 缺失时，若 `locked != true` 推断 `public`，否则有 `coin_price` 推断 `coin`，否则 `restricted`（`core/network/JsonExt.kt:151-168`）。

#### 2.7.5 正文链接、下载与分享

- 链接模型 `ReaderLink`：`label/normalizedUrl/kind/host/suggestedFileName/price`（`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:120-138`）。
- `ReaderLinkPolicy`：只接受 http/https；识别站内、站外、直链下载、网盘域名；危险 scheme 拒绝；下载扩展名包括 epub/mobi/azw3/pdf/zip/rar/7z/txt（`feature/reader/ReaderLinkPolicy.kt:7-79`）。
- 直链下载交给 Android `DownloadManager`；站外网盘显示真实域名并二次确认后交系统浏览器；站内支付只允许已验证路径（`ReaderScreen.kt:894-927`；`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:149-167`、`:289-299`）。
- 图书分享固定 `https://www.lightnovel.fun/book/{bookId}`，支持复制和系统分享（`feature/book/BookScreen.kt:235-269`；`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:201-215`）。

### 2.8 网络层：Cronet、CDN、重试与备用域

- 基址：`WEB_BFF_BASE_URL=https://www.lightnovel.fun/api/pc-proxy/`；评论 `https://api.lightnovel.fun/pc-comment-proxy/`；福利 `https://api.lightnovel.fun/proxy/`（`core/network/LightNovelApi.kt:58-62`）。
- 备用域仅用于**只读**路径：`home-*-feed-v1`、`book-rank-list-v1`、`apk-search-taxonomy-v1`、`apk-search-result-v1`、`my-home-v1`、`bookshelf-v1`、`reader-bootstrap-v1`、`get-book-detail`、`get-book-volumes`、`get-volume-chapters`、`get-chapter-detail`、`get-book-library-state`；业务错误和写操作不切域（`LightNovelApi.kt:63-83`）。
- 搜索结果备用路径特殊：只走 `pc-comment-proxy`；`api.lightnovel.fun/proxy/` 虽 HTTP 200 但返回业务 `code=3`/`pageSize` 校验错误，不能当兼容代理（`docs/NETWORK_CDN.md:11-17`）。
- Cronet 引擎：启用 QUIC（AUTO）、HTTP/2（非 HTTP1）、Brotli；对 `www/api/res.lightnovel.fun` 加 QUIC hint；**跟随系统 DNS 和站点当前 CDN，不固定 IP**（`CronetHttpTransport.kt:49-64`）。
- 协议回退：AUTO → HTTP2 → HTTP1 → AUTO（最后一次），按域名短期记住成功协议 300 秒；仅对可重试连接错误（`ERR_CONNECTION_RESET`、`ERR_QUIC_PROTOCOL_ERROR`、`ERR_TIMED_OUT`、`ERR_NAME_NOT_RESOLVED`、`ERR_ADDRESS_UNREACHABLE`、`ERR_NETWORK_CHANGED`）切换；每次路由 12 秒超时；写操作只尝试一次（`CronetHttpTransport.kt:77-116`、`:199-216`；`NetworkConnectionPreferences.kt:14-20`）。
- 历史踩坑：旧实现把域名固定映射到过时 Cloudflare IP，导致 TLS 握手失败/`net_error -101`；修复为跟随系统 DNS，不写死 CDN IP（`docs/NETWORK_CDN.md:5-9`）。
- 站点 feed 还返回 `content_route`（样本：`content_scope=global`、`storage_region=overseas`、`read_route=mainland_bff_proxy`、`requires_proxy=1`），这是服务端路由说明；客户端仍只请求 `www.lightnovel.fun/api/pc-proxy`，不要据此直连海外源站（`.raw/curl/epub.json`；`docs/IMPLEMENTATION_PLAN.md:23-30`）。
- 代码中没有应用内代理设置；Cronet 是否跟随 Android 系统代理未在代码中声明，需真机验证（`core/network/*` 未见 Proxy 配置）。

### 2.9 对 iOS 的可复用/不可复用

- **可复用（MIT）**：endpoint 常量、字段兼容解析、`ReaderContentParser`/`ReaderPagination` 的算法、`SessionStore` 的加密思路、缓存 TTL/作用域/LRU 设计、锁定章节状态机、链接安全分类、分享 URL 规则。
- **不可直接复制**：Kotlin/Compose 代码需翻译；`android.security.keystore`、`Cronet`、`DownloadManager`、`BatteryManager` 都是 Android API；站点正文/插图不在 MIT 范围内（`README.md:195-197`）。
- **不要照搬**：把 `locked` 当禁用条件（已踩坑）；把 `body_text` 当插图来源；在写操作上自动重试/切域。

## 3. hesitation-snow/Yomiru

### 3.1 定位、版本、许可证

- Flutter 3 / Dart `>=3.12.0`，`version: 1.7.0+15`；Android + iOS（`Yomiru/pubspec.yaml:4-7`；`README.md:49-63`）。
- iOS 部署目标 15.0，Bundle ID `moe.yutro.yomiru`，CocoaPods，`enable-swift-package-manager: false`（`ios/Runner.xcodeproj/project.pbxproj:353`、`:376`；`ios/Podfile:2`；`pubspec.yaml:46`）。
- MIT License，Copyright (c) 2026 Yutro（`LICENSE:1-3`；`README.md:66-68`）。
- 仓库没有 iOS 真机验证记录；`RunnerTests` 只有空测试（`ios/RunnerTests/RunnerTests.swift:1-9`），发布为**未签名 IPA**（`.github/workflows/release.yml:113-160`、`:188`）。

### 3.2 功能清单

- 阅读：滚动/翻页双模式、简繁切换、排版调节、插画混排、多种配色（`README.md:29-32`）。
- 个人中心：书架、阅读历史、消息通知、任务中心、勋章（`README.md:33-36`）。
- 听书：Android 与 iOS 双端朗读、在线神经网络语音、自定义 TTS（`README.md:39-41`）。
- 社区：推荐频道、榜单、动态、书评、用户主页、评论互动（`README.md:43-46`）。
- 额外：勇者答题（`lib/pages/brave_quiz_page.dart`）、EPUB 制作（`lib/pages/epub_maker_page.dart`）、公开用户主页/公开书架、勋章商城、福利任务、深色/纯黑主题等。
- 与 v1 范围对照：动态/私信/评论写/勋章/福利/TTS/EPUB 都超出当前 map 的 v1；阅读器、书架、历史、登录/会话是直接参考。

### 3.3 接口清单与调用方式

`lib/api/lk_api.dart` 是主要端点封装（`LKClient.base = https://www.lightnovel.fun/api/pc-proxy`，`lk_client.dart:59`）：

- 认证：`auth-password-login-v1`、`auth-session-v1`、`logout-v1`；注册/重置密码在 `lib/api/account_access.dart:1-35`（`auth-email-status-v1`、`auth-email-register-captcha-send-v1`、`auth-email-register-v1`、`auth-reset-password-captcha-send-v1`、`auth-reset-password-v1`）。
- 首页：`home-feed-v1`、`home-recent-updates-feed-v1`、`home-lightnovel-feed-v1`、`home-original-feed-v1`、`home-fanfic-feed-v1`、`home-epub-feed-v1`、`home-promo-v1`、`book-rank-list-v1`（`lib/api/home_channels.dart:11-19`；`lk_api.dart:85-151`）。
- 搜索：`apk-search-taxonomy-v1`、`apk-search-result-v1`、`apk-search-suggest-v1`（`lk_api.dart:153-184`）。
- 书籍：`get-book-detail`、`reader-bootstrap-v1`、`get-book-volumes`、`get-volume-chapters`、`get-chapter-detail`、`get-chapter-paragraphs`（`lk_api.dart:198-382`）。
- 书架/历史：`get-book-library-state`、`toggle-book-shelf`、`bookshelf-v1`、`history-v1`、`save-book-history`、`report-reading-progress`、`delete-book-history`（`lk_api.dart:536-618`）。
- 评论：`get-book-comments`、`publish-book-comment`、`like-book-comment`、`get-paragraph-comments`、`publish-paragraph-comment`（`lk_api.dart:384-534`）。
- 社区/消息/福利/勋章/勇者：`dynamic/*`、`message-*`、`dm-*`、`welfare-*`、`my-medals-*`、`question/*`（`lk_api.dart` 全表；`lib/pages/brave_quiz_page.dart`）。
- 解锁：`new-content-read/unlock-chapter`（`lk_api.dart:669-674`）。
- **未实现**：`save-my-reader-settings-v1` 在 Yomiru 代码中不存在，阅读设置只本地保存。

### 3.4 登录、会话与安全存储

- `LKStore.load()`：从 `flutter_secure_storage` 读 `security_key`；从 SharedPreferences 读 `uid/nickname/avatar`；支持旧版 SharedPreferences 明文 key 迁移到 Keychain；用 `session_invalidated_v1` 两阶段标记避免“写了一半”的会话（`lib/api/store.dart:434-488`、`:574-610`）。
- 登录：`LKApi.login` 从 `auth.security_key` 取 key，`auth.uid` 取 uid，`user` 取昵称头像；成功后 `LKStore.save()`（`lk_api.dart:37-58`；`store.dart:574-610`）。
- **启动时不调用 `auth-session-v1`**：`validateSession()` 定义在 `lk_api.dart:60-67`，全仓库没有调用点；只有收到 HTTP 401 或业务 `code == 8` 时才 `expireSessionIfCurrent` 清会话（`lk_client.dart:169-181`、`:273-294`）。
- 退出：`logout-v1` 支持“所有设备/本机”选择；清 Keychain、SharedPreferences、响应缓存、章节缓存和按 UID 的语音缓存（`lk_api.dart:69-82`；`store.dart:717-760`）。
- iOS 安全存储细节：`FlutterSecureStorage()` 默认无 `IOSOptions`，即 Keychain 默认可访问性；没有 Keychain Sharing entitlement；`security_key` 在 Keychain，其他资料在明文 plist（`store.dart:434`；`ios/Runner` 无 `.entitlements`）。

### 3.5 缓存

- 响应缓存：内存 128 条、磁盘 256 条/8 MiB/单条 512 KiB，存 SharedPreferences；`_validatedCacheKeys` 命中的 key 在**同一进程内**直接返回缓存（无 TTL），重启后只作为网络失败兜底；`forceRefresh` 递增版本并清 key（`lk_client.dart:64-75`、`:100-140`、`:295-375`）。
- 章节正文缓存：`ReaderContentCache`，50 个文件/12 条内存，按 `ownerUid:bookId:chapterId` 隔离；不缓存 `locked && !unlocked` 章节；写临时文件后 rename，5 次写入触发一次 LRU（按 lastModified）（`lib/api/reader_cache.dart:11-14`、`:59-170`、`:218-230`）。
- 章节缓存目录在 `getApplicationSupportDirectory()` 下（`reader_cache.dart:49`）；**没有设置 `NSURLIsExcludedFromBackupKey`**，iOS 默认会把它纳入 iCloud/iTunes 备份（对比 Android 的 `backup_rules.xml` 排除数据库）。
- 插图缓存：`cached_network_image`/`flutter_cache_manager`，30 天 stale、2000 个对象；无自定义请求头（`lib/services/illustration_cache.dart:11-20`、`:62-105`）。

### 3.6 阅读进度

- 本地位置：`ReaderPrefs` 按章节存 `r_pos_v2_$chapterId`（JSON 锚点：blockIndex + blockFraction + textOffset）和 `r_pos_$chapterId`（比例），300 ms 防抖保存（`lib/api/store.dart:1516-1536`；`lib/reader/reading_position.dart:1-55`；`lib/pages/reader_page.dart:483-485`、`:1605-1611`）。
- 章节加载时 `save-book-history` 上报当前进度（`source: 'android'`）（`reader_page.dart:2009-2016`；`lk_api.dart:581-593`）。
- 阅读时长：`LKReadingSession` 记录 activeDuration，`ReadingProgressReporter` 每 60 秒/进入后台/退出强制 flush `report-reading-progress`，字段 `progress_percent`、`read_duration_seconds`、`active_seconds_delta`，同样硬编码 `source: 'android'`（`lib/api/reading_session.dart:47-110`；`lib/services/reading_progress_reporter.dart:34-84`；`reader_page.dart:1488-1510`、`:1514-1548`；`lk_api.dart:595-614`）。
- 进度在章节内单调递增（`LKReadingSession.update` 只在 value > 当前时更新）；切章 `begin()` 重置（`reading_session.dart:47-92`）。
- 本地阅读设置只存 SharedPreferences，不同步服务端（`store.dart:1309-1536`；`ReaderPrefs`）。

### 3.7 阅读器实现

#### 3.7.1 分页、双栏与翻页手势

- `_buildPages()`：用 `TextPainter` 按当前字体/字号/行高/页宽把每个 block 切成 line ranges，再按页高装页；文本块可跨页；插图独立成页；双栏模式按左右两列切；锁定章节在末尾追加 unlock card，最后追加 chapter-end 页（`lib/pages/reader_page.dart:6589-6765`）。
- `PageView.builder` + `PageController`；`ClampingScrollPhysics`；`onPageChanged` 更新锚点/进度；`PageView` 的 `itemCount` 包含 unlock/章末页（`reader_page.dart:6004-6110`）。
- 点击：左 1/3 上一页、右 1/3 下一页、中间切换工具栏（`reader_page.dart:7069-7095`）。
- 章边界：在首/末页继续横向 overscroll，累计 72 px 才触发上一/下一章；避免普通回弹误切章（`reader_page.dart:5940-5966`）。
- 返回：`PopScope(canPop:false)`，第一次返回只提示“再按一次返回退出阅读”，第二次才退出（`reader_page.dart:7109-7122`、`:1561-1600`）。
- 音量键翻页仅 Android：`ReaderVolumeKeys.supported` 只对 `TargetPlatform.android` 为 true（`lib/services/reader_volume_keys.dart:11-14`）。

#### 3.7.2 简繁转换

- `flutter_open_chinese_convert 0.9.0`（`pubspec.yaml:20`；`pubspec.lock:238-245`），基于 OpenCC；MIT 插件 + Apache-2.0 的 OpenCC 词典。
- `_parseBlocks`：若开启增强排版，先对 `body_html` 做结构化解析，再按模式对 `StructuredBlock` 转换；否则先把 `body_html` 整体转换再解析；无 HTML 时转换 `body_text`；解析结果按 `chapterId+mode+enhanced+indent+source.length+hashCode` 缓存（`reader_page.dart:2341-2430`）。
- 转换结果只用于显示，不写回缓存；`[res]` 占位在 HTML 解析时被删除，在纯文本 fallback 中也被删除（`reader_page.dart:2514-2535`；`lib/reader/structured_content.dart:1100-1110`）。

#### 3.7.3 插图与 `[res]`

- `StructuredContentParser.parseHtml` 用 `package:html` 解析 DOM：识别 `<img>`（http/https）、`<ruby>`、`<sup>/<sub>`、`<a>`、列表、引用、标题、分隔线；`[res]...[/res]` 先删掉，插图完全依赖 `body_html` 的 `<img src>`（`lib/reader/structured_content.dart:1100-1320`）。
- `LKChapterDetail.fromJson` 还兼容 `render_preview.body_text/body_html`（当 `body_snapshot` 缺正文时），这是旧响应/受限响应的兜底（`lib/api/models.dart:1712-1724`）。
- 图片宽高优先 `img-width/img-height` 或 `width/height`，否则从已缓存图片字节解析 JPEG/PNG/GIF/WebP 宽高比，无法得知则用默认比例（`reader_page.dart:1023-1097`；`illustration_cache.dart:62-170`）。
- 站点实测（2026-12-26）：`body_snapshot.paragraphs` 中图片块的 `text` 是 `[res]ext:...[/res]`，同序 `body_html` 里有真实 `<img src="https://api.lightnovel.fun/upload-files/...">`；样本 `ch-324573.json` 有 830 段、1 个 image 块、1 个 `<img>`。这验证了“按 paragraphs 顺序配对 body_html 图片队列”的可行性（见 §4.3 lnfdler 做法）。

#### 3.7.4 锁定章节与勇者权限

- `LKChapter`：`locked`、`unlocked`、`accessType`、`braveRequired`；`LKChapterDetail` 另含 `coinPrice`、`prev/next`（`lib/api/models.dart:1505-1550`、`:1626-1760`）。
- `classifyChapterAccess`：识别 `is_brave/brave_required/brave_only`、`access_type=brave`、`meta_json.brave_scope`；书籍侧还会识别标签“勇者/勇者可读”、`display_badge_code` 等（`lib/api/book_access.dart:32-84`）。
- 阅读页：`_locked && !_unlocked` 时显示 `_unlockCard()`，显示 `coinPrice`、余额和“解锁本章”按钮；点击直接调 `unlock-chapter`，成功后 `_load()` 重新加载（`reader_page.dart:6330-6400`、`:2680-2695`；`lk_api.dart:669-674`）。**没有二次确认弹窗**，这是与 Android 的明显差异，也是 iOS 不应照搬的点（扣费前应确认）。
- 403/无正文：`_fetchChapterDetail` 把 403、`没有权限`、`无权限`、`无法阅读`、`内容已删除` 统一映射成 `accessRestricted` 的 `LKException`；阅读页显示访问受限错误（`lk_api.dart:320-365`）。
- 勇者答题：`BraveQuizPage` + `question/is-answered`、`get-questions`、`get-score`；通过后书籍/章节标记 brave（`lib/pages/brave_quiz_page.dart`；`lk_api.dart:620-668`）。

#### 3.7.5 TTS/听书

- 原生系统 TTS：`moe.yutro.yomiru/tts` MethodChannel；Android 支持多引擎切换；**iOS 的 `getEngines` 只返回一个 `com.apple.speech.synthesis`（Apple 系统语音）**，`getVoices` 列出 AVSpeechSynthesisVoice（`ios/Runner/AppDelegate.swift:132-230`；`lib/services/system_tts.dart:151-230`）。
- iOS 播放：`AVSpeechSynthesizer` + `AVAudioSession .playback/.spokenAudio`；`UIBackgroundModes` 只有 `audio`（`AppDelegate.swift:152`、`:390-397`；`Info.plist:56-59`）。
- iOS 文件合成：`AVSpeechSynthesizer.write` 输出 PCM，按 16-bit LPCM 写入 `.wav`（44 字节头校验），限制输出必须在临时目录/缓存目录内（`AppDelegate.swift:259-345`、`:695-745`）。
- 在线语音：`EdgeSpeechClient` 用非官方 `speech.platform.bing.com` WebSocket + 固定 TrustedClientToken/Sec-MS-GEC（`lib/services/edge_speech.dart:131-270`；`lib/services/edge_protocol.dart:1-10`）。这是第三方非官方服务，存在 ToS/稳定性风险，不建议作为 v1 依赖。
- 自定义 SSML TTS：`CustomSsmlTts` 支持自定义 endpoint/voice，凭据存 `flutter_secure_storage`（`lib/services/custom_ssml_tts.dart:121-230`、`:359-372`）。
- 媒体会话：`audio_service` + `just_audio` + `audio_session`；iOS 使用 `AudioSessionConfiguration.speech()`，处理中断/耳机拔出（`lib/services/reader_audio_handler.dart:1-60`、`:395-465`；`pubspec.yaml:33-35`）。

#### 3.7.6 EPUB 制作

- `EpubDownloadService`：按卷选择、目录分页 50、章节并发 6、章节超时 40 秒、失败章节 3 次指数退避重试（1s/2s）、暂停/恢复 checkpoint、临时目录 `getTemporaryDirectory()/epub_maker/tasks/{uid}_{bookId}`、`meta.json` 记录任务状态（`lib/services/epub/epub_download_service.dart:99-130`、`:359-470`、`:733-780`、`:1048-1066`、`:1465-1495`）。
- `EpubBuilder`：EPUB 3.0（`package version="3.0"`），`mimetype` 首条不压缩、`nav.xhtml` 分级目录、`toc.ncx`、`Cover.xhtml`、`content.opf`；正文保留 ruby（`<ruby><rt>`）、上下标、行内样式；图片按真实格式识别并写入；支持 TXT 导出（`lib/services/epub/epub_builder.dart:119-230`、`:276-450`、`:803-850`；`epub_zip_writer.dart`）。
- iOS 导出：MethodChannel `moe.yutro.yomiru/epub_export` 的 `saveDocument` 打开 `UIDocumentPickerViewController(forExporting:asCopy:)`，把临时文件交给 Files（`ios/Runner/AppDelegate.swift:22-66`；`lib/pages/epub_maker_page.dart:263-270`）。
- 限制：任务只存在内存/临时目录，App 重启不恢复；后台无 URLSession background download，iOS 挂起会中断；完成后临时文件可能被系统清理。

### 3.8 网络层与诊断

- 基址单一：`https://www.lightnovel.fun/api/pc-proxy`；请求头：`Content-Type/Accept/User-Agent(Android Chrome)/Origin/Referer`，**iOS 额外加 `Connection: close`**（`lib/api/lk_client.dart:59-90`）。
- 超时默认 30 秒；没有自动重试；超时/网络异常/5xx 时若有缓存则返回缓存，否则抛 `LKException(-1, ...)`（`lk_client.dart:100-181`）。
- 没有备用域名、没有应用内代理设置；依赖系统网络/VPN。`NetworkDiagnosticService` 检测 DNS、百度、Google、LK 官网、LK API；8 秒超时；解析 `cf-ray`/`cf-cache-status`；Cloudflare 验证挑战单独报错（`lib/services/network_diagnostic_service.dart:121-137`、`:300-441`；`lib/pages/network_diagnostic_page.dart:241`、`:406`）。
- 错误码：HTTP 401/业务 `code=8` 视为会话失效；业务码映射 2 密码错误、3 参数错误、6 权限不足、8 登录失效、403 无权限、404 不存在、429 频繁、500 服务端（`lk_client.dart:169-181`、`:560-575`）。
- 诊断报告默认脱敏 Cloudflare Ray ID，用户可勾选“包含 Cloudflare 请求标识”；版本/平台字段有白名单校验（`network_diagnostic_service.dart:464-560`；`network_diagnostic_page.dart:406`）。

### 3.9 iOS 平台特定问题（重点）

1. **安全存储**：`flutter_secure_storage` 在 iOS 走 Keychain；`security_key` 存 Keychain，`uid/nickname/avatar` 存 SharedPreferences 明文；无 `IOSOptions`/Keychain Sharing entitlement（`lib/api/store.dart:434`、`:450-488`；`ios/Runner` 无 `.entitlements`）。Keychain 条目在 App 卸载后可能残留，重装后可能带着旧 token；需要显式“首次安装/清除”策略。另外 iOS 默认 Keychain accessibility 可能在设备锁定时不可读，若做后台启动/后台刷新需改为 `AfterFirstUnlockThisDeviceOnly`。
2. **后台**：`Info.plist` 只声明 `UIBackgroundModes=audio`（`Info.plist:56-59`）；`didChangeAppLifecycleState(paused/hidden)` 时强制 flush 阅读进度（`reader_page.dart:1488-1510`），但 iOS 可能在网络请求完成前挂起；EPUB 下载、章节下载都没有 background `URLSession`，离开 App 会暂停/中断（`epub_download_service.dart:99-130`、`:1465-1495`）。`AppBackground.moveToBackground()` 只支持 Android（`lib/services/app_background.dart:11-14`）。
3. **字体**：Yomiru 没有字体家族选择，只有字号/行高/字重/字距/词距/首行缩进/对齐（`lib/reader/reader_typography.dart:1-120`；`reader_page.dart:1645-1700`）；`pubspec.yaml` 未声明自定义字体（`pubspec.yaml:43-46` 只有 shader）。iOS 默认 PingFang SC，Android 默认 Noto Sans CJK，同一字号/行高下换行与页数不同；`MediaQuery.textScaler` 参与分页 key（`reader_page.dart:7164-7180`），Dynamic Type 会重排。
4. **翻页手势**：`PageView` + `ClampingScrollPhysics` + 自定义 1/3 点击区 + 72px overscroll 切章 + 双击返回退出（`reader_page.dart:6004-6110`、`:5940-5966`、`:7069-7095`、`:7109-7122`）。iOS 的 `UINavigationController` 边缘右滑返回会与横向翻页/左侧点击冲突；原生实现需在阅读页禁用 interactive pop 或使用自定义容器。音量键翻页仅 Android（`reader_volume_keys.dart:11-14`）。
5. **TTS**：iOS 只有 Apple 系统语音引擎；`AVSpeechSynthesizer` 不支持 SSML，文件合成输出 WAV/PCM，`AVAudioSession .playback/.spokenAudio` + `UIBackgroundModes audio` 才能后台播（`AppDelegate.swift:132-230`、`:259-345`、`:390-397`；`Info.plist:56-59`）。在线神经语音是 Edge 非官方 WebSocket，不应视为稳定 API（`edge_speech.dart:131-270`）。
6. **IPA 分发**：CI 只做 `flutter build ios --release --no-codesign`，把 `Runner.app` 放进 `Payload/` 压成 `yomiru-ios-*-unsigned.ipa`；发布说明明确要求用户用 Apple Developer 证书重签（`.github/workflows/release.yml:113-160`、`:188`）。个人侧载需要自签/AltStore/Sideloadly 等；重签 team/bundle id 变化会影响 Keychain 访问与推送/共享容器。
7. **方向**：Yomiru 支持 iPhone 竖屏 + 横屏、iPad 全方向（`Info.plist:64-76`）；本项目 v1 只做 iPhone 竖屏，需在 iOS 26 的 Info.plist 里明确限制。
8. **网络栈**：Yomiru 用 Dart `http`/`dart:io`（不是原生 `URLSession`），所以其 iOS 行为不能直接代表原生 URLSession；`Connection: close` 是 Dart 侧的 workaround（`lk_client.dart:89`）。原生 iOS 要用 `URLSession` 重新验证连接复用、代理、ATS、HTTP/2/3。
9. **备份**：`ReaderContentCache` 在 `Application Support` 且未排除 iCloud 备份（`reader_cache.dart:49`）；原生 iOS 应把正文缓存放 Caches 或设置 `NSURLIsExcludedFromBackupKey`。
10. **进度上报字段**：`save-book-history` 和 `report-reading-progress` 都硬编码 `source: 'android'`（`lk_api.dart:581-593`、`:595-614`）；iOS 应改为 `ios` 或站点认可的值并验证。
11. **启动会话校验**：`validateSession()` 未被调用（`lk_api.dart:60-67` 全仓库无调用），原生 iOS 应在启动/首屏调用 `auth-session-v1`，否则过期 token 会显示为已登录直到首个业务请求。
12. **深链**：Yomiru 没有 Universal Links/URL Scheme 处理；Android 1.9.0 已验证 app links（`lightnovel-android/README.md:9-18`）。iOS 若要接管 `lightnovel.fun` 链接，需要站点提供 `apple-app-site-association` 并在 Xcode 配 Associated Domains；否则只能用自定义 scheme。

### 3.10 对 iOS 的可复用/不可复用

- **可复用（MIT）**：`LKChapter`/`LKChapterDetail`/`LKReaderBootstrap` 的字段兼容解析；`ReaderContentCache` 的 per-UID 隔离与临时文件 rename；`ReaderTypography` 的排版参数模型；`EpubBuilder` 的 EPUB 3 结构（若后续做 EPUB）；网络诊断的检测项与报告脱敏。
- **不要照搬**：`unlock-chapter` 无确认直接扣费；`source: 'android'`；`EdgeSpeechClient` 非官方服务；Keychain 无 accessibility 配置；Application Support 不排除备份；未签名 IPA 不是可分发方案。
- **注意**：Yomiru 是 Flutter，iOS 原生 SwiftUI 的文本度量、手势、生命周期、Keychain、音频都要重写。

## 4. 旁证：lllll081926i/lnfdler（Go 桌面客户端）

### 4.1 功能与架构

- 纯 Go + MyGo/Lobe MyGo，零 WebView、GPU 原生绘制；Windows/Linux/macOS 桌面（`README.md:7-8`、`:65`）。
- 功能：全站浏览、榜单推荐、选卷 EPUB 3 导出、护眼阅读器、账号书架同步、本地书库、书签、最近打开（`README.md:17-34`）。
- 账号：密码登录、`security_key` 放 JSON body、同步资料/书架/历史/站内信（`internal/lnfun/account.go:11-30`、`:51-120`）；`security_key` 明文存 `account.json`，不加密（`internal/store/account.go:10-20`、`:36-50`）。**这是桌面便利做法，iOS 绝不能照抄。**
- 进度：本地 `progress.json`（书籍 → 卷/章/章内比例），不向服务端 `save-book-history` 推送；书架/历史只拉取不写回（`internal/store/store.go:1-7`、`:555-620`；`internal/gui/reader.go:799-825`）。
- 缓存：本地 `data/cache/<id>/` 已下载书籍 JSON、`covers/`、`epub/`（`internal/store/store.go:1-7`、`:20-40`）。

### 4.2 网络与代理（对 iOS 最有价值的旁证）

- README 明确：`www.lightnovel.fun` 在 Cloudflare 后面，**直连其 IP 会在 TLS 握手中途被 RST**（`wsarecv: An existing connection was forcibly closed`），程序必须经代理访问站点（`README.md:85-93`）。
- 代理解析顺序：应用内设置 > `HTTPS_PROXY`/`ALL_PROXY` 环境变量（`NO_PROXY` 排除）> Windows 系统代理 > 直连；macOS/Linux 没有统一系统代理读取，只能环境变量（`internal/netx/netx.go:1-40`、`:100-140`；`internal/netx/system_other.go:1-15`）。
- `http.Client` 超时 60 秒；最多 3 次尝试，退避 600ms/1200ms；可重试错误包括 `ECONNRESET/ECONNABORTED/EPIPE/EOF/UnexpectedEOF`、`wsarecv/wsasend/forcibly closed/connection reset/unexpected EOF/broken pipe/i/o timeout/TLS handshake timeout`（`internal/lnfun/http.go:157-238`）。
- 固定 UA（Windows Chrome）、`Accept-Language: zh-CN,zh;q=0.9`、默认 `Referer: https://www.lightnovel.fun/`；注释指出缺少 `Accept-Language` 会拿到英文/空内容（`internal/lnfun/http.go:32-35`、`:157-193`）。
- 这说明：**大陆网络下“直连 IP 不行、必须代理”是被独立项目验证的事实**；iOS `URLSession` 会自动使用系统代理/VPN，但不会自动处理“直连 IP 被 RST”之外的域名解析问题；不要固定 IP，优先域名 + 系统 DNS + 系统代理。

### 4.3 阅读器与 EPUB（可直接借鉴的解析策略）

- `ChapterDetail` 解析 `body_snapshot.paragraphs`：`paragraph_no`、`block_type`、`text`、`first_line_indent`；`block_type=image` 的 `text` 是 `[res]ext:...[/res]` 占位（`internal/lnfun/api.go:229-283`）。
- `convertParas`：以 `paragraphs` 顺序为准；遇到 `image` 块，从 `body_html` 的 `<img>` 队列按顺序取一张；若 paragraphs 没给图但 body_html 有图，追加到末尾，避免丢图（`internal/reader/fetch.go:256-299`）。**这是对 iOS 最稳的插图配对算法。**
- 旧书“整本合一”自动分章：抽样 55 本书，规则覆盖 Markdown `#`、`第X章/话/回/节/幕/篇`、`序/终章/后记/番外`、`间章` 等；宁可不分也不乱分（`internal/reader/split.go:1-60`）。
- EPUB 3 导出：按卷拆分/合并、跳过/压缩插图、章节与插图并发 6、保留 ruby/着重号/上下标/行内样式、`mimetype` 首条不压缩、`nav.xhtml`/`toc.ncx`/`Cover.xhtml`（`internal/reader/export.go:15-27`、`:274-400`；`internal/epub/epub.go`）。

### 4.4 许可与复用边界

- **仓库没有 LICENSE 文件**（`git ls-tree` 仅有 README、代码、assets；`README.md:127-129` 只写“学习与技术交流”）。默认版权保留，**不能复制代码**；只能借鉴接口事实、代理排障结论、EPUB/分章思路。

## 5. 旁证：xvex1/xvexi（Android）

- 仓库**只有 README.md**（`git ls-tree` 仅 `README.md`），没有源码、没有 LICENSE。
- README 声称：书架封面网格、阅读进度同步；首页排行榜/猜你喜欢/最近更新/题材板块；分类浏览排序、无限加载；阅读器翻页动画/主题配色/OLED 纯黑/字号行高；网络诊断、错误日志复制、应用内更新、清理缓存（`xvexi/README.md:12-16`）。
- 明确“不登录、不抓取签名、不绕过付费墙”（`xvexi/README.md:42`），因此只能作为“游客阅读器 + 网络诊断”的功能旁证，不能作为登录/付费/接口实现参考。
- 无许可证 → 不可复用代码（且没有代码）。

## 6. 横向对比与对 iOS 的结论

### 6.1 接口覆盖对比（相对 Web BFF）

| 能力 | Android 实际调用 | Yomiru 实际调用 | 对 iOS v1 建议 |
|---|---|---|---|
| 登录/会话 | `auth-password-login-v1`、`auth-session-v1`、注册系列 | 同上 + `logout-v1`、`auth-reset-password-*` | 用登录 + `auth-session-v1`；注册/改密跳网页（按 map） |
| 首页 | `home-feed-v1`、`home-original/fanfic/epub/recent`、`book-rank-list-v1` | 同上 + `home-lightnovel-feed-v1`、`home-promo-v1` | 先按 map 的频道；`home-lightnovel`/`home-promo` 可作为补充分区 |
| 搜索 | `apk-search-taxonomy-v1`、`apk-search-result-v1` | 同上 + `apk-search-suggest-v1` | taxonomy 缓存 24h；结果 5min；备用只读代理 |
| 书籍/目录 | `get-book-detail`、`reader-bootstrap-v1`、`get-book-volumes`、`get-volume-chapters`、`get-chapter-detail` | 同上 + `get-chapter-paragraphs` | 详情/目录 30min 缓存；正文 7d |
| 正文 | `body_snapshot.body_text/body_html` | `body_html` 优先，`body_text` fallback；`get-chapter-paragraphs` 可用 | 以 `body_html` 为插图源，`paragraphs` 为段落顺序/偏移源 |
| 书架/历史 | `get-book-library-state`、`toggle-book-shelf`、`bookshelf-v1`、`history-v1`、`delete-book-history` | 同上 | 用显式 `action: add/remove`，不要依赖服务端默认翻转 |
| 进度 | `save-book-history` | `save-book-history` + `report-reading-progress` | 两者都接；前者位置、后者时长 |
| 阅读设置 | `save-my-reader-settings-v1` | ❌ 未调用 | 建议接；简繁三态仅本地，`traditional_chinese` 布尔单独映射 |
| 轻币解锁 | 无原生；跳网页 | `unlock-chapter` 原生 | v1 不做原生扣费，跳网页 + 返回刷新（更安全） |
| 评论/消息 | 只读评论 + 只读消息 | 读写评论 + 读写消息 | v1 不做（按 map out of scope） |
| EPUB | 单链接下载 | 批量 EPUB 3 | v1 不做（按 map out of scope） |
| TTS | — | 系统 TTS + Edge 在线 + 自定义 SSML | v1 不做；后续再评估 |

### 6.2 阅读器关键实现对比

| 维度 | lightnovel-android | Yomiru | iOS 原生建议 |
|---|---|---|---|
| 分页引擎 | Compose `TextMeasurer` 按行切页 | `TextPainter` line ranges，支持双栏 | TextKit 2 / CoreText `CTFramesetter`；不要用 SwiftUI `Text` 估算 |
| 默认模式 | 左右分页（`ReaderPreferencesStore.kt:28`） | 上下滚动（`store.dart:1365` `r_paged` 默认 false） | 按 map：默认左右分页 + 可选滚动 |
| 翻页 | 点击左右 30%、滑动 10% 宽；Pager 禁用户滚动 | PageView + 1/3 点击 + 72px overscroll 切章 | 自定义 pager + 手势；iOS 边缘返回要禁用 |
| 简繁 | opencc4j，转换显示模型 | flutter_open_chinese_convert，转换 HTML/结构化块 | OpenCC native（Apache-2.0），只转显示模型 |
| 插图 | `body_html` `<img>`，`[res]` 占位 | `body_html` `<img>`，`[res]` 删除 | `paragraphs` 顺序 + `body_html` `<img>` 队列（lnfdler 法） |
| 锁定 | `accessType/unlocked/coinPrice` + 网页解锁 | 同字段 + 原生 `unlock-chapter`（无确认） | 字段保留；v1 跳网页；任何扣费必须二次确认 |
| 进度 | 800ms 防抖 `save-book-history` | 60s `report-reading-progress` + 章节 `save-book-history` | 两者都接；本地 anchor 优先 |
| 页脚 | 电量 + 时间 + 本章页码 | 时间 + 可配置指示器（无电量） | iOS 用 `UIDevice` 电量/时间，注意安全区 |
| 缓存 | SQLite 96MiB + TTL + 备份排除 | SharedPreferences 8MiB + 50 章 + 无 TTL/无备份排除 | SQLite/GRDB + 96MiB LRU + TTL + 备份排除 |

### 6.3 Android Cronet vs iOS URLSession（原生实现必须重新验证）

| 维度 | Android（lightnovel-android） | iOS `URLSession`（建议/待验证） |
|---|---|---|
| HTTP/3 | 嵌入式 Cronet，`enableQuic(true)` + `addQuicHint` 三个域名（`CronetHttpTransport.kt:49-64`） | `URLSession` 可自动使用 HTTP/3（Alt-Svc），但没有手动 QUIC hint/协议切换 API；需实测站点是否发 Alt-Svc |
| 协议回退 | AUTO→HTTP2→HTTP1→AUTO，12s/路由（`CronetHttpTransport.kt:77-116`） | 系统自动选择 HTTP/2/1.1；超时用 `timeoutIntervalForRequest`（建议 15–20s） |
| 重试 | 仅连接类错误重试；写操作一次（`CronetHttpTransport.kt:199-216`） | `URLSession` 不自动重试；需自己实现幂等 GET/只读重试；写操作绝不重试 |
| 备用域名 | 只读路径可切 `api.lightnovel.fun/proxy/`；搜索只切 `pc-comment-proxy`（`LightNovelApi.kt:63-83`、`docs/NETWORK_CDN.md:11-17`） | 可复制同一策略；先验证 iOS 上这两个域名的 TLS/证书/响应 |
| DNS/CDN | 跟随系统 DNS，不固定 IP；旧静态 IP 导致 `net_error -101`（`docs/NETWORK_CDN.md:5-9`） | 同样跟随系统 DNS；不要 pin IP；Cloudflare 可能要求代理/VPN |
| 代理 | 代码无应用内代理；Cronet 是否跟随 Android 系统代理待验证 | `URLSession` 默认跟随系统代理/VPN；也可用 `connectionProxyDictionary` 做应用内代理（侧载可用） |
| 头 | `Origin`、`Referer`、`Accept-Language`、`Accept`（`CronetHttpTransport.kt:183-192`） | 同样需要；图片可能需要 `Referer`；`Accept-Language` 不能少（lnfdler 注释 `internal/lnfun/http.go:3-10`） |
| 连接复用 | Cronet 连接池 | `URLSession` 连接池；Yomiru 在 iOS 用 `Connection: close`（`lk_client.dart:89`），原生不必照抄，但要测 Cloudflare 空闲连接行为 |
| Cookie | Cronet 未显式用 Cookie，token 走 body | `URLSession` 默认 `HTTPCookieStorage` 可能带 cookie；建议 ephemeral 配置或清 cookie，避免和 `security_key` 混淆 |
| 后台下载 | Cronet 进程内；无后台 | `URLSessionConfiguration.background` 可后台下载（若未来做 EPUB）；API 请求不建议后台 session |
| 错误映射 | Cronet error message → 中文（`CronetHttpTransport.kt:199-216`） | `NSURLErrorDomain`（-1001 超时、-1003 DNS、-1004 连接拒绝、-1005 断网、-1200/1202 TLS 等）→ 中文；不要把所有错误都当 CDN |

### 6.4 许可证与可复用边界

| 仓库/资源 | 许可证 | 可复用 | 不能做 |
|---|---|---|---|
| `lightnovel-android` | MIT（`LICENSE:1-3`） | 翻译/改写代码、数据模型、解析/缓存/分页算法；保留版权与许可声明 | 移除版权声明；把站点正文/插图当 MIT 内容；用其商标 |
| `Yomiru` | MIT（`LICENSE:1-3`） | 同上；EPUB builder、TTS 架构、诊断设计可参考 | 直接分发未签名 IPA；把 Edge 非官方 TTS 当稳定服务；复制其 UI 素材 |
| `lnfdler` | **无 LICENSE**（仓库无 LICENSE 文件） | 只能借鉴事实/思路：代理顺序、Cloudflare 结论、paragraphs+body_html 配对、分章规则 | 复制代码/文档/资源；再分发 |
| `xvexi` | **无 LICENSE**（仅 README） | 只能参考功能清单 | 复制任何内容 |
| `opencc4j` / OpenCC 词典 | Apache-2.0（`lightnovel-android/app/src/main/assets/licenses/reader-conversion-notices.txt`） | 在 iOS 用 OpenCC 原生库；保留 NOTICE | 移除 Apache NOTICE |
| `flutter_open_chinese_convert` | MIT（pub.dev 0.9.0 LICENSE） | 仅 Flutter 参考 | 其打包的 OpenCC 数据仍需遵守 Apache-2.0 |
| 站点正文/插图/商标 | 不属于客户端代码许可 | 个人阅读缓存（按站点规则） | 批量抓取、分发、商用、绕过付费 |

### 6.5 「Android 已验证但 iOS 需重新验证」清单

> 说明：Android 的验证记录见 `lightnovel-android/README.md:133-145`；Yomiru 没有公开 iOS 真机验证记录。以下每项都必须在 iOS 真机/模拟器 + 真实网络下重新验证。

**A. 会话与安全**
1. Keychain 存取 `security_key`：iOS 用 `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`；验证卸载重装残留、设备锁定时启动、重签 team 后是否可读（对照 Android Keystore：`SessionStore.kt:34-111`）。
2. 启动 `auth-session-v1` 校验：Android 启动即校验（`LightNovelRepository.kt:59-74`）；Yomiru 未调用（`lk_api.dart:60-67` 无调用点）；iOS 必须验证过期 token 的首屏行为。
3. `logout-v1`：Yomiru 支持所有设备/本机（`lk_api.dart:69-82`）；Android 只本地清（`LightNovelRepository.kt:105-111`）。iOS 需验证服务端是否真的使 token 失效。
4. `security_key` 只放 JSON body，不用 Cookie/Authorization（`lnfdler/internal/lnfun/account.go:11-30`；`docs/IMPLEMENTATION_PLAN.md:27`）；iOS 需禁用/清理 `HTTPCookieStorage`。

**B. 传输与网络**
5. HTTP/3/QUIC：Android Cronet 有 QUIC hint；iOS `URLSession` 是否走 HTTP/3、是否被 Cloudflare 支持，需实测（`CronetHttpTransport.kt:49-64`）。
6. 超时：Android 12s/路由、Yomiru 30s、lnfdler 60s；iOS 建议 15–20s + 1 次只读重试，需用大陆网络实测（`CronetHttpTransport.kt:205-216`；`lk_client.dart:105`；`lnfun/http.go:50`）。
7. 备用域名：`api.lightnovel.fun/proxy/` 和 `pc-comment-proxy/` 在 iOS 的证书/TLS/响应；搜索备用只能用 `pc-comment-proxy`（`docs/NETWORK_CDN.md:11-17`）。
8. Cloudflare/代理：直连 IP 可能 TLS RST，必须允许系统代理/VPN（`lnfdler/README.md:85-93`；`docs/NETWORK_CDN.md:5-9`）；iOS 需验证 Wi-Fi 代理、VPN、TUN 三种路径。
9. 请求头：`Origin`、`Referer`、`Accept-Language`、`User-Agent` 是否被 iOS URLSession 原样发送；图片是否要求 `Referer`（`CronetHttpTransport.kt:183-192`；`internal/lnfun/http.go:3-10`）。
10. ATS/HTTPS：站点全 HTTPS；Info.plist 不要开 `NSAllowsArbitraryLoads`；`http://` 外链交 Safari（`Yomiru/ios/Runner/Info.plist` 无 ATS 例外；`lightnovel-android/app/src/main/AndroidManifest.xml:15` `usesCleartextTraffic=false`）。
11. 压缩：Android Cronet 开 Brotli（`CronetHttpTransport.kt:55`）；iOS `URLSession` 对 Brotli 支持需验证（可显式 `Accept-Encoding` 测试）。
12. 连接复用：Yomiru iOS `Connection: close`（`lk_client.dart:89`）是 workaround；原生 `URLSession` 连接池需验证 Cloudflare 长连接/空闲超时。

**C. 内容解析**
13. `body_snapshot.paragraphs` 是否存在：2026-12-26 实测 `get-chapter-detail`（book 11534/chapter 226147）返回 `paragraphs`（71 条，含 `block_type/first_line_indent`），但旧样本 `chapter-detail-light.json` 没有该字段；iOS 必须有 `body_html`/`body_text`/`render_preview` fallback（`.raw/curl/chapter-detail.json`（62 条）、`chapter-detail-light.json`；`lnfdler/internal/lnfun/api.go:229-283`；`Yomiru/lib/api/models.dart:1712-1724`）。
14. `[res]` 与 `<img>` 配对：`paragraphs` 的 image 块 text 是 `[res]ext:...[/res]`，`body_html` 有真实 `<img>`；按顺序配对（`internal/reader/fetch.go:256-299`；样本 `ch-324573.json`）。
15. 签名图片 URL：`api.lightnovel.fun/upload-files/...?m=...&t=...` 有 `m/t` 签名参数；iOS 需验证过期、Referer、缓存策略（`ch-324573.json` 的 `<img>`；`docs/IMPLEMENTATION_PLAN.md:30`）。
16. 图片尺寸：`body_html` 可能没有 width/height（只有 `style=max-width`）；iOS 需要从图片字节解析宽高比或占位重排（`Yomiru/lib/services/illustration_cache.dart:62-170`；`ReaderPagination.kt:120-140`）。
17. 权限字段：`locked` 不等于不可读；必须读 `access_type`、`unlocked`、`coin_price`；还要处理 `access_type=brave`（`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md:45-47`；`Yomiru/lib/api/book_access.dart:32-84`；`brave-chapter.json`）。
18. 空正文语义：`get-chapter-detail` 返回空 `body_text/body_html` 时，Android 映射为“没有权限访问该章节，或内容已删除”（`ReaderAccessPolicy.kt:1-15`）；iOS 不要显示“本章暂无正文”。

**D. 阅读器**
19. 分页引擎：iOS 用 TextKit 2/CoreText 重写；同一段文字在 PingFang/Noto、不同 Dynamic Type 下页数不同，必须真机对比（`ReaderPagination.kt:35-145`；`Yomiru/lib/reader/reader_typography.dart:1-120`）。
20. 简繁转换：OpenCC native 与 opencc4j/flutter 插件结果一致性；转换后段落/页码定位；不得改缓存原文和图片 URL（`ReaderChineseConverter.kt:10-42`；`reader_page.dart:2341-2430`）。
21. 首行缩进：站点 `body_html` 自带全角空格，Android 保留；Yomiru 在 `firstLineIndent=false` 时会剥掉；iOS 要明确“保留站点缩进 vs 设置统一缩进”（`structured_content.dart:1150-1190`；`ReaderContentParser.kt:42-60`）。
22. 翻页手势：iOS 边缘右滑返回 vs 横向翻页；点击 1/3 区域；双击返回退出；音量键仅 Android（`reader_page.dart:5940-5966`、`:7069-7095`、`:7109-7122`；`reader_volume_keys.dart:11-14`）。
23. 页脚：Android 电量/时间/页码（`ReaderStatusFooter.kt:54-159`）；iOS 用 `UIDevice` 电量 + 时间 + 本章页码；注意刘海/圆角/Dynamic Island 安全区。
24. 阅读设置同步：Android `save-my-reader-settings-v1`（`LightNovelRepository.kt:750-765`）；Yomiru 不调用；iOS 若接，需验证 `traditional_chinese` 布尔与三态简繁的冲突。

**E. 进度与缓存**
25. `save-book-history`：Android 800ms 防抖 + `last_position` + `read_finished`（`ReaderViewModel.kt:162-184`）；Yomiru 只在章节加载时上报（`reader_page.dart:2009-2016`）。iOS 建议页面变化防抖 + 退出/后台强制 flush。
26. `report-reading-progress`：Yomiru 60s/后台/退出上报，`source: 'android'` 需改（`reading_progress_reporter.dart:34-84`；`lk_api.dart:595-614`）；iOS 验证服务端接受 `source=ios`。
27. 本地 anchor：Android `paragraphIndex`（`ReaderPreferencesStore.kt:45-58`）；Yomiru `ReadingPosition` JSON（`store.dart:1516-1536`）；iOS 建议 blockIndex+offset+bodyVersion。
28. 缓存：TTL/LRU/96MiB 是 Android 实测（`docs/CACHE_AND_REFRESH_PLAN.md:54-65`；`SqliteCacheStore.kt:13`）；iOS 用 SQLite/GRDB，缓存目录排除 iCloud 备份，退出清 `user:*`。
29. 后台：iOS `scenePhase` 进入 background 时可能只有几秒；本地先写，再异步上报；不要依赖网络完成（`reader_page.dart:1488-1510` 是 Yomiru 的做法，但不足以保证完成）。

**F. 平台能力**
30. TTS：iOS 只有 Apple 系统语音；`AVSpeechSynthesizer` 不支持 SSML；文件合成是 WAV/PCM；后台播放需 `UIBackgroundModes audio` + `.playback/.spokenAudio`（`AppDelegate.swift:132-230`、`:259-345`、`:390-397`）。
31. EPUB：`UIDocumentPickerViewController` 导出；临时目录可能被清理；无后台下载（`AppDelegate.swift:22-66`；`epub_download_service.dart:1465-1495`）。v1 不做则仅记录。
32. IPA：未签名 IPA 必须重签；Keychain/team/bundle id 变化影响会话；个人侧载方案需另定（`.github/workflows/release.yml:113-160`、`:188`）。
33. 深链：Android app links 已验证（`lightnovel-android/README.md:9-18`）；iOS Universal Links 需要 AASA + Associated Domains，否则用自定义 scheme。
34. 字体：iOS 系统 PingFang；不要打包未授权字体；字号/字重/Dynamic Type 都要真机验证（`Yomiru/pubspec.yaml:43-46` 无自定义字体）。

## 7. 对 LK iOS v1 的具体建议

1. **网络层**：`URLSession` + `URLSessionConfiguration.ephemeral`（或自定义 cookie 清空）；`timeoutIntervalForRequest=15–20s`；只对 GET/只读 POST 做 1 次重试；写操作不重试；备用域只对已验证只读路径（先 `api.lightnovel.fun/pc-comment-proxy` 做搜索 fallback）；不固定 IP；允许系统代理/VPN；可加应用内代理开关（个人侧载）。
2. **会话**：Keychain 存 `security_key`（`AfterFirstUnlockThisDeviceOnly`）；启动调 `auth-session-v1`；收到 HTTP 401/业务 8 清会话并提示重新登录；退出调 `logout-v1`（若可用）或本地清；绝不存密码/验证码。
3. **缓存**：SQLite（GRDB/SQLite.swift）实现 `scope/key/payload/savedAt/lastAccess/bytes`；96 MiB LRU；TTL 按 Android 表；`user:{uid}` 隔离；退出清私有；缓存目录 `Caches` 或排除 iCloud 备份；章节正文 7 天。
4. **正文解析**：先读 `body_snapshot.paragraphs`（`block_type=paragraph/image`、`first_line_indent`、`paragraph_no`）；同时解析 `body_html` 的 `<p>`/`<img>`/`<a>`/`<ruby>`；图片按 paragraphs 顺序与 `<img>` 队列配对；无 `body_html` 才用 `body_text`，`[res]` 不直接展示。
5. **阅读器**：TextKit 2/CoreText 分页；默认左右翻页 + 可选滚动；点击左右 1/3；跨章按钮/滑动；页脚电量/时间/本章页码；阅读设置本地 + 可选服务端同步；简繁用 OpenCC native，三态本地，`traditional_chinese` 仅映射布尔。
6. **锁定章节**：读 `access_type/unlocked/coin_price`；v1 只做“显示价格 + 余额 + 前往官方网页解锁”，返回前台后刷新；任何情况下不在 App 内自动扣款；`access_type=brave` 显示“勇者权限”提示，不做答题（超出 v1）。
7. **进度**：本地 anchor（chapterId + blockIndex + offset + bodyVersion）优先；页面变化 800ms 防抖写本地；登录后 `save-book-history` 同步位置；`report-reading-progress` 仅在登录时按 60s/后台/退出上报，`source` 用 `ios`（待验证）。
8. **不要做**：整本 EPUB（v1 out of scope）、TTS、社区/私信写、评论写、原生轻币支付；这些可后续按 Yomiru 参考再做。
9. **可复用顺序**：先 Android 的 API/缓存/权限/进度设计，再 Yomiru 的 `LKChapter`/`LKChapterDetail` 兼容解析和 EPUB（后续）；lnfdler 只用于 paragraphs+body_html 配对和代理排障。
10. **验收基线**：以 `lightnovel-android/README.md:133-145` 的真机验证项为 Android 基线，按 §6.5 在 iOS 重跑；任何“Android 已验证”都不自动等于 iOS 已验证。

## 附录 A：复核样本与命令

- 2026-12-26 公开接口复核（只读、无登录）：
  - `POST https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-chapter-detail`，body `{"book_id":11534,"chapter_id":226147}`：`code=0`，`body_snapshot` 含 `body_text`、`body_html`、`paragraphs`（71 条，`block_type=paragraph`）。
  - `POST .../get-chapter-paragraphs`，同一 body：`code=0`，`paragraphs` 71 条，含 `paragraph_text/first_line_indent/render_hint`。
  - 项目内已有样本（前序研究）：`.scratch/lk-ios-client/research/.raw/curl/chapter-detail.json`（book 33224/chapter 324571，62 条 paragraphs）、`paragraphs.json`（同章 62 条）、`ch-324573.json`（830 段、1 个 image block）、`brave-chapter.json`（`access_type=brave`、`locked=1`、`unlocked=0`）、`epub.json`（EPUB feed + `content_route`）。
- 本次调研的临时 clone 已清理；项目 `.scratch/lk-ios-client/research/.raw/android-ref` 与 `.raw/yomiru-ref` 为同 commit 的参考 clone（前序研究留下），可用于复核；`lnfdler`/`xvexi` 可按文首 commit 重新 `git clone --depth 1`。
- 注意：`.scratch/lk-ios-client/research/.raw/` 下已有前序研究留下的 `android-ref`/`yomiru-ref`/`curl` 样本，本报告只读引用，未修改。
