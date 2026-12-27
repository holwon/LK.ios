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

## 功能

- 发现：热门 / 最近更新 / 原创 / 同人 / EPUB / 轻小说频道，周榜 / 日榜。
- 搜索：关键词 300ms 防抖、频道/标签筛选、搜索历史。
- 书籍详情：封面、作者、标签、简介、评分、其他版本、分卷目录、锁定标记。
- 阅读器：CoreText 分页 + 左右翻页，上下滚动模式，字号/行高/主题/内容宽度/简繁设置，跨章翻页。
- 进度：本地 800ms 防抖保存，站点 `reading-text-v1` 锚点恢复与登录同步。
- 书架/历史：登录同步，游客本地保存，过滤、网格/列表、长按移除。
- 书签：本地增删、Contents 列表、跳转。
- 缓存：章节与图片缓存、TTL、LRU、UID 隔离、离线阅读、缓存管理。
- 我的：账号信息、关于、免责声明、缓存管理、退出登录。

## 架构

- `AppEnvironment` 组合根，注入 `APIClient`、会话、书架、进度、设置、缓存。
- `APIClient` 是网络边界，BFF 的 snake_case JSON 在 `Core/Networking` 解析为领域模型。
- 阅读器：`ReaderLayoutEngine` 纯函数分页；`ReaderViewModel` 负责章节、设置、进度与缓存。
- 本地存储：按 UID 隔离的 JSON 文件仓库，位于 Application Support / Caches，排除 iCloud 备份。
- 设计：三 Tab（发现 / 书架 / 我的）；系统 Liquid Glass；内容层不使用玻璃。

详细契约见 [docs/agents/ios-architecture.md](docs/agents/ios-architecture.md)。

## 目录

```text
LKS/App             入口与组合根
LKS/Core            领域、网络、持久化、设计系统、阅读引擎
LKS/Features        发现、搜索、详情、阅读器、书架、我的、登录
LKSTests            单元测试
LKSUITests          UI 测试
scripts               构建与截图脚本
.scratch/lk-ios-client  spec、票与研究
```

## 限制

- 未使用真实账号验证登录成功路径；登录失败、会话恢复与状态机由单元测试覆盖。
- 真机安装、30 分钟连续阅读与 60k 字章节性能需在真机复验。
- BFF 接口可能改版；Cloudflare 或网络波动会导致请求失败，App 提供重试与缓存回退。
- 站点内容版权归站点与原作者，App 仅消费公开接口数据。
