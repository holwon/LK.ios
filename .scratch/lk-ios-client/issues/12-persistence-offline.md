# 12 — 数据持久化与离线缓存

Type: grilling
Status: open
Blocked by: 05, 10

## Question

确定本地数据方案：

- 选型：SwiftData vs CoreData vs GRDB/SQLite vs 文件 + Codable；iOS 26+ 下的推荐。
- 数据模型：Book、Volume、Chapter、ReadingProgress、BookshelfItem、ReaderSettings、Bookmark、CachedChapter。
- 缓存：已读章节正文、图片、封面；容量上限（建议 200–500MB）、LRU、按 UID 隔离、退出登录清理。
- 离线：已读章节可离线打开；不做整本离线/EPUB（当前假设）。
- 迁移与版本：Schema 版本、轻量迁移。
- iCloud 同步：v1 是否做（建议不做，站点已同步）。

产出：数据模型图、存储表/文件布局、缓存淘汰策略、迁移计划。
