# 05 — 阅读器排版、分页与进度锚定技术

> 研究日期：2026-12-26。目标平台：iOS 26+、Swift 6、SwiftUI（Liquid Glass）；v1 按 `map.md` 为 iPhone 竖屏，横屏双栏列为 v2 扩展点。
> 结论先行：**正文排版/分页用 CoreText 自定义引擎，滚动模式用 TextKit 2 `UITextView`，SwiftUI `Text` 只用于 chrome；翻页容器 v1 用 `UIPageViewController(.scroll)` 包装，长期可替换为自定义 `UICollectionView` pager。**

---

## 0. 结论摘要（给主 agent）

1. **不要用 SwiftUI `Text` 做正文排版或分页**。SwiftUI 没有公开的行片段/分页 API；`Text.Layout`/`TextRenderer` 面向自定义绘制效果，不是章节级布局引擎；`AttributeScopes.SwiftUIAttributes` 也没有 `paragraphStyle`/`firstLineHeadIndent`（只有 `alignment`、`lineHeight` 等少量属性）。见 [Text](https://developer.apple.com/documentation/swiftui/text)、[Text.Layout](https://developer.apple.com/documentation/swiftui/text/layout)、[TextRenderer](https://developer.apple.com/documentation/swiftui/textrenderer)、[SwiftUI Attributes](https://developer.apple.com/documentation/foundation/attributescopes/swiftuiattributes)。
2. **TextKit 2 适合滚动模式，不适合直接做多页分页**。`NSTextLayoutManager` 只有一个 `textContainer`（没有 TextKit 1 那种多容器分页）；Apple 论坛有专门的 “Page-based layouts with TextKit 2?” 讨论确认这一点（[Apple Developer Forums](https://developer.apple.com/forums/tags/wwdc21-10061)）。`NSTextViewportLayoutController` 的 viewport/非连续布局非常适合长章节滚动（[NSTextViewportLayoutController](https://developer.apple.com/documentation/uikit/nstextviewportlayoutcontroller)、[Meet TextKit 2, WWDC21](https://developer.apple.com/videos/play/wwdc2021/10061/)）。
3. **分页用 CoreText**：`CTFramesetterCreateFrame` + `CTFrameGetVisibleStringRange` 天然给出每页字符范围（[CTFramesetterCreateFrame](https://developer.apple.com/documentation/coretext/ctframesettercreateframe(_:_:_:_:))、[CTFrameGetVisibleStringRange](https://developer.apple.com/documentation/coretext/ctframegetvisiblestringrange(_:))）。更推荐按段落用 `CTTypesetterSuggestLineBreak` 测量行、再按页高装页；这样每段成本有界，也天然支持插图块和段落级锚点（[CTTypesetterSuggestLineBreak](https://developer.apple.com/documentation/coretext/cttypesettersuggestlinebreak(_:_:_:))）。
4. **`reading-text-v1` 的唯一持久锚点是 `absolute_text_offset`**：它是 `reading_anchor.text` 的 **Unicode code point 偏移**（站点前端用 `Array.from(text).length === char_count` 校验），不是 UTF-16、不是字节、不是页号。Swift 侧必须显式做 code point ↔ UTF-16 转换。协议还要求 `coordinate_version`、`body_version`、`text_sha256` 三者与当前章节一致，`absolute_text_offset <= char_count`。见 §1 与站点前端 `DAgtMK5I.js`。
5. **`reading_anchor.text` 与 `selection_text` 是两套坐标**：前者包含每个 block 的字面 `U+3000` 缩进、图片是空行（零字符）；后者不含缩进、图片是 `[res]…[/res]` 占位（样本中 42 个字符）。不要把 `paragraphs[].start_offset` 直接当 `absolute_text_offset`。
6. **排版变化不改变锚点**：字号/行高/内容宽度/字体/简繁/视口变化只重建 `ChapterLayout`，然后用同一个 `absolute_text_offset` 重新求 block → 页/滚动位置。图片加载完成、字体注册完成后再恢复，避免“先恢复后跳动”。站点前端也是用 `ResizeObserver + load + document.fonts.ready + 3s timeout` 后再 `scrollTo(absoluteTextOffset)`（`CRMYwpDP.js`）。
7. **阅读设置按站点默认**：`fontSize=18`（范围 14–24）、`lineHeight=2`、`theme ∈ {white, paper, gray, dark}`、`contentWidth ∈ {narrow, standard, wide}`、`traditionalChinese=false`；站点前端字段是 camelCase，服务端设置接口（Android 文档记录）是 `save-my-reader-settings-v1`，字段 `font_size / line_height / theme / page_mode / traditional_chinese / updated_at`。见 §1.4。
8. **插图按 `selection_nodes` 的 image 节点顺序布局**；`asset.width/height` 实测为 0，必须先占位（默认宽高比 0.72，Android 参考实现）再异步解析真实像素尺寸；图片加载后从该图片所在页开始重排，当前阅读锚点保持不变。`body_html` 的 `<img>` 作为 fallback 配对来源，绝不自行拼接 `[res]` URL。
9. **段评/划线用 `paragraph_no` + `paragraph_hash`**（实测 `paragraph_hash = SHA-256(UTF-8(paragraph_text))`）+ paragraph-local UTF-16 range。屏幕点 → `CTLineGetStringIndexForPosition` → 行内偏移 → paragraph 内偏移。见 §3.9。
10. **翻页 v1 用 `UIPageViewController(.scroll)`**：成熟、手势/动画由系统处理；点击左/右 30% 翻页、中间切换 chrome；跨章在距离边界 1–2 页时预取下一章。`TabView(.page)` 只适合原型（页面集合静态、内存不可控、无真正双页）；横屏双栏/自定义 page curl 用 `UICollectionView` 自定义 pager（v2）。见 §2.3。
11. **性能基线**：普通 20–30k 字章节单 framesetter 足够；≥60k 字或加入自定义 CJK 标点挤压 kerns 后，改用段落对齐窗口（Yuedu `CoreTextChapterFramesetter`：64k 最小窗口、最多 8 窗口、8k overlap）。Yuedu 实测 100k 字 iOS 27.2 模拟器 first page/full pagination ≈ 65/282 ms；400k 字 iOS 26.5 ≈ 3,390/3,900 ms（窗口化后 116/1,360 ms）。见 §5。
12. **测试必须覆盖**：`reading_anchor.text` 重建 + SHA-256/char_count 校验、code point/UTF-16 转换、分页不丢字/不重复、锚点兼容矩阵、图片占位重排、Dynamic Type、旋转、iPhone SE 级低端机。见 §6。

---

## 1. 站点 `reading-text-v1` 契约（2026-12-26 实测）

### 1.1 `get-chapter-detail` 的 `reading_anchor`

请求（公开书，只读）：

```http
POST https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-chapter-detail
Content-Type: application/json

{"book_id":33224,"chapter_id":324571}
```

响应中 `data.body_snapshot.reading_anchor` 的实测结构（正文用省略号代替，不保存站点正文）：

```json
{
  "coordinate_version": "reading-text-v1",
  "body_version": 2,
  "text": "　　第一段……\n　　第二段……\n……",
  "text_sha256": "ca7ed4116f6cfced2818aa7d816029166c1f01beff2500fc0e4da2f1d990cde7",
  "char_count": 2095
}
```

已核验：

- `SHA-256(text.encode("utf-8")) == text_sha256`（样本完全相等）。
- `len(text) == char_count == 2095`，即 `char_count` 是 **Unicode code point 数**，不是 UTF-16 code unit 数，也不是字节数。
- `body_snapshot.body_version` 与 `reading_anchor.body_version` 一致（样本均为 2）。
- `body_snapshot.checksum` 是另一个字段，和 `reading_anchor.text_sha256` 不是同一个东西；进度恢复只认 `reading_anchor.text_sha256`。

同一响应里还有：

- `body_snapshot.body_html`：`<p class="ln-paragraph">　　段落……</p>` 形式，图片是 `<img src="https://api.lightnovel.fun/upload-files/...?m=...&t=...">`。**不要从 `[res]` 自行拼 URL**。
- `body_snapshot.paragraphs[]`：`paragraph_no / block_type / text / first_line_indent`。注意：该数组的 `first_line_indent` 在样本中全部为 0，但 `body_html` 每段都有字面 `U+3000 U+3000`；不要据此重复加缩进。
- `body_snapshot.selection_text / selection_char_count / selection_body_version`：供段评/选择用的另一套文本，不含首行缩进，图片为 `[res]...[/res]` 占位。
- `body_snapshot.reading_anchor`：仅用于阅读进度坐标。

### 1.2 `get-chapter-paragraphs` 的节点结构

请求：

```http
POST https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-chapter-paragraphs
Content-Type: application/json

{"book_id":33224,"chapter_id":324572}
```

响应 `data` 的关键字段：

| 字段 | 含义 | 实测注意 |
|---|---|---|
| `body_version` | 正文版本 | 与 `get-chapter-detail` 的 `reading_anchor.body_version` 对应 |
| `selection_body_version` | 选择/段评版本 | 样本与 `body_version` 相同 |
| `selection_text` | 段评/选择坐标文本 | 不含首行缩进；图片为 `[res]...[/res]`，样本 3 张图各 42 字符 |
| `selection_char_count` | `selection_text` 的 code point 数 | 样本 19,651 |
| `selection_nodes[]` | 按正文顺序的节点（paragraph / image） | **布局顺序的权威来源** |
| `selection_paragraphs[]` | 段评用段落表 | 含 `paragraph_no / paragraph_hash / selection_start_offset / selection_end_offset` |
| `paragraphs[]` | 段落元数据 | 含 `paragraph_no / paragraph_hash / paragraph_text / paragraph_excerpt / first_line_indent / render_hint / start_offset / end_offset / comment_count` |

`selection_nodes[]` 的字段（实测）：

```json
{
  "node_no": 21,
  "node_type": "image",
  "selectable": 0,
  "selection_start_offset": 581,
  "selection_end_offset": 623,
  "selection_hash": "",
  "first_line_indent": 0,
  "render": {
    "render_rule_version": "2026-11-24-legacy-paragraph-boundaries-v15",
    "block_spacing_before": 0,
    "block_spacing_after": 12,
    "text_indent_em": 0
  },
  "block_id": 121051689,
  "asset_id": 312088,
  "asset_key": "",
  "asset": {
    "asset_id": 312088,
    "chapter_id": 324572,
    "asset_type": "image",
    "legacy_res_key": "ext:53da51d562f3b9fbadd88cb0e061",
    "legacy_resid": 0,
    "source_url": "https://api.lightnovel.fun/upload-files/images/...?m=...&t=...",
    "stored_url": "https://api.lightnovel.fun/upload-files/images/...?m=...&t=...",
    "width": 0,
    "height": 0,
    "mime_type": "",
    "size_bytes": 0,
    "meta_json": [],
    "created_at": "2026-10-20 15:37:54",
    "updated_at": "2026-10-20 15:37:54"
  },
  "comment_count": 0
}
```

段落节点的 `text_content` 不含 `U+3000`，但 `render.text_indent_em` 表示是否应加 2em 首行缩进；`body_html` 则把缩进写成字面 `U+3000 U+3000`。两者不能同时叠加。

### 1.3 三套坐标空间

| 坐标空间 | 来源 | 单位 | 是否含首行缩进 | 图片如何表示 |
|---|---|---|---|---|
| `reading_anchor.text` | `get-chapter-detail.body_snapshot.reading_anchor` | Unicode code point | **含**字面 `U+3000`（每个 block 一行） | 空行，图片不占字符 |
| `selection_text` | `get-chapter-paragraphs.selection_text` | Unicode code point（`selection_char_count`） | 不含 | `[res]ext:...[/res]`，每张约 42 字符 |
| `paragraph_text` | `paragraphs[].paragraph_text` / `selection_paragraphs[].text_content` | 字符串（站点按 code point 处理） | 不含 | 无（图片不是 paragraph） |
| `absolute_text_offset` | 阅读进度记录 | Unicode code point into `reading_anchor.text` | 含 | 零宽（落在空行） |

`paragraph_hash` 实测：

```
paragraph_hash = SHA-256(UTF-8(paragraph_text))
```

样本第一个段落（正文不落库，只保留校验关系）：

```
paragraph_text = "（示例段落文本，实际正文不落库）"
paragraph_hash = "<SHA-256(UTF-8(paragraph_text))>"
```

实测样本的 `paragraph_hash` 与 `SHA-256(UTF-8(paragraph_text))` 完全相等；测试用合成文本即可。

### 1.4 站点前端如何校验/恢复（第一手实现）

站点前端 chunk `/_nuxt/mx07f1to/DAgtMK5I.js`（压缩单行；2026-12-26 抓取）包含：

```js
// 解析/校验 reading_anchor
const x = t => {
  if (!p(t) || t.coordinate_version !== "reading-text-v1" || typeof t.text !== "string") return;
  const e = n(t.body_version), o = n(t.char_count);
  if (!e || o === undefined || !f(t.text_sha256) || Array.from(t.text).length !== o) return;
  return { coordinateVersion: "reading-text-v1", bodyVersion: e, text: t.text, textSha256: t.text_sha256, charCount: o };
};

// 解析进度记录
const v = t => {
  // ...
  const e = t.coordinate_version ?? t.coordinateVersion;
  const s = n(t.body_version ?? t.bodyVersion);
  const h = t.text_sha256 ?? t.textSha256;
  const i = e === "legacy-percentage-v1";
  if (!i && e !== "reading-text-v1" || !o || !a || s === undefined || !i && !s || !g || !f(h)) return;
  const u = n(t.absolute_text_offset ?? t.absoluteTextOffset);
  // ...
  return { coordinateVersion: e, bodyVersion: s, textSha256: h, absoluteTextOffset: u,
           anchorAvailable: !i && l(t.anchor_available ?? t.anchorAvailable) && u !== undefined,
           progressPercent: ..., settingsHash: ... };
};

// 兼容性检查
const m = (t, e) => !!(e && e.charCount > 0 && t.anchorAvailable &&
  t.coordinateVersion === e.coordinateVersion &&
  t.bodyVersion === e.bodyVersion &&
  t.textSha256 === e.textSha256 &&
  t.absoluteTextOffset !== undefined &&
  t.absoluteTextOffset <= e.charCount);
```

`CRMYwpDP.js`（阅读页 chunk）包含：

- `tn(html, readingAnchor, convert)`：遍历 DOM text nodes，`p/div/h1.../li/pre/tr` 等 block 元素之间插入 `\n`，跳过 `script/style/template/rt/rp`，对每个 text node 记录 `data-reading-coordinate-start` / `data-reading-coordinate-length`；最后校验 `P.join("") === readingAnchor.text && M === readingAnchor.charCount`，否则 `mapped=false`。
- `an(container, readingAnchor)`：从当前滚动视口顶部找第一个可见 text span，二分找 text node 内偏移，返回 `absolute_text_offset`（code point）。
- `$a(container, readingAnchor, offset)`：按 offset 找 span + text node 偏移，`window.scrollTo` 恢复；等待 `ResizeObserver`、图片 `load`、`document.fonts.ready`，并有 3 秒 timeout。
- `sa()`：构造进度记录：
  ```js
  {
    bookId, chapterId, volumeId,
    coordinateVersion: readingAnchor.coordinateVersion,
    bodyVersion: readingAnchor.bodyVersion,
    textSha256: readingAnchor.textSha256,
    absoluteTextOffset: an(...),
    progressPercent: ve().progressPercent,
    anchorAvailable: true,
    settingsHash: `${w.fontSize}|${w.lineHeight}|${w.contentWidth}|${w.traditionalChinese ? "tw" : "cn"}`,
    updatedAt: Date.now()
  }
  ```
- `bt()`：调用 `h.reader.saveReaderHistory(bookId, chapterId, { volumeId, progressPercent, lastPosition, readFinished, resume: record })`；服务端返回 `reason` 可能为：
  `saved`、`duplicate`、`stale`、`timestamp_conflict`、`body_changed`、`offset_out_of_range`。
- `la()`：恢复逻辑：`legacy-percentage-v1` → 按 `progressPercent` 滚；否则先检查 `m(record, readingAnchor)`，再 `$a(...)`；不兼容或无法映射 → 回到章首。
- 本地缓存 key：`lk-reading-resume-v1:<uid|guest>:<bookId>`。

站点阅读设置默认值（同 chunk）：

```js
const Fa = { fontSize: 18, lineHeight: 2, theme: "white", contentWidth: "standard", traditionalChinese: false };
// fontSize clamp 14...24
// theme ∈ white|paper|gray|dark
// contentWidth ∈ narrow|standard|wide
```

### 1.5 站点契约的坑（必须写进实现）

1. **`first_line_indent` 不一致**：`get-chapter-detail.body_snapshot.paragraphs[].first_line_indent` 在样本中全为 0，但 `body_html` 有字面 `U+3000`；`get-chapter-paragraphs.paragraphs[].first_line_indent` 在样本中 61/62 为 1。**不要用 detail 的 `first_line_indent` 决定缩进**；用 `selection_nodes[].render.text_indent_em` 或 `body_html` 的字面空格，二选一。
2. **图片零宽**：`reading_anchor.text` 中图片位置是空行，图片不占 code point；`selection_text` 中图片占 `[res]` 42 字符。做进度映射时按 `reading_anchor.text`；做段评/选择映射时按 `selection_text`。
3. **`paragraphs[]` 与 `selection_nodes[]` 数量不一致**：样本 324572 有 649 个 nodes（646 paragraph + 3 image），但 `paragraphs[]` 只有 633 条（空段落可能不进入 `paragraphs[]`）。用 `selection_nodes[].selection_start_offset/end_offset` 与 `paragraphs[].start_offset/end_offset` 做区间匹配，不要假设数组下标一一对应。
4. **`render_rule_version` 会变**：样本 `2026-11-24-legacy-paragraph-boundaries-v15`。把它记入本地 `ChapterDocument` 的 layout fingerprint；未知版本时退回 `body_html` + 默认 2em/12pt 间距。
5. **`body_version` 与 `text_sha256` 必须同时匹配**：只匹配 `body_version` 不够；正文可能被修正但版本号未变（或反之）。站点前端的 `m()` 就是两者都校验。
6. **`absolute_text_offset` 的边界**：0 表示章首；`char_count` 表示章末；站点 `m()` 允许 `offset <= charCount`。恢复时若 `offset == charCount`，显示最后一页；不要 `+1`。
7. **`selection_text` 中的 `[res]` 不能显示**：渲染时必须用 `selection_nodes[].asset.source_url` 或 `body_html` 的 `<img>`；`[res]` 只在纯文本 fallback 中替换为“插图暂时无法加载”。
8. **ruby**：站点样本（324571/324572/324578）没有 `<ruby>`；`selection_nodes` 也没有 ruby 类型。若未来出现 `<ruby>`，用 CoreText `CTRubyAnnotation`（[CTRubyAnnotationCreate](https://developer.apple.com/documentation/coretext/ctrubyannotationcreate(_:_:_:_:))、[kCTRubyAnnotationAttributeName](https://developer.apple.com/documentation/coretext/kctrubyannotationattributename)）或退化为 `base(annotation)` 文本；不要假设 SwiftUI `Text` 能渲染注音。

---

## 2. 方案对比

### 2.1 排版引擎：SwiftUI Text vs TextKit 2 vs CoreText 自定义

| 维度 | SwiftUI `Text` | TextKit 2 | CoreText 自定义 |
|---|---|---|---|
| 首行缩进 / 段距 / 行高 | 公开的 SwiftUI attribute scope 只有 `alignment`、`lineHeight` 等；没有 `paragraphStyle`/`firstLineHeadIndent`；只能插入全角空格 hack（[SwiftUI Attributes](https://developer.apple.com/documentation/foundation/attributescopes/swiftuiattributes)） | 完整 `NSParagraphStyle`：`firstLineHeadIndent`、`lineSpacing`、`minimumLineHeight`、`maximumLineHeight`、`paragraphSpacing`（[NSParagraphStyle](https://developer.apple.com/documentation/uikit/nsparagraphstyle)、[firstLineHeadIndent](https://developer.apple.com/documentation/uikit/nsparagraphstyle/firstlineheadindent)） | 完整 `CTParagraphStyle`，同上；可直接控制 `CTTypesetter` 行断点 |
| CJK 断行 / 避头尾 | 系统实现但不透明、不可查询、不可定制 | 系统 CJK 断行；iOS 17 起对中文/日文/韩文有额外改进，但按 text style 生效（[WWDC23 10058](https://developer.apple.com/videos/play/wwdc2023/10058/)） | `CTTypesetterSuggestLineBreak` + 自定义禁则/标点挤压；YueduCoreText 0.7.0 按 CLREQ/JLREQ 实现（[README](https://github.com/CHANG-JUI-LIN/YueduCoreText#readme)、[CoreTextLineBreaker.swift](https://github.com/CHANG-JUI-LIN/YueduCoreText/blob/main/Sources/YueduCoreText/Engine/CoreTextLineBreaker.swift)） |
| 分页 | **无 API**；无法获取 line fragment，无法算页范围 | **单 `NSTextContainer`**；无多容器分页；需枚举 `NSTextLayoutFragment`/`NSTextLineFragment` 自行切页（[NSTextLayoutManager](https://developer.apple.com/documentation/uikit/nstextlayoutmanager)、[论坛](https://developer.apple.com/forums/tags/wwdc21-10061)） | `CTFramesetterCreateFrame` 填满一页，`CTFrameGetVisibleStringRange` 返回本页范围，天然级联（[文档](https://developer.apple.com/documentation/coretext/ctframegetvisiblestringrange(_:))） |
| 数万字章节性能 | 不透明，无法插入测量 | viewport 布局对滚动极好；全章 `ensureLayout` 可能昂贵（[WWDC21](https://developer.apple.com/videos/play/wwdc2021/10061/)） | 单 framesetter 20–30k 字够用；>60k 或自定义 CJK kerns 用窗口化/按段 typesetter（[Yuedu 实测](https://github.com/CHANG-JUI-LIN/Yuedu-reader/commit/66debe506788ac54f2b628ca19ac48cef85f50b5)） |
| 选择 / 链接 / 无障碍 | 基础（`Text` 只读） | `UITextView` 原生支持选择、链接、无障碍；iOS 16 起 `UITextView` 默认 TextKit 2（[WWDC22 10090](https://developer.apple.com/videos/play/wwdc2022/10090/)） | 需自己实现 `CTLine` 命中测试、选择、链接、`UIAccessibilityElement` |
| 插图 | 简单但不可控 | `NSTextAttachment` / `NSTextAttachmentViewProvider`（[NSTextAttachment](https://developer.apple.com/documentation/uikit/nstextattachment)、[ViewProvider](https://developer.apple.com/documentation/uikit/nstextattachmentviewprovider)） | block image / `CTRunDelegate`，完全可控 |
| Ruby/注音 | 无公开支持 | 需实测（文档没有专门 ruby API） | `CTRubyAnnotation` 原生（[CTRubyAnnotation](https://developer.apple.com/documentation/coretext/ctrubyannotation)） |
| 适合用途 | 工具栏、按钮、设置项、短标签 | 滚动模式正文；分页的备用测量 | **分页模式正文**；高排版质量 |

**结论**：正文不要用 SwiftUI `Text`；**分页 CoreText，滚动 TextKit 2**。如果团队不想维护两套引擎，退路是 CoreText 全栈（分页 + 自绘滚动），但滚动模式的选择/无障碍工作量会明显增加。

### 2.2 分页 + 渲染架构

| 方案 | 分页方式 | 渲染方式 | 优点 | 缺点 | 建议 |
|---|---|---|---|---|---|
| A. TextKit 2 全栈 | 枚举 `NSTextLayoutFragment`/`NSTextLineFragment`，按行高累加切页；或每页一个 `UITextView` | `UITextView`/自定义 `NSTextLayoutManager` viewport | 现代 API、选择/链接/无障碍好、滚动性能好 | 单容器无原生多页；跨页段落切片/附件/ruby 复杂；页范围不如 CoreText 直观 | 滚动模式首选；分页 v1 不推荐 |
| B. CoreText 全栈 | 按段 `CTTypesetter` 或章级 `CTFramesetter`；页范围 `CTFrameGetVisibleStringRange` | 自绘 `CTLine`/`CTFrame` 到 `UIView` | 精确页范围、CJK 可控、长章节可分窗口、插图/ ruby 可控 | 选择/无障碍/链接要自己做；代码量大 | **分页模式推荐**；滚动可后续补 |
| C. 混合（推荐） | 分页用 CoreText；滚动用 TextKit 2 `UITextView` | CoreText 页面自绘 + `UITextView` | 分页质量 + 滚动开发效率；共享文档/锚点模型 | 两引擎 metrics 可能轻微漂移，需要 golden test；两套渲染路径 | **v1 推荐**；如果漂移不可接受，收敛到 B |
| D. 采用 YueduCoreText（MPL-2.0） | 包内 `BrowserLayoutSession` 分页/连续文档 | 包内 display list + CoreText | 直接获得 HTML/CSS/CJK/ruby/图片分页，最快接近生产质量 | 第三方依赖、MPL-2.0 文件级 copyleft、API 较大、需要版本锁定 | 可作为加速器/对照实现，不作为唯一计划 |

### 2.3 翻页容器：UIPageViewController vs TabView(.page) vs 自定义

| 方案 | 翻页/动画 | 双页/横屏 | 性能/内存 | 开发成本 | 结论 |
|---|---|---|---|---|---|
| `UIPageViewController` | `.scroll` / `.pageCurl`；系统手势 + 动画；`setViewControllers` 程序化跳页（[文档](https://developer.apple.com/documentation/uikit/uipageviewcontroller)、[setViewControllers](https://developer.apple.com/documentation/uikit/uipageviewcontroller/setviewcontrollers(_:direction:animated:completion:))） | `isDoubleSided` + `.mid` spine，但 `spineLocation` 仅在 `.pageCurl` 下有效（[isDoubleSided](https://developer.apple.com/documentation/uikit/uipageviewcontroller/isdoublesided)、[spineLocation](https://developer.apple.com/documentation/uikit/uipageviewcontroller/optionskey/spinelocation)） | 子 VC 生命周期由系统管理；预取/复用需自己控制 | 低–中（`UIViewControllerRepresentable` 包装） | **v1 推荐**（`.scroll`） |
| `TabView(.page)` | `PageTabViewStyle` 的 paged 滚动（[PageTabViewStyle](https://developer.apple.com/documentation/swiftui/pagetabviewstyle)） | 无真正双页 | TabView 的子视图集合是静态的；数百页需要窗口化/重建，内存不可控 | 低 | 原型/短内容可以；长章节不推荐 |
| 自定义 `UICollectionView` pager | 横向 paging + cell 复用/预取；可自定义 page curl/转场 | 可做双页/横屏（每 cell 两页） | 最好：cell 复用、prefetch、可控缓存（[UICollectionView](https://developer.apple.com/documentation/uikit/uicollectionview)、[CompositionalLayout](https://developer.apple.com/documentation/uikit/uicollectionviewcompositionallayout)） | 中–高 | v2 横屏双栏/高级动画首选 |
| 手势 + 自定义动画 | 完全自定义 interactive transition | 可任意 | 取决于实现 | 高（取消、回弹、无障碍、旋转） | 除非要做仿真 page curl，否则不建议 |

**v1 交互建议**（参考 Android `ReaderScreen.kt:449-520` 与 Yomiru `reader_page.dart:5900-6140`、`:7080-7095`）：

- 左 30% 点击 → 上一页；右 30% 点击 → 下一页；中间 40% → 显示/隐藏 chrome。
- 横向滑动：右滑上一页、左滑下一页；滑动阈值约屏宽 10%。
- 章边界：最后一页继续左滑/点击 → 下一章第一页；第一页右滑 → 上一章最后一页。预取下一章/上一章，未就绪时显示“正在进入下一章…”占位页。
- 竖向滚动模式：中间 30–70% 区域点击切换 chrome；底部接近边界时自动加载下一章。
- iOS 边缘右滑返回会与横向翻页冲突：阅读页禁用 `interactivePopGestureRecognizer`，或使用自定义容器；不要依赖系统导航返回手势。

---

## 3. 推荐方案（v1）

### 3.1 总体架构

```text
SwiftUI App
└─ ReaderScreen (SwiftUI)
   ├─ ReaderChrome (top/bottom bars, Liquid Glass, settings sheet)
   └─ ReaderContainerView (UIViewControllerRepresentable)
      └─ ReaderContainerController (UIViewController)
         ├─ PagedMode: ReaderPagerController (UIPageViewController, .scroll)
         │  ├─ ReaderPageViewController(pageLocation)
         │  │  └─ ReaderPageView (UIView, CoreText draw)
         │  └─ PageSequence / ChapterPrefetcher
         └─ ScrollMode: ReaderScrollController
            └─ UIScrollView + [ChapterTextView] (UITextView, TextKit 2)

Shared:
  ChapterRepository (BFF)
  ChapterDocumentBuilder (selection_nodes → blocks + anchor map)
  CoreTextPaginator (per-paragraph CTTypesetter)
  PaginationCache (LRU)
  ReadingProgressStore (local + server)
  ReaderSettingsStore
```

原则：

- **一个 `ChapterDocument` 同时服务分页、滚动、段评、划线、TTS 预留**。不要为分页和滚动各建一套文本模型。
- **页面/滚动位置是输出，不是身份**。身份是 `(chapterId, absolute_text_offset)`；页号、scrollY 都可重建。Yuedu 的文章也强调 “Page numbers are output, not source truth”（[From WebView to CoreText](https://yuedureader.com/2026/05/20/from-webview-to-coretext/)）。
- **所有排版参数进入 layout fingerprint**；任何参数变化只重建 layout，不重置进度。

### 3.2 数据模型

```swift
struct ReadingAnchor: Codable, Equatable, Sendable {
    let coordinateVersion: String   // "reading-text-v1"
    let bodyVersion: Int
    let text: String
    let textSha256: String
    let charCount: Int
}

struct ReadingProgressRecord: Codable, Equatable, Sendable {
    let bookId: Int
    let chapterId: Int
    let volumeId: Int
    let coordinateVersion: String
    let bodyVersion: Int
    let textSha256: String
    let absoluteTextOffset: Int
    let progressPercent: Double
    let anchorAvailable: Bool
    let settingsHash: String?
    let updatedAt: Date
}

struct ChapterDocument: Sendable {
    let chapterId: Int
    let volumeId: Int
    let bodyVersion: Int
    let anchor: ReadingAnchor
    let blocks: [ReaderBlock]
    let paragraphsByNo: [Int: ParagraphMeta]
    let anchorMap: AnchorMap
}

enum ReaderBlock: Sendable {
    case paragraph(ParagraphMeta, text: String, indentEm: Int,
                   spacingBefore: Double, spacingAfter: Double)
    case image(ImageBlock)
}

struct ParagraphMeta: Sendable, Hashable {
    let paragraphNo: Int
    let paragraphHash: String       // SHA-256(UTF-8(paragraph_text))
    let selectionRange: Range<Int>  // code points in selection_text
    let anchorRange: Range<Int>     // code points in reading_anchor.text
    let commentCount: Int
}

struct ImageBlock: Sendable {
    let assetId: Int
    let sourceURL: URL
    let placeholderAspect: Double   // width / height, default 0.72
    var pixelSize: CGSize?
}

struct AnchorMap: Sendable {
    struct Entry: Sendable {
        let blockIndex: Int
        let anchorRange: Range<Int> // code points in reading_anchor.text
        let indentCodePoints: Int   // leading U+3000 stripped from display
    }
    let canonicalText: String
    let entries: [Entry]

    func entry(forAnchorOffset offset: Int) -> Entry? { /* binary search */ }
    func anchorOffset(blockIndex: Int, utf16Offset: Int) -> Int { /* reverse map */ }
}
```

### 3.3 `ChapterDocumentBuilder`：从两套响应构造文档

输入：

- `ChapterDetailResponse`：`body_snapshot.reading_anchor`、`body_html`、`body_snapshot.paragraphs`。
- `ChapterParagraphsResponse`：`selection_nodes`、`selection_paragraphs`、`paragraphs`。

步骤：

1. **优先用 `selection_nodes` 作为 block 顺序**：
   - `node_type == "paragraph"`：`text = node.text_content`，`indentEm = node.render.text_indent_em`，`spacingBefore/After = node.render.block_spacing_before/after`。
   - `node_type == "image"`：`ImageBlock(assetId: node.asset.asset_id, sourceURL: node.asset.source_url, placeholderAspect: 0.72)`；`asset.width/height` 为 0 时不要相信。
   - 空段落/空节点保留为 `spacer` 或跳过（但要计入 anchor 映射）。
2. **用 `selection_start_offset/end_offset` 与 `paragraphs[].start_offset/end_offset` 匹配 `paragraph_no/paragraph_hash/comment_count`**。不要用数组下标。
3. **计算 `anchorRange`**：按 `selection_nodes` 顺序扫描 `reading_anchor.text`：
   - 对 paragraph node：从 cursor 起找到 `text_content`（允许前面的 `U+3000`/空格），记录 start/end；cursor 移到该 block 末尾的 `\n` 之后。若 `absolute_text_offset` 落在段首缩进 `U+3000` 内，归到该段 offset 0。
   - 对 image node：在 `reading_anchor.text` 中该 block 是空行，记录 `start == end == cursor`（零宽），cursor 移到下一行。
   - 最后校验 `reconstructed == reading_anchor.text`、`char_count`、`SHA-256`；失败则退回“仅 paragraph 级锚点”，并标记 `anchorQuality = .paragraphOnly`。
4. **校验**：`SHA-256(canonicalText.utf8) == anchor.textSha256` 且 `canonicalText.unicodeScalars.count == anchor.charCount`；不通过则不要用该 anchor 恢复进度，退到 `progressPercent`。
5. **段落缩进**：显示文本去掉开头 `U+3000`（若有），用 `NSParagraphStyle.firstLineHeadIndent = CGFloat(indentEm) * fontSize`；`AnchorMap.Entry.indentCodePoints` 记录去掉的 code point 数。若选择保留字面 `U+3000`，则不要设置 `firstLineHeadIndent`，但 copy/搜索会带空格，不推荐。

### 3.4 分页算法：按段落 `CTTypesetter` + 行高装页

推荐**按段落测量**，而不是整章一个 `CTFramesetter`：

- 每段最多几百到几千字，`CTTypesetterCreateWithAttributedString` 成本有界；
- 段落可以跨页，页内只存 `CTLine` 行对象/范围；
- 插图是独立 block，不需要 `CTRunDelegate`；
- 长章节（>60k）天然不会触发“整章 typesetter + CJK kerns”爆炸；
- 段落级 line metrics 可缓存，字号变化只重算受影响段落（可选优化）。

伪代码：

```swift
struct PageLine: @unchecked Sendable {
    let paragraphNo: Int
    let utf16Range: NSRange        // in paragraph text
    let anchorRange: Range<Int>    // in reading_anchor.text (code points)
    let line: CTLine               // 只读绘制；不要跨 executor 写
    let ascent: CGFloat
    let descent: CGFloat
    let leading: CGFloat
    let isFirstLineOfParagraph: Bool
}

struct PageLayout: @unchecked Sendable {
    let pageIndex: Int
    let lines: [PageLine]
    let images: [ImageBlock]
    let anchorRange: Range<Int>    // code points covered by this page
}

final class CoreTextPaginator {
    func paginate(document: ChapterDocument,
                  settings: ReaderSettings,
                  contentSize: CGSize) -> [PageLayout] {
        let contentWidth = contentSize.width
        let contentHeight = contentSize.height
        var pages: [PageLayout] = []
        var currentLines: [PageLine] = []
        var currentImages: [ImageBlock] = []
        var usedHeight: CGFloat = 0

        func flush() {
            guard !currentLines.isEmpty || !currentImages.isEmpty else { return }
            pages.append(PageLayout(pageIndex: pages.count,
                                    lines: currentLines,
                                    images: currentImages,
                                    anchorRange: /* min...max */))
            currentLines.removeAll()
            currentImages.removeAll()
            usedHeight = 0
        }

        for block in document.blocks {
            switch block {
            case .paragraph(let meta, let text, let indentEm, let before, let after):
                usedHeight += CGFloat(before)
                let attributed = AttributedStringBuilder.paragraph(
                    text: text, meta: meta, settings: settings, indentEm: indentEm)
                let typesetter = CTTypesetterCreateWithAttributedString(attributed)
                var start = 0
                var lineIndex = 0
                while start < attributed.length {
                    let count = CTTypesetterSuggestLineBreak(typesetter, start, contentWidth)
                    guard count > 0 else { break }
                    let line = CTTypesetterCreateLine(
                        typesetter, CFRange(location: start, length: count))
                    var ascent: CGFloat = 0, descent: CGFloat = 0, leading: CGFloat = 0
                    _ = CTLineGetTypographicBounds(line, &ascent, &descent, &leading)
                    let lineHeight = ascent + descent + leading + settings.lineSpacing
                    if usedHeight + lineHeight > contentHeight, usedHeight > 0 { flush() }
                    currentLines.append(PageLine(... lineHeight ...))
                    usedHeight += lineHeight
                    start += count
                    lineIndex += 1
                }
                usedHeight += CGFloat(after)
            case .image(let image):
                let height = image.displayHeight(width: contentWidth)
                if usedHeight + height > contentHeight, usedHeight > 0 { flush() }
                currentImages.append(image)
                usedHeight += height
            }
        }
        flush()
        return pages
    }
}
```

注意：

- `CTTypesetterSuggestLineBreak` 的宽度要扣掉 `firstLineHeadIndent`（第一行）或 `headIndent`（其余行）；`CTParagraphStyle` 的 `firstLineHeadIndent` 会参与 typesetter 的断行，但要写测试确认。
- `CTLineGetTypographicBounds` 返回的 width 可能包含 trailing whitespace；必要时 trim trailing space 并重新创建 line（YueduCoreText 有同样处理，见 `CoreTextLineBreaker.swift:169-217`）。
- 中文行高：用 `ascent + descent + leading`，再叠加 `lineSpacing`；如果 `lineHeight` 是倍数（如 2.0），用 `fontSize * lineHeight` 作为 `minimumLineHeight`/`maximumLineHeight`，并确保 ruby/emoji 不被裁剪。
- 段落首行缩进：`firstLineHeadIndent = 2 * fontSize`（W3C clreq 推荐 2em；见 [W3C clreq §6.3.2](https://www.w3.org/TR/clreq/)）；站点 `render.text_indent_em` 优先。
- 段间距：`paragraphSpacing = render.block_spacing_after`（样本 12），默认 12pt。
- 断行模式：用 `NSLineBreakMode.byWordWrapping`（默认），让 CoreText 按 Unicode line breaking 处理 CJK；不要用 `.byCharWrapping` 做正文（会允许在闭标点前断行，破坏避头尾）。`NSParagraphStyle.lineBreakStrategy` 的 `.pushOut` 是西文 orphan word 策略，不是中文禁则；中文禁则需要自己实现 post-pass（见 §3.4 后文）或使用 YueduCoreText 的 CJKTypography。
- 标题/分隔符：`block_type` 或文本为 `◇` 时按样式区分；不要当作普通段落。

### 3.5 渲染：`ReaderPageView`

```swift
final class ReaderPageView: UIView {
    var page: PageLayout?
    var theme: ReaderTheme = .white

    override func draw(_ rect: CGRect) {
        guard let ctx = UIGraphicsGetCurrentContext(), let page else { return }
        theme.background.setFill()
        ctx.fill(bounds)

        ctx.saveGState()
        ctx.textMatrix = .identity
        ctx.translateBy(x: 0, y: bounds.height)
        ctx.scaleBy(x: 1, y: -1)

        for line in page.lines {
            let x = contentRect.minX
            let y = contentRect.maxY - line.originY - line.ascent
            ctx.textPosition = CGPoint(x: x, y: y)
            CTLineDraw(line.line, ctx)
        }
        ctx.restoreGState()

        for image in page.images {
            image.uiImage?.draw(in: image.rect(in: contentRect))
        }
    }
}
```

- `CTLineDraw` 的坐标是 CoreText 的 y-up；UIKit 的 `draw(_:)` 是 y-down，所以先 flip。
- 高亮/下划线：不要修改 `CTLine`；在绘制文字前，用 `CTLineGetOffsetForStringIndex` 计算每行的起止 x，画半透明圆角矩形（[CTLineGetOffsetForStringIndex](https://developer.apple.com/documentation/coretext/ctlinegetoffsetforstringindex(_:_:_:))）。
- 点击命中：`CTFrameGetLines` + `CTFrameGetLineOrigins` 或直接保存每行 `lineRect`；`CTLineGetStringIndexForPosition`（[文档](https://developer.apple.com/documentation/coretext/ctlinegetstringindexforposition(_:_:))）。
- 无障碍：`ReaderPageView.isAccessibilityElement = true`，`accessibilityLabel` 为本页纯文本；段评/划线元素作为 `UIAccessibilityElement` 子元素（后续）。

### 3.6 滚动模式：TextKit 2 `UITextView`

- `UITextView` 从 iOS 16 起默认使用 TextKit 2（WWDC22 10090 明确说所有 UIKit/AppKit 文本控件使用 TextKit 2，包括 `UITextView`）。初始化可用 `init(usingTextLayoutManager: true)`（[UITextView](https://developer.apple.com/documentation/uikit/uitextview/init(usingtextlayoutmanager:))），通过 `textLayoutManager` 访问（[textLayoutManager](https://developer.apple.com/documentation/uikit/uitextview/textlayoutmanager)）。
- 设置：`isEditable = false`、`isSelectable = true`、`textContainerInset = .zero`、`textContainer.lineFragmentPadding = 0`、`contentInsetAdjustmentBehavior = .never`；背景/文字颜色按主题。
- Attributed string 与分页共用 `AttributedStringBuilder`；段落样式相同。
- 顶部可见位置：
  ```swift
  func topAnchorOffset(in textView: UITextView) -> Int? {
      let point = CGPoint(x: 0, y: textView.contentOffset.y + textView.adjustedContentInset.top)
      guard let lm = textView.textLayoutManager,
            let fragment = lm.textLayoutFragment(for: point) else { return nil }
      // 用 fragment 的 textLineFragments + characterIndex(for:) 找行内偏移
      // 再通过 AnchorMap 转成 canonical offset
  }
  ```
  `NSTextLineFragment.characterIndex(for:)` 是官方 API（[文档](https://developer.apple.com/documentation/uikit/nstextlinefragment/characterindex(for:))）。
- 长章节高度：`NSTextLayoutManager.usageBoundsForTextContainer` 给出当前布局的 usage bounds（[文档](https://developer.apple.com/documentation/uikit/nstextlayoutmanager/usageboundsfortextcontainer)）；viewport 布局会估算总高度，UI 上不要依赖精确总页数。
- 滚动到边界自动加载下一章：
  - 方案 A（v1 推荐）：`UIScrollView` 垂直堆叠当前章/下一章的 `UITextView`（`isScrollEnabled = false`），外层 `UIScrollView` 统一滚动；接近底部 1 屏时插入下一章并预取，滚动位置按 `(chapterId, absoluteTextOffset)` 记录。
  - 方案 B：单 `UITextView` 到章末后 push/切换下一章；交互上不如 A 连续，但实现简单。
  - 不要用嵌套 `UITextView` 自身滚动 + 外层 `UIScrollView` 滚动（手势冲突）。
- 模式切换：分页 ↔ 滚动时，用当前 `absolute_text_offset` 映射到目标模式；目标模式先完成首屏布局再恢复，避免闪跳。

### 3.7 翻页容器：`UIPageViewController`

```swift
final class ReaderPagerController: UIPageViewController,
                                   UIPageViewControllerDataSource,
                                   UIPageViewControllerDelegate {
    private let sequence: PageSequence

    init(sequence: PageSequence) {
        self.sequence = sequence
        super.init(transitionStyle: .scroll,
                   navigationOrientation: .horizontal,
                   options: nil)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        dataSource = self
        delegate = self
        setViewControllers([makeVC(sequence.currentLocation)],
                           direction: .forward, animated: false)
    }

    func pageViewController(_ pvc: UIPageViewController,
                            viewControllerBefore vc: UIViewController) -> UIViewController? {
        guard let loc = (vc as? ReaderPageViewController)?.location,
              let prev = sequence.location(before: loc) else { return nil }
        return makeVC(prev)
    }

    func pageViewController(_ pvc: UIPageViewController,
                            viewControllerAfter vc: UIViewController) -> UIViewController? {
        guard let loc = (vc as? ReaderPageViewController)?.location,
              let next = sequence.location(after: loc) else { return nil }
        return makeVC(next)
    }

    private func makeVC(_ loc: PageLocation) -> UIViewController {
        if let layout = sequence.layout(for: loc) {
            return ReaderPageViewController(location: loc, page: layout)
        }
        sequence.requestChapter(for: loc.chapterId)
        return ReaderLoadingPageViewController(location: loc)
    }
}
```

关键点：

- `UIPageViewControllerDataSource` 方法是同步的；不能在里面 `await` 网络。**必须在打开章节/翻到边界前预取**下一章/上一章（至少文本 + 图片尺寸；图片可后到）。
- 预取窗口：当前页距离章首/章尾 ≤ 2 页时，后台加载相邻章节；`PageSequence` 维护 `[chapterId: ChapterLayout]` LRU（当前 + 前后各 1）。
- 若用户快速滑到未加载的章：返回 `ReaderLoadingPageViewController`，并触发加载；加载完成后用 `setViewControllers([current], direction: .forward, animated: false)` 替换，或提示“正在进入下一章…”。Yomiru 在章边界用 72px overscroll 才触发切章，可作为交互参考（`reader_page.dart:5940-5966`）。
- `UIPageViewController` 的 `.pageCurl` 双面模式：`isDoubleSided = true` + `.mid` spine 只在 `.pageCurl` 有效；v1 默认 `.scroll`，不要为了“像书”强行 page curl（性能/手势/双页复杂度高）。
- 旋转/尺寸变化：`viewWillTransition(to:with:)` 里重新计算 `contentSize`，重建当前章 layout，并用当前 `absolute_text_offset` 恢复页；v1 iPhone 竖屏也要处理 Dynamic Island/安全区变化。

### 3.8 进度锚定与恢复

**保存**：

1. 当前页第一行/滚动顶部 → `PageLine`/`NSTextLineFragment` → paragraph-local UTF-16 offset → `AnchorMap.anchorOffset` → `absolute_text_offset`（code point）。
2. 构造 `ReadingProgressRecord`：
   - `coordinateVersion = "reading-text-v1"`
   - `bodyVersion = anchor.bodyVersion`
   - `textSha256 = anchor.textSha256`
   - `absoluteTextOffset`
   - `progressPercent = absoluteTextOffset / max(1, charCount) * 100`（近似值；站点按滚动高度计算，真正恢复以 `absoluteTextOffset` 为准；不要用页号/总页数）
   - `anchorAvailable = true`
   - `settingsHash = "\(fontSize)|\(lineHeight)|\(contentWidth)|\(traditionalChinese ? "tw" : "cn")"`（站点格式；本地可加 fontFamily）
   - `updatedAt`
3. 本地先写 `UserDefaults`/SwiftData（按 `bookId`），再 debounce 800ms–1s 调 `save-book-history`/`saveReaderHistory`；退出/进后台强制 flush（`scenePhase`）。站点前端 2s 节流 + 800ms debounce，可参考 `CRMYwpDP.js` 的 `bt()`。
4. 服务端返回：
   - `saved` / `duplicate`：成功；
   - `stale` / `timestamp_conflict`：重新拉 `getReaderLibraryState`，按 `updatedAt` 取新；
   - `body_changed` / `offset_out_of_range`：本地 anchor 失效，降级到 `paragraph_hash` 或 `progressPercent`，不要重试同一 offset。

**恢复**：

```swift
func restore(record: ReadingProgressRecord,
             document: ChapterDocument,
             layout: ChapterLayout) -> PageLocation? {
    // 1. 兼容性
    guard record.coordinateVersion == "reading-text-v1",
          record.coordinateVersion == document.anchor.coordinateVersion,
          record.bodyVersion == document.anchor.bodyVersion,
          record.textSha256 == document.anchor.textSha256,
          record.absoluteTextOffset >= 0,
          record.absoluteTextOffset <= document.anchor.charCount
    else {
        return fallbackByParagraphOrPercent(record, document, layout)
    }
    // 2. code point -> block + UTF-16
    guard let entry = document.anchorMap.entry(forAnchorOffset: record.absoluteTextOffset) else {
        return fallbackByParagraphOrPercent(record, document, layout)
    }
    // 3. block -> page
    return layout.pageLocation(containing: entry.blockIndex,
                               anchorOffset: record.absoluteTextOffset)
}

func fallbackByParagraphOrPercent(...) -> PageLocation? {
    // 若 record 有 paragraphNo/paragraphHash（扩展字段），先按 hash 找段落；
    // 否则按 progressPercent * pageCount 取页；再否则章首。
}
```

**排版变化后的恢复**：

- 字号/行高/内容宽度/字体/简繁/视口变化：清空 `ChapterLayout`，用同一 `absolute_text_offset` 重新映射；不要重置到页首。
- 图片尺寸变化：只重排图片所在 block 之后的页；若当前页包含该图片，重新计算当前页并保持 anchor。
- 字体注册/图片加载：等待 `UIFont` 可用 + 图片尺寸已知（或 3s timeout）后恢复；站点前端 `$a()` 就是这种策略。
- 正文版本变化：若 `body_version` 或 `text_sha256` 变化，anchor 不可用；按 `paragraph_no + paragraph_hash` 找最近段落，否则 `progressPercent`，最后章首。不要把旧 offset 强加到新文本。

### 3.9 段落评论 / 划线

**命中测试**：

- 每页 `PageLine` 记录 `paragraphNo`、`utf16Range`（paragraph 内）、`lineRect`。
- 点 `(x, y)` → 找包含点的 line → `CTLineGetStringIndexForPosition(line, CGPoint(x: x - lineRect.minX, y: 0))` → 得到 line 的 UTF-16 index → 减去 `line.utf16Range.location` → paragraph 内 UTF-16 offset。
- 若点在行尾空白，clamp 到行末；若在段间距，归属上一段末尾/下一段开头（按 UX 定义，建议上一段末尾）。
- 反向：paragraph 内 range → `CTLineGetOffsetForStringIndex` 得每行起止 x → 画高亮矩形。

**存储**：

```swift
struct HighlightAnchor: Codable, Equatable {
    let chapterId: Int
    let bodyVersion: Int
    let paragraphNo: Int
    let paragraphHash: String
    let startUTF16: Int   // in paragraph_text
    let endUTF16: Int
}
```

- 段评 API（参考 Yomiru `lk_api.dart:474-499`）：`get-paragraph-comments` / `publish-paragraph-comment` 使用 `paragraph_hash` + `paragraph_no`；v1 只读段评时只需 `get-paragraph-comments`。
- 段评标记：在段落最后一行的行尾绘制小气泡/数字；`comment_count` 来自 `paragraphs[].comment_count`。
- 正文变化：`paragraph_hash` 不匹配 → 高亮/段评标记为 orphan，不显示或提示“原文已变化”。

### 3.10 横屏双栏（v2 扩展点，不在 v1）

`map.md` 明确把“iPad 专属布局、横屏双栏、多窗口（v1 仅 iPhone 竖屏）”列为 out of scope。因此：

- v1 只实现单栏；`ReaderLayoutMetrics` 预留 `columnCount: 1|2`、`columnGap`。
- v2 若做横屏双栏：`UIPageViewController` 的 `.pageCurl` + `isDoubleSided` 可以显示左右两页，但 `.scroll` 下 `spineLocation` 不适用；更可控的是自定义 `UICollectionView` pager，每个 cell 显示左右两页。
- 分页算法按“栏”而不是“页”装行：先填左栏，再填右栏，再翻页；Yomiru `_buildPages()` 的双栏实现可作为参考（`reader_page.dart:6672-6759`）。

---

## 4. 关键代码骨架

### 4.1 code point ↔ UTF-16 转换

`reading-text-v1` 用 code point；CoreText/`NSRange` 用 UTF-16。必须集中封装：

```swift
extension String {
    /// code point offset -> UTF-16 offset
    func utf16Offset(fromCodePoint offset: Int) -> Int? {
        guard offset >= 0 else { return nil }
        var scalarIndex = unicodeScalars.startIndex
        var count = 0
        while scalarIndex < unicodeScalars.endIndex {
            if count == offset {
                return utf16Offset(of: scalarIndex, in: self)
            }
            unicodeScalars.formIndex(after: &scalarIndex)
            count += 1
        }
        return count == offset ? utf16.count : nil
    }

    /// UTF-16 offset -> code point offset
    func codePointOffset(fromUTF16 offset: Int) -> Int? {
        guard offset >= 0, offset <= utf16.count else { return nil }
        let utf16Index = utf16.index(utf16.startIndex, offsetBy: offset)
        guard let stringIndex = String.Index(utf16Index, within: self) else { return nil }
        return unicodeScalars.distance(from: unicodeScalars.startIndex,
                                       to: stringIndex.samePosition(in: unicodeScalars)!)
    }
}
```

测试必须覆盖：BMP 汉字（1:1）、emoji/补充平面（UTF-16 2 vs code point 1）、组合字符/ZWJ、`U+3000`、空字符串、offset 0 和末尾。

### 4.2 `AnchorMap` 构建伪代码

```swift
static func buildAnchorMap(document: ChapterDocument,
                           nodes: [SelectionNode]) throws -> AnchorMap {
    let text = document.anchor.text
    var cursor = text.startIndex
    var entries: [AnchorMap.Entry] = []

    for (index, node) in nodes.enumerated() {
        switch node.nodeType {
        case "paragraph":
            let content = node.textContent
            guard let start = text.range(of: content, range: cursor..<text.endIndex)?.lowerBound else {
                throw AnchorMapError.nodeNotFound(node.nodeNo)
            }
            let end = text.index(start, offsetBy: content.count)
            let indent = text[cursor..<start].filter { $0 == "\u{3000}" }.count
            entries.append(.init(blockIndex: index,
                                 anchorRange: codePointRange(start..<end, in: text),
                                 indentCodePoints: indent))
            cursor = text.index(after: text.range(of: "\n", range: end..<text.endIndex)?.lowerBound
                                ?? text.endIndex)
        case "image":
            let lineEnd = text[cursor...].firstIndex(of: "\n") ?? text.endIndex
            entries.append(.init(blockIndex: index,
                                 anchorRange: codePointRange(cursor..<cursor, in: text),
                                 indentCodePoints: 0))
            cursor = lineEnd == text.endIndex ? text.endIndex : text.index(after: lineEnd)
        default:
            break
        }
    }
    // validate reconstructed == text
    return AnchorMap(canonicalText: text, entries: entries)
}
```

### 4.3 `ReaderSettings` 与同步

```swift
struct ReaderSettings: Codable, Equatable, Sendable {
    var fontSize: Double = 18          // 14...24
    var lineHeight: Double = 2.0       // 1.2...2.2
    var theme: ReaderTheme = .white    // white|paper|gray|dark
    var contentWidth: ContentWidth = .standard // narrow|standard|wide
    var traditionalChinese = false
    var fontFamily: FontFamily = .serif // local-only: system sans/serif
    var pageMode: PageMode = .paged

    var layoutFingerprint: String {
        "\(fontFamily.rawValue)|\(fontSize)|\(lineHeight)|\(contentWidth.rawValue)|\(traditionalChinese)"
    }
}
```

- 本地：`UserDefaults`（v1）或 SwiftData（12 票）；`Codable` 存整个结构。
- 服务端：`save-my-reader-settings-v1`（Android 文档 `docs/IMPLEMENTATION_PLAN.md:61`）字段 `font_size / line_height / theme / page_mode / traditional_chinese / updated_at`；站点前端 `saveReaderSettings` 使用 camelCase `fontSize / lineHeight / theme / contentWidth / traditionalChinese`，以 01 票实测为准。
- 登录合并：服务端 `libraryState.settings` 优先覆盖站点字段；本地 `fontFamily` 保留；退出登录不清本地阅读设置（或按产品决定）。
- 简繁：站点三态（原文/简/繁）映射为本地 enum；服务端只有 `traditional_chinese` 布尔，`original` 和 `simplified` 都映射 false，本地记住三态。转换只影响显示，缓存原文不动；转换后长度变化时，anchor 用 paragraph 级回退。

建议的本地主题/宽度映射（最终由 09 票视觉定稿）：

| 设置 | 值 | 建议 |
|---|---|---|
| `theme` | `white` / `paper` / `gray` / `dark` | 白 `#FFFFFF/#1A1A1A`；纸 `#F6F0E2/#3B2F24`；灰 `#E9E9E9/#2B2B2B`；深色 `#121212/#D8D8D8`（文字/背景） |
| `contentWidth` | `narrow` / `standard` / `wide` | iPhone 竖屏水平内边距约 28 / 20 / 12 pt；大屏按最大内容宽度 680pt 居中（Yomiru `computePadding` 参考） |
| `fontFamily` | `system` / `serif` | `PingFang SC`（无衬线）/ `Songti SC`（衬线）；不打包未授权字体 |
| `fontSize` | 14–24 | 默认 18；用 `UIFontMetrics` 叠加 Dynamic Type，上限约 1.3× |
| `lineHeight` | 1.2–2.2 | 默认 2.0；以 `fontSize * lineHeight` 作为 `minimumLineHeight`/`maximumLineHeight` |

### 4.4 `ImageBlock` 布局

```swift
extension ImageBlock {
    func displayHeight(width: CGFloat, maxHeight: CGFloat) -> CGFloat {
        let aspect = pixelSize.map { $0.width / $0.height } ?? placeholderAspect
        return min(width / max(0.1, aspect), maxHeight)
    }
}
```

- `placeholderAspect = 0.72`（Android `ReaderPagination.kt:129-141` 默认值）。
- 图片加载：
  1. `URLSession` 下载 data（带 Referer/缓存策略由 01 票定义）。
  2. `CGImageSourceCreateWithData` 读 `kCGImagePropertyPixelWidth/Height`。
  3. 用 `CGImageSourceCreateThumbnailAtIndex` 下采样到屏幕宽度 × scale，避免大图内存。
  4. 缓存 `assetId → aspect`；更新 `ImageBlock.pixelSize`；调用 `paginator.invalidate(from: imageBlockIndex)` 重排。
- 图片加载失败：保留占位（带“插图加载失败”图标/alt），不阻塞翻页；不要反复重试同页。

### 4.5 段落命中测试

```swift
struct ParagraphHit {
    let paragraphNo: Int
    let utf16Offset: Int
}

func hitTest(point: CGPoint, page: PageLayout) -> ParagraphHit? {
    for line in page.lines {
        guard line.lineRect.contains(point) else { continue }
        let localPoint = CGPoint(x: point.x - line.lineRect.minX, y: 0)
        let index = CTLineGetStringIndexForPosition(line.line, localPoint)
        guard index != kCFNotFound else { continue }
        let offset = max(0, index - line.utf16Range.location)
        return ParagraphHit(paragraphNo: line.paragraphNo, utf16Offset: offset)
    }
    return nil
}
```

### 4.6 滚动模式顶部锚点

```swift
func topAnchor(in textView: UITextView) -> Int? {
    let point = CGPoint(x: 0,
                        y: textView.contentOffset.y + textView.adjustedContentInset.top)
    guard let lm = textView.textLayoutManager,
          let fragment = lm.textLayoutFragment(for: point),
          let line = fragment.textLineFragments.first(where: {
              $0.typographicBounds.contains(CGPoint(x: 0,
                  y: point.y - fragment.layoutFragmentFrame.minY))
          })
    else { return nil }
    let utf16 = line.characterIndex(for: CGPoint(x: 0, y: 0))
    return document.anchorMap.anchorOffset(forUTF16: utf16)
}
```

实际实现建议用 `UITextView.characterRange(at:)` 或 `NSTextLayoutManager` 的 `textLayoutFragment(for:)` + `NSTextLineFragment.characterIndex(for:)`，并对 `adjustedContentInset` 做补偿；上面是伪代码。

---

## 5. 性能与缓存

### 5.1 分页成本模型

| 阶段 | 成本来源 | 控制手段 |
|---|---|---|
| 章节解析 | `body_html` / `selection_nodes` → blocks | 后台解析；按章节缓存 `ChapterDocument`；只解析一次 |
| 段落测量 | `CTTypesetterCreateWithAttributedString` + `CTTypesetterSuggestLineBreak` | 按段 typesetter；段落级缓存；长章节窗口化 |
| 页装配 | 行高累加 | O(行数)，纯内存；可在后台完成 |
| 首屏渲染 | `CTLineDraw` / `UIImage.draw` | 只画当前页；相邻页预渲染到 `UIImage`/`CALayer` 可选 |
| 图片解码 | 下载 + `CGImageSource` + 下采样 | 预取、缓存 aspect/缩略图；失败占位 |
| 设置变化 | 全章重排 | 只重排受影响段落（段落级缓存）；防抖 200–300ms |

### 5.2 长章节基准（第一手数据）

Yuedu `CoreTextChapterFramesetter.swift:6-36` 注释（2026-11-15 模拟器，HTML pipeline，CJK 标点挤压 kerns）：

- 单 typesetter：100k/200k/400k/857k 字，iOS 27.2 分别 292/529/5,200/16,613 ms；iOS 26.5 400k 为 14,101 ms。
- 窗口化（64k 最小窗口、最多 8 窗口、8k overlap）：400k 字 iOS 26.5 first page/full pagination/scroll slicing 从 3,390/3,900/6,000 ms 降到 116/1,360/3,280 ms；857k 从 25,507/27,421/34,451 降到 262/3,300/10,700 ms。
- 100k 字 iOS 27.2：单 typesetter 65/282/522 ms；窗口化 59/284/559 ms（几乎不变）。
- 结论：**≤60k 字单 typesetter 足够；>60k 或启用自定义 CJK kerns 必须窗口化**。

> 注意：以上是模拟器数据，不是真机；我们的目标章节通常 20–30k 字，单 framesetter 预计远低于 100ms（需实测）。如果把标点挤压实现为大量 `kern`，必须按 Yuedu 的窗口化方案，否则会触发 `TCompositionEngine::AdjustSpacing` 的平方级增长。

### 5.3 预分页与懒加载策略

- **打开章节**：
  1. 同步/快速：用缓存 `ChapterDocument` 或 `get-chapter-detail` + `get-chapter-paragraphs` 并行拉取。
  2. 后台：构建 `ChapterDocument`、首屏 `ChapterLayout`（只测前 N 段），主线程显示第一页。
  3. 继续后台：完整分页，更新总页数/进度条；不阻塞阅读。
- **翻页预取**：当前页 ±1 页预渲染；距章边界 2 页时预取相邻章节文本 + 图片 aspect。
- **缓存 key**：
  ```
  chapterId | bodyVersion | textSha256 | layoutFingerprint | viewportWidth x viewportHeight | safeArea | imageAspectVersion | renderRuleVersion
  ```
  任何一项变化 → 重新分页。Yuedu 的 `CacheKey` 包含 width/height/fontSize/margins/lineSpacing/paragraphSpacing/letterSpacing/writingMode/contentFingerprint（[performance-benchmark.md](https://github.com/CHANG-JUI-LIN/Yuedu-reader/blob/main/docs/coretext/performance-benchmark.md)）；我们至少覆盖这些。
- **LRU**：当前章 + 前后各 1 章；每章存 `PageLayout` 范围/行 metrics，不存 `CTFrame`/大图。`ReaderLayoutCache` 容量 2 的 Yomiru 参考（`lib/reader/layout_cache.dart:1-17`）可借鉴；我们建议 3。
- **滚动模式**：`UITextView` 自己管理 viewport；不要预先 `ensureLayout` 全章；用 `usageBoundsForTextContainer` 估算高度，滚动时按需布局。

---

## 6. 测试与基准计划

### 6.1 单元测试

| 测试 | 用例 | 期望 |
|---|---|---|
| 协议解析 | `reading_anchor` 合法/缺字段/`coordinate_version` 未知/`text_sha256` 非 64 hex/`char_count` 不匹配 | 合法通过；非法拒绝并走 legacy |
| 文本重建 | 用 `selection_nodes` 重建 `reading_anchor.text`；含图片/空段落/`U+3000`/`◇` | 完全相等；`SHA-256`/`char_count` 匹配 |
| 坐标转换 | BMP/emoji/补充平面/组合字符/空串/offset 0/末尾 | 双向转换一致；越界返回 nil |
| 段落匹配 | `selection_nodes` 与 `paragraphs[]` 区间匹配；空节点/图片节点 | 每个非空 paragraph 得到正确 `paragraph_no/hash` |
| 分页不变量 | 任意章节：页范围连续、无重叠、覆盖全部文本；每页高度 ≤ 内容高度；段落跨页 | 全部通过 |
| 锚点兼容 | 同版本/不同 `body_version`/不同 `text_sha256`/`offset=0`/`offset=charCount`/`offset` 在缩进或图片空行 | 正确恢复或正确 fallback |
| 设置 | 范围 clamp、layout fingerprint、简繁三态、服务端字段映射 | 符合站点默认/范围 |
| 图片 | 未知尺寸、加载失败、aspect 更新、超大图 | 占位/重排/不阻塞 |
| 命中测试 | 每段首/尾/中间、行边界、段间距 | 正确 `paragraph_no` + offset |
| 段评 hash | `paragraph_hash == SHA-256(UTF-8(paragraph_text))` | 匹配 |

### 6.2 性能测试

- 使用 `XCTestCase.measure(metrics: [XCTClockMetric(), XCTMemoryMetric()])`（[XCTClockMetric](https://developer.apple.com/documentation/xctest/xctclockmetric)、[XCTMemoryMetric](https://developer.apple.com/documentation/xctest/xctmemorymetric)、[measure](https://developer.apple.com/documentation/xctest/xctestcase/measure(metrics:options:block:))）。
- 合成语料：
  - `plain-10k`、`plain-30k`、`plain-100k`、`plain-400k` 汉字；
  - `dialogue-30k`（大量 `「」`、`。`、`，`，触发 CJK 标点挤压）；
  - `image-40`（40 张不同宽高比图片）；
  - `ruby-10k`（如未来支持）。
- 记录阶段：`chapter.parse`、`document.build`、`layout.firstPage`、`layout.full`、`render.page`、`image.decode`、`settings.relayout`。
- 基准设备：iPhone SE（第 3 代，最低端 iOS 26 设备）、iPhone 16/17 真机；模拟器只做回归，不作为门槛。
- 初始门槛（待真机校准）：
  - 30k 字章节首屏 ≤ 100ms（从数据就绪到可交互）；
  - 30k 字全部分页 ≤ 300ms；
  - 100k 字全部分页 ≤ 800ms；
  - 翻页 ≤ 16ms（60Hz）；
  - 100k 字章节内存增量 ≤ 80MB；
  - 主线程单次阻塞 ≤ 50ms。

### 6.3 UI / 设备测试

- 点击左/右/中区域；滑动翻页；章边界跨章；快速连续翻页。
- 滚动模式到边界自动加载下一章；模式切换保持位置。
- 字号 14/18/24、行高 1.2/2.0/2.2、四主题、三内容宽度、简繁切换；重启 App 保留。
- Dynamic Type：xSmall / large / AX1 / AX5；使用 `UIFontMetrics`（[文档](https://developer.apple.com/documentation/uikit/uifontmetrics)）。
- 旋转/安全区：iPhone 竖屏、横屏（即使 v1 不开放，也要保证不崩溃）、Dynamic Island/刘海。
- 低电量模式、Reduce Motion、Reduce Transparency、Increase Contrast。
- 字体缺失/中文 fallback：PingFang SC / Songti SC / 系统 serif；不要打包未授权字体。

### 6.4 真机验收清单

- [ ] 公开书 33224 的 324571（纯文本）与 324572/324578（含图）在 iPhone SE 上首屏 < 100ms。
- [ ] 30k 字合成章节：页码总数与手动计算一致；翻到最后一页无丢字。
- [ ] 图片未知尺寸时先占位、加载后重排，当前阅读段落不跳走。
- [ ] 字号从 18 改到 24 后，当前段落仍在当前页/相邻页，不回到章首。
- [ ] 切到滚动模式再切回分页，位置一致（±1 行可接受）。
- [ ] 段评点击命中正确段落；`paragraph_hash` 与站点响应一致。
- [ ] 后台/退出再进入，进度从本地 anchor 恢复；服务端同步不覆盖较新本地记录。

---

## 7. 风险与缓解

| # | 风险 | 概率/影响 | 缓解 |
|---|---|---|---|
| 1 | TextKit 2 单 `NSTextContainer`，无法原生多页 | 高/高 | 分页用 CoreText；TextKit 2 只做滚动；不要尝试用多个 `UITextLayoutManager` 共享 content 做页布局（需要手工同步，Apple 论坛/开发者反馈都不推荐） |
| 2 | CoreText 长章节 + CJK 标点挤压 kerns 触发 `AdjustSpacing` 爆炸 | 高/高 | 按段 typesetter；>60k 或自定义 kerns 用 Yuedu 窗口化（64k/8 窗口/8k overlap）；基准 100k/400k |
| 3 | 分页 CoreText 与滚动 TextKit 2 行断点/行高不一致 | 中/中 | 共享 `AttributedStringBuilder`；golden corpus 对比每行范围；不一致时以分页为准或收敛到 CoreText 全栈 |
| 4 | `absolute_text_offset` code point vs Swift UTF-16 错误 | 高/高 | 集中转换函数 + 属性测试；所有外部 offset 进入 `AnchorMap` 前先校验 |
| 5 | `reading_anchor.text` 与 `body_html` 重建不一致 | 中/高 | 启动时 SHA-256/char_count 校验；失败走 paragraph_hash/percent fallback；记录 `render_rule_version` |
| 6 | `first_line_indent` 字段不一致导致双缩进/无缩进 | 高/中 | 只信 `selection_nodes[].render.text_indent_em` 或 `body_html` 字面 `U+3000`，二选一；golden 截图 |
| 7 | 图片 `width/height=0`，加载后布局跳动 | 高/中 | 默认 0.72 占位；预取图片字节解析 aspect；加载后只重排图片之后页；缓存 aspect |
| 8 | `UIPageViewController` dataSource 同步，跨章加载卡顿 | 中/中 | 预取相邻章；未就绪显示 loading 页；限制快速滑动；`PageSequence` LRU |
| 9 | Dynamic Type / 字体变化导致页数剧变 | 中/中 | `UIFontMetrics` + 用户字号组合；layout fingerprint 包含字体/字号/行高；测试 AX5 |
| 10 | 旋转/横屏双栏 | 低（v1）/中（v2） | v1 只支持竖屏；`ReaderLayoutMetrics.columnCount` 预留；v2 用自定义 `UICollectionView` pager |
| 11 | Ruby/注音 | 低（站点样本无 ruby） | 预留 `CTRubyAnnotation` 路径；不在 v1 阻塞；如果内容出现，先做 `base(annotation)` 文本 fallback |
| 12 | 站点协议变更（`coordinate_version`/`body_version`/`text_sha256`） | 中/高 | 解析器版本化；未知 `coordinate_version` 走 `legacy-percentage-v1`；`body_changed`/`offset_out_of_range` 时降级 |
| 13 | 服务端进度覆盖本地较新记录 | 中/中 | 本地 `updatedAt` 比较；`stale`/`timestamp_conflict` 时重新拉取；本地先写 |
| 14 | 第三方参考代码许可证 | 低/中 | Yomiru/lightnovel-android MIT；Yuedu-reader/YueduCoreText MPL-2.0（文件级 copyleft，不能直接拷贝到闭源文件而不披露）；只借鉴思路/重写 |
| 15 | Liquid Glass chrome 影响正文可读性 | 低/低 | 正文 canvas 纯色/纸色，不用玻璃；chrome 用系统 toolbar/`.glassEffect`；安全区计算用 `safeAreaInsets`/`adjustedContentInset`（[Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/liquid-glass)） |

---

## 8. 参考与许可证

### 8.1 Apple 官方文档 / WWDC

- [Meet TextKit 2 — WWDC21 Session 10061](https://developer.apple.com/videos/play/wwdc2021/10061/)：TextKit 2 架构、viewport/noncontiguous layout、`NSTextLayoutFragment`/`NSTextLineFragment`、`NSTextViewportLayoutController`。
- [What's new in TextKit and text views — WWDC22 Session 10090](https://developer.apple.com/videos/play/wwdc2022/10090/)：iOS 16 起 `UITextView` 等文本控件使用 TextKit 2；non-simple text container（exclusion paths）；line fragment 迁移示例。
- [What's new with text and text interactions — WWDC23 Session 10058](https://developer.apple.com/videos/play/wwdc2023/10058/)：中文/日文/韩文断行改进，按 text style 生效。
- [NSTextLayoutManager](https://developer.apple.com/documentation/uikit/nstextlayoutmanager) / [NSTextViewportLayoutController](https://developer.apple.com/documentation/uikit/nstextviewportlayoutcontroller) / [NSTextContainer](https://developer.apple.com/documentation/uikit/nstextcontainer) / [NSTextLineFragment](https://developer.apple.com/documentation/uikit/nstextlinefragment) / [NSTextLayoutFragment](https://developer.apple.com/documentation/uikit/nstextlayoutfragment)
- [UITextView](https://developer.apple.com/documentation/uikit/uitextview) / [init(usingTextLayoutManager:)](https://developer.apple.com/documentation/uikit/uitextview/init(usingtextlayoutmanager:)) / [textLayoutManager](https://developer.apple.com/documentation/uikit/uitextview/textlayoutmanager)
- [NSParagraphStyle](https://developer.apple.com/documentation/uikit/nsparagraphstyle) / [firstLineHeadIndent](https://developer.apple.com/documentation/uikit/nsparagraphstyle/firstlineheadindent) / [lineSpacing](https://developer.apple.com/documentation/uikit/nsparagraphstyle/linespacing) / [minimumLineHeight](https://developer.apple.com/documentation/uikit/nsparagraphstyle/minimumlineheight) / [maximumLineHeight](https://developer.apple.com/documentation/uikit/nsparagraphstyle/maximumlineheight) / [paragraphSpacing](https://developer.apple.com/documentation/uikit/nsparagraphstyle/paragraphspacing) / [lineBreakMode](https://developer.apple.com/documentation/uikit/nsparagraphstyle/linebreakmode) / [lineBreakStrategy](https://developer.apple.com/documentation/uikit/nsparagraphstyle/linebreakstrategy-swift.property)
- [NSLineBreakMode.byCharWrapping](https://developer.apple.com/documentation/uikit/nslinebreakmode/bycharwrapping)
- [CTFramesetter](https://developer.apple.com/documentation/coretext/ctframesetter) / [CTFramesetterCreateWithAttributedString](https://developer.apple.com/documentation/coretext/ctframesettercreatewithattributedstring(_:)) / [CTFramesetterCreateFrame](https://developer.apple.com/documentation/coretext/ctframesettercreateframe(_:_:_:_:)) / [CTFramesetterSuggestFrameSizeWithConstraints](https://developer.apple.com/documentation/coretext/ctframesettersuggestframesizewithconstraints(_:_:_:_:_:)) / [CTFrameGetVisibleStringRange](https://developer.apple.com/documentation/coretext/ctframegetvisiblestringrange(_:))
- [CTTypesetter](https://developer.apple.com/documentation/coretext/cttypesetter) / [CTTypesetterCreateWithAttributedString](https://developer.apple.com/documentation/coretext/cttypesettercreatewithattributedstring(_:)) / [CTTypesetterSuggestLineBreak](https://developer.apple.com/documentation/coretext/cttypesettersuggestlinebreak(_:_:_:))
- [CTLineGetStringIndexForPosition](https://developer.apple.com/documentation/coretext/ctlinegetstringindexforposition(_:_:)) / [CTLineGetOffsetForStringIndex](https://developer.apple.com/documentation/coretext/ctlinegetoffsetforstringindex(_:_:_:)) / [CTFrameGetLines](https://developer.apple.com/documentation/coretext/ctframegetlines(_:)) / [CTFrameGetLineOrigins](https://developer.apple.com/documentation/coretext/ctframegetlineorigins(_:_:_:))
- [CTRubyAnnotation](https://developer.apple.com/documentation/coretext/ctrubyannotation) / [CTRubyAnnotationCreate](https://developer.apple.com/documentation/coretext/ctrubyannotationcreate(_:_:_:_:)) / [kCTRubyAnnotationAttributeName](https://developer.apple.com/documentation/coretext/kctrubyannotationattributename)
- [UIPageViewController](https://developer.apple.com/documentation/uikit/uipageviewcontroller) / [setViewControllers](https://developer.apple.com/documentation/uikit/uipageviewcontroller/setviewcontrollers(_:direction:animated:completion:)) / [isDoubleSided](https://developer.apple.com/documentation/uikit/uipageviewcontroller/isdoublesided) / [spineLocation](https://developer.apple.com/documentation/uikit/uipageviewcontroller/optionskey/spinelocation)
- [UIScrollView](https://developer.apple.com/documentation/uikit/uiscrollview) / [isPagingEnabled](https://developer.apple.com/documentation/uikit/uiscrollview/ispagingenabled) / [adjustedContentInset](https://developer.apple.com/documentation/uikit/uiscrollview/adjustedcontentinset) / [UIScrollViewDelegate](https://developer.apple.com/documentation/uikit/uiscrollviewdelegate)
- [UICollectionView](https://developer.apple.com/documentation/uikit/uicollectionview) / [UICollectionViewCompositionalLayout](https://developer.apple.com/documentation/uikit/uicollectionviewcompositionallayout)
- [TabView](https://developer.apple.com/documentation/swiftui/tabview) / [PageTabViewStyle](https://developer.apple.com/documentation/swiftui/pagetabviewstyle) / [PagingScrollTargetBehavior](https://developer.apple.com/documentation/swiftui/pagingscrolltargetbehavior)
- [Text](https://developer.apple.com/documentation/swiftui/text) / [Text.Layout](https://developer.apple.com/documentation/swiftui/text/layout) / [TextRenderer](https://developer.apple.com/documentation/swiftui/textrenderer) / [SwiftUI Attributes](https://developer.apple.com/documentation/foundation/attributescopes/swiftuiattributes) / [UIKit paragraphStyle](https://developer.apple.com/documentation/foundation/attributescopes/uikitattributes/paragraphstyle)
- [NSTextAttachment](https://developer.apple.com/documentation/uikit/nstextattachment) / [NSTextAttachmentViewProvider](https://developer.apple.com/documentation/uikit/nstextattachmentviewprovider) / [NSTextAttachment.bounds](https://developer.apple.com/documentation/uikit/nstextattachment/bounds)
- [UIFontMetrics](https://developer.apple.com/documentation/uikit/uifontmetrics)
- [XCTClockMetric](https://developer.apple.com/documentation/xctest/xctclockmetric) / [XCTMemoryMetric](https://developer.apple.com/documentation/xctest/xctmemorymetric) / [measure(metrics:options:block:)](https://developer.apple.com/documentation/xctest/xctestcase/measure(metrics:options:block:))
- [UIView.safeAreaInsets](https://developer.apple.com/documentation/uikit/uiview/safeareainsets) / [Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/liquid-glass)

### 8.2 标准 / 排版规范

- [Unicode UAX #14: Line Breaking Algorithm](https://www.unicode.org/reports/tr14/)：CJK 断行类、禁则（LB13/LB14 等）。
- [W3C Requirements for Chinese Text Layout（中文排版需求）](https://www.w3.org/TR/clreq/)：首行缩进 2em、行首行尾禁则、标点挤压“先挤进，后推出”。
- [W3C JLREQ](https://www.w3.org/TR/jlreq/)（日文排版，ruby/禁则参考）。

### 8.3 开源参考实现与许可证

| 仓库 | 许可证 | 可借鉴 | 注意 |
|---|---|---|---|
| [hesitation-snow/Yomiru](https://github.com/hesitation-snow/Yomiru) | MIT（`LICENSE:1-3`） | Flutter 阅读器：`lib/pages/reader_page.dart:6589-6874` 按 block/line 分页、双栏、`ReaderPaginationKey`、`ReadingPosition`（`lib/reader/reading_position.dart:1-66`）、`StructuredContentParser`（`lib/reader/structured_content.dart:1102-1324`） | 代码是 Dart/Flutter，需翻译；站点正文/插图不属于 MIT |
| [jiangyuyi/lightnovel-android](https://github.com/jiangyuyi/lightnovel-android) | MIT（`LICENSE:1-3`） | Kotlin/Compose：`ReaderPagination.kt:46-146` 行高装页/图片 0.72、`ReaderContentParser.kt:22-133` body_html/`[res]`、`ReaderScreen.kt:449-520` HorizontalPager + 30%/70% 点击、`ReaderPreferencesStore.kt:20-60` 设置默认值、`ReaderChineseConverter.kt:15-44` OpenCC | 需翻译 Kotlin；Android API 不可直接复用 |
| [CHANG-JUI-LIN/Yuedu-reader](https://github.com/CHANG-JUI-LIN/Yuedu-reader) | MPL-2.0 | 原生 SwiftUI + CoreText 阅读器：`Modules/Core/ReaderCore/Page/CoreTextReadingPosition.swift:3-17` 用 `(spineIndex, charOffset)` 作为 durable position；`docs/coretext/performance-benchmark.md` 性能基准；commit `66debe5` 长章节窗口化 | MPL-2.0 文件级 copyleft；不能把其文件直接拷入闭源项目而不披露；建议重写 |
| [CHANG-JUI-LIN/YueduCoreText](https://github.com/CHANG-JUI-LIN/YueduCoreText) | MPL-2.0 | 原生 HTML/CSS + CoreText 分页/连续文档；`Sources/YueduCoreText/Engine/CoreTextLineBreaker.swift:40-217` 行断/字素簇处理；README:158 说明 CLREQ/JLREQ 标点挤压、ruby、图片 | 可作为参考/加速器；注意 MPL 义务与 0.x API 稳定性 |
| [Readium/swift-toolkit](https://github.com/readium/swift-toolkit) | BSD-3-Clause | EPUB 导航/资源模型；不是原生文本分页实现 | 仅参考架构；本项目不读 EPUB |
| [MatthewWaller/ReaderViewExample](https://github.com/MatthewWaller/ReaderViewExample)（Ember Glow 的示例） | **无 LICENSE**（默认保留所有权利） | 简单 CoreText `CTFramesetterCreateWithAttributedString` 分页、`Layout` 测量、章节起始页（[博客](https://www.cephalopod.studio/blog/making-the-reader-mode-for-ember-glow-my-creative-fiction-writing-app/)） | 只能参考思路，不能复制代码；适合最小可行分页参考 |
| OpenCC / opencc4j | Apache-2.0 | 简繁转换词典/算法；iOS 可接 OpenCC native 或用 ICU transform | 保留 Apache-2.0 NOTICE；不要把转换后的正文写回缓存 |

### 8.4 站点一手证据（2026-12-26）

- `POST https://www.lightnovel.fun/api/pc-proxy/api/new-content-read/get-chapter-detail`，`{"book_id":33224,"chapter_id":324571}`：`data.body_snapshot.reading_anchor = {coordinate_version:"reading-text-v1", body_version:2, text:"…", text_sha256:"ca7ed411…", char_count:2095}`；`SHA-256(UTF-8(text))` 与 `text_sha256` 相等；`len(text)==2095`。
- `POST .../get-chapter-paragraphs`，`{"book_id":33224,"chapter_id":324572}`：`selection_nodes` 649 个（646 paragraph + 3 image），`selection_text` 19,651 字符，图片节点 `asset.width/height=0`、`source_url` 为签名 URL。
- 站点前端 `https://www.lightnovel.fun/_nuxt/mx07f1to/DAgtMK5I.js`（压缩单行，2026-12-26）：`x()` 解析/校验 `reading-text-v1`；`v()` 解析进度记录；`m()` 兼容性检查；`r()/w()` 本地缓存 `lk-reading-resume-v1:*`。
- 站点前端 `https://www.lightnovel.fun/_nuxt/mx07f1to/CRMYwpDP.js`（压缩单行，2026-12-26）：`tn()` DOM → `data-reading-coordinate-start` 映射；`an()` 计算 `absolute_text_offset`；`$a()` 按 offset 恢复；`sa()` 构造进度记录；`bt()` 调 `saveReaderHistory`；默认设置 `{fontSize:18,lineHeight:2,theme:"white",contentWidth:"standard",traditionalChinese:false}`。
- 站点公开书 `33224` 的章节 `324570`（5 张图）、`324572`（3 张图）、`324578`（3 张图）用于图片/锚点 fixture；测试不要提交正文，运行时只读拉取或使用合成文本。

---

## 9. 给 09/12/13 票的交接点

- **09 阅读器交互**：采用 §2.3 的点击 30%/70%、中间 chrome、章边界预取、滚动边界加载；默认分页，滚动可选；page curl 不在 v1。
- **12 持久化**：`ChapterDocument`/`ChapterLayout` 缓存键与 LRU；阅读进度表字段 `chapterId / bodyVersion / textSha256 / absoluteTextOffset / progressPercent / settingsHash / updatedAt`；本地设置 `ReaderSettings`。
- **13 工程结构**：`ReaderCore` 模块（纯 Swift/CoreText，无 UI） + `ReaderUI`（SwiftUI/UIKit）；`ReaderCore` 负责 `ChapterDocumentBuilder`、`AnchorMap`、`CoreTextPaginator`、`ReadingProgress`；`ReaderUI` 负责 `ReaderPageView`、`ReaderPagerController`、`ReaderScrollController`。
- **01 接口契约**：确认 `saveReaderHistory`/`save-book-history` 的 `resume` 对象字段、`save-my-reader-settings-v1` 的 snake_case 字段、`getReaderLibraryState` 的 `resumeState` 结构；本报告基于 2026-12-26 站点前端与公开响应，字段以 01 实测为准。
