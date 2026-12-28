# 05: 划词高亮与笔记

**What to build:** 同一段落内的非空选区出现「高亮」「写笔记」「查词典」「分享摘录」；高亮四色叠加背景不改分页；笔记编辑器支持颜色、摘录预览、500 字、保存删除分享；锚点在正文版本变化后按摘录回退定位，找不到标记「正文已更新」；本书笔记列表按章节排列并可跳转；全局「笔记与书摘」按书分组；查词典用系统词典；数据按 UID 本地隔离。

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] 选区动作仅在单段落内出现，跨段落只保留系统复制；保留现有「发表段评」条件。
- [ ] `Annotation`/`AnnotationColor` 模型与按 UID 作用域的 `AnnotationStore`（原子写、内存缓存、退出登录切换不清空）。
- [ ] `AnnotationAnchorResolver` 按 bodyVersion + 绝对偏移定位，回退段落号/hash + 摘录匹配，失败置 `orphaned`。
- [ ] 正文 attributed string 叠加高亮背景；有笔记的高亮在段落末显示圆点；点击高亮打开详情。
- [ ] 笔记列表按章节与锚点排序，点击跳回页面并短暂闪烁；左滑删除；顶部导出 Markdown/纯文本到系统分享。
- [ ] 全局笔记页按书籍分组进入本书列表。
- [ ] `UIReferenceLibraryViewController` 查词典，无释义时提示。
- [ ] 单元测试覆盖锚点解析、孤立映射、存储隔离与导出内容；UI 测试覆盖列表跳转与预置数据显示。
