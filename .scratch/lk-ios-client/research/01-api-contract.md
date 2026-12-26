# 01 — 网页 BFF 接口与鉴权契约（实测版）

- 调研日期：2026-12-26（Asia/Shanghai）
- 目标站点：`https://www.lightnovel.fun`（Nuxt 应用）
- 主 BFF：`https://www.lightnovel.fun/api/pc-proxy`
- 一手来源：
  - 站点真实响应：本机 `curl` 实测（2026-12-26，经本地代理出口，Cloudflare `FRA` 节点）
  - 网页源码：Nuxt 生产 bundle（`/_nuxt/mx07f1to/*.js`），重点 `BEesFk3A.js`、`CUH7qn2B.js`、`B4aBT3x4.js`、`C6pB6atT.js`、`C5SabZBp.js`、`DlX2P2WG.js`、`CEonifri.js`、`_usv3eqD.js`、`DZH9AKAN.js`
  - 开源客户端：`jiangyuyi/lightnovel-android`（`docs/IMPLEMENTATION_PLAN.md`、`docs/NETWORK_CDN.md`、`LightNovelApi.kt`、`LightNovelRepository.kt`）、`hesitation-snow/Yomiru`（`lib/api/lk_client.dart`、`lk_api.dart`、`models.dart`）
- 约束：未登录真实账号；未调用加入书架、保存进度、发评论、解锁章节等写接口；未绕过付费/验证码；正文样例一律截断/省略，不在仓库保存正文、`security_key`、密码或 Cookie。

## 0. 结论速览

1. 所有现代接口均为 `POST application/json`；成功响应外层固定为 `{code:0,data:{...},t:<Unix 秒>}`，业务错误通常仍是 HTTP 200，只有 `code` 非 0。
2. 匿名读接口可用且不需要 Cookie/Referer/User-Agent：首页各频道、排行、搜索分类/结果/建议、书籍详情、分卷、章节列表、章节详情、章节段落、阅读入口、书籍评论、段落评论、错误码目录均已实测 `code=0`。
3. `security_key` 是请求体顶层字段，不是 `Authorization` header；登录 `auth-password-login-v1` 成功后从 `data.auth.security_key`/`data.auth.uid` 与 `data.user` 恢复会话（成功响应未实测，代码与开源实现一致）。
4. 会话恢复 `auth-session-v1`：游客/无效 key 返回 HTTP 200 + `code:0,data.logged_in:0`；其他需要登录的接口在无效 key 下返回 `{"code":8}`（无 message），客户端应清理本地会话并跳登录。
5. 分页存在 `pagination` 与 `page_info` 两套字段；请求页码基准因接口而异：搜索、最近更新、轻小说频道是 0 起，首页热门/排行/分卷/章节是 1 起；`page_info.cur` 永远是 1 起展示页。
6. 列表容器存在 `list`/`cards`/`items` 三种；首页 `cards` 是精简卡片（缺默认章节、阅读状态等），`list` 才是完整书籍对象；`modules` 是开关/计数字典，不是列表。
7. 章节访问控制已实测三类：`public`、`brave`、`coin`。`brave` 章节 `get-chapter-detail` 返回 `code:0` 但正文为空；`coin` 章节返回约 `free_node%` 的付费预览，`get-chapter-paragraphs` 返回 `code:1000` 与「本章需要 20 轻币解锁」。
8. 正文以 `body_snapshot.body_text`/`body_html`/`paragraphs` 为主；`body_text` 保留 `[res]ext:<hash>[/res]` 图片占位，`body_html` 已生成带签名参数的 `<img>`；`get-chapter-paragraphs` 额外给出 `paragraph_hash`、偏移、`selection_nodes` 与图片 `asset`。
9. 图片域名 `api.lightnovel.fun`、`res.lightnovel.fun`；URL 带 `?m=<token>&t=<Unix 秒>`，`t=8000000000` 为永久哨兵；实测无 Referer、去参数、篡改 `m`、过期 `t` 仍返回 200（当前未强制校验，客户端仍应原样使用服务端 URL）。
10. Cloudflare 前置，API `cache-control: no-store`，图片 30 天缓存；观测延迟 1.5–7.2 s，无 `x-ratelimit-*`/429；`api.lightnovel.fun/pc-comment-proxy` 可作公开读备用代理，`api.lightnovel.fun/proxy` 对 `pageSize` 请求不兼容。
11. 写接口（书架、进度、设置、解锁、评论）只记录契约，未实际调用；书签未发现服务端接口，参考实现为本地存储。
12. 完整接口表、错误码、分页矩阵、curl 示例与风险清单见本文；同目录的 `02-existing-clients.md` 提供客户端实现对照。

---

## 1. 基址、请求与响应信封

### 1.1 基址与路径拼接

| 基址 | 用途 | 实测结果 |
| --- | --- | --- |
| `https://www.lightnovel.fun/api/pc-proxy` | 主 Web BFF；网页与两个开源客户端都用它 | 全部读接口可用 |
| `https://api.lightnovel.fun/pc-comment-proxy` | 评论代理；网页在评论 API 中显式设置 `signRequests:false` | 评论、搜索、书籍详情、首页、排行均可用 |
| `https://api.lightnovel.fun/proxy` | 站点另一个 welfare 代理 | 对 `home-feed-v1`/`apk-search-result-v1` 返回 `code:3`、`pageSize` 校验错误，不能作为这些读接口的兼容备用 |
| `https://www.lightnovel.fun/api/...`（无 `/pc-proxy`） | 无前缀直连 | Nuxt 404 页面，必须带 `/api/pc-proxy` |

拼接规则：基址去掉末尾 `/`，再拼以 `/api/...` 开头的路径。例如：

```text
https://www.lightnovel.fun/api/pc-proxy + /api/bff/home-feed-v1
= https://www.lightnovel.fun/api/pc-proxy/api/bff/home-feed-v1
```

`reader-bootstrap-v1` 返回的 `content_route` 进一步说明站点路由意图（2026-12-26 实测）：

```json
{"content_scope":"global","storage_region":"overseas","read_route":"mainland_bff_proxy","write_route":"overseas_origin","requires_proxy":1,"resolved_by":"meta"}
```

即：读走大陆 BFF 代理，写走海外源站；iOS 客户端应把 BFF 代理作为默认读路径，并预留代理开关。

### 1.2 请求方法、Content-Type 与请求头

- 方法：**POST**。对 `home-feed-v1` 发 GET（无 body）得到 HTTP 200 + `code:3`（`pageSize` 校验错误），说明服务端不按 GET 语义处理；不要用 GET。
- `Content-Type: application/json` 为标准；`application/json; charset=utf-8` 也可以。
- 实测：不传 `Content-Type` 时，Nuxt 仍能解析 JSON body（`get-book-detail` 正常返回）；但 `application/x-www-form-urlencoded` 或 `text/plain` + JSON 字符串会被当成表单/文本，导致 `code:5001`（缺 `book_id`）。客户端应显式设置 JSON。
- `Origin`、`Referer`、`User-Agent` 在公开读接口中**不是必需**：去掉后 `get-book-detail` 仍返回 `code:0`。为减少风控差异，可带 `Origin: https://www.lightnovel.fun`、`Referer: https://www.lightnovel.fun/`、常规移动 UA。
- `OPTIONS` 预检返回 HTTP 405，且无 CORS 头；原生客户端不受影响，网页端依赖同源 `/api/pc-proxy`。
- 超时：网页 API 客户端硬编码 30 秒（`U=3e4`）；建议 iOS 读请求 30 秒，图片单独 30–60 秒。

### 1.3 响应信封

成功（绝大多数）：

```json
{"code":0,"data":{...},"t":1798287985}
```

- `t` 是 Unix 秒（实测 `1798287985` 对应 2026-12-26 20:26:25 +08:00），不是毫秒。
- 成功时通常没有 `message`；`data` 为对象。
- 网页解析器同时支持 `data` 和 `d` 两个字段；Android 在两者都不存在时会把根对象除 `code/message/msg/t` 外的字段当作数据。iOS 建议只认 `data`，并保留 `d` 兼容。

业务错误（HTTP 200）：

```json
{"code":8}
```

```json
{"code":3,"data":{"pageSize":["Page Size的值必须不小于1。"]},"t":1798288729}
```

```json
{"code":1000,"data":{"message":"没有权限访问或者内容已删除"},"message":"没有权限访问或者内容已删除","t":1798288739}
```

非信封错误：

- 非法 JSON：HTTP 400，Nuxt 原始错误 `{"error":true,"url":"...","statusCode":400,"statusMessage":"Bad Request","message":"Invalid JSON body"}`，不是 `{code,data}`；`content-type: application/json`。
- 未知路径：HTTP 500，`{"code":4,"message":"404"}`，`content-type: text/json;charset=utf-8`。

响应头（实测）：

