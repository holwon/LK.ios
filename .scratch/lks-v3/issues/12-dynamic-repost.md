# 12: 动态转发与引用卡片

**What to build:** 动态卡片底部在点赞/评论/收藏之外显示转发按钮与转发数，自己的动态不显示；转发面板展示被引用动态摘要、附言（≤300 字）与话题选择，可空附言直接转发；成功后新动态进入动态流、原动态计数增加、详情缓存失效；转发动态以引用卡片展示作者与内容，不可见时显示「原动态不可见」并可跳转原详情；失败保留输入；游客引导登录。

**Blocked by:** 02 网络契约层 — 第三版新增端点、DTO 与假客户端

**Status:** ready-for-agent

- [ ] `QuoteDynamic`/`RepostDraft`/`RepostResult` 模型与 `DynamicItem` 的 `repostCount`、`quoteDynamic` 字段。
- [ ] 动态项解析兼容 `repost_count`/`share_count`、`quote_dynamic`/`quoteDynamic` 与事件文案写法，`unavailable` 映射为 nil 摘要加标记。
- [ ] 发布复用 `publish-repost-v1`，携带 `quote_dynamic_id`、`content`、可选 `topic_tags`、`feed_scope` 与 `request_id`。
- [ ] `noop` 为真不增加计数；成功且非 noop 插入动态流顶部并刷新原动态与详情缓存。
- [ ] 转发面板 UI 与引用预览卡，样式沿用现有互动栏与内容层无玻璃规则。
- [ ] 单元测试覆盖解析、payload 与 noop 分支、计数更新；UI 测试覆盖面板与引用卡展示。
