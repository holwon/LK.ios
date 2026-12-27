Status: ready-for-agent

# LKS 第二版 — 社区与消息规格

## Problem Statement

第一版覆盖了阅读核心：发现、排行、搜索、书籍详情、目录、阅读器、书架、阅读历史、登录与阅读设置。站点上的社区互动在 App 内仍然缺失：

- 书籍详情页看不到作品评论与评分，无法了解其他读者的评价，也无法发表评论、回复、点赞、评分或举报。
- 阅读器内看不到本卷评论与段评，阅读过程中无法查看或参与讨论。
- 没有消息中心，收不到回复、@、点赞、新粉丝与系统通知，不能私信，也无法从通知回到对应内容。
- 无法查看其他用户的主页、关注或查看粉丝，不能关注、取关或私信对方。
- 没有动态社区，无法浏览、互动或发布动态。

用户希望在第二版把站点已有的社区互动能力带进 LKS。数据全部来自站点现有 Web BFF 接口，视觉与交互延续第一版的 Google Play Books 布局与 Liquid Glass 功能层，游客可以浏览，登录用户可以参与。

## Solution

第二版补齐社区与消息，包含六个功能域：

- **作品评论与评分**：书籍详情页展示作品评论（热门/最新、分页）、评分汇总与评分列表；支持发表评论、回复、点赞、删除自己的评论、举报、表情、@ 提及与图片附件；评分支持 1–5 星与文字评价，每人每书一次。
- **本卷评论**：阅读器内按当前分卷加载评论（同一卷内切换章节时保持同一批评论，与站点一致），支持浏览、发表、回复、点赞、删除与举报。
- **段评**：正文段落显示段评计数角标；点击角标查看段评线程；选中整段文字或从段评面板输入发表段评；支持回复、点赞、删除与举报。
- **消息中心与私信**：我的页新增消息入口与未读角标；消息分「我的消息（私信）」「回复我的」「@ 我的」「收到的赞」「新粉丝」「系统通知」六类；支持分页、全部已读、跳转对应内容、消息内回复/回赞、私信会话与发送。
- **用户主页与关注**：公开资料、发布的书籍、动态、公开书架、关注/粉丝列表；关注/取关与私信入口。
- **动态社区**：动态流（综合/关注）、动态详情、评论、点赞/收藏、发布短动态（文字、话题、图片、关联书籍）、删除自己的动态；支持举报动态与动态评论。

所有写操作需要登录。游客可以浏览评论、评分、段评、用户主页与动态；触发写操作时展示登录页，登录后留在当前页面。

## User Stories

### 作品评论

1. As a 游客, I want 在书籍详情页看到作品评论列表，so that 我能了解其他读者的评价。
2. As a 游客, I want 在热门与最新之间切换排序，so that 我能看到高赞或最新的评论。
3. As a 游客, I want 滚动到底部时加载更多评论，so that 我能继续阅读较早的评论。
4. As a 游客, I want 看到评论的作者头像、昵称、等级、发布时间、点赞数与回复数，so that 我能判断评论的时效与质量。
5. As a 游客, I want 看到回复预览并展开全部回复，so that 我能跟上讨论的上下文。
6. As a 游客, I want 看到「登录 / 注册 后参与评论」入口，so that 我知道需要登录才能发表。
7. As a 游客, I want 点击评论作者进入其用户主页，so that 我能了解对方。
8. As a 游客, I want 看到评论中的表情、换行、链接与图片，so that 内容完整可读。
9. As a 登录用户, I want 发表作品评论，so that 我能分享阅读感受。
10. As a 登录用户, I want 在评论中使用表情，so that 表达更丰富。
11. As a 登录用户, I want 在评论中 @ 我关注的人，so that 对方能收到提醒。
12. As a 登录用户, I want 在评论中附加图片，so that 我能分享截图或插图。
13. As a 登录用户, I want 回复某条评论或某条回复，so that 我能参与讨论。
14. As a 登录用户, I want 给评论或回复点赞、取消点赞，so that 我能表达认同。
15. As a 登录用户, I want 删除自己的评论或回复，so that 我能撤回误发内容。
16. As a 登录用户, I want 举报评论并选择原因、填写说明、选择是否拉黑对方，so that 我能反馈违规内容。
17. As a 登录用户, I want 复制评论链接或在网页打开评论，so that 我能分享讨论。
18. As a 读者, I want 评论列表支持下拉刷新，so that 我能看到最新内容。
19. As a 读者, I want 评论加载失败时看到错误提示与重试，so that 我能恢复。
20. As a 读者, I want 发表评论时看到发送状态与失败原因，so that 我能修正或重试。
21. As a 读者, I want 空评论区显示明确的空状态，so that 我知道还没有人评论。

