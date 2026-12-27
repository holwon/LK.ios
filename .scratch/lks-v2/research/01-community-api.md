# 01 — 社区互动接口复核

> 复核日期：2026-12-27。公开读接口以匿名请求实测；写接口只从站点前端 JS（`_nuxt` 评论、消息、用户、动态、阅读器模块）读取调用契约，未实际调用。仓库不保存正文、评论内容、用户昵称、`security_key` 或 Cookie。

## 基址与通用约定

- 主 BFF：`https://www.lightnovel.fun/api/pc-proxy`，全部 `POST application/json`，成功响应 `{code: 0, data, t}`。
- 评论读取：`https://api.lightnovel.fun/pc-comment-proxy`（网页对评论读取关闭签名），路径仍为 `/api/new-content-read/...`；失败可回退主 BFF。
- 写操作（发表、回复、点赞、删除、举报、私信、发布动态、关注、上传图片）走主 BFF，`security_key` 在请求体顶层。
- 评论、评分、段评读取匿名可用；`viewer.logged_in` 表示当前请求的登录态。

## 作品评论、本卷评论与评分

`POST /api/new-content-read/get-book-comments`

| 字段 | 说明 |
| --- | --- |
| `book_id` | 书籍 ID |
| `volume_id` / `chapter_id` | 书级评论均为 0；本卷评论传 `volume_id`、`chapter_id: 0` |
| `view` | 评分列表传 `rating`，其余为空字符串 |
| `comment_id` | 取指定根评论时传，否则 0 |
| `page` / `pageSize` | 1 起页 |
| `comment_sort` | `hot` 或 `latest` |
| `rating_filter` | 网页固定传 `all` |
| `include_user_interactions` | 1 |
| `security_key` | 可选 |

响应字段：`list`、`page_info{cur,size,count,has_next}`、`root_comment`、`rating_state{has_rated, rating_stars, comment_id}`、`rating_summary{average_rating, rating_count, rating_displayable, rating_status}`、`rating_filter_counts{all,latest,hot,long_review}`、`viewer{uid,logged_in}`。

评论项字段（实测）：

- `comment_id` / `commentId`、`root_comment_id`、`comment_type`（`topic` 或 `rating`）、`content`、`publish_time`、`update_time`。
- `author{uid,nickname,avatar,level{name,level},medals,followed,can_dm,dm_disabled_reason}`。
- `stats{like_count,dislike_count,conversation_count}`、`interaction_state{liked,disliked}`、`reply_count`、`reply_preview`、`replies`、`isMine`、`imageUrls`。
- 评分项额外有 `rating{rating_stars, legacy_rate, read_after_seconds, read_after_hours_text}`、`ratingStars`。

实测评分字段：

- 书籍详情：`rating_score`（0–1）、`rating_score_10`、`rating_stars_average`（0–5）、`rating_count`、`rating_displayable`、`rating_status`、`rating_min_count`、`rating_min_word_count`。
- 示例：书籍 1338 `rating_stars_average=4.97`、`rating_count=90`、`rating_displayable=1`；书籍 33298 `rating_count=0`、`rating_displayable=0`、`rating_status=insufficient_rating_count`。
- 评分列表 `rating_state.has_rated` 为 true 时不可再次评分；评分提交要求 1–5 星与文字内容。

写入接口（站点 JS 契约）：

- 发表评论 / 回复 / 评分：`POST /api/discuss/publish-book-comment`，字段 `security_key`、`book_id`、`volume_id`、`chapter_id`、`root_comment_id`、`reply_comment_id`、`content`、`mention_uids?`、`media_json?`、`rating_stars`、`read_duration_seconds`。
- 点赞：`POST /api/discuss/like-book-comment`，字段 `security_key`、`book_id`、`volume_id`、`chapter_id`、`comment_id`、`root_comment_id`（网页传 0）、`act: like|unlike`。
- 删除：`POST /api/new-content-read/delete-book-comment`，字段 `security_key`、`book_id`、`volume_id`、`chapter_id`、`comment_id`、`root_comment_id`。
- 表情：`POST /api/bff/comment-emoji-list-v1`。
- 图片上传：`POST /api/dynamic/upload-image-v1`（multipart：`file`、`security_key`、`scene=book_comment`）。

## 段评

`POST /api/new-content-read/get-paragraph-comments`（评论代理）

