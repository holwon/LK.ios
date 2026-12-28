# 01 — 第三版站点剩余能力接口复核

> 复核日期：2026-12-28。来源：站点当前 Nuxt 生产 bundle（`/_nuxt/mx07f1to/*.js`，路由 `/activity`、`/me`、`/user/:id`、`/search`、`/write`、`/scribe`）与对应 service 模块。公开读接口可匿名验证；写接口仅从站点 JS 读取调用契约，未使用真实账号调用。仓库不保存正文、昵称、`security_key` 或 Cookie。

## 基址与通用约定

- 主 BFF：`https://www.lightnovel.fun/api/pc-proxy`，全部 `POST application/json`，成功响应 `{code: 0, data, t}`。
- 写操作把 `security_key` 放在请求体顶层；`code: 8` 表示会话失效，沿用现有 `SessionManager` 处理。
- 少数站点旧接口走 `application/x-www-form-urlencoded`（`postLegacy`），本轮涉及的旧接口只有个人页背景与 `/api/user/block`，均不在第三版范围。
- 分页字段兼容 `page_info` 与 `pagination`；第三版新增接口均为 1 起页（`page` 与响应 `cur` 从 1 开始），勋章商城 `pageSize` 站点默认 24。

## 动态投票

发布复用 `/api/dynamic/publish-short-post-v1`，在原字段基础上增加 `poll_json`（JSON 字符串）：

| 字段 | 说明 |
| --- | --- |
| `title` | 投票标题，站点输入框最多 32 字 |
| `description` | 投票说明，选填，站点输入框最多 80 字 |
| `deadline_at` | 截止时间，格式 `YYYY-MM-DD HH:mm:ss`，站点要求不早于当前时间 + 30 分钟 |
| `allow_multiple` | 是否多选 |
| `max_choices` | 单选为 1；多选时站点传选项数量 |
| `options` | 2–6 个选项：`{id, text, image, image_url}`；文本最多 20 字，可带选项图片 |

投票接口：`POST /api/dynamic/submit-poll-vote-v1`

- 请求：`security_key`、`dynamic_id`、`option_ids`（数组）、`request_id`（`poll-vote-<dynamicID>-<timestamp>`）。
- 响应：动态项或 `poll`/`vote`/`poll_json` 对象，字段与动态项内嵌投票一致。

动态项内嵌投票字段（站点 normalizer 兼容多种写法）：

- 来源：`poll`、`vote`、`poll_json`，以及详情响应里的 `detail.poll`。
- 字段：`poll_id`/`id`、`title`/`question`、`description`/`desc`、`deadline_at`/`deadlineAt`、`participant_count`/`participantCount`/`vote_user_count`/`total_votes`、`ended`/`is_ended`/`expired`、`viewer_voted`（或 `viewer_option_ids`）、`allow_multiple`/`multiple`、`vote_options`/`options`。
- 选项：`option_id`/`id`、`text`/`title`/`content`/`label`/`name`、`image`/`image_url`、`vote_count`/`votes`、`percent`/`ratio`、`voted`。
- 动态项统计补充：`repost_count`、`repostCount`、`share_count`。

UI 规则：动态卡片展示投票入口行（标题、参与人数、参与状态）；详情与投票面板展示选项、可多选标记、参与人数、票数/百分比；已投或已到期展示结果并禁用选择；未登录点击投票引导登录；未投时点击选项选中，多选可切换，提交后刷新结果。

## 动态转发（引用）

发表接口：`POST /api/dynamic/publish-repost-v1`

- 请求：`security_key`、`quote_dynamic_id`、`content`（附言，站点输入框最多 300 字，可为空）、可选 `topic_tags`（数组）、`feed_scope: "follow"`、`request_id`（`repost-<timestamp>-<random>`）。
- 响应：`{dynamic_id, quote_dynamic_id, noop, dynamic}`；`noop` 为真表示已有重复转发或未新增，客户端按 `noop` 不增加转发数。
- 站点行为：自己的动态不弹出转发面板；转发的是原动态 ID。

动态项补充字段：

- `repost_count` / `repostCount` / `share_count`。
- `quote_dynamic`：`{dynamic_id, author.nickname, event_text, title, summary, unavailable}`；`unavailable` 为真时展示「原动态不可见」。
- 事件类型：`dynamic_reposted` / `dynamic_repost_published` / `repost_published`，默认文案「转发了动态」；动态卡片显示引用卡片，点击进入原动态详情。

## 勋章中心