- 成功/业务错误：`content-type: application/json; charset=UTF-8`、`cache-control: no-store, no-cache, must-revalidate`、`pragma: no-cache`、`server: cloudflare`、`cf-cache-status: DYNAMIC`。
- 图片：`content-type: image/jpeg`、`cache-control: public, max-age=2592000`、`cf-cache-status: HIT`（缓存命中时）。

### 1.4 错误码映射

完整目录可实测获取：`POST /api/bff/pc-error-code-list-v1`，body `{}`，返回 `data.version=1` 与 35 条 `{code,message,field,retryable,ui_hint}`。关键映射：

| code | message | field / ui_hint | 说明 |
| --- | --- | --- | --- |
| 0 | — | — | 成功 |
| -1 | 系统错误，请稍后重试 | retryable=1 / toast | 服务端异常 |
| 1 | 未知错误，请联系客服 | retryable=1 / toast | 未知 |
| 2 | 密码错误，请重新输入 | form | 登录密码错误 |
| 3 | 参数错误，请检查输入内容 | toast | `data` 内是按字段的错误数组，如 `pageSize` |
| 4 | 不支持此操作 | toast | 未知路由时实测 `{code:4,message:"404"}` |
| 5 | 操作受限，请稍后再试 | toast | 风控/频率 |
| 6 | 权限不足，无法执行此操作 | toast | 权限 |
| 7 | 验证码错误或已过期，请重新获取 | form | 邮箱注册/重置 |
| 8 | 访问被拒绝，请重新登录 | field=`security_key`, ui_hint=`login` | 未登录/会话失效；实测响应只有 `{"code":8}` |
| 9 | 网络错误，请检查网络连接 | retryable=1 / toast | 网络 |
| 20 | 数据保存失败，请稍后重试 | retryable=1 / toast | 写操作 |
| 21 | 数据读取失败，请稍后重试 | retryable=1 / toast | 读操作 |
| 30 / 31 | 缓存设置/读取失败 | retryable=1 / toast | 缓存 |
| 1000 | 展示后端返回的 message | toast | 实测用于「没有权限访问或者内容已删除」「本章需要 20 轻币解锁」 |
| 1001 | 用户不存在 | field=`uid` / toast | 假登录实测返回 `{"code":1001}` |
| 1006 / 1007 / 1009 / 1010 / 1011 / 1012 | 昵称/签名/手机号/密码校验 | form | 账号资料 |
| 101–113 | 文件类型/大小/上传/图片校验 | form/toast | 上传相关 |
| 5001 | （无 message） | — | **实测补充**：缺 `book_id`/`chapter_id`/`volume_id` 或非法 ID 时返回 `{"code":5001}`；不在 35 条目录中，按「内容不存在/参数缺失」处理 |

错误处理建议：

- 先看 HTTP 状态，再解析 body；只有 body 是 `{code,...}` 才走业务码。
- `code=8` 统一清会话、跳登录；不要显示空 message。
- `code=1000` 显示 `data.message` 或 `message`（两者通常相同）。
- `code=3` 可把 `data` 中的字段错误映射到表单；其他 code 用本地映射表。
- `code=5001` 按「内容不存在或已删除」处理，不重试。
- HTTP 5xx/超时只对幂等读请求做有限重试（建议 1–2 次，指数退避）；写操作不自动重试。

### 1.5 分页字段兼容

同一批接口同时返回两套分页对象（首页、搜索、排行、分卷、章节等）：

```json
"pagination":{"page":1,"page_size":20,"total":232,"page_count":12}
"page_info":{"count":232,"size":20,"cur":1,"prev":0,"next":2,"has_prev":0,"has_next":1,"model":0,"support_model":[0]}
```

- `pagination.page` / `page_info.cur`：1 起展示页。
- `pagination.page_size` / `page_info.size`：页大小。
- `pagination.total` / `page_info.count`：总数（但见首页异常）。
- `pagination.page_count`：总页数。
- `page_info.has_next` / `pagination` 无 `has_next`：下一页判断优先用 `page_info.has_next`；搜索另有顶层 `has_next`。
- `get-book-comments` 返回 `page_info`，`pagination:null`；`get-paragraph-comments` 返回 `page_info` 与 `has_more`。
- `pageSize` 实测上限 50：`home-feed-v1` 传 51 返回 `code:3` + `data.pageSize:["Page Size的值必须不大于50。"]`；`pageSize` 缺失或小于 1 返回 `Page Size的值必须不小于1。`。客户端统一 clamp 到 1–50。
- 网页解析器的兼容 fallback（`X` 函数）：列表 `items` → `list` → `cards`；页码 `page`/`current_page`/`cur_page`；页大小 `page_size`/`per_page`/`pageSize`；总数 `total`/`total_count`/`count`；页数 `page_count`/`total_page`/`page_total`；`has_next`/`has_more`/`hasMore`。iOS 模型建议保留这些别名。

**实测异常：首页 `home-feed-v1` 的 `total` 不稳定。** 同一游客、`channel:"hot"`、`page:1` 下：

| pageSize | `pagination.total` | `page_count` |
| --- | --- | --- |
| 5 | 192 | 39 |
| 10 | 192 | 20 |
| 20 | 232 | 12 |
| 30 | 352 | 12 |
| 50 | 589 | 12 |

相同 `pageSize=20` 连续三次均返回 232，说明不是随机波动，而是 `total` 随页大小变化。**不要用首页 `total` 计算真实总页数；用 `page_info.has_next` 或「本页返回条数」判断是否继续。**

---

## 2. 鉴权模型

### 2.1 `security_key` 是 body 字段，不是 header

证据（一手代码）：

- 网页 API 客户端 `BEesFk3A.js`：所有 `post` 请求把业务对象直接 JSON.stringify 为 body；登录后 `_usv3eqD.js` 的 `g()` 从 localStorage/cookie 取 `security_key`，调用方把它放进 body，例如 `auth-session-v1` 的 `{security_key:e}`。
- Android `LightNovelApi.kt` / `LightNovelRepository.kt`：`jsonBody("security_key" to key, ...)`；`LightNovelApi.post` 只设置 `Content-Type: application/json`，没有把 token 放 header。
- Yomiru `lk_client.dart`：`authed()` 明确 `b['security_key'] = session.securityKey`，再作为 JSON body 发送。
- 网页通用客户端只有在构造时传入 `e.token` 才会设置 `Authorization: Bearer ${e.token}`；LK 网页没有使用这个 token 机制，`security_key` 始终在 body。

**结论：`security_key` 是请求体顶层字段；不要放 `Authorization`、`X-*` header，也不要放 query。** 有效会话未实测（没有真实账号），但三条独立代码路径一致。

### 2.2 登录

```http
POST /api/bff/auth-password-login-v1
Content-Type: application/json

{"username":"<用户名或邮箱>","password":"<密码>"}
```

成功响应结构（代码推断，未实测成功）：

```json
{
  "code": 0,
  "data": {
    "auth": {"uid": 123, "security_key": "<key>", "login_type": "password"},
    "user": {"uid": 123, "nickname": "...", "avatar": "..."}
  },
  "t": 1798288000
}
```

- 网页 `CUH7qn2B.js` 的 `y()` 从 `data.auth.security_key`/`securityKey`/`token` 与 `data.auth.uid`/`data.uid` 解析；`user` 至少要有 `uid`、`nickname`、`avatar`，否则抛「Login response user is missing」。
- Android `parseAndSaveSession` 同样接受 `auth.security_key`/`securityKey`/`token` 与 `data.security_key` fallback。
- 实测错误：用明显不存在的用户名 `__probe_nonexistent_20261226__` + 假密码调用，HTTP 200 返回 `{"code":1001}`（用户不存在）；目录中 `code=2` 为密码错误。
- 未登录真实账号，因此登录成功、`login_type` 取值、`security_key` 长度/格式均**未实测**。

### 2.3 会话恢复与失效

```http
POST /api/bff/auth-session-v1
Content-Type: application/json

{"security_key":"<key>"}
```

实测游客/无效 key：

```json
{"code":0,"data":{"logged_in":0,"auth":{"uid":0,"security_key":"","login_type":""},"user":null,"request_id":"auth-session-20261226202722-c7b8b95e","server_time":"2026-12-26 20:27:22"},"t":1798288042}
```

- 游客/无效 key 不返回 `code:8`，而是 `code:0` + `logged_in:0`；客户端应把 `logged_in==0` 当作「未登录」，清本地 key。
- 有效会话预期返回 `logged_in:1` + `auth` + `user`（代码推断）。
- 对需要登录的接口，用无效 key 实测均返回 `{"code":8}`（HTTP 200）：
  - `bookshelf-v1`
  - `history-v1`
  - `book-reading-progress-v1`
  - `my-reader-settings-v1`
  - `get-book-library-state`
- Yomiru 还处理 HTTP 401：`if (resp.statusCode == 401) expireSessionIfCurrent(...)`；本次未观察到 401，通常业务层 200 + `code:8`。
- 网页把 key 存 localStorage + Cookie `lk_security_key`（`max-age=2592000` 即 30 天，`SameSite=Lax`）；Android 用加密偏好；Yomiru 内存/偏好。服务端 TTL 未知，网页 30 天只是客户端 Cookie 寿命。