- 请求：`book_id`、`chapter_id`、`body_version`、`paragraph_no`、`paragraph_hash`、`page`（1 起）、`pageSize`。
- 响应：`list`、`page_info`、`has_more`、`comment_count`。
- 回复列表：`POST /api/new-content-read/get-paragraph-comment-replies`，额外传 `comment_id`（父评论）。

写入接口（站点 JS 契约）：

- 发表：`POST /api/new-content-read/publish-paragraph-comment`，字段 `security_key`、`book_id`、`chapter_id`、`body_version`、`paragraph_no`、`paragraph_hash`、`paragraph_excerpt`、`content`、`mention_uids`。
- 回复：`POST /api/new-content-read/publish-paragraph-comment-reply`，额外 `comment_id`（根评论）与 `reply_comment_id`（被回复评论或 0）。
- 点赞：`POST /api/new-content-read/toggle-paragraph-comment-vote`，字段含段落定位字段、`comment_id`、`act`、`reply_comment_id: 0`。
- 删除：`POST /api/new-content-read/delete-paragraph-comment`，字段含段落定位字段、`comment_id`、`reply_comment_id`。
- 段落元数据来自 `get-chapter-paragraphs`：`paragraphs[]` 与 `selection_nodes[]` 均带 `comment_count`、`paragraph_hash`/`selection_hash`、`body_version`/`selection_body_version`。网页在 `paragraph_hash_mismatch` 时重新取章节段落并用 `selection_body_version` + `selection_hash` 重试一次。

## 举报

- 原因列表：`POST /api/bff/report-reasons-v1`，返回 `list[{code,text}]`、`supports_block_user`、`reason_text_required`、`reason_text_min_length`、`reason_text_max_length`、`reason_text_placeholder`。
- 提交：`POST /api/bff/submit-report-v1`，字段 `security_key`、`target_type`、`target_id`、`parent_id`、`book_id`、`volume_id`、`chapter_id`、`dynamic_id`、`reason_code`、`reason_text`、`content_snapshot`、`block_user`。
- `target_type` 取值：`book`、`book_comment`、`rating_comment`、`paragraph_comment`、`dynamic`、`dynamic_comment`、`user`。

## 消息中心与私信

| 能力 | 路径 | 请求字段 |
| --- | --- | --- |
| 未读汇总 | `/api/bff/message-unread-v1` | `security_key`；响应 `unread_count, reply_count, mention_count, like_count, fan_count, system_count, dm_count` |
| 回复 / @ | `/api/bff/message-replies-v1` | `security_key, page`（0 起）, `page_size`, `@` 时 `filter: mention` |
| 收到的赞 | `/api/bff/message-likes-v1` | `security_key, page, page_size` |
| 新粉丝 | `/api/bff/message-fans-v1` | `security_key, page, page_size` |
| 系统通知 | `/api/bff/message-system-v1` | `security_key, page, page_size` |
| 全部/分类已读 | `/api/bff/message-mark-read-v1` | `security_key, scope: all|category, category?, ts, nonce` |
| 私信会话 | `/api/bff/dm-conversations-v1` | `security_key, page, page_size` |
| 私信消息 | `/api/bff/dm-messages-v1` | `security_key, peer_uid, page, page_size` |
| 发送私信 | `/api/bff/dm-send-v1` | `security_key, peer_uid, content_text, ts, nonce, client_msg_id` |
| 私信已读 | `/api/bff/dm-mark-read-v1` | `security_key, ts, nonce` |
| 私信可发送状态 | `/api/bff/dm-thread-state-v1` | `security_key, peer_uid, conversation_id: 0`；响应 `can_dm, dm_disabled_reason, dm_disabled_reason_code, conversation_id` |

消息项包含 `target_type`、`target_url`、`content_target_url`、`target_book_id`、`target_volume_id`、`target_chapter_id`、`target_dynamic_id`、`target_comment_id`、`target_reply_id`、`root_comment_id`、`jump_type`、`jump_target`、`jump_value`、`unread`、`user`、`source`、`comment`、`reply`、`dynamic` 等字段，目标解析需兼容多种写法与 URL 参数。

## 用户主页与关注

