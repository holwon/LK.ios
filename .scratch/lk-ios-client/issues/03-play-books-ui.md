# 03 — Google Play Books iOS 交互与视觉拆解

Type: research
Status: resolved
Blocked by:

## Question

拆解 Google Play Books iOS 版的界面与交互，作为本 App 的参考规范。需要覆盖：

- 信息架构：底部导航/侧边栏、首页（推荐）、书架/图书馆、商店（是否需要在套壳中省略）、搜索。
- 书架：网格/列表切换、封面比例、进度条、分组/合集、排序/筛选、下载状态、空状态。
- 书籍详情：封面、标题、作者、简介、评分、标签、相关书籍、开始/继续阅读按钮的层级。
- 阅读器：点击左右区域翻页、滑动、页码/进度、顶部栏、底部栏、目录、Aa 设置（字体、字号、行高、主题、亮度）、书签、划线/笔记、搜索、TTS/听书。
- 视觉：字体层级、间距、圆角、封面阴影、深色模式、动效时长与曲线。
- 哪些交互适合原样移植到 iOS 26 + Liquid Glass，哪些需要按 Apple HIG 调整。
- 提供可核对的截图/官方帮助页链接。

产出：`.scratch/lk-ios-client/research/03-play-books-ui.md`，按屏幕逐页写「布局 / 交互 / 动效 / 适配注意」。

## Answer

1. **主导航**：当前 Google Play Books iOS 版是三个底部 Tab：Home（推荐/发现）、Library（书架，右下角）、Shop（购买/免费书）；2026 年改版后从侧边菜单改为底部导航。LK 无商店，建议映射为「发现 / 书架 / 我的」，搜索作为全局入口。
2. **Home**：纵向推荐流，包含继续阅读、为你推荐、热门/趋势、免费/特价、分类主题卡片；封面 2:3、标题 2 行、作者/评分一行；顶部搜索框 + profile。
3. **Library**：Books/Audiobooks 两个内容类型；过滤器 All / Unfinished / Finished / Downloaded（新版为横向 tabs）；支持网格/列表、排序、隐藏书籍、Shelves（`Library > Shelves > Create new`、长按 `Add to shelf`）、Series；封面底部细进度条与下载徽标。
4. **书籍详情**：大封面、标题、作者、格式/页数、评分分布、简介、Sample/Buy/Read 主按钮；右上分享/书签；Family Library 等以底部 sheet 呈现。
5. **阅读器 chrome**：全屏沉浸；点击页面任意处显示/隐藏顶部栏与底部栏；顶部栏返回/书名/书签/Display settings/更多；底部栏 Contents/进度滑杆/页码/Search；左右滑动或点击左右区域翻页；双指捏合调字号。
6. **Display settings**：Text（字体、字号、行距、对齐）与 Tone（亮度、Light/Dark/Sepia、Night Light）两组；部分书支持 Original pages 与 Flowing text 两种模式。
7. **划词菜单**：长按选词后可高亮（多色）、添加笔记、翻译、查词典、搜索；笔记/高亮/书签可保存到 Google Drive；LK 对应段评，v1 建议只读或不显示。
8. **视觉规则**：内容优先、留白大、圆角卡片、封面轻投影；8pt 间距基准；全局深色 + 阅读器独立主题；动效短、淡入/滑动为主。
9. **对 LK 的取舍**：直接借鉴三 Tab、Library 过滤器、书籍详情主操作、阅读器 chrome、Display settings 结构；不做 Shop、Audiobooks、Family Library、Google Drive 笔记、Bubble Zoom、Original pages、自定义 Shelves/Series。
10. **Liquid Glass 适配**：系统 TabBar/导航栏/工具栏用 iOS 26 自动玻璃；阅读器浮动控制条用 `GlassEffectContainer` 包 3–5 个 `.glassEffect(.regular.interactive())` 按钮；书架网格/书籍卡片等内容层不用玻璃。
11. 完整逐屏规范、视觉系统与验收清单见 [03-play-books-ui.md](../research/03-play-books-ui.md)。
