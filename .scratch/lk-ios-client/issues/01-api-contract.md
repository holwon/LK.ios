# 01 — 网页 BFF 接口与鉴权契约

Type: research
Status: resolved
Blocked by:

## Question

为 v1 阅读核心确定一份经过实测的 lightnovel.fun Web BFF 接口契约：哪些接口可用、请求/响应字段是什么、鉴权与风控边界在哪里、哪些字段需要兼容处理？

必须覆盖：

- 基址与传输：`https://www.lightnovel.fun/api/pc-proxy/` 的路径拼接规则、请求方法、Content-Type、响应信封 `{code,data,message,t}`、错误码映射；是否存在需要签名的接口（网页端 `signRequests` 的条件）。
- 鉴权：`auth-password-login-v1`、`auth-session-v1`、`auth-email-*`、退出；`security_key` 的传递方式（body 字段 vs Authorization header）、有效期、失效表现；是否需要 Cookie/CSRF。
- v1 读接口：首页各频道、排行、搜索 taxonomy/result、书籍详情、分卷/章节、章节正文（`get-chapter-detail` / `get-chapter-paragraphs`）、阅读进度、书架、历史、阅读设置、书签；给出每个接口的最小请求与关键响应字段。
- 写接口（只记录契约，不实际调用）：加入/移出书架、保存进度、保存设置、添加/删除书签、章节解锁。
- 图片与静态资源：`body_html` 中签名图片 URL 的生成规则、域名、Referer 要求、缓存头。
- 风控与网络：Cloudflare/WAF、限流、超时、重试、CDN 域名、备用评论代理 `api.lightnovel.fun/pc-comment-proxy/`；大陆网络下的可用性。
- 内容字段兼容：`data.list/cards/items`、`pagination/page_info`、书籍 `alternate_versions`、章节 `locked/access_type/coin_price` 等历史字段。
- 列出「已实测」「仅从代码推断」「未知」三档，并给出可复现的 curl 示例（公开书籍 `book_id=33224`、`chapter_id=324571`；搜索关键词「剑」）。

产出：`.scratch/lk-ios-client/research/01-api-contract.md`，含接口表、示例 JSON（截断）、鉴权时序、错误码与风险清单。不要尝试登录真实账号、不要调用写接口、不要绕过付费/验证码。

## Answer

1. 主 BFF 为 `https://www.lightnovel.fun/api/pc-proxy`，路径拼接为「基址去尾斜杠 + `/api/...`」；所有现代接口均为 `POST application/json`，成功外层 `{code:0,data:{...},t:<Unix 秒>}`，业务错误通常仍是 HTTP 200（只有 `code` 非 0）。
2. 匿名读接口已实测可用且不需要 Cookie/Referer/User-Agent：首页热门/最近更新/原创/同人/EPUB/轻小说、`home-promo-v1`、`book-rank-list-v1`、`apk-search-taxonomy-v1`/`apk-search-result-v1`/`apk-search-suggest-v1`、`get-book-detail`、`get-book-volumes`、`get-volume-chapters`、`get-chapter-detail`、`get-chapter-paragraphs`、`reader-bootstrap-v1`、`get-book-comments`、`get-paragraph-comments`、`pc-error-code-list-v1`。
3. `security_key` 是请求体顶层字段，不是 `Authorization` header；登录 `auth-password-login-v1` 成功时从 `data.auth.security_key`/`data.auth.uid` 与 `data.user` 恢复会话（成功响应未实测，网页 JS + Android + Yomiru 三条代码路径一致）；无效登录实测 `code:1001`。
4. 会话恢复 `auth-session-v1`：游客/无效 key 返回 HTTP 200 + `code:0,data.logged_in:0`；其他鉴权接口在无效 key 下返回 `{"code":8}`（无 message）；客户端应以 `logged_in==0` 或 `code:8` 清理本地会话。网页把 key 存 localStorage + `lk_security_key` Cookie（30 天，SameSite=Lax），但 API 仍显式传 body；无 CSRF token。
5. 分页同时存在 `pagination` 与 `page_info`；请求页码基准不一致：`apk-search-result-v1`、`home-recent-updates-feed-v1`、`home-lightnovel-feed-v1` 为 0 起，`home-feed-v1`、`book-rank-list-v1`、`get-book-volumes`、`get-volume-chapters` 为 1 起；`page_info.cur` 始终是 1 起展示页。首页 `total` 会随 `pageSize` 变化（5→192、20→232、50→589），不要用于计算总页数。
6. 列表容器有 `list`/`cards`/`items`：首页 `cards` 是精简卡片（缺 `default_volume_id`/`default_chapter_id`/`read_state` 等），`list` 才是完整书籍对象；`modules` 是开关/计数字典，不是列表。
7. 章节访问控制已实测 `public`/`brave`/`coin` 三类：`brave` 的 `get-chapter-detail` 仍返回 `code:0` 但 `body_snapshot` 正文为空、`render_preview:[]`；`coin` 返回 `free_node` 比例预览（示例 `coin_price:20`、539/594 字），`get-chapter-paragraphs` 返回 `code:1000`「本章需要 20 轻币解锁」；不能只看 `locked`，必须结合 `access_type`/`coin_price`/`brave_required`。
8. 正文结构：`body_snapshot.body_text` 保留 `[res]ext:<hash>[/res]` 图片占位，`body_html` 已生成带签名参数的 `<img>`（`&amp;` 需反转义）；`body_snapshot.paragraphs` 由 `with_reader_metadata:0` 控制，`render_preview` 由 `with_render_preview:0` 控制；`get-chapter-paragraphs` 提供 `paragraph_hash`/offset/`selection_nodes` 与图片 `asset.source_url`，适合精确渲染与段落评论。
9. 图片域名主要为 `api.lightnovel.fun`、`res.lightnovel.fun`；URL 带 `?m=<token>&t=<Unix 秒>`，`t=8000000000` 为永久哨兵；实测无 Referer、去参数、篡改 `m`、过期 `t` 仍返回 200（当前未强制校验，但客户端必须原样使用服务端 URL，不能自行拼接）。
10. Cloudflare 前置，API `cache-control: no-store`，图片 30 天缓存；观测延迟 1.5–7.2 s，无 `x-ratelimit-*`/429；`https://api.lightnovel.fun/pc-comment-proxy` 可作公开读备用（评论/搜索/详情/首页/排行均实测），`https://api.lightnovel.fun/proxy` 对 `pageSize` 请求不兼容（`code:3`）。
11. 写接口（加入/移出书架、保存进度、保存设置、解锁、评论）只记录契约未调用；书签未发现服务端接口，参考实现为本地存储。网页端 `signRequests` 仅在 `baseUrl !== "/api/pc-proxy"` 时启用（HMAC-SHA256 + `platform:"pc"`/`client:"web"` 信封）；iOS v1 用 `/api/pc-proxy` 的未签名 Web 契约即可。
12. 详细接口表、错误码、分页矩阵、5 个 curl 示例、截断响应与风险清单见 [01-api-contract.md](../research/01-api-contract.md)。