### 评分

22. As a 游客, I want 在书籍详情页看到评分星级与评分人数，so that 我能快速判断口碑。
23. As a 游客, I want 评分人数不足时看到「暂无评分」，so that 不展示不可靠的平均分。
24. As a 游客, I want 查看评分列表并切换热门与最新排序，so that 我能阅读评价内容。
25. As a 登录用户, I want 点击评分区域打开评分面板，so that 我能给书籍评分。
26. As a 登录用户, I want 选择 1–5 星并填写文字评价后提交，so that 我的评分被记录。
27. As a 登录用户, I want 已评分后看到自己的星级且不能重复评分，so that 规则明确。
28. As a 登录用户, I want 在评分列表中回复、点赞、举报评价，so that 我能参与互动。
29. As a 登录用户, I want 评分提交失败时看到原因并重试，so that 我能完成评分。
30. As a 游客, I want 未登录时点击评分区域被引导登录，so that 我知道需要登录。

### 本卷评论

31. As a 读者, I want 在阅读器内打开「本卷评论」，so that 我不用回到详情页就能看讨论。
32. As a 读者, I want 本卷评论按当前分卷加载，so that 评论与正在读的卷对应。
33. As a 读者, I want 在本卷评论中切换热门与最新排序并加载更多，so that 我能浏览讨论。
34. As a 登录用户, I want 在本卷评论中发表、回复、点赞、删除与举报，so that 我能参与卷级讨论。
35. As a 游客, I want 阅读本卷评论但不能发言，so that 我能浏览内容。
36. As a 读者, I want 本卷评论加载失败时看到重试入口，so that 我能恢复。

### 段评

37. As a 读者, I want 在正文中看到有段评的段落角标与数量，so that 我知道哪些段落有讨论。
38. As a 读者, I want 段评角标不影响正文排版与分页，so that 阅读位置保持稳定。
39. As a 读者, I want 点击角标打开该段落的段评线程，so that 我能查看讨论。
40. As a 读者, I want 在段评线程中看到段落摘录与评论列表，so that 我理解上下文。
41. As a 读者, I want 通过选中整段文字或段评面板的输入入口发表段评，so that 我能参与段落讨论。
42. As a 登录用户, I want 在段评中回复、点赞、取消点赞、删除自己的评论与举报，so that 我能完整互动。
43. As a 读者, I want 段落 hash 过期时自动刷新段落元数据并重试发表，so that 发表不因正文版本变化失败。
44. As a 游客, I want 查看段评但不能发表，so that 我能浏览内容。
45. As a 读者, I want 段评面板支持分页加载与下拉刷新，so that 我能浏览完整讨论。

### 消息中心与私信

