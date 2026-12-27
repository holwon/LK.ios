# 08: 段评

**What to build:** 正文段落显示段评数量角标；点击角标打开段评线程；通过段评面板输入或选中整段文字发表段评；支持回复、点赞/取消、删除自己的段评与举报；段落 hash 过期时自动刷新段落元数据并重试一次。段评角标不改变正文分页与阅读位置。

**Blocked by:** 05.

**Status:** ready-for-agent

- [ ] 章节段落元数据包含 `paragraphHash`、`commentCount` 与 `selectionBodyVersion`；有段评的段落在段末显示主色角标与数量，分页行数、页码与阅读位置保持不变。
- [ ] 分页与滚动模式下点击角标打开段评面板，顶部显示段落摘录与评论列表；支持分页加载与下拉刷新。
- [ ] 段评面板输入可发表段评；分页模式选中整段文字时提供段评入口；提交参数含 `book_id`、`chapter_id`、`body_version`、`paragraph_no`、`paragraph_hash`、`paragraph_excerpt`、`content`。
- [ ] 返回 `paragraph_hash_mismatch` 时重新请求章节段落接口，用最新 `selection_body_version` 与 `selection_hash` 重试一次；仍失败则展示错误并保留输入。
- [ ] 登录用户可回复、点赞/取消、删除自己的段评与举报；游客可查看，写操作走登录门禁；发表或删除后角标数量即时更新。
- [ ] 段评数据使用内存缓存 30 分钟；发表/回复/点赞/删除后缓存失效；下拉刷新跳过缓存。
- [ ] 交互控件命中区不小于 44pt；支持 Dynamic Type 与深色模式；段评面板使用系统 sheet 玻璃，正文内容层不使用 Liquid Glass。
- [ ] 单元测试覆盖 hash 重试、角标不改变分页、请求参数与 ViewModel；UI 测试覆盖段评角标与面板（依赖真实数据时 `XCTSkip`）。