### 2.4 Cookie、CSRF 与 CORS

- 公开读接口不需要 Cookie；本次所有读请求均未带 Cookie。
- 未在网页 JS 中发现 `csrf`/`xsrf` 字样；没有 CSRF token 头或字段。
- `OPTIONS` 预检返回 405，响应无 `Access-Control-Allow-Origin`；网页靠同源 `/api/pc-proxy` 工作，原生客户端无 CORS 限制。
- 网页的 `lk_security_key` Cookie 是否会被服务端作为 body 缺失时的 fallback，**未实测**；建议客户端始终显式传 body。

### 2.5 请求签名 `signRequests` 的真实条件

网页 API 客户端（`BEesFk3A.js`）的关键逻辑：

```js
R = e.signRequests ?? (isLive && baseUrl !== "/api/pc-proxy")
```

- 默认 `baseUrl` 是 `/api/pc-proxy`，生产网页的 `R` 为 **false**，即普通网页请求不签名。
- 只有当 `NUXT_PUBLIC_PC_API_BASE` 指向非 `/api/pc-proxy` 的直连地址，且 `signRequests` 未显式关闭时，才会签名。
- 签名算法（代码推断，未实测签名请求）：
  1. body 加 `client_scope:"pc"`，递归按 key 排序（数组保持顺序）；
  2. `ts = Math.floor(Date.now()/1000)`，`nonce = Math.random().toString(36).slice(2,14)`；
  3. 待签字符串 = `pathWithoutLeadingSlash + "\n" + "web" + "\n" + "pc" + "\n" + ts + "\n" + nonce + "\n" + JSON.stringify(sortedBody)`；
  4. `HMAC-SHA256(pcApiSignSecret, 待签字符串)` 转小写 hex；
  5. 发送 `{is_encrypted:0, platform:"pc", client:"web", ts, nonce, sign, gz:0, d:sortedBody}`。
- 评论代理创建时显式 `signRequests:false`。
- 网页后台 mock 诊断里出现 `platform=android, client=app, ts, nonce, sign, d.security_key`，说明原生 App 可能使用另一套 client 标识和签名 secret；secret 不在公开 JS 中。**iOS v1 使用 `/api/pc-proxy` 的未签名 Web 契约即可，不要尝试伪造签名。**

### 2.6 邮箱注册/重置/改密/退出（代码推断，未调用）

| 能力 | 方法/路径 | 请求体 |
| --- | --- | --- |
| 邮箱状态 | `POST /api/bff/auth-email-status-v1` | `{"email":"..."}` |
| 发送注册验证码 | `POST /api/bff/auth-email-register-captcha-send-v1` | `{"email":"..."}` |
| 邮箱注册 | `POST /api/bff/auth-email-register-v1` | `{"email","captcha","code","nickname","password"}`（网页把 `captcha` 与 `code` 都填同一个验证码） |
| 发送重置验证码 | `POST /api/bff/auth-reset-password-captcha-send-v1` | `{"email":"..."}` |
| 重置密码 | `POST /api/bff/auth-reset-password-v1` | `{"email","captcha","new_password"}` |
| 修改密码 | `POST /api/bff/settings-change-password-v1` | `{"security_key","password","new_password"}` |
| 退出 | `POST /api/bff/logout-v1` | `{"security_key"}`（Yomiru 使用；网页端只清本地，未调用服务端） |

实测 `auth-email-status-v1` 用不存在邮箱返回：

```json
{"code":0,"data":{"email":"probe-nonexistent-20261226@example.com","registered":0,"next_step":"register","account_scope":"lk","request_id":"auth-email-status-20261226203328-304160cc","server_time":"2026-12-26 20:33:28"},"t":1798288408}
```

### 2.7 鉴权时序

```text
App 启动
  │
  ├─ Keychain 无 security_key ──► 游客模式（公开读接口均可直接用）
  │
  └─ Keychain 有 security_key
        │
        ▼
  POST /api/bff/auth-session-v1  {security_key}
        │
        ├─ code:0, data.logged_in == 0 ──► 清除 Keychain；游客模式
        │
        └─ code:0, data.logged_in == 1 ──► 保存 auth.uid/auth.security_key/user；进入已登录
              │
              ▼
        任意鉴权接口返回 {"code":8}
              │
              └──► 清除 Keychain；跳登录（网页/Android/Yomiru 均按此语义处理）

登录（可选，v1 可先只做游客读 + 登录后书架/进度）
  POST /api/bff/auth-password-login-v1  {username,password}
        │
        ├─ code:0 ──► data.auth.security_key + data.auth.uid + data.user
        │             写入 Keychain（不要写日志/仓库）
        ├─ code:2 ──► 密码错误
        └─ code:1001 ──► 用户不存在

退出
  可选 POST /api/bff/logout-v1 {security_key}（Yomiru 调用；网页只清本地）
  然后清除 Keychain、内存缓存、阅读进度内存态
```

说明：`logged_in==1` 的成功响应、登录成功响应均为**代码推断**；游客/无效 key 与 `code:8` 为实测。

---

## 3. 接口表

> 状态定义：
> - **已实测**：2026-12-26 用 `curl` 实际请求，HTTP 200 且业务 `code=0`（或预期错误码）并检查了字段。
> - **代码推断**：来自网页 JS 或开源客户端源码，未实际调用（多为写接口/成功登录/登录后数据）。
> - **未知**：无一手证据。

### 3.1 公开读接口（主 BFF）

| 能力 | 方法 | 路径 | 关键参数 | 关键响应字段 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 首页热门 | POST | `/api/bff/home-feed-v1` | `channel:"hot"`, `page`(1 起), `pageSize`/`page_size`, `read_filter`, `status_filter`, `category_filter`, `sort`, `security_key?`, `sequence_id?` | `scene,channel,user_context,list,cards,pagination,page_info,filters,modules,request_id,server_time` | 已实测 |
| 首页最近更新 | POST | `/api/bff/home-recent-updates-feed-v1` | `page`(**0 起**), `pageSize`/`page_size` | 同上（`scene:"recent_updates"`） | 已实测 |
| 首页原创 | POST | `/api/bff/home-original-feed-v1` | `page`(1 起), `pageSize`/`page_size` | 同上（`scene:"original_books"`） | 已实测 |
| 首页同人 | POST | `/api/bff/home-fanfic-feed-v1` | `page`(1 起), `pageSize`/`page_size` | 同上（`scene:"fanfic_books"`） | 已实测 |
| 首页 EPUB | POST | `/api/bff/home-epub-feed-v1` | `page`(1 起), `pageSize`/`page_size` | 同上（`scene:"epub_books"`） | 已实测 |
| 首页轻小说 | POST | `/api/bff/home-lightnovel-feed-v1` | `page`(**0 起**), `pageSize`/`page_size` | 同上（`scene:"lightnovel_books"`） | 已实测 |
| 首页新书 | POST | `/api/bff/home-new-books-feed-v1` | `page`, `pageSize`/`page_size` | 同上（`scene:"new_books"`）；实测 page 0/1 返回同一页 | 部分实测 |
| 首页推荐 | POST | `/api/bff/home-promo-v1` | `page`, `pageSize`/`page_size` | `scene:"home_promo"`, `list`, `pagination`, `page_info` | 已实测 |
| 排行 | POST | `/api/bff/book-rank-list-v1` | `rank_scene`（`weekly_hot`/`daily_fresh`/`weekly_all`/`daily_all`/`weekly_fresh` 等）, `page`(1 起), `pageSize`/`page_size`, `security_key?` | `scene,snapshot{id,scene,window_start,window_end,generated_at,total_count,status},list,pagination,page_info` | 已实测 |
| 搜索分类 | POST | `/api/bff/apk-search-taxonomy-v1` | `{}` | `channels,tabs,tags,modules,scene,request_id,server_time` | 已实测 |
| 搜索 | POST | `/api/bff/apk-search-result-v1` | `q`, `page`(**0 起**), `pageSize`, `sort`, `primary_tag`, `channel_code`, `work_type`, `preset`, `filters` | `scene,list,total,has_next,pagination,page_info,filter_snapshot,available_primary_tags` | 已实测 |
| 搜索建议 | POST | `/api/bff/apk-search-suggest-v1` | `q`, `limit` | `scene,keyword,list[{title,tag_id,alias,jump_type,jump_value,match_mode,heat}]` | 已实测 |
| 书籍详情 | POST | `/api/new-content-read/get-book-detail` | `book_id`, `with_volumes`(0/1；默认 1), `security_key?`, `admin_preview?` | 书籍字段 + `volumes`/`volumes_loaded` + `alternate_versions` | 已实测 |
| 分卷列表 | POST | `/api/new-content-read/get-book-volumes` | `book_id`, `page`(1 起), `pageSize`（必填，≤50） | `book_id,title,author_name,alternate_version_count,alternate_versions,list,pagination,page_info` | 已实测 |
| 分卷章节 | POST | `/api/new-content-read/get-volume-chapters` | `volume_id`（必填；`book_id` 可省）, `page`(1 起), `pageSize`（必填，≤50） | `book_id,book_title,volume_id,title,chapter_count,list,pagination,page_info` | 已实测 |
| 章节详情 | POST | `/api/new-content-read/get-chapter-detail` | `chapter_id`（必填；`book_id` 可省）, `with_render_preview`(0/1), `with_reader_metadata`(0/1), `security_key?` | `chapter_id,book_id,book_title,volume_id,chapter_no,title,access_type,locked,unlocked,coin_price,coin_allowed,coin_chapter,coin_list_price,brave_required,brave_allowed,free_node,word_count,body_snapshot,render_preview,navigation,poster_user` | 已实测 |
| 章节段落 | POST | `/api/new-content-read/get-chapter-paragraphs` | `chapter_id`（必填；`book_id` 可省）, `security_key?` | `chapter_id,book_id,chapter_no,body_version,selection_body_version,selection_char_count,selection_contract_status,selection_text,paragraphs,selection_nodes` | 已实测 |
| 阅读入口 | POST | `/api/bff/reader-bootstrap-v1` | `book_id`, `security_key?` | `viewer,book,book_summary,book_stats,read_target,effective_read_target,library_state,default_volume,progressive_endpoints` | 已实测（游客） |
| 阅读进度 | POST | `/api/bff/book-reading-progress-v1` | `security_key`, `book_id` | `progress_by_chapter_id`/`chapter_progress_map`, `list`/`chapters`, `summary` | 代码推断（游客 code 8） |
| 我的书架 | POST | `/api/bff/bookshelf-v1` | `security_key`, `page`, `pageSize` | `list`, `pagination`, `page_info` | 代码推断（游客 code 8） |
| 阅读历史 | POST | `/api/bff/history-v1` | `security_key`, `page`, `pageSize` | `list`, `pagination`, `page_info` | 代码推断（游客 code 8） |
| 阅读设置读取 | POST | `/api/bff/my-reader-settings-v1` | `security_key` | `font_size,line_height,theme,traditional_chinese`（+ `content_width`） | 代码推断（游客 code 8） |
| 书架状态 | POST | `/api/new-content-read/get-book-library-state` | `security_key`, `book_id` | `in_shelf`, `history{volume_id,chapter_id,last_position,progress_percent,last_read_at}` | 代码推断（游客 code 8） |
| 书籍评论 | POST | `/api/new-content-read/get-book-comments` | `book_id`, `volume_id?`, `chapter_id?`, `view?`(`rating` 时), `page`, `pageSize`, `comment_sort`, `rating_filter`, `include_user_interactions`, `security_key?` | `book_id,comment_id,mode,view,page,page_size,storage_ready,comment_target,list,hots,root_comment,page_info,viewer` | 已实测（公开） |
| 段落评论 | POST | `/api/new-content-read/get-paragraph-comments` | `book_id`, `chapter_id`, `body_version`, `paragraph_no`, `paragraph_hash`, `page`, `pageSize` | `book_id,chapter_id,body_version,paragraph_no,paragraph_hash,paragraph_excerpt,comment_count,list,page_info,viewer` | 已实测（公开） |
| 错误码目录 | POST | `/api/bff/pc-error-code-list-v1` | `{}` | `version,list[{code,message,field,retryable,ui_hint}]` | 已实测 |