46. As a 登录用户, I want 在「我的」看到消息入口与未读角标，so that 我知道有新消息。
47. As a 登录用户, I want 在「我的」Tab 上看到未读总数，so that 我不用进入页面就知道有未读。
48. As a 登录用户, I want 查看「回复我的」「@ 我的」「收到的赞」「新粉丝」「系统通知」「我的消息」六类消息，so that 我能分类处理。
49. As a 登录用户, I want 每类消息显示未读数，so that 我能定位未读。
50. As a 登录用户, I want 分页加载更多消息，so that 我能查看历史。
51. As a 登录用户, I want 一键全部已读，so that 我能清空未读。
52. As a 登录用户, I want 点击消息跳转到对应书籍评论、段评、动态评论或用户主页，so that 我能查看上下文。
53. As a 登录用户, I want 在消息内直接回复评论或给评论点赞，so that 我能快速互动。
54. As a 登录用户, I want 查看私信会话列表与未读数，so that 我能找到对话。
55. As a 登录用户, I want 进入私信会话查看历史消息并发送新消息，so that 我能与对方交流。
56. As a 登录用户, I want 对方不可私信时看到原因，so that 我知道无法发送。
57. As a 登录用户, I want 私信消息只在内存中保存、不写入磁盘，so that 隐私安全。
58. As a 登录用户, I want 退出登录后清除消息与私信数据，so that 账号隔离。
59. As a 游客, I want 在「我的」看到登录提示而不是消息入口，so that 我知道登录后可用。

### 用户主页与关注

60. As a 游客/登录用户, I want 查看用户主页的头像、昵称、等级、签名、关注数、粉丝数与徽章，so that 我能了解对方。
61. As a 游客/登录用户, I want 查看用户发布的书籍、动态与公开书架，so that 我能发现更多内容。
62. As a 登录用户, I want 关注或取消关注用户，so that 我能追踪其动态。
63. As a 登录用户, I want 查看关注列表与粉丝列表，so that 我能管理关系。
64. As a 登录用户, I want 从用户主页发起私信，so that 我能联系对方。
65. As a 登录用户, I want 查看自己的主页，so that 我能看到自己的公开资料。
66. As a 游客, I want 点击关注或私信时被引导登录，so that 我知道需要登录。
67. As a 登录用户, I want 用户公开书架不可见时看到说明，so that 我知道对方未公开。

### 动态社区

68. As a 游客, I want 在发现页进入动态社区，so that 我能浏览社区内容。
69. As a 游客, I want 在综合与关注动态流之间切换，so that 我能看到不同来源的内容。
70. As a 游客, I want 查看动态详情，包括正文、图片、话题、关联书籍与互动数据，so that 我能了解动态。
71. As a 游客, I want 在动态流与详情中看到评论与回复，so that 我能参与讨论。
72. As a 登录用户, I want 给动态点赞、取消点赞、收藏与取消收藏，so that 我能表达喜欢与留存。
73. As a 登录用户, I want 在动态下发表评论、回复、点赞与删除自己的评论，so that 我能互动。
74. As a 登录用户, I want 发布短动态，支持文字、话题、图片与关联书籍，so that 我能分享内容。
75. As a 登录用户, I want 删除自己的动态，so that 我能撤回内容。
76. As a 登录用户, I want 举报动态或动态评论，so that 我能反馈违规内容。
77. As a 登录用户, I want 看到动态未读提示，so that 我知道有新内容。
78. As a 游客, I want 在动态中点击关联书籍进入书籍详情，so that 我能发现书籍。
79. As a 读者, I want 动态图片可点开查看大图并双指缩放，so that 我能看清细节。
80. As a 读者, I want 动态流支持下拉刷新与分页加载，so that 浏览流畅。

### 跨功能

81. As a 用户, I want 未登录时触发写操作弹出登录页，登录后留在当前页面并可继续操作，so that 不丢上下文。
82. As a 用户, I want 会话失效时被提示重新登录，so that 我能恢复。
83. As a 用户, I want 列表在加载中显示骨架或进度、空状态与错误重试，so that 状态清晰。
84. As a 用户, I want 社区内容层不使用 Liquid Glass，仅功能层使用玻璃，so that 可读性与性能稳定。
85. As a 用户, I want 支持 Dynamic Type、VoiceOver、Reduce Transparency 与 Reduce Motion，so that 无障碍可用。
86. As a 用户, I want 深色模式下评论、消息、动态与阅读器保持一致，so that 夜间使用舒适。
87. As a 用户, I want 评论、消息与动态分页缓存减少重复请求，so that 浏览流畅。
88. As a 用户, I want 举报原因与字数限制由站点接口返回，so that 规则与网页一致。
89. As a 用户, I want 在评论或动态中打开网页链接时使用系统浏览器，so that 浏览安全。