| 能力 | 路径 | 请求字段 |
| --- | --- | --- |
| 勋章中心 | `/api/bff/my-medal-center-v1` | `security_key, page, pageSize`（pageSize ≤ 50） |
| 我的勋章 | `/api/bff/my-medals-v1` | `security_key`；响应 `list` |
| 佩戴 / 卸下 | `/api/bff/toggle-my-medal-v1` | `security_key, medal_id, act`（取 `equip` 或 `unequip`） |
| 领取任务勋章 | `/api/bff/claim-my-medal-v1` | `security_key, task_id`（站点前端传勋章条目 id） |
| 兑换勋章 | `/api/bff/exchange-my-medal-v1` | `security_key, goods_id`（缺失时站点回退传勋章 id） |

`my-medal-center-v1` 响应结构：

- `equipped_limit`、`equipped_count`、`equipped_items` / `equipped_medals`。
- `task_medals`：数组，元素为分组 `{group_id, title, description, items[]}`；`items` 中为勋章条目。
- `exchange_medals`：`{list, page_info}`；站点也兼容顶层 `goods` 或数组；分页 `page_info{cur, size, count}`。
- 勋章条目字段：`medal_id`/`id`/`goods_id`、`name`/`title`、`image`/`img`/`icon`/`icon_url`、`equipped`/`equip`/`is_equipped`、`can_equip`、`owned`/`has_owned`/`obtained`、`claimable`/`can_claim`/`can_exchange`、`status_text`/`state_text`、`coin_price`/`price`/`cost`/`coin`、`description`/`condition_text`/`condition`/`requirement`、`validity_text`、`group_key`、`group_title`、`goods_id`。
- 站点默认佩戴上限 5，以接口返回 `equipped_limit` 为准；任务分组标题、条件文案使用接口返回；领取成功与兑换成功后刷新整个勋章中心，兑换同时刷新轻币余额。
- 用户主页与评论区展示佩戴勋章图片：公开用户与评论作者数据中的 `medals` / `medal_list` / `medal_image_urls` 提供图片地址；无图片时回退现有徽章文字或隐藏。

## 个人资料

- 修改昵称或签名：`/api/bff/update-my-profile-v1`，请求 `security_key` + `nickname` 或 `security_key` + `signature`。
  - 昵称：去首尾空白后 2–16 字；错误码 `1006` 昵称已被使用、`1007` 昵称长度不符合要求。
  - 签名：最多 48 字；错误码 `1009` 签名长度不符合要求。
- 上传头像：`/api/bff/upload-my-avatar-v1`，multipart 字段 `security_key`、`file`、`scene=user_avatar`。站点 JS 在配置签名密钥时走 `postSignedMultipart`；App 按普通 multipart 发送，需真实账号验证，失败展示接口消息。
- 保存成功后刷新会话中的昵称/头像，使「我的」与公开主页同步更新。

## 书签同步

| 能力 | 路径 | 请求字段 |
| --- | --- | --- |
| 读取书签 | `/api/bff/get-bookmarks-v1` | `security_key, book_id`；响应 `list[{id, chapter_id, chapter_title, position, label, created_at}]` |
| 新增书签 | `/api/bff/add-bookmark-v1` | `security_key, book_id, chapter_id, position`（四舍五入整数）、`label`（默认「未命名书签」）；响应 `{id}` |
| 删除书签 | `/api/bff/delete-bookmark-v1` | `security_key, bookmark_id` |

`position` 的坐标语义需真实账号复核；当前客户端书签位置与阅读进度都使用 `reading-text-v1` 的绝对文本偏移（code point），第三版按该偏移发送并记录复核结果。

## 热门搜索

`POST /api/dynamic/hot-search-v1`，请求 `{}`（无需登录）。

- 响应兼容 `list`、`items` 或数组；条目取 `title`/`keyword`/`word`/`name`，可选 `badge`/`tag`/`label` 与 `url`/`link`。
- 搜索页空查询时展示「热搜榜」，点击条目以标题作为关键词搜索；加载失败时保留搜索历史，不阻塞搜索。

## 签到福利（每日签到）

当前站点 Nuxt 路由中没有福利中心页面，但 Web BFF 的福利接口仍可用，站点旧版/第三方客户端（Yomiru、triomi、Mixn）均调用同一组接口。

| 能力 | 路径 | 请求字段 |
| --- | --- | --- |
| 签到状态 | `/api/bff/welfare-sign-detail-v1` | `security_key`（可匿名；匿名返回 `status: "guest"`） |
| 领取今日签到 | `/api/bff/claim-welfare-sign-v1` | `security_key`；匿名返回 `{code: 8}` |
| 福利首页（不纳入第三版） | `/api/bff/welfare-home-v1` | `security_key` + `includeTaskList: 1`；同时返回 `wallet`、`sign_in`、`earn_coin`、`newcomer_gift`、`tasks` 等模块 |

`welfare-sign-detail-v1` 匿名实测响应（2026-12-28 10:25:26）：

