# LKS

[![iOS](https://github.com/holwon/LK.ios/actions/workflows/ios.yml/badge.svg)](https://github.com/holwon/LK.ios/actions/workflows/ios.yml)

轻之国度（lightnovel.fun）的非官方 iOS 阅读客户端，LKS 即 LK 的 iOS 端。Swift + SwiftUI，iOS 26+，Liquid Glass，交互参考 Google Play Books。数据来自站点公开 Web BFF 接口。

## 定位

个人自用/侧载，不公开分发 IPA，不上架 App Store。App 不内置内容、不提供轻币支付或章节解锁，轻币/勇者题章节引导到站点网页处理。

## 构建

要求：macOS、Xcode 26.6+、iOS 26+ 模拟器或真机、[XcodeGen](https://github.com/yonaskolb/XcodeGen)。

```bash
xcodegen generate
open LKS.xcodeproj
```

命令行验证：

```bash
./scripts/verify.sh              # 构建 + 单元测试 + 安装到模拟器
RUN_UI_TESTS=1 ./scripts/verify.sh
```

## CI 与安装包

工作流 [`.github/workflows/ios.yml`](.github/workflows/ios.yml) 使用 GitHub 托管的 `macos-26` 运行器与 Xcode 26.6：

- 推送到 `main` 或提交 PR：生成工程并运行单元测试（`LKSTests`）。
- 推送到 `main` 或手动触发：额外构建未签名 IPA，作为 Actions Artifact 上传（保留 30 天）。
- 推送 `v*` 标签（如 `git tag v1.0.0 && git push origin v1.0.0`）：构建未签名 IPA 并创建 GitHub Release，附带 `LKS-<版本>.ipa`。

未签名 IPA 需使用 AltStore / SideStore / Sideloadly / 爱思助手等工具，以自己的 Apple ID 重签后安装，系统要求 iOS 26.0 或更高版本。

### 真机安装（免费 7 天签名）

使用免费 Apple ID 的 Personal Team 可以直接把 App 安装到已连接的真机，签名有效期为 7 天：

1. 打开 Xcode，在 **Settings > Accounts** 登录自己的 Apple ID。
2. 打开 `LKS.xcodeproj`，选择 **LKS target > Signing & Capabilities**，勾选 **Automatically manage signing**，Team 选择 **Personal Team**。
3. 手机插线、解锁并信任此电脑后运行：

```bash
./scripts/install-device.sh
```

脚本会自动识别已连接的真机，使用自动签名以 Release 配置构建并安装；7 天到期前重新运行即可续签，App 数据通常保留。若有多台设备，可通过 `DEVICE_ID=<UDID>` 指定；也可用 `DEVELOPMENT_TEAM=<TeamID>` 直接传入团队 ID。免费个人团队同时最多安装 3 个自签 App，且不能使用 TestFlight 或上架 App Store。

## 功能

- 发现：热门 / 最近更新 / 原创 / 同人 / EPUB / 轻小说频道，周榜 / 日榜。
- 搜索：关键词 300ms 防抖、频道/标签筛选、搜索历史。
- 书籍详情：封面、作者、标签、简介、评分、其他版本、分卷目录、锁定标记。
- 阅读器：CoreText 分页 + 左右翻页，上下滚动模式，字号/行高/主题/内容宽度/简繁设置，跨章翻页。
- 进度：本地 800ms 防抖保存，站点 `reading-text-v1` 锚点恢复与登录同步。
- 书架/历史：登录同步，游客本地保存，过滤、网格/列表、长按移除。
- 书签：本地增删、Contents 列表、跳转。
- 缓存：章节与图片缓存、TTL、LRU、UID 隔离、离线阅读、缓存管理。
- 社区：作品评论、评分与评分列表、本卷评论、段评（段落角标与面板）、评论回复/点赞/删除/举报、表情、@ 提及、图片九宫格与全屏缩放。
- 用户与动态：用户主页（作品/动态/公开书架）、关注/粉丝列表、动态流与动态详情、发布/删除短动态、动态点赞/收藏/评论。
- 消息：消息中心六类通知（我的消息/回复我的/@ 我的/收到的赞/新粉丝/系统通知）、未读徽标、全部/分类已读、私信会话与发送。
- 我的：账号信息、关于、免责声明、缓存管理、退出登录。

## 架构

- `AppEnvironment` 组合根，注入 `APIClient`、会话、书架、进度、设置、缓存。
- `APIClient` 是网络边界，BFF 的 snake_case JSON 在 `Core/Networking` 解析为领域模型。
- 阅读器：`ReaderLayoutEngine` 纯函数分页；`ReaderViewModel` 负责章节、设置、进度与缓存。
- 本地存储：按 UID 隔离的 JSON 文件仓库，位于 Application Support / Caches，排除 iCloud 备份。
- 设计：三 Tab（发现 / 书架 / 我的）；系统 Liquid Glass；内容层不使用玻璃；社区内容与消息缓存仅存内存（公开内容 30 分钟、动态流 5 分钟、消息与私信 30 秒，私信不落盘）。
- 社区与消息：`Features/Community`、`Features/Dynamic`、`Features/UserProfile`、`Features/Messages`；评论读取优先走 `pc-comment-proxy` 并回退主 BFF；写操作与其余接口走主 BFF；`code: 8` 统一交给 `SessionManager` 清理会话并提示重新登录。

详细契约见 [docs/agents/ios-architecture.md](docs/agents/ios-architecture.md)。

## 目录

```text
LKS/App             入口与组合根
LKS/Core            领域、网络、持久化、设计系统、阅读引擎
LKS/Features        发现、搜索、详情、阅读器、书架、社区、动态、用户主页、消息、我的、登录
LKSTests            单元测试
LKSUITests          UI 测试
scripts               构建与截图脚本
.scratch             各版本 spec、研究、设计补充与实施票
```

## 限制

- 未使用真实账号验证登录成功路径与社区写接口（发表/回复/点赞/删除/评分/段评/举报/关注/私信/发布动态/图片上传）；这些写接口仅通过契约单元测试覆盖，发布前需用测试账号在真机或模拟器逐项手动验证。
- 匿名公开读接口已实测（书籍评论/评分、段评、书籍详情/章节段落、用户主页/书架/关注、动态流/详情/评论、表情与举报原因）；消息与私信接口需要登录，未用真实账号实测。
- 私信列表/消息分页默认按 0 起页发送，并根据响应 `page_info.cur`/`pagination` 自动适配 1 起页服务端（避免漏页或重复页）；真实账号验证时需复核。
- 真机安装、30 分钟连续阅读与 60k 字章节性能需在真机复验。
- BFF 接口可能改版；Cloudflare 或网络波动会导致请求失败，App 提供重试与缓存回退。
- 站点内容版权归站点与原作者，App 仅消费公开接口数据。