## Implementation Decisions

### 范围与导航

- 第二版主题为「社区与消息」，覆盖作品评论、评分、本卷评论、段评、消息中心、私信、用户主页与关注、动态社区、举报。
- 保持三 Tab 信息架构：发现、书架、我的。
  - 发现页导航栏新增「动态」入口，push 动态流页面；有未读动态时显示红点。
  - 我的页新增「消息」行与未读数；登录后新增「我的主页」行；「我的」Tab 显示未读总数徽标。
  - 书籍详情页在目录下方新增「评分」与「作品评论」区块；书名区域展示评分星级与评分人数。
  - 阅读器顶部控制条新增「本卷评论」入口；段评角标显示在段落末尾，点击打开段评面板。
- 新增导航目的地：消息中心、私信会话、用户主页、关注列表、粉丝列表、动态流、动态详情、发布动态、评论线程、举报面板。
- 消息跳转使用统一的 `MessageTarget` 解析结果：书籍评论与评分评论进入书籍详情并定位到对应根评论；段评进入阅读器对应章节并打开该段落的段评面板；动态评论进入动态详情并定位评论；关注、粉丝、点赞、私信进入对应用户主页或会话；系统通知打开其目标或展示详情。
- 游客态与登录态：读接口不传 `security_key`，写接口必须传；无会话时触发写操作展示登录页，登录成功后关闭登录页并保留当前页面与输入内容；收到 `code: 8` 时交给现有会话管理器处理并提示重新登录。

### API 契约