- 顶层：`enabled`（1）、`type`（`sign_in`）、`title`（如「新手签到」）、`sub_title`、`status`（匿名为 `guest`）、`button_text`、`button_action`（匿名为 `login`）、`claimable`（0/1）、`claimed`（0/1）、`progress`、`total_progress`、`current_day`、`campaign_key`、`campaign_mode`、`start_time`、`end_time`、`popup{show}`、`loop_segment_type`、`loop_segment_bucket`、`cycle_start_date`、`cycle_end_date`、`round_no`、`round_profile`、`comeback_boost_level`、`last_success_date`、`reset_count_7d`、`request_id`、`server_time`。
- `rewards`：`[{day, reward_amount, claimed, claimable}]`，固定 7 格（示例奖励 10/20/30/40/50/60/88 轻币，实际以响应为准）。
- 登录后状态字段预期以 `status`、`claimed`、`claimable`、`button_action`、`last_success_date` 与 `rewards` 为准；第三方客户端兼容 `signed`/`is_signed`/`signed_today`/`today_claimed`/`today_signed` 等写法。
- 领取 `claim-welfare-sign-v1` 的响应字段按第三方客户端契约：`reward_amount`、`balance`、`streak_days`；重复领取或已签到时的具体返回需真实账号复核。

自动签到判定规则：

1. 先请求 `welfare-sign-detail-v1`；若 `claimed == 1`、`status` 为 `signed`/`claimed`/`completed`、`button_action` 为 `claimed`/`signed`，或 `rewards[current_day].claimed == 1`，判定今日已签到，不再调用 `claim-welfare-sign-v1`。
2. 仅当 `enabled == 1`、未签到且 `claimable == 1`（或 `button_action` 明确为 `claim`/`sign_in`）时调用一次 `claim-welfare-sign-v1`。
3. 请求按账号串行化；同一自然日内每个账号最多执行一次，同一天内不重复触发；本地按账号记录 `lastSignedDate` 与 `lastCheckedDate`，当日已签到则后续启动直接跳过网络请求。
4. 日期以响应 `server_time` 的日期为准，缺少时使用本地日历日期。

其他福利模块（浏览赚轻币、睡觉赚轻币、宝箱、普通任务）接口存在于 `welfare-home-v1`，第三版只做每日签到与自动签到，不调用这些模块。

## 未发现或排除的能力

- **勇者答题**：当前站点路由（`/activity`、`/me`、`/messages`、`/rank`、`/search`、`/scribe`、`/write`、`/legacy/post`）与生产 bundle 未发现 `question/*` 或答题入口；「勇者」仅作为章节访问标记出现。Yomiru 中的 `question/*` 端点在当前 Web 客户端没有调用点，第三版不纳入。
- **福利中心其他模块**：`welfare-home-v1` 中的 `earn_coin`（浏览 15 分钟赚轻币）、`sleep`（睡觉赚轻币）、`treasure_box`、普通任务与宝箱依赖官方客户端计时/心跳或额外活动规则，第三版只做每日签到，不纳入这些模块。
- **长文文章**：`/api/user/get-articles` 为旧接口（form 编码），返回条目只带外链 `url`；`/write`、`/scribe`、`author-center-*`、`catalog-organizer-*`、`longform-*` 均为作者/文书工作台。第三版不做长文发布与原生阅读。
- **个人页背景**：`my-profile-background-list-v1`、`buy-my-profile-background-v1`、`use-my-profile-background-v1` 存在，涉及轻币消费与背景素材，第三版不纳入。
- **通知偏好 / 在线状态**：站点「我的」设置页有开关，但未发现独立保存接口，第三版不纳入。
- **用户黑名单管理**：站点只在举报流程提供拉黑（`submit-report-v1` 的 `block_user`），没有黑名单列表接口；第三版保持现状。

## 实测状态

| 接口 / 能力 | 状态 |
| --- | --- |
| 站点路由与 bundle 检查 | 2026-12-28 已复核当前生产 bundle |
| `hot-search-v1` | 公开读接口，站点搜索页调用（请求 `{}`） |
| `welfare-sign-detail-v1` | 2026-12-28 匿名实测 `code=0`，返回 guest 签到详情与七日奖励 |
| `claim-welfare-sign-v1` | 匿名返回 `{code: 8}`；登录后请求/响应契约来自站点旧版与第三方客户端，未用真实账号调用 |
| 动态投票、转发、勋章中心、个人资料、书签同步 | 站点 JS 契约，未用真实账号调用 |
| 勇者答题 | 当前站点未发现对应入口与接口 |
| 福利中心其他模块（浏览/睡觉/宝箱/任务） | `welfare-home-v1` 可见模块，第三版不纳入 |
| 长文文章原生阅读 | 未发现读者端内容接口；只有旧外链与作者工作台 |