### 3.2 鉴权接口

| 能力 | 方法 | 路径 | 关键参数 | 关键响应字段 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 密码登录 | POST | `/api/bff/auth-password-login-v1` | `username`, `password` | `auth{uid,security_key,login_type}`, `user{uid,nickname,avatar,...}` | 部分实测（错误 1001）/成功代码推断 |
| 会话恢复 | POST | `/api/bff/auth-session-v1` | `security_key` | `logged_in`, `auth`, `user`, `request_id`, `server_time` | 已实测（游客/无效） |
| 邮箱状态 | POST | `/api/bff/auth-email-status-v1` | `email` | `email,registered,next_step,account_scope` | 已实测 |
| 发送注册验证码 | POST | `/api/bff/auth-email-register-captcha-send-v1` | `email` | `code` | 代码推断（未调用） |
| 邮箱注册 | POST | `/api/bff/auth-email-register-v1` | `email,captcha,code,nickname,password` | `auth`, `user` | 代码推断（未调用） |
| 发送重置验证码 | POST | `/api/bff/auth-reset-password-captcha-send-v1` | `email` | `code` | 代码推断（未调用） |
| 重置密码 | POST | `/api/bff/auth-reset-password-v1` | `email,captcha,new_password` | `code` | 代码推断（未调用） |
| 修改密码 | POST | `/api/bff/settings-change-password-v1` | `security_key,password,new_password` | `code` | 代码推断（未调用） |
| 退出 | POST | `/api/bff/logout-v1` | `security_key` | `code` | 代码推断/未知（网页不调用，Yomiru 调用） |

### 3.3 写接口（仅契约，未调用）

| 能力 | 方法 | 路径 | 关键参数 | 关键响应字段 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 加入/移出书架 | POST | `/api/new-content-read/toggle-book-shelf` | `security_key`, `book_id`, `action:"add"\|"remove"`, `source:"pc_web"\|"android"` | `code` | 代码推断，未调用 |
| 删除书架条目 | POST | `/api/new-content-read/delete-book-shelf` | `security_key`, `book_id`, `source` | `code` | 代码推断，未调用 |
| 保存阅读进度 | POST | `/api/new-content-read/save-book-history` | `security_key`, `book_id`, `volume_id?`, `chapter_id?`, `progress_percent?`, `last_position?`, `read_finished?`, `resume_protocol?`, `coordinate_version?`, `body_version?`, `text_sha256?`, `absolute_text_offset?`, `client_updated_at?`, `settings_hash?` | `code`；可选 `resume_result{applied,reason,updated_at}` | 代码推断，未调用 |
| 上报阅读时长 | POST | `/api/new-content-read/report-reading-progress` | `security_key`, `book_id`, `volume_id`, `chapter_id`, `progress_percent`, `read_duration_seconds`, `active_seconds_delta`, `source` | `code` | 代码推断，未调用 |
| 删除阅读历史 | POST | `/api/new-content-read/delete-book-history` | `security_key`, `book_id` | `code` | 代码推断，未调用 |
| 保存阅读设置 | POST | `/api/bff/save-my-reader-settings-v1` | `security_key`, `font_size`, `line_height`, `theme`(`white\|paper\|gray\|dark`), `page_mode`, `traditional_chinese`(0/1), `updated_at`(Unix 秒) | `font_size,line_height,theme,traditional_chinese` | 代码推断，未调用 |
| 解锁章节 | POST | `/api/new-content-read/unlock-chapter` | `security_key`, `chapter_id` | `code` | 代码推断，未调用 |
| 发布书评 | POST | `/api/discuss/publish-book-comment` | `security_key`, `scope:"book"\|"volume"`, `book_id`, `volume_id`, `chapter_id`, `root_comment_id`, `reply_comment_id`, `content`, `rating_stars`, `read_duration_seconds`, `media_json?` | `code` | 代码推断，未调用 |
| 点赞书评 | POST | `/api/discuss/like-book-comment` | `security_key`, `book_id`, `volume_id?`, `chapter_id?`, `comment_id`, `root_comment_id`, `act:"like"\|"unlike"` | `code` | 代码推断，未调用 |
| 发布段落评论 | POST | `/api/new-content-read/publish-paragraph-comment` | `security_key`, `book_id`, `chapter_id`, `body_version`, `paragraph_no`, `paragraph_hash`, `paragraph_excerpt`, `content`, `mention_uids` | `code` | 代码推断，未调用 |
| 段落评论点赞 | POST | `/api/new-content-read/toggle-paragraph-comment-vote` | `security_key`, `book_id`, `chapter_id`, `body_version`, `paragraph_no`, `paragraph_hash`, `comment_id`, `act:"like"\|"unlike"`, `reply_comment_id:0` | `code` | 代码推断，未调用 |
| 删除段落评论 | POST | `/api/new-content-read/delete-paragraph-comment` | `security_key`, `book_id`, `chapter_id`, `body_version`, `paragraph_no`, `paragraph_hash`, `comment_id`, `reply_comment_id` | `code` | 代码推断，未调用 |
| 书签 | — | **未发现服务端接口** | — | 参考实现 `reader_bookmarks.dart` 用本地 SharedPreferences 按 `uid/book/chapter` 存储 | 未知/本地 |

### 3.4 静态资源