- 主 BFF 基址沿用 `https://www.lightnovel.fun/api/pc-proxy`；评论读取走站点评论代理 `https://api.lightnovel.fun/pc-comment-proxy`（网页对评论读取关闭签名），失败时回退主 BFF 一次；写操作走主 BFF。
- 所有请求为 `POST application/json`，`security_key` 放在请求体顶层；成功响应 `{code: 0, data, t}`；分页字段兼容 `page_info` 与 `pagination`；读请求保留一次瞬时错误重试，写请求不重试。
- 书籍评论、本卷评论与评分列表：`/api/new-content-read/get-book-comments`，请求字段 `book_id`、`volume_id`、`chapter_id`、`view`（评分时传 `rating`）、`comment_id`（取指定根评论时传）、`page`、`pageSize`、`comment_sort`（`hot` 或 `latest`）、`rating_filter`（`all`）、`include_user_interactions`（`1`）、可选 `security_key`；书级评论传 `volume_id: 0` 与 `chapter_id: 0`，本卷评论传 `volume_id` 与 `chapter_id: 0`；响应包含 `list`、`page_info`、`root_comment`、`rating_state{has_rated, rating_stars, comment_id}`、`rating_summary{average_rating, rating_count, rating_displayable, rating_status}`、`rating_filter_counts`、`viewer`。
- 段评列表：`/api/new-content-read/get-paragraph-comments`，请求字段 `book_id`、`chapter_id`、`body_version`、`paragraph_no`、`paragraph_hash`、`page`、`pageSize`；段评回复列表：`/api/new-content-read/get-paragraph-comment-replies`，额外传 `comment_id`（父评论）。
- 发表书籍评论、本卷评论或评分评论：`/api/discuss/publish-book-comment`，请求字段 `security_key`、`book_id`、`volume_id`、`chapter_id`、`root_comment_id`、`reply_comment_id`、`content`、可选 `mention_uids`、可选 `media_json`、`rating_stars`（评分时为 1–5，其余为 0）、`read_duration_seconds`（0）。发表根评论时两个评论 ID 为 0；回复根评论时 `root_comment_id` 为根评论 ID、`reply_comment_id` 为 0；回复某条回复时 `root_comment_id` 为根评论 ID、`reply_comment_id` 为被回复回复 ID。
- 点赞书籍评论、本卷评论或评分评论：`/api/discuss/like-book-comment`，请求字段 `security_key`、`book_id`、`volume_id`、`chapter_id`、`comment_id`、`root_comment_id`（与网页一致传 0）、`act`（`like` 或 `unlike`）；响应返回 `liked` 与 `like_count`。
- 删除书籍评论、本卷评论或评分评论：`/api/new-content-read/delete-book-comment`，请求字段 `security_key`、`book_id`、`volume_id`、`chapter_id`、`comment_id`、`root_comment_id`（删除根评论为 0，删除回复为根评论 ID）。
- 发表段评：`/api/new-content-read/publish-paragraph-comment`，请求字段 `security_key`、`book_id`、`chapter_id`、`body_version`、`paragraph_no`、`paragraph_hash`、`paragraph_excerpt`、`content`、`mention_uids`；回复段评：`/api/new-content-read/publish-paragraph-comment-reply`，额外传 `comment_id`（根评论）与 `reply_comment_id`（被回复评论或 0）；段评点赞：`/api/new-content-read/toggle-paragraph-comment-vote`，请求字段包含上述段落定位字段、`comment_id`、`act`、`reply_comment_id`（0）；删除段评：`/api/new-content-read/delete-paragraph-comment`，请求字段包含段落定位字段、`comment_id`、`reply_comment_id`。
- 段评发表返回 `paragraph_hash_mismatch` 时，重新请求章节段落接口，用最新的 `selection_body_version` 与段落 `selection_hash` 重试一次，失败则展示错误。
- 评论表情列表：`/api/bff/comment-emoji-list-v1`；举报原因：`/api/bff/report-reasons-v1`；提交举报：`/api/bff/submit-report-v1`，请求字段 `security_key`、`target_type`、`target_id`、`parent_id`、`book_id`、`volume_id`、`chapter_id`、`dynamic_id`、`reason_code`、`reason_text`、`content_snapshot`、`block_user`。举报目标类型使用站点取值：`book`、`book_comment`、`rating_comment`、`paragraph_comment`、`dynamic`、`dynamic_comment`、`user`。
- 图片上传：`/api/dynamic/upload-image-v1`，multipart 字段 `file`、`security_key`、`scene`（评论用 `book_comment`，动态用 `dynamic`）；响应包含 `url`、`res_url`、`res_path`、`stored_url`、`source_url`、`width`、`height`、`res_id`。
- 消息中心：`/api/bff/message-unread-v1`；分类列表使用 `/api/bff/message-replies-v1`（`@` 分类加 `filter: mention`）、`/api/bff/message-likes-v1`、`/api/bff/message-fans-v1`、`/api/bff/message-system-v1`，分页参数 `page`（网页为 0 起页）、`page_size`；全部已读与分类已读使用 `/api/bff/message-mark-read-v1`（`scope: all` 或 `scope: category` + `category`），附 `ts` 与 `nonce`；私信使用 `/api/bff/dm-conversations-v1`、`/api/bff/dm-messages-v1`、`/api/bff/dm-send-v1`、`/api/bff/dm-mark-read-v1`、`/api/bff/dm-thread-state-v1`。
- 用户与关注：`/api/bff/public-user-home-v1`、`/api/bff/public-user-bookshelf-v1`、`/api/bff/user-following-v1`、`/api/bff/user-followers-v1`、`/api/bff/toggle-user-follow-v1`、`/api/bff/my-profile-v1`；`@` 提及候选来自当前登录用户的关注列表。
- 动态：`/api/dynamic/get-feed-v1`（`tab` 取 `mixed` 或 `follow`，`cursor`、`page`、`page_size`、`pageSize`）、`/api/dynamic/get-detail-v1`、`/api/dynamic/get-comments-v1`、`/api/dynamic/publish-comment-v1`、`/api/dynamic/toggle-like-v1`、`/api/dynamic/toggle-favorite-v1`、`/api/dynamic/toggle-comment-vote-v1`、`/api/dynamic/delete-comment-v1`、`/api/dynamic/publish-short-post-v1`（`content` 与 `summary` 为正文、`media_json`、`topic_tags`、关联书籍使用 `target_type: book`、`target_id: <book id>` 与嵌套 `extension: { quote_book: {...} }`、`feed_scope: follow`、`visibility: public`、`request_id`）、`/api/dynamic/delete-dynamic-v1`、`/api/dynamic/get-topic-tags-v1`、`/api/dynamic/get-unread-v1`、`/api/dynamic/mark-read-v1`、`/api/dynamic/get-user-feed-v1`。
- 消息内回复与回赞复用评论接口：按 `MessageTarget` 解析评论作用域与根评论/回复 ID，回复走 `publish-book-comment` 或 `publish-paragraph-comment-reply`，回赞走 `like-book-comment` 或 `toggle-paragraph-comment-vote`。
- 分页差异封装在网络层：书籍评论、段评、关注/粉丝列表、`public-user-home-v1` 与 `public-user-bookshelf-v1` 为 1 起页（2026-12-27 实测 `page=0` 与 `page=1` 均返回 `page_info.cur=1`，`page=2` 返回 `cur=2`）；消息分类列表为 0 起页；私信列表/消息默认发送 0 起页并按响应 `page_info.cur`/`pagination` 自动适配 1 起页服务端；动态流使用游标与页码；UI 层统一使用 1 起页，客户端负责换算与 `has_next` 兼容。

