# 02 — 现有第三方客户端实现与可复用经验

Type: research
Status: resolved
Blocked by:

## Question

研究现有第三方 LK 客户端，提炼对 iOS 原生实现有直接价值的架构与踩坑结论：

- `jiangyuyi/lightnovel-android`（Kotlin/Compose，重点读 `README.md`、`docs/IMPLEMENTATION_PLAN.md`、`docs/NETWORK_CDN.md`、`docs/CACHE_AND_REFRESH_PLAN.md`、`docs/LOCKED_CHAPTER_DOWNLOAD_SHARE_PLAN.md`）
- `hesitation-snow/Yomiru`（Flutter，含 iOS 构建）
- `lllll081926i/lnfdler`（Go 桌面客户端）与 `xvex1/xvexi`（Android）可作为旁证

需要回答：

- 它们各自实现了哪些功能、调用了哪些接口、如何处理登录/会话/缓存/阅读进度。
- 阅读器的分页、简繁转换、插图（`body_html` / `[res]`）、锁定章节、EPUB 下载是怎么做的。
- 网络层如何应对 CDN/Cloudflare/超时/重试；有哪些已验证的备用域名或代理。
- iOS 端（Yomiru）有哪些平台特定问题：安全存储、后台、字体、翻页手势、TTS、IPA 分发。
- 许可证与可复用边界：哪些是通用思路可借鉴，哪些代码不能直接复制（MIT/Apache 等）。
- 列出「Android 已验证但 iOS 需重新验证」的差异清单。

产出：`.scratch/lk-ios-client/research/02-existing-clients.md`，按仓库分节，附文件路径/行号引用与结论。

## Answer

1. `jiangyuyi/lightnovel-android`（MIT，Kotlin/Compose，v1.9.0）是“阅读核心”最完整的参考：登录/注册、发现/排行/搜索、书籍/分卷/章节、分页+滚动、简繁、`body_html` 插图、书架、进度/设置同步、只读评论/消息均有实现；明确不做整本 EPUB 和原生轻币支付。
2. 它的 API 覆盖可作为 iOS v1 的接口底稿：`auth-password-login-v1`、`auth-session-v1`、`home-*-feed-v1`、`book-rank-list-v1`、`apk-search-*`、`get-book-detail`、`reader-bootstrap-v1`、`get-book-volumes`、`get-volume-chapters`、`get-chapter-detail`、`save-book-history`、`save-my-reader-settings-v1` 等；统一 `{code,data}` 信封，`code=0` 才成功。
3. 阅读器关键结论：`locked=true` 不等于不可读，必须保留 `access_type/unlocked/coin_price` 并由 `get-chapter-detail` 最终判定；Android 目录曾因 `clickable(enabled=!locked)` 误禁用，iOS 不要重犯；v1 的轻币章建议只做“显示价格/余额 + 跳官方网页解锁 + 返回刷新”。
4. 插图解析最稳的是 `body_snapshot.paragraphs`（`block_type=image` 的 text 是 `[res]ext:...[/res]`）与 `body_html` 的真实 `<img>` 按顺序配对（lnfdler 已验证）；Android 的 `body_html` 优先、`[res]` 占位 fallback 可作兜底；2026-12-26 实测 `get-chapter-detail` 同时返回 `body_text/body_html/paragraphs`。
5. 缓存/进度：Android 的 stale-while-revalidate + SQLite 96 MiB LRU + TTL（正文 7 天）+ `public/user:{uid}` 作用域 + 备份排除，可直接翻译为 iOS 方案；进度用 800 ms 防抖 `save-book-history`（`last_position`、`read_finished`），阅读设置 700 ms 防抖 `save-my-reader-settings-v1`。
6. `hesitation-snow/Yomiru`（MIT，Flutter，v1.7.0+15）是唯一带 iOS 构建的参考，但网络层是 Dart `http`/`dart:io` 而非原生 `URLSession`，且没有公开 iOS 真机验证记录；其发布为 `flutter build ios --release --no-codesign` 的未签名 IPA，必须用户自行重签。
7. Yomiru 阅读器结构：`TextPainter` line ranges + `PageView`（1/3 点击区、72px overscroll 切章、双击返回退出）、`flutter_open_chinese_convert`（OpenCC）、`body_html` 结构化解析、`unlock-chapter` 原生解锁（无二次确认，iOS 不应照搬）、TTS 用 AVSpeechSynthesizer（iOS 仅 Apple 引擎，文件合成 WAV）、EPUB 3 制作（卷选择/插图/ruby/暂停恢复）。
8. Yomiru 的 iOS 平台问题清单：Keychain 卸载残留与默认 accessibility、仅 `UIBackgroundModes=audio` 且无后台下载、无自定义字体（系统 PingFang）、iOS 边缘返回手势与横向翻页冲突、AVSpeechSynthesizer 不支持 SSML、未签名 IPA 重签、`source: 'android'` 硬编码、启动不校验 `auth-session-v1`、正文缓存未排除 iCloud 备份。
9. 网络层：Android 用嵌入式 Cronet + HTTP/3/QUIC hints、12 秒/路由超时、按 Chromium 错误码重试、只读接口备用域；iOS `URLSession` 没有等价 QUIC hint/协议切换，需重验超时、重试、代理、DNS/CDN、备用域；`api.lightnovel.fun/proxy/` 只适合已验证只读路径，搜索 fallback 只能走 `pc-comment-proxy`；lnfdler 独立验证了“直连 IP 可能 TLS RST、必须允许系统代理/VPN”。
10. 许可证边界：`lightnovel-android` 与 `Yomiru` 均 MIT，可翻译/改写并保留版权声明；`lnfdler` 与 `xvexi` 均无 LICENSE（默认保留所有权利），只能借鉴事实/思路，不能复制代码；站点正文/插图/商标不属于任何客户端代码许可证。
11. “Android 已验证但 iOS 需重新验证”清单已列 34 项，重点包括 Keychain/卸载残留、启动会话校验、`URLSession` HTTP/3/超时/重试/代理、`body_snapshot.paragraphs` 与 `body_html` 双源、`access_type/brave`、TextKit 分页、OpenCC、翻页手势 vs 边缘返回、后台 flush、缓存备份排除、TTS/EPUB/未签名 IPA/Universal Links。
12. 产出文件：[02-existing-clients.md](../research/02-existing-clients.md)（含按仓库分节的详细引用、功能矩阵、Cronet vs URLSession 对照、许可证表与 iOS 重验清单）。