| 能力 | 方法 | 路径 | 关键参数 | 关键响应 | 状态 |
| --- | --- | --- | --- | --- | --- |
| 封面/横幅/章节插图/头像 | GET | `cover_url`/`banner_url`/`body_html` 中的 `<img src>`；域名 `api.lightnovel.fun`、`res.lightnovel.fun` | `m`、`t` 查询参数（服务端生成） | `image/jpeg` 等；`cache-control: public, max-age=2592000` | 已实测 |
| EPUB 下载 | GET | `epub_download_url`（相对路径，如 `/downloads/<file>.epub`，拼 `https://www.lightnovel.fun`） | — | `application/epub+zip`；支持 `Range: bytes=0-15` 返回 206；示例文件 6,086,044 bytes | 已实测 |
| 评论/表情静态资源 | GET | `api.lightnovel.fun/static/...`、`static.lightnovel.fun`、`stage.lightnovel.fun`（网页 JS 允许列表） | — | 图片 | 代码推断/部分实测 |

---

## 4. 关键字段与兼容处理

### 4.1 书籍字段

实测书籍对象（首页 `list` / 搜索 / 排行 / 书籍详情）关键字段：

| 字段 | 类型/示例 | 说明 |
| --- | --- | --- |
| `book_id` | int，`33224` | 书籍主键；章节详情响应里的 `book_id` 可能与请求不同（见 4.2） |
| `source_series_id` | int | 旧库系列 ID |
| `title` | string | 书名 |
| `author_name` | string | 作者 |
| `illustrator_name` | string | 插画作者，可能为空 |
| `cover_url` | string | 签名图片 URL，见第 5 节 |
| `banner_url` | string | 横幅图，可能为空 |
| `summary` / `summary_short` | string | 简介；列表常给 `summary_short`，详情给 `summary` |
| `word_count` | int | 总字数 |
| `volume_count` | int | 分卷数 |
| `chapter_count` | int | 章节数（可能含未发布/锁定章节） |
| `default_volume_id` / `default_chapter_id` | int | 默认阅读起点 |
| `serial_status` | string，`"serializing"` | 详情返回；列表项可能为 `null` |
| `is_completed` | 0/1 | 详情返回；列表项可能为 `null` |
| `status` | int，`1` | 站点状态 |
| `work_type` | object，`{"code":"lightnovel","text":"轻小说"}` | 值含 `lightnovel`/`original`/`fanfic`/`epub` |
| `content_scope` | string，`"global"` | 内容范围 |
| `content_route` | object | 见 1.1，读走 BFF 代理 |
| `rating_score` / `rating_score_10` / `rating_stars_average` | number | 评分 |
| `tags` / `visible_tags` | array | 标签 |
| `alternate_version_count` | int | 同书其他版本数 |
| `alternate_versions` | array | 版本数组；元素是完整书籍对象 + `is_current_version`；可为空；版本 `work_type` 可不同（如 lightnovel vs epub） |
| `volumes` / `volumes_loaded` | array / 0/1 | 仅 `with_volumes` 非 0 时返回；默认 1，显式 `with_volumes:0` 可减小响应 |
| `read_state` | object | `{is_readable,reason_code,message,default_volume_id,default_chapter_id,volume_count,published_chapter_count,has_body}` |
| `discovery_flags` | object | `{hot,new,updated}` |
| `poster_user` / `poster_users` | object/array | 发布者/上传者信息，含 `uid,nickname,avatar_url,followed,followers,...` |
| `compat` / `compat_enabled` | object / 0/1 | 旧库兼容字段 |
| `payload_mode` | string，`"list"`/`"rank"` | 响应载荷模式 |
| `epub_ready` / `epub_download_url` | 0/1 / string | EPUB 可下载标记与相对路径 |

实测 `alternate_versions` 样例（书籍 18822）：

```json
{"book_id":18822,"title":"寢取魔法使的冒險","alternate_version_count":1,"alternate_versions":[{"book_id":361,"title":"寢取魔法使的冒險","author_name":"まじかり","is_current_version":0,"work_type":{"code":"epub","text":"EPUB"},"status":1,"volume_count":16,"chapter_count":16,"cover_url":"https://api.lightnovel.fun/upload-files/images/250515/7278d3a3a4ff597144547c111b69f30a.jpg?m=vu5JK4LclZ2ZBeMXU4ApdA&t=8000000000"}]}
```

兼容建议：`alternate_versions` 可能为空、可能指向不同 `work_type` 的版本；切换版本后应重新获取书籍详情/分卷/章节，不要复用旧 `book_id` 的目录缓存。

### 4.2 章节访问控制：`locked` / `access_type` / `coin_price`

实测三类章节（同一套接口）：

| 类型 | `access_type` | `locked` | `unlocked` | `coin_price` | `brave_required` | 正文表现 |
| --- | --- | --- | --- | --- | --- | --- |
| 公开 | `public` | 0 | 1 | 0 | 0 | `body_snapshot.body_text/body_html` 完整；`get-chapter-paragraphs` 正常 |
| 勇者题锁 | `brave` | 1 | 0 | 0 | 1 | `get-chapter-detail` 仍 `code:0`，但 `body_snapshot.body_text/body_html` 为空、`render_preview:[]`；`get-chapter-paragraphs` 返回 `code:1000`「没有权限访问或者内容已删除」 |
| 轻币 | `coin` | 1 | 0 | 20（示例） | 0 | `get-chapter-detail` 返回 `free_node:90` 的付费预览（示例 539/594 字），`render_preview.source:"paid_preview"`；`get-chapter-paragraphs` 返回 `code:1000`「本章需要 20 轻币解锁」 |

实测样例（书籍 18822，章节 249263，brave）：

```json
{"code":0,"data":{"chapter_id":249263,"book_id":18822,"title":"卷首信息","access_type":"brave","locked":1,"unlocked":0,"coin_price":0,"brave_required":1,"brave_allowed":0,"free_node":100,"word_count":587,"body_snapshot":{"body_text_len":0,"body_html_len":0},"render_preview":[]}}
```

实测样例（章节 261248，coin；请求 `book_id=11534`，响应 `book_id=436`）：

```json
{"code":0,"data":{"chapter_id":261248,"book_id":436,"book_title":"才女的侍从[EPUB]","volume_id":24159,"chapter_no":1,"title":"[坂石游作]才女的侍从 01 ...","access_type":"coin","locked":1,"unlocked":0,"coin_price":20,"coin_allowed":0,"coin_chapter":1,"coin_list_price":20,"brave_required":0,"brave_allowed":1,"free_node":90,"word_count":594,"body_snapshot":{"body_text_len":539,"body_html_len":1544},"render_preview":{"source":"paid_preview"}}}
```

关键结论：

- `locked=1` 不等于「完全不可读」，也不等于「目录不能点」。必须结合 `access_type`、`coin_price`、`brave_required`、`unlocked` 和 `body_snapshot` 是否为空。
- 章节详情是最终访问判定；目录里的 `locked` 只作为 UI 提示。
- 请求 `book_id` 与响应 `book_id` 可能不同（章节属于同书的其他版本/旧库 shell）；以响应 `book_id` 为准做缓存与进度上报。
- `coin_allowed` 在游客为 0，登录后可能为 1；`coin_chapter`/`coin_list_price` 是付费相关字段。
- 其他 `access_type` 值未在公开样本中出现，按未知处理，默认不崩溃。

### 4.3 正文结构：`body_text` / `body_html` / `paragraphs`

`get-chapter-detail` 的 `body_snapshot` 实测字段：

```json
{
  "body_version": 2,
  "char_count": 1898,
  "checksum": "f7c7c85ee719c1279b88fbaed97103a137aac11600b0d6140323c89d22786b87",
  "body_text": "<正文省略>",
  "body_html": "<p class=\"ln-paragraph\">...</p>",
  "paragraphs": [{"paragraph_no":1,"block_type":"paragraph","text":"...","first_line_indent":0}],
  "indent_paragraph_nos": [],
  "reading_anchor": "...",
  "selection_body_version": 2,
  "selection_char_count": 1959,
  "selection_text": "<正文省略>",
  "updated_at": "..."
}
```

- `body_text`：纯文本；图片位置保留旧式 `[res]ext:<hash>[/res]` 占位（实测章节 324572 有 3 个）。
- `body_html`：已转换的 HTML；图片为 `<img src="https://api.lightnovel.fun/upload-files/images/...?m=...&amp;t=...">`。注意 `&amp;` 需在客户端反转义。
- `body_snapshot.paragraphs`：由 `with_reader_metadata:0` 控制；传 0 时该数组为空，不传时返回 62 段（章节 324571 实测）。元素字段 `paragraph_no`、`block_type`（`paragraph`/`image`）、`text`、`first_line_indent`。`block_type=image` 时 `text` 是 `[res]ext:...[/res]`（实测章节 324572 的图片段）。
- `render_preview`：由 `with_render_preview:0` 控制；公开章节为对象 `{"source":"body_snapshot","body_text":"...","body_html":"..."}`；轻币章节为 `{"source":"paid_preview",...}`。
- `get-chapter-detail` 传 `with_render_preview:0` + `with_reader_metadata:0` 时，`body_snapshot.paragraphs` 为空、`render_preview` 为空，但 `body_text`/`body_html` 仍在；适合只需要正文、不需要段落评论元数据的场景（响应从 53 KB 降到 28 KB 左右）。只传 `with_render_preview:0` 时保留 62 段但去掉 `render_preview`（约 39 KB）；只传 `with_reader_metadata:0` 时去掉段落但保留 `render_preview`（约 43 KB）。
- `navigation.prev_chapter` / `next_chapter`：中间章节为对象；首章 `prev_chapter:[]`，末章 `next_chapter:[]`。客户端要同时兼容对象和空数组（Yomiru 还兼容单元素数组）。
- `body_version`/`checksum`/`selection_body_version` 可用于正文缓存 key 与段落评论校验。