### 数据模型

- `Comment`：`id`、`rootCommentID`、`replyToCommentID`、`author`、`content`、`media`、`publishedAt`、`likeCount`、`liked`、`replyCount`、`replies`、`isMine`、`ratingStars`、`commentType`。
- `CommentAuthor`：`uid`、`nickname`、`avatarURL`、`levelName`、`medals`、`followed`、`canDM`、`dmDisabledReason`。
- `CommentPage`：`items`、`page`、`hasMore`、`total`、`rootComment`、`ratingState`、`ratingSummary`。
- `RatingSummary`：`average`、`count`、`displayable`、`status`、`hasRated`、`myStars`、`myCommentID`。
- `CommentScope`：`.book`、`.volume`、`.rating`、`.paragraph`、`.dynamic`。
- 段落元数据：`ParagraphBlock` 增加 `paragraphHash`、`commentCount`；章节文档增加 `selectionBodyVersion`；段落 DTO 与选择节点 DTO 增加 `paragraphHash` 或 `selectionHash`、`commentCount`。
- `MessageSummary`：`unreadCount` 与 `replyCount`、`mentionCount`、`likeCount`、`fanCount`、`systemCount`、`dmCount`。
- `MessageCategory`：`.dm`、`.reply`、`.mention`、`.like`、`.fan`、`.system`。
- `MessageItem`：`id`、`category`、`title`、`content`、`quoteText`、`sourceUser`、`time`、`unread`、`target`、`likeUsers`。
- `MessageTarget`：`.bookComment(bookID:volumeID:commentID:)`、`.paragraphComment(bookID:chapterID:paragraphNo:)`、`.dynamicComment(dynamicID:commentID:)`、`.user(uid:)`、`.book(bookID:)`、`.none`，由消息的目标字段与目标链接解析。
- `DMConversation`、`DMMessage`、`DMThreadState`。
- `PublicUser`、`PublicUserRelation`、`FollowUser`、`FollowPage`、`PublicUserPage`、`PublicBookshelfPage`。
- `DynamicItem`：`id`、`author`、`content`、`media`、`topics`、`bookReference`、`eventType`、`likeCount`、`commentCount`、`favoriteCount`、`liked`、`favorited`、`time`、`read`。
- `DynamicPage`、`DynamicCommentPage`、`DynamicMedia`、`TopicTag`、`DynamicUnread`。
- `ReportReason`、`ReportTarget`、`CommentEmoji`、`UploadedMedia`。
- 书籍模型补充评分汇总字段：`ratingStarsAverage`、`ratingCount`、`ratingDisplayable`、`ratingStatus`；详情页与评分面板统一使用 0–5 星口径，不再展示 0–1 的 `rating_score`。

