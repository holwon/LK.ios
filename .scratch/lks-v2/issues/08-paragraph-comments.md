# 08: 段评

**What to build:** 正文段落显示段评数量角标；点击角标打开段评线程；通过段评面板输入或选中整段文字发表段评；支持回复、点赞/取消、删除自己的段评与举报；段落 hash 过期时自动刷新段落元数据并重试一次。段评角标不改变正文分页与阅读位置。

**Blocked by:** 05.

**Status:** resolved

- [x] 章节段落元数据包含 `paragraphHash`、`commentCount` 与 `selectionBodyVersion`；有段评的段落在段末显示主色角标与数量，分页行数、页码与阅读位置保持不变。
- [x] 分页与滚动模式下点击角标打开段评面板，顶部显示段落摘录与评论列表；支持分页加载与下拉刷新。
- [x] 段评面板输入可发表段评；分页模式选中整段文字时提供段评入口；提交参数含 `book_id`、`chapter_id`、`body_version`、`paragraph_no`、`paragraph_hash`、`paragraph_excerpt`、`content`。
- [x] 返回 `paragraph_hash_mismatch` 时重新请求章节段落接口，用最新 `selection_body_version` 与 `selection_hash` 重试一次；仍失败则展示错误并保留输入。
- [x] 登录用户可回复、点赞/取消、删除自己的段评与举报；游客可查看，写操作走登录门禁；发表或删除后角标数量即时更新。
- [x] 段评数据使用内存缓存 30 分钟；发表/回复/点赞/删除后缓存失效；下拉刷新跳过缓存。
- [x] 交互控件命中区不小于 44pt；支持 Dynamic Type 与深色模式；段评面板使用系统 sheet 玻璃，正文内容层不使用 Liquid Glass。
- [x] 单元测试覆盖 hash 重试、角标不改变分页、请求参数与 ViewModel；UI 测试覆盖段评角标与面板（依赖真实数据时 `XCTSkip`）。

## Answer

已实现并合入 `feat/lks-v2`（主要提交 `0a90626`，合并 `0be8672`）。段落元数据扩展、段评 API、段评角标（不改变分页与阅读位置）、段评面板与选中发表、`paragraph_hash_mismatch` 自动刷新并重试一次、角标计数即时更新、30 分钟缓存；代码审查后修正滚动模式布局影响。最终集成分支 `LKSTests` 共 523 个测试通过。
