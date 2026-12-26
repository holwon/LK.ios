# LK iOS 客户端 — Wayfinder 地图

## Destination

一份可直接开工的《LK iOS 客户端》开发规格：在个人侧载前提下，用 Swift + SwiftUI（iOS 26+、Liquid Glass）实现 Google Play Books 式阅读体验，全部数据来自 lightnovel.fun 的公开 Web BFF 接口。

## Notes

- 本次按推荐默认值推进（用户未在本次会话中逐项确认）：个人自用/侧载；v1 为阅读核心（登录、发现/排行/搜索、书籍详情/目录、阅读器、书架/历史）；iOS 26+；阅读器左右翻页 + 可选上下滚动；账号登录（注册/改密跳网页）；直连 BFF 并预留代理开关；已读章节缓存；保持全站内容。「套壳」暂按「原生 SwiftUI 界面 + 站点 Web BFF 数据」理解（待 07 与用户确认，排除 WKWebView 包壳）。若用户改选，先更新本节与 Destination。
- 设计约束：Swift 6 / SwiftUI；Liquid Glass（iOS 26+）；信息架构与交互参考 Google Play Books iOS 版；中文界面。
- 站点事实（2026-12-26 实测）：BFF 基址 `https://www.lightnovel.fun/api/pc-proxy/`；密码登录 `api/bff/auth-password-login-v1` 返回 `auth.security_key`；正文段落 `api/new-content-read/get-chapter-paragraphs`；内容层级为 Book → Volume → Chapter；官方仅有 Android 客户端；GitHub 有 `jiangyuyi/lightnovel-android` 与 `hesitation-snow/Yomiru` 可参考。
- 每个会话必读：`grilling`、`domain-modeling`；研究票用 `research`；原型票用 `prototype`；领域语言见根目录 `GLOSSARY.md`。
- 禁止：绕过登录/付费/验证码/风控；批量抓取；把 `security_key`、密码或正文提交到仓库。
- 工作目录：`/Users/holvony/Documents/projects/LK.ios`；使用本地 Markdown 追踪器（`.scratch/lk-ios-client/`）。
- 开发规格：[spec.md](spec.md)（`Status: ready-for-agent`，按 `to-spec` 模板；基于 6 份研究与推荐默认值，待 07–14 决策确认后定稿）。
- 实施票：`issues/16-*.md` 至 `issues/29-*.md`（`to-tickets` 垂直切片；frontier = 16 步行骨架）。

## Decisions so far

<!-- the index: one line per closed ticket, enough to judge relevance, then zoom the link for the detail the ticket holds -->

- [01 — 网页 BFF 接口与鉴权契约](issues/01-api-contract.md): 主 BFF `https://www.lightnovel.fun/api/pc-proxy`，全部 POST JSON、`{code:0,data}`；`security_key` 在 body 顶层；分页 0/1 起混用；`list/cards/items` 并存；章节需看 `access_type/coin_price/brave_required`。
- [02 — 现有第三方客户端实现与可复用经验](issues/02-existing-clients.md): `lightnovel-android`（MIT）是阅读核心最完整参考；`Yomiru` 是唯一 iOS 参考；锁定章需看 `access_type/unlocked/coin_price`；插图用 `paragraphs` + `body_html` 双源；iOS 不能照搬 Cronet。
- [03 — Google Play Books iOS 交互与视觉拆解](issues/03-play-books-ui.md): 三 Tab（Home/Library/Shop）；Library 过滤器 All/Unfinished/Finished/Downloaded + 网格/列表 + Shelves；阅读器点击中间呼出 chrome、左右翻页、底部进度滑杆、Aa 的 Text/Tone 两组设置；LK 映射为「发现/书架/我的」并省略 Shop/Audiobooks/笔记同步。
- [04 — iOS 26+ Liquid Glass SwiftUI 能力与组件映射](issues/04-liquid-glass.md): iOS 26.0+ 用 `Glass`/`.glassEffect`/`GlassEffectContainer`；系统 bar 自动玻璃，自定义玻璃只用于功能层；部署目标 26.0、Xcode 27.3；同屏玻璃簇 ≤2。
- [05 — 阅读器排版、分页与进度锚定技术](issues/05-reader-engineering.md): 分页用 CoreText 自定义、滚动用 TextKit 2、翻页 v1 用 `UIPageViewController(.scroll)`；`absolute_text_offset` 是 code point 偏移，Swift 侧需转 UTF-16；`reading_anchor.text` 与 `selection_text` 是两套坐标。
- [06 — 合规与分发可行性](issues/06-compliance-distribution.md): 个人侧载是唯一稳妥路径；TestFlight 外部与 App Store 在当前全站内容定位下不可行；App 名避开「轻之国度/LK」；无 EPUB/整本离线。

## Not yet specified

<!-- in-scope fog you can't ticket yet; graduates as the frontier advances -->

- 阅读器高级能力（TTS/听书、划线笔记、字典、全文搜索、分享卡片）——待阅读器交互（09）与工程选型（13）落定后再拆。
- 小组件、Live Activity、Handoff、iCloud 同步——待持久化方案（12）落定后评估。
- 应用图标、品牌命名、启动页与 App 内品牌露出——待分发与合规定位（07）落定。
- 阅读统计与年度报告——待数据模型（12）落定。

## Out of scope

<!-- see "Out of scope": work ruled beyond the destination; closed, never graduates -->

- App Store 上架与内容过滤整改（当前定位个人侧载；若将来要上架，另开 effort）。
- 修改或搭建站点后端、绕过登录/付费/验证码/风控、批量抓取或分发站点内容。
- Android 与 Web 客户端。
- 内容创作、作者中心、管理后台。
- v1 的社区与消息：动态流、书评/段评写操作、私信、关注、签到福利、消息中心。
- 整本离线下载与 EPUB 导出。
- iPad 专属布局、横屏双栏、多窗口（v1 仅 iPhone 竖屏）。
- 多语言 UI（v1 仅中文）。