### 网络与缓存

- 扩展 `APIClient` 协议，按领域增加评论与评分、段评、消息与私信、用户与关注、动态、举报与表情、图片上传方法；`BFFAPIClient` 实现并保留现有方法签名。
- `BFFAPIClient` 增加评论代理基址；评论读取优先代理，代理失败回退主 BFF；其他接口走主 BFF。
- 新增社区 DTO 与映射，兼容站点双写法：`comment_id` 与 `commentId`、`stats.like_count` 与 `likeCount`、`interaction_state.liked` 与 `liked`、`reply_preview` 与 `replies`、`page_info` 与 `pagination`、`list` 与 `items`。
- 评论内容解析为安全文本：保留换行，替换表情码为内联图片，识别链接，渲染图片附件；不执行 HTML，不渲染脚本。
- 缓存策略：评论、评分、本卷评论、段评、用户主页、动态详情在内存中缓存 30 分钟；动态流缓存 5 分钟；消息与私信仅内存缓存 30 秒，不写入磁盘；退出登录清空全部社区缓存；发表、回复、点赞、删除、评分、关注后使对应缓存失效；下拉刷新跳过缓存。
- 未读状态：登录后拉取消息未读数并展示在「我的」Tab 与消息入口；打开消息分类或全部已读后更新本地计数；动态未读用于发现页「动态」入口红点；应用回到前台时刷新未读数；游客不请求未读接口。
- 图片上传流程：从相册选择图片，压缩到最长边不超过 1600 像素并转为 JPEG，单张上传失败提示重试；评论最多 9 张，动态最多 9 张。
- 消息与私信数据按登录用户隔离，退出登录时清除；游客状态下消息入口显示登录提示。

### 交互与视觉

- 视觉延续第一版令牌：页面底色、`surfaceContainer`、`primary`、`onSurface`、`onSurfaceVariant`、`outline` 与字号层级；内容层不使用 Liquid Glass；导航栏、TabBar、sheet、浮动操作条使用系统玻璃。
- 评论行采用列表布局：头像 36pt、昵称与等级一行、时间与元数据使用次级文字、正文使用正文字号、图片九宫格、底部点赞与回复按钮；回复预览最多两条，超出显示「展开 N 条回复」。
- 评论输入器为 sheet：多行输入、表情面板、@ 提及候选、图片附件、字数与发送状态；游客点击输入区展示登录引导。
- 评分面板为 sheet：1–5 星选择、必填文字评价、提交按钮、已评分状态；评分列表复用评论行样式并显示星级。
- 段评角标使用主色小字号标记并叠加在段落末尾，不参与正文排版与分页计算；段评面板为 sheet，顶部显示段落摘录，下方为评论列表与输入器。
- 消息中心使用下划线分类 Tab（我的消息、回复我的、@ 我的、收到的赞、新粉丝、系统通知），每类显示未读数；消息行显示头像、来源、内容摘要、时间与未读点；顶部提供「全部已读」。
- 私信会话使用左右气泡布局，底部输入栏；发送失败保留输入并提示重试；不可私信时显示站点返回的原因。
- 用户主页顶部展示头像、昵称、等级、签名、关注/粉丝数与徽章；下方为发布的书籍、动态、公开书架三个分段；关注按钮与私信按钮固定可见。
- 动态流卡片展示作者、正文、图片、话题、关联书籍卡片与互动栏；动态详情展示完整内容与评论区；发布动态为 sheet，支持文字、话题选择、图片选择与关联书籍。
- 举报面板为 sheet：原因列表来自站点接口、说明文本必填且满足最小长度、可选拉黑对方、提交后返回结果。
- 无障碍：所有交互控件命中区不小于 44pt；图片与头像提供 accessibilityLabel；评论、消息、动态支持 Dynamic Type；Reduce Transparency 时玻璃回退为不透明底色；Reduce Motion 时关闭非必要动画。

### 错误与边界