`get-chapter-paragraphs` 实测字段：

```json
{
  "chapter_id": 324571,
  "book_id": 33224,
  "chapter_no": 2,
  "body_version": 2,
  "selection_body_version": 2,
  "selection_char_count": 1959,
  "selection_contract_status": "matched",
  "paragraphs": [
    {"paragraph_no":1,"paragraph_hash":"4473...","paragraph_text":"...","paragraph_excerpt":"...","first_line_indent":1,"render_hint":{"first_line_indent":1},"start_offset":0,"end_offset":18,"comment_count":0}
  ],
  "selection_nodes": [
    {"node_no":1,"node_type":"paragraph","selectable":1,"selection_start_offset":0,"selection_end_offset":18,"selection_hash":"4473...","first_line_indent":1,"render":{"render_rule_version":"2026-11-24-legacy-paragraph-boundaries-v15","block_spacing_before":0,"block_spacing_after":12,"text_indent_em":2},"block_id":121051584,"asset_id":0,"asset_key":"","asset":null,"text_content":"...","comment_count":0}
  ]
}
```

- `paragraphs[]` 适合评论/划线：有 `paragraph_no`、`paragraph_hash`、`start_offset`/`end_offset`、`comment_count`。
- `selection_nodes[]` 适合精确渲染：`node_type` 为 `paragraph` 或 `image`；图片节点有 `asset.source_url`/`asset.stored_url`/`asset.legacy_res_key`，可直接映射 `body_text` 的 `[res]ext:<hash>[/res]`。
- 实测章节 324572 有 633 个段落 + 3 个图片节点，响应约 1,079,405 bytes；章节 324571 有 62 段，响应约 106,987 bytes。要缓存，不要每次进入阅读器都重拉。
- 对 brave/coin 锁定章节，`get-chapter-paragraphs` 返回 `code:1000` 与具体 message；客户端应在章节详情阶段先判断访问类型，避免无意义请求。

### 4.4 分页实测矩阵

| 接口 | 请求 `page` 基准 | 实测 `page:0` | 实测 `page:1` | 结论 |
| --- | --- | --- | --- | --- |
| `/api/bff/home-feed-v1` | 1 起 | `page_info.cur=1` | `cur=1`（同第一页） | 0 会被归一到 1 |
| `/api/bff/home-recent-updates-feed-v1` | **0 起** | `cur=1`, first=30898 | `cur=2`, first=33331 | 请求 0 才是第一页 |
| `/api/bff/home-lightnovel-feed-v1` | **0 起** | `cur=1`, first=30898 | `cur=2`, first=33331 | 与最近更新一致 |
| `/api/bff/home-original-feed-v1` | 1 起 | `cur=1`, first=33328 | `cur=1`, first=33328 | 0 归一 |
| `/api/bff/home-fanfic-feed-v1` | 1 起 | `cur=1`, first=33285 | `cur=1`, first=33285 | 0 归一 |
| `/api/bff/home-epub-feed-v1` | 1 起 | `cur=1`, first=264 | `cur=1`, first=264 | 0 归一 |
| `/api/bff/home-new-books-feed-v1` | 不明确 | `cur=1`, first=33167 | `cur=1`, first=33167 | 实测 page 被忽略 |
| `/api/bff/book-rank-list-v1` | 1 起 | `cur=1` | `cur=1` | 0 归一 |
| `/api/bff/apk-search-result-v1` | **0 起** | `cur=1`, first=3137 | `cur=2`, first=5239 | 请求 0 才是第一页 |
| `/api/new-content-read/get-book-volumes` | 1 起 | — | `cur=1` | `page` 可省，默认 1；`pageSize` 必填 |
| `/api/new-content-read/get-volume-chapters` | 1 起 | — | `cur=1` | 同上 |
| `/api/new-content-read/get-book-comments` | 1 起 | — | `cur=1` | 未测 page 0 |
| `/api/new-content-read/get-paragraph-comments` | 1 起 | — | `cur=1` | 未测 page 0 |

实现建议：不要写一个全局 `page` 适配器；为每个接口标注 `pageBase`，请求前统一把 UI 的 1 起页码转成接口页码，响应后把 `page_info.cur` 当作展示页码。

### 4.5 列表容器兼容

| 容器 | 出现位置（实测/代码） | 内容 | 建议 |
| --- | --- | --- | --- |
| `data.list` | 首页、搜索、排行、分卷、章节、书架、历史 | 完整书籍/分卷/章节对象 | 首选 |
| `data.cards` | 首页 feed | 精简卡片：`book_id,title,author_name,cover_url,banner_url,display_badge_*,rating,recommendation,stats,summary_short,active_reader_count` | 仅用于卡片 UI；需要详情时用 `list` |
| `data.items` | 网页解析器支持；Yomiru 部分章节接口 fallback | 视接口而定 | 兼容读取，优先 `list` |
| `data.modules` | 首页/详情 | 对象，值为 0/1 或计数（如 `{"feed_list":1,"feed_cards":1,...}`），不是数组 | 不要当列表解析 |
| `data.filters` | 首页 | `{selected:{read_filter,status_filter,category_filter,sort},read_options,status_options,category_options}` | 用于筛选 UI |
| `data.filter_snapshot` | 搜索 | 当前搜索条件快照 | 用于回填筛选 |
| `data.available_primary_tags` | 搜索 | `[{tag_name,display_group}]` | 用于标签筛选 |

---

## 5. 图片、静态资源与网络

### 5.1 图片域名

实测可访问：

| 域名/路径 | 用途 | 实测 |
| --- | --- | --- |
| `https://api.lightnovel.fun/upload-files/images/...` | 封面、横幅、章节插图 | 200 `image/jpeg`，支持 Range/HEAD |
| `https://api.lightnovel.fun/upload-files/user/avatar_input/...` | 用户头像（评论/发布者） | 200 |
| `https://res.lightnovel.fun/user/avatar/...` | 用户头像 CDN | 200 `image/jpeg`；根路径 `/` 返回 403 |
| `https://www.lightnovel.fun/downloads/...` | EPUB 文件 | 200 `application/epub+zip`，示例 6,086,044 bytes |
| `https://api.lightnovel.fun/static/...` | 站点静态图（作者横幅等） | 代码中出现，未逐一实测 |
| `static.lightnovel.fun` / `stage.lightnovel.fun` | 表情/静态资源（网页 JS 允许列表） | 代码推断 |

### 5.2 签名 URL 规则

实测 URL 形态：

```text
https://api.lightnovel.fun/upload-files/images/261020/07613fe74349378ab89d83966f5650dd.jpg?m=aqpXHSGtvANAO31x2v0cDg&t=1792600146
https://api.lightnovel.fun/upload-files/images/261020/ec90790f2549de9fc58edb70d1ed76f5.jpg?m=pfYQXUiT3b4HH__-3ZjqCg&t=1798378142
```

- `m`：服务端生成的签名/映射 token（22 字符左右，base64url 风格）。
- `t`：Unix 秒。`t=8000000000` 是「永久」哨兵（对应 2223 年）；章节正文图片的 `t` 常为响应时间 + 约 24 小时（例：`1798378142` ≈ 2026-12-27 21:29 +08:00）。
- 未在网页 JS 中找到客户端自行拼接 `m`/`t` 的代码；`body_html` 已由服务端生成好 `<img>`，客户端应原样使用。
- **实测签名未强制**：同一图片 URL 去掉 `?m&t`、篡改 `m`、把 `t` 改成 `1000000000`（过去）均返回 200 `image/jpeg`；不带 Referer 也返回 200。不要因此自行拼接或长期缓存永久 URL；站点可能随时启用校验。
- `body_html` 中的 `&amp;` 必须反转义；否则 URL 的 `t` 参数会带 `amp;` 前缀导致缓存 key 不同。

### 5.3 Referer、Cookie 与防盗链

- API 读接口：无 Referer/Cookie/UA 也能返回 `code:0`（实测 `get-book-detail`）。
- 图片：无 Referer 也能返回 200（实测封面与章节插图）。
- 网页/Android 仍会带 `Referer: https://www.lightnovel.fun/`、`Origin: https://www.lightnovel.fun`；建议 iOS 也带，减少未来防盗链策略变化的风险。
- `res.lightnovel.fun` 根路径 403，但具体头像文件 200；不要因根路径探测失败就判定 CDN 不可用。

