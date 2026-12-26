# 05 — 阅读器排版、分页与进度锚定技术

Type: research
Status: resolved
Blocked by:

## Question

为中文长文本阅读器确定技术方案，目标接近 Google Play Books 的阅读体验：

- 排版引擎选型：SwiftUI Text vs TextKit 2 vs CoreText 自定义；CJK 断行、标点避头尾、首行缩进、ruby/注音（如站点有）。
- 分页：根据字体、字号、行高、页边距、安全区计算每页文本范围；章节超长（数万字）时的性能；预分页与懒加载。
- 翻页：`UIPageViewController` vs 自定义 `TabView(.page)` vs 手势 + 动画；点击左右区域、滑动、跨章翻页、横屏双栏。
- 滚动模式：与分页共用段落锚点；滚动到边界自动加载下一章。
- 进度锚定：站点 `reading-text-v1` 协议（`body_version`、`text_sha256`、`absolute_text_offset`、`coordinate_version`）如何映射到本地排版位置；排版变化后的恢复策略。
- 插图：解析 `body_html` 的 `<img>` 并按段落顺序布局；图片尺寸/比例未知时的占位与重排。
- 阅读设置：字体、字号、行高、主题（white/paper/gray/dark）、内容宽度、简繁转换；本地持久化与服务端同步。
- 段落级评论/划线：如何把屏幕位置映射回 `paragraph_no` 与字符偏移。
- 测试与基准：长章节、低端设备、动态字体、旋转。

产出：`.scratch/lk-ios-client/research/05-reader-engineering.md`，给出 2–3 个方案对比、推荐方案、关键伪代码与风险。

## Answer

1. **排版引擎**：正文不要用 SwiftUI `Text`（无行片段/分页/paragraphStyle API）；分页用 CoreText 自定义（按段 `CTTypesetterSuggestLineBreak` 或章级 `CTFramesetterCreateFrame` + `CTFrameGetVisibleStringRange`），滚动模式用 TextKit 2 `UITextView`（iOS 16+ 默认 TextKit 2，viewport 非连续布局）。详见 [research/05-reader-engineering.md](../research/05-reader-engineering.md) §2–§3。
2. **分页**：按段落测量行高再按页高装页；每页保存 `PageLine` 的 paragraphNo、paragraph 内 UTF-16 range、canonical code point range；首屏先出、后台完整分页；布局 key = chapterId + bodyVersion + textSha256 + 字号/行高/内容宽度/字体/简繁/视口/图片 aspect 版本。
3. **翻页**：v1 用 `UIPageViewController(.scroll)` + `UIViewControllerRepresentable`；点击左/右 30% 翻页、中间切换 chrome、横向滑动翻页；章边界预取下一/上一章。`TabView(.page)` 仅适合原型；横屏双栏/自定义 page curl 用 `UICollectionView` pager（v2，map 已把横屏双栏列为 out of scope）。
4. **进度锚定**：站点 `reading-text-v1` 的 `absolute_text_offset` 是 `reading_anchor.text` 的 **Unicode code point 偏移**（`char_count = Array.from(text).length`，`text_sha256 = SHA-256(UTF-8(text))`）；Swift 侧必须做 code point ↔ UTF-16 转换。恢复要求 `coordinate_version` + `body_version` + `text_sha256` 全部匹配且 `offset <= charCount`。
5. **两套坐标**：`reading_anchor.text` 含每段字面 `U+3000` 缩进、图片为零宽空行；`selection_text`/`paragraph_text` 不含缩进、图片为 `[res]...[/res]` 占位。不要把 `paragraphs[].start_offset` 直接当 `absolute_text_offset`；`first_line_indent` 在 detail 与 paragraphs 两个响应中不一致，按 `selection_nodes[].render.text_indent_em` 或字面 `U+3000` 二选一。
6. **排版变化恢复**：字号/行高/内容宽度/字体/简繁/视口变化只重建 `ChapterLayout`，用同一个 `absolute_text_offset` 重新映射；图片加载/字体注册完成后再恢复（站点前端 `ResizeObserver + load + document.fonts.ready + 3s timeout`）。`body_changed`/`offset_out_of_range` 时降级到 `paragraph_hash` 或 `progressPercent`。
7. **插图**：按 `selection_nodes` 的 image 节点顺序布局；`asset.width/height` 实测为 0，用默认宽高比 0.72 占位，异步解析 `CGImageSource` 像素尺寸后从该图片页开始重排；`body_html` 的 `<img>` 作为 fallback，绝不自行拼接 `[res]` URL。
8. **阅读设置**：站点默认 `fontSize=18`（14–24）、`lineHeight=2`、`theme=white|paper|gray|dark`、`contentWidth=narrow|standard|wide`、`traditionalChinese=false`；本地持久化 + `save-my-reader-settings-v1` 同步（字段以 01 票实测为准）；简繁只转显示、不改缓存原文，转换长度变化时回退段落级锚点。
9. **段评/划线**：用 `paragraph_no` + `paragraph_hash`（实测 = SHA-256(UTF-8(paragraph_text))）+ paragraph 内 UTF-16 range；屏幕点 → `CTLineGetStringIndexForPosition` → 行内偏移 → paragraph 偏移；v1 段评只读。
10. **性能与测试**：普通 20–30k 字章节单 framesetter 足够；>60k 或自定义 CJK 标点挤压 kerns 用 Yuedu 式窗口化（64k 最小窗口/最多 8 窗口/8k overlap；Yuedu 实测 400k 字 iOS 26.5 全分页 3.9s→1.36s）。测试覆盖 `reading_anchor.text` 重建 + SHA/char_count、code point/UTF-16、分页不丢字、锚点兼容矩阵、图片重排、Dynamic Type、旋转、iPhone SE 低端机。
11. **完整报告**：[research/05-reader-engineering.md](../research/05-reader-engineering.md)