- 空列表显示明确空状态；分页加载失败保留已加载内容并提供重试。
- 内容已删除或无权限（`code: 1000`、`5001`）展示站点提示并允许返回。
- 重复评分展示「你已经评分过了」；评分人数不足时展示「暂无评分」。
- 图片上传失败、评论发送失败、私信发送失败均保留输入内容并展示错误。
- 段落 hash 过期按上述重试规则处理；段评数量变化时更新角标，不重建正文排版。
- 会话失效统一跳转登录；登录后刷新当前页面数据。

## Testing Decisions

- 好测试只验证外部行为：给定假 API 响应或请求，断言页面状态、模型输出、调用参数与用户可见结果，不验证私有实现细节。
- 首选且唯一的新增测试 seam 是现有 `APIClient` 协议：社区功能全部通过它接入，`FakeAPIClient` 扩展对应响应与调用记录；不新增协议 seam。
- DTO 映射测试使用现有 `MockURLProtocol` 固定 JSON fixtures，覆盖评论、评分、段评、消息、用户、动态、举报的字段兼容与分页换算。
- ViewModel 测试覆盖：书籍详情评论区与评分状态、阅读器本卷评论与段评（含 hash 重试）、消息中心分类与已读、私信发送与不可私信、用户主页与关注、动态流与发布、举报表单校验。
- 纯逻辑测试覆盖：评论内容解析（表情码、链接、换行、图片）、`MessageTarget` 解析、未读汇总与缓存失效。
- 既有测试模式可直接复用：`DiscoverAPIMappingTests` 的映射测试、`BookDetailViewModelTests` 与 `ReaderViewModelCacheTests` 的 ViewModel 测试、`FakeAPIClient` 与 `MockURLProtocol`。
- UI 测试覆盖：游客在书籍详情看到评论与登录引导、从「我的」进入消息中心、从发现页进入动态流、阅读器打开本卷评论；依赖真实网络时保留 `XCTSkip` 处理。
- 写接口（发表、回复、点赞、评分、关注、私信、发布动态、举报、上传图片）在单元测试中使用假客户端验证调用参数，不依赖真实账号；发布前用测试账号在真机或模拟器手动验证一次。

## Out of Scope

- 签到福利、轻币任务、勋章中心与勋章装备、勇者答题、阅读统计与年度报告。
- 长文文章发布、编辑与转载，动态投票、转发与引用；第二版动态仅支持短动态（文字、图片、话题、关联书籍）。
- 全文搜索、划词笔记、字典、TTS 听书、分享卡片。
- 整本离线下载与 EPUB 导出。
- iPad 专属布局、横屏双栏、多窗口。
- App Store 上架、TestFlight、多语言界面。
- 内购、轻币支付与章节解锁（保持跳转网页）。
- 用户黑名单管理（仅举报时可选拉黑一次）、消息推送（APNs）与后台刷新。

## Further Notes

- 研究依据：第一版 API 契约与现有客户端研究，以及 2026-12-27 对站点公开读接口与站点 JS 的接口复核。
- 站点事实：书籍详情评论为书级（`scope: book`），阅读器内为「本卷评论」（按 `volume_id` 加载，`chapter_id: 0`）；评分需要星级与文字评价，每人每书一次；评分展示受 `rating_displayable` 与最低人数/字数限制；段评按段落 hash 定位；@ 提及候选来自当前用户关注列表；举报说明最少 10 个有效文字（以接口返回为准）；评论读取走 `pc-comment-proxy`，写操作走主 BFF。
- 风险：站点接口可能改版；写接口尚未用真实账号验证，发布前需用测试账号逐项验证；消息目标字段存在多种写法，解析需覆盖 `target_*`、`jump_*` 与 `target_url`；评论内容包含表情码与图片占位，渲染需要防止注入；私信涉及隐私，不得落盘或写入日志。
- 验证要求：单元测试与 UI 测试通过；手动验证游客浏览、登录后发表评论/评分/段评/回复/点赞/删除/举报、消息跳转与私信、关注与动态发布；不提交 `security_key`、密码或站点正文。