### 5.4 Cloudflare / CDN / 缓存

实测（2026-12-26）：

- 响应头 `server: cloudflare`、`cf-ray: ...-FRA`、`cf-cache-status: DYNAMIC`（API）/`HIT`（图片）。
- `alt-svc: h3=":443"`，支持 HTTP/3。
- DNS：`www.lightnovel.fun`、`api.lightnovel.fun`、`res.lightnovel.fun` 均解析到 `104.21.25.53`、`172.67.222.184`（Cloudflare anycast，测试时）。
- TLS 证书：Google Trust Services `WE1`，`CN=lightnovel.fun`，有效期 2026-11-15 至 2027-02-13。
- API `cache-control: no-store, no-cache, must-revalidate`、`pragma: no-cache`；图片 `cache-control: public, max-age=2592000`（30 天）；EPUB `max-age=86400`。
- 未观察到 WAF challenge、5 秒盾、验证码；不排除其他地区/网络出现。

### 5.5 限流与超时

- 未观察到 `x-ratelimit-*`、`retry-after`、429；错误目录中有 `code=5 操作受限，请稍后再试`，说明业务层存在频率限制，但本次公开读未触发。
- 观测延迟（本机经代理）：1.5–7.2 秒；典型 `home-feed` 20 条约 2.9 秒，`get-chapter-detail` 约 2.2 秒，`get-chapter-paragraphs` 约 3 秒。
- 响应体积：`home-feed` 20 条约 199 KB，50 条约 412 KB；`get-chapter-paragraphs` 62 段约 107 KB，633 段约 1.08 MB；图片封面约 58 KB，章节插图约 468 KB。
- 建议：读请求 30 秒超时；大响应走磁盘缓存；不要并发抓取大量章节/书籍；对 429/`code=5` 退避。

### 5.6 备用域名/代理

| 备用 | 实测结果 | 建议 |
| --- | --- | --- |
| `https://api.lightnovel.fun/pc-comment-proxy` | 评论、搜索、书籍详情、首页 feed、排行均返回 `code:0` 且数据一致 | 可作为公开读备用；网页对评论显式 `signRequests:false` |
| `https://api.lightnovel.fun/proxy` | `home-feed-v1`/`apk-search-result-v1` 即使换 `page_size` 也返回 `code:3` `pageSize` 校验错误 | 不要用于这些读接口；仅按已知兼容路径使用 |
| `https://www.lightnovel.fun/api/...`（无 `/pc-proxy`） | Nuxt 404 | 必须带 `/api/pc-proxy` |
| `www.lightnovel.fun` 与 `api.lightnovel.fun` | 同一 Cloudflare IP/证书 | 可互为域名级 fallback，但路径前缀不同 |

---

## 6. 可复现 curl 示例与截断响应

以下示例均可在 2026-12-26 复现；正文用 `<正文省略>` 代替，避免把站点正文写入仓库。

### 示例 1：首页热门（1 起页）

```bash
curl -sS -X POST 'https://www.lightnovel.fun/api/pc-proxy/api/bff/home-feed-v1' \
  -H 'Content-Type: application/json' \
  -H 'Origin: https://www.lightnovel.fun' \
  -H 'Referer: https://www.lightnovel.fun/' \
  -d '{"channel":"hot","page":1,"pageSize":20,"page_size":20}'
```

截断响应：

```json
{"code":0,"t":1798287985,"data":{"scene":"home","channel":{"code":"hot","label":"热门","kind":"virtual","filter":{"sort":"hot"}},"user_context":{"uid":0,"logged_in":0},"list":[{"book_id":2481,"title":"国王的求婚","author_name":"橘公司","cover_url":"https://api.lightnovel.fun/upload-files/images/220911/4b9a21d29c1e21fc52c948272525644e.jpg?m=FWf_dX3Ig4Fy9xTXo8IDbQ&t=8000000000","word_count":1055746,"volume_count":11,"chapter_count":75,"default_volume_id":5367,"default_chapter_id":46066,"work_type":{"code":"lightnovel","text":"轻小说"},"content_scope":"global","content_route":{"content_scope":"global","storage_region":"overseas","read_route":"mainland_bff_proxy","write_route":"overseas_origin","requires_proxy":1,"resolved_by":"derived"}}],"pagination":{"page":1,"page_size":20,"total":232,"page_count":12},"page_info":{"count":232,"size":20,"cur":1,"prev":0,"next":2,"has_prev":0,"has_next":1,"model":0,"support_model":[0]}}}
```

### 示例 2：搜索「剑」（0 起页）

```bash
curl -sS -X POST 'https://www.lightnovel.fun/api/pc-proxy/api/bff/apk-search-result-v1' \
  -H 'Content-Type: application/json' \
  -H 'Origin: https://www.lightnovel.fun' \
  -H 'Referer: https://www.lightnovel.fun/' \
  -d '{"q":"剑","page":0,"pageSize":20,"sort":"relevance","primary_tag":"","preset":"","channel_code":"","work_type":"","filters":"{}"}'
```

截断响应：

```json
{"code":0,"t":1798288070,"data":{"scene":"apk_search_result","total":397,"has_next":1,"pagination":{"page":1,"page_size":20,"total":397,"page_count":20},"page_info":{"count":397,"size":20,"cur":1,"prev":0,"next":2,"has_prev":0,"has_next":1,"model":0,"support_model":[0]},"list":[{"book_id":3137,"title":"在地下城寻求邂逅是否搞错了什么 外传 剑姬神圣谭","author_name":"大森藤ノ","matched_by":"both","matched_keyword":"剑"}]}}
```

### 示例 3：书籍详情（显式不返回 volumes）

```bash
curl -sS -X POST 'https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-book-detail' \
  -H 'Content-Type: application/json' \
  -H 'Origin: https://www.lightnovel.fun' \
  -H 'Referer: https://www.lightnovel.fun/' \
  -d '{"book_id":33224,"with_volumes":0}'
```

截断响应：

```json
{"code":0,"t":1798288008,"data":{"book_id":33224,"title":"憑藉過剩魔力成為異世界最強 各懷隱情的美少女們似乎不能沒有我","author_name":"十利ハレ","cover_url":"https://api.lightnovel.fun/upload-files/images/261020/07613fe74349378ab89d83966f5650dd.jpg?m=aqpXHSGtvANAO31x2v0cDg&t=1792600146","word_count":122434,"volume_count":1,"chapter_count":9,"default_volume_id":50926,"default_chapter_id":324570,"serial_status":"serializing","is_completed":0,"alternate_version_count":0,"alternate_versions":[],"volumes_loaded":0}}
```

### 示例 4：章节详情（公开章节）

```bash
curl -sS -X POST 'https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-chapter-detail' \
  -H 'Content-Type: application/json' \
  -H 'Origin: https://www.lightnovel.fun' \
  -H 'Referer: https://www.lightnovel.fun/' \
  -d '{"book_id":33224,"chapter_id":324571}'
```

截断响应：

```json
{"code":0,"t":1798288011,"data":{"chapter_id":324571,"book_id":33224,"volume_id":50926,"chapter_no":2,"title":"序章","access_type":"public","locked":0,"unlocked":1,"coin_price":0,"brave_required":0,"brave_allowed":1,"free_node":100,"word_count":1898,"body_snapshot":{"body_version":2,"char_count":1898,"checksum":"f7c7c85ee719c1279b88fbaed97103a137aac11600b0d6140323c89d22786b87","body_text":"<正文省略>","body_html":"<正文省略>","paragraphs":[{"paragraph_no":1,"block_type":"paragraph","text":"<正文省略>","first_line_indent":0}]},"navigation":{"prev_chapter":{"chapter_id":324570,"book_id":33224,"volume_id":50926,"chapter_no":1,"title":"錄入信息+下載"},"next_chapter":{"chapter_id":324572,"book_id":33224,"volume_id":50926,"chapter_no":3,"title":"第一章　異世界召喚與變態吸血鬼"}}}}
```

### 示例 5：章节段落（结构化渲染/评论）

```bash
curl -sS -X POST 'https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-chapter-paragraphs' \
  -H 'Content-Type: application/json' \
  -H 'Origin: https://www.lightnovel.fun' \
  -H 'Referer: https://www.lightnovel.fun/' \
  -d '{"book_id":33224,"chapter_id":324571}'
```

截断响应：

```json
{"code":0,"t":1798288014,"data":{"chapter_id":324571,"book_id":33224,"chapter_no":2,"body_version":2,"selection_body_version":2,"selection_char_count":1959,"selection_contract_status":"matched","paragraphs":[{"chapter_id":324571,"body_version":2,"paragraph_no":1,"paragraph_hash":"4473f5d320b0edc41dbd5bf958afdb8d0d7c320af3fcf4b9595f6ad7400209c9","paragraph_text":"<正文省略>","paragraph_excerpt":"<正文省略>","first_line_indent":1,"render_hint":{"first_line_indent":1},"start_offset":0,"end_offset":18,"comment_count":0}],"selection_nodes":[{"node_no":1,"node_type":"paragraph","selectable":1,"selection_start_offset":0,"selection_end_offset":18,"selection_hash":"4473...","first_line_indent":1,"render":{"render_rule_version":"2026-11-24-legacy-paragraph-boundaries-v15","block_spacing_before":0,"block_spacing_after":12,"text_indent_em":2},"block_id":121051584,"asset_id":0,"asset_key":"","asset":null,"text_content":"<正文省略>","comment_count":0}]}}
```

