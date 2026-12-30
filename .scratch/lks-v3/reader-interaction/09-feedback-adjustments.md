# 阅读器交互调整（2026-12-30 反馈）

针对用户反馈调整正式阅读器：

1. **切换控制栏不再重排正文**：取消控制栏显隐触发的重新分页；分页与滚动都使用固定正文区域（安全区 + `max(8, 字号×0.5)` 边距），控制栏以 Liquid Glass 悬浮岛覆盖在正文上方，切换时正文位置、高度、分页完全不变。
2. **阅读设置改为悬浮岛屿面板**：移除 `.sheet` 抽屉；`Aa` 打开底部的玻璃浮层 `ReaderSettingsPanel`，不遮罩、不占满屏幕，调整字号/行距/主题/宽度/简繁时正文实时重排可见。评论、目录、搜索等仍保留现有抽屉。
3. **移除高亮入口**：划词菜单一级只剩“写笔记”“发表段评”“更多”（查词典、分享摘录、系统项）；`ReaderAnnotationAction.highlight` 与相关处理删除。
4. **搜索默认本章**：`BookSearchView` 新增“本章 / 全书”分段选择，默认“本章”，仅本地检索当前章节文档，不拉取目录与全书章节；切换到“全书”时才懒加载目录并并发检索全书。入口文案由“搜索本书”改为“搜索”。

实测（book 1338，字号 24，iPhone 18 Pro）：

- 控制栏显示 / 隐藏：`textView` frame 均为 `(20, 74, 362, 754)`，切换前后完全一致，正文无位移、无重排。
- 设置面板打开后调整字号 24 → 22，正文实时重排；面板为底部玻璃浮层，无全屏遮罩。
- 划词菜单：`["写笔记", "发表段评", "更多"]`，无“高亮”。
- 搜索：默认选中“本章”；输入“八奈见”后本地立即返回“本章共找到 135 处”，未触发目录请求；切换“全书”后显示“正在搜索 3/90 章…”。

验证：

- `./scripts/verify.sh` 通过。
- `ReaderInteractionUITests`（4 项通过）、`ReaderPaginationUITests`（3 项通过 1 项单页跳过）、`BookSearchUITests`、`ReaderAppliedScreenshotUITests` 通过。
- 截图证据：`.audit/screenshots/reader-interaction/feedback/`（`feedback-01-paged-visible.png`、`feedback-02-paged-hidden.png`、`feedback-03-settings-island.png`、`feedback-04-settings-live.png`、`feedback-05-selection-menu.png`、`feedback-06-search-default-chapter.png`、`feedback-07-search-chapter-results.png`、`feedback-08-search-whole-book.png`），以及更新后的 `.audit/screenshots/reader-interaction/applied/`。