- `POST /api/bff/public-user-home-v1`：`uid, page`（1 起；2026-12-27 实测 `page=0` 与 `page=1` 均返回 `page_info.cur=1`，`page=2` 返回 `cur=2`）, `pageSize`, 可选 `security_key`；响应含 `profile`、`stats{followers,following,publish_articles}`、`relation{followed,is_self,can_follow,can_dm,dm_disabled_reason,blocked}`、`publish.books.list`、`modules{public_bookshelf,...}`。
- `POST /api/bff/public-user-bookshelf-v1`：`uid, page`（1 起；2026-12-27 实测 `page=0` 与 `page=1` 均返回 `page_info.cur=1`，`page=2` 返回 `cur=2`）, `pageSize`；响应含 `visible`、`list`、`page_info`。
- `POST /api/bff/user-following-v1` / `/api/bff/user-followers-v1`：`uid, page`（1 起）, `pageSize`, 可选 `security_key`。
- `POST /api/bff/toggle-user-follow-v1`：`security_key, uid, act: follow|unfollow`。
- `POST /api/bff/my-profile-v1`：`security_key`。
- 动态用户流：`POST /api/dynamic/get-user-feed-v1`，`author_uid, cursor, page_size, pageSize`。

## 动态

| 能力 | 路径 | 请求字段 |
| --- | --- | --- |
| 动态流 | `/api/dynamic/get-feed-v1` | `tab: mixed|follow`, `cursor`, `page`, `page_size`, `pageSize`, 可选 `security_key` |
| 动态详情 | `/api/dynamic/get-detail-v1` | `dynamic_id`, 可选 `security_key` |
| 动态评论 | `/api/dynamic/get-comments-v1` | `dynamic_id, comment_id, cursor, sort, page_size, pageSize`, 可选 `security_key` |
| 发表评论 | `/api/dynamic/publish-comment-v1` | `security_key, dynamic_id, content, mention_uids?, reply_comment_id, media_json` |
| 点赞 | `/api/dynamic/toggle-like-v1` | `security_key, dynamic_id, act: like|unlike` |
| 收藏 | `/api/dynamic/toggle-favorite-v1` | `security_key, dynamic_id, act: favorite|unfavorite` |
| 评论点赞 | `/api/dynamic/toggle-comment-vote-v1` | `security_key, dynamic_id, comment_id, act: like|unlike` |
| 删除评论 | `/api/dynamic/delete-comment-v1` | `security_key, dynamic_id, comment_id` |
| 发布短动态 | `/api/dynamic/publish-short-post-v1` | `security_key, title, summary, content, media_json, topic_tags?, target_type, target_id, extension, feed_scope: follow, visibility: public, request_id`；关联书籍时 `target_type=book`、`target_id=<book id>`，书籍信息嵌套在 `extension.quote_book`（站点 JS `kKK4IPZj.js` 契约） |
| 删除动态 | `/api/dynamic/delete-dynamic-v1` | `security_key, dynamic_id` |
| 话题标签 | `/api/dynamic/get-topic-tags-v1` | `q, limit` |
| 未读 | `/api/dynamic/get-unread-v1` | `security_key`；响应 `all_unread, follow_unread, news_unread, storage_ready` |
| 标记已读 | `/api/dynamic/mark-read-v1` | `security_key, tab, last_read_dynamic_id, last_read_feed_time` |
| 图片上传 | `/api/dynamic/upload-image-v1` | multipart：`file, security_key, scene=dynamic` |

动态项包含 `dynamic_id`、`author{uid,nickname,avatar,medals}`、`target_type`、`event_type`、`title`、`summary`、`media[]`、`topic_tags[]`、`stats{like_count,comment_count,favorite_count}`、`interaction_state{liked,favorited,read}`、`feed_time`、`target_brief{book_id,title,cover_url}` 等字段。

## 实测状态

| 接口 | 状态 |
| --- | --- |
| `get-book-comments`（书级 / 本卷 / 评分列表） | 2026-12-27 匿名实测 `code=0` |
| `get-chapter-paragraphs` 段落元数据（`paragraph_hash`、`comment_count`） | 2026-12-27 匿名实测 `code=0` |
| `public-user-home-v1` / `public-user-bookshelf-v1` 分页 | 2026-12-27 匿名实测为 1 起页（`page=0` 与 `page=1` 均返回 `cur=1`，`page=2` 返回 `cur=2`） |
| 评论写入、段评写入、举报、图片上传 | 仅站点 JS 契约，未调用 |
| 消息、私信、用户、关注、动态接口 | 站点 JS 契约（路径与请求字段已核对），未用登录账号调用 |