### 示例 6：游客会话（验证鉴权失效）

```bash
curl -sS -X POST 'https://www.lightnovel.fun/api/pc-proxy/api/bff/auth-session-v1' \
  -H 'Content-Type: application/json' \
  -d '{}'
```

响应：

```json
{"code":0,"data":{"logged_in":0,"auth":{"uid":0,"security_key":"","login_type":""},"user":null,"request_id":"auth-session-20261226202722-c7b8b95e","server_time":"2026-12-26 20:27:22"},"t":1798288042}
```

---

## 7. 风险清单与 iOS 实现建议

### 7.1 未实测清单

| 项目 | 状态 | 影响/建议 |
| --- | --- | --- |
| 有效账号登录成功响应 | 未实测（无真实账号） | 以 `data.auth.security_key`/`uid` + `data.user` 实现；加容错 `securityKey`/`token` |
| 有效会话 `logged_in:1` 响应 | 未实测 | 按代码解析；启动时调用 `auth-session-v1` |
| 书架/历史/阅读进度/阅读设置成功响应 | 未实测（游客 code 8） | 按 Yomiru/Android parser 字段实现；保留 `list`/`pagination` 兼容 |
| 加入/移出书架、保存进度、保存设置、解锁、评论写入 | 未调用（按要求） | 只做契约层；上线前用测试账号在网页/客户端小流量验证 |
| 轻币支付/解锁后的正文 | 未实测 | v1 建议只显示价格/余额并跳官方网页解锁，返回后刷新 |
| 服务端 `security_key` TTL | 未知 | 以 `code:8`/`logged_in:0` 为失效信号；本地 Cookie 30 天仅参考 |
| 中国大陆网络可用性 | 未实测（本次出口为 Cloudflare FRA） | 大陆需真机/本地网络复测；参考 `lightnovel-android` 的 `NETWORK_CDN.md` 记录过 CDN/代理波动，不能把单次超时当接口失效 |
| 限流阈值/429 表现 | 未知（未触发） | 读请求 30 秒超时；退避；不批量抓取 |
| 图片签名强制策略 | 当前未强制（实测） | 原样使用服务端 URL；不要把「去参数可用」写死 |
| 其他 `access_type` 值 | 未知 | 默认按不可读处理并显示通用提示 |
| `api.lightnovel.fun/proxy` 正确契约 | 未知 | 不作为主读 fallback；只用已验证的 `pc-comment-proxy` |
| 书签服务端接口 | 未发现 | 本地存储；如未来发现再接入 |

### 7.2 兼容处理清单

1. **信封**：`code/data/t`；兼容 `d`；错误 body 可能只有 `code`；HTTP 200 不等于成功。
2. **分页**：按接口配置 `pageBase`（0/1）；优先 `page_info.has_next`；不要用首页 `total` 算页数。
3. **列表**：`list` 优先；`cards` 仅卡片；`items` fallback；`modules` 不是列表。
4. **书籍**：`work_type` 是对象；`alternate_versions` 可空/可跨 work_type；列表可能缺 `serial_status`/`is_completed`，需要详情补齐。
5. **章节**：`locked`/`unlocked`/`access_type`/`coin_price`/`brave_required` 全保留；章节详情是最终判定；`book_id` 以响应为准。
6. **正文**：`body_text` 保留 `[res]`；`body_html` 已生成 `<img>`；`selection_nodes` 提供图片资产；`&amp;` 反转义；`body_version`/`checksum` 做缓存 key。
7. **图片**：原样使用 `cover_url`/`banner_url`/`body_html` 中的 URL；不要自行拼 `m/t`；无 Referer 可用但建议带。
8. **网络**：主 BFF 读、`pc-comment-proxy` 备用；30 秒超时；只对幂等读重试；写操作不重试。
9. **安全**：`security_key` 只放 body；不写日志；不写仓库；用 Keychain 存储；不实现签名伪造。
10. **内容边界**：不批量抓取、不绕过付费/验证码、不下载整本（v1 范围）。

### 7.3 对 v1 阅读核心的最小接口集

- 启动/会话：`auth-session-v1`（可选 `auth-password-login-v1`）
- 发现：`home-feed-v1` + 各频道 + `book-rank-list-v1`
- 搜索：`apk-search-taxonomy-v1` + `apk-search-result-v1`
- 详情：`get-book-detail` + `get-book-volumes` + `get-volume-chapters`
- 阅读：`reader-bootstrap-v1` + `get-chapter-detail` + `get-chapter-paragraphs`
- 书架/进度：`bookshelf-v1`、`history-v1`、`get-book-library-state`、`book-reading-progress-v1`、`save-book-history`
- 设置：`my-reader-settings-v1`、`save-my-reader-settings-v1`
- 评论（只读）：`get-book-comments`、`get-paragraph-comments`

---

## 附录 A：本次实测请求记录（摘要）

| 日期 | 请求 | 结果 |
| --- | --- | --- |
| 2026-12-26 | `home-feed-v1` `{channel:"hot",page:1,pageSize:20,page_size:20}` | 200，`code:0`，199,239 B，2.95 s |
| 2026-12-26 | `home-recent-updates-feed-v1` `{page:0,pageSize:20}` | 200，`code:0`，160,298 B |
| 2026-12-26 | `book-rank-list-v1` `{rank_scene:"weekly_hot",page:1,pageSize:20}` | 200，`code:0`，89,133 B |
| 2026-12-26 | `apk-search-taxonomy-v1` `{}` | 200，`code:0`，18,262 B |
| 2026-12-26 | `apk-search-result-v1` `{q:"剑",page:1,pageSize:20,...}` | 200，`code:0`，82,431 B |
| 2026-12-26 | `get-book-detail` `{book_id:33224,with_volumes:0}` | 200，`code:0`，3,439 B，1.69 s |
| 2026-12-26 | `get-book-volumes` `{book_id:33224,page:1,pageSize:50}` | 200，`code:0`，1,794 B |
| 2026-12-26 | `get-volume-chapters` `{volume_id:50926,page:1,pageSize:50}` | 200，`code:0`，4,293 B |
| 2026-12-26 | `get-chapter-detail` `{book_id:33224,chapter_id:324571}` | 200，`code:0`，53,097 B，2.21 s |
| 2026-12-26 | `get-chapter-paragraphs` `{book_id:33224,chapter_id:324571}` | 200，`code:0`，106,987 B，2.95 s |
| 2026-12-26 | `reader-bootstrap-v1` `{book_id:33224}` | 200，`code:0`，6,583 B |
| 2026-12-26 | `get-book-comments` `{book_id:33224,page:1,pageSize:20}` | 200，`code:0`，678 B（空列表） |
| 2026-12-26 | `get-paragraph-comments` 公开章节 | 200，`code:0`，629 B（空列表） |
| 2026-12-26 | `pc-error-code-list-v1` `{}` | 200，`code:0`，3,574 B（35 条） |
| 2026-12-26 | `auth-session-v1` `{}` | 200，`code:0`，`logged_in:0` |
| 2026-12-26 | `auth-session-v1` 无效 key | 200，`code:0`，`logged_in:0` |
| 2026-12-26 | `bookshelf-v1`/`history-v1`/`book-reading-progress-v1`/`my-reader-settings-v1`/`get-book-library-state` 无 key 或无效 key | 200，`{"code":8}` |
| 2026-12-26 | `auth-password-login-v1` 假用户名/假密码 | 200，`{"code":1001}` |
| 2026-12-26 | `get-chapter-detail` brave 章节 249263 | 200，`code:0`，`locked:1`，正文空 |
| 2026-12-26 | `get-chapter-detail` coin 章节 261248 | 200，`code:0`，`access_type:"coin"`，`coin_price:20`，预览 539 字 |
| 2026-12-26 | `get-chapter-paragraphs` coin 章节 261248 | 200，`code:1000`，「本章需要 20 轻币解锁」 |
| 2026-12-26 | 图片 `api.lightnovel.fun/...` 原 URL/去参数/改 m/过期 t | 均 200 `image/jpeg` |
| 2026-12-26 | `https://www.lightnovel.fun/downloads/...epub` HEAD + Range | 200 `application/epub+zip` 6,086,044 B；Range 206 |
| 2026-12-26 | `api.lightnovel.fun/pc-comment-proxy` 搜索/详情/首页/排行/评论 | 均 `code:0`，数据与主 BFF 一致 |
| 2026-12-26 | `api.lightnovel.fun/proxy` 首页/搜索 | `code:3` `pageSize` 校验错误 |
