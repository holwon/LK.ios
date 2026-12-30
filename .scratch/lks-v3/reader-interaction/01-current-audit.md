# 当前阅读器交互审计

审计时间：2026-12-30。设备：iPhone 18 Pro 模拟器（402×874pt，iOS 27.3），构建来自当前 `main`。截图与视频保存在 `.audit/screenshots/reader-interaction/current/`。

## 1. 代码事实

审计文件：

- `LKS/Features/Reader/ReaderView.swift`
- `LKS/Features/Reader/ReaderPagerView.swift`
- `LKS/Features/Reader/ReaderPageView.swift`
- `LKS/Features/Reader/ReaderTextPageView.swift`
- `LKS/Features/Reader/ReaderPaginationViewModel.swift`
- `LKS/Features/Reader/ReaderContentsSheet.swift`
- `LKS/Features/Reader/ReaderSettingsSheet.swift`

### 分页模式

- `ReaderPagerController.handleTap` 按 `view.bounds.width` 切分点击区：左侧 `< 0.3` 上一页，中间 `0.3...0.7` 开关控制栏，右侧 `> 0.7` 下一页。中间区占 40%，两侧各 30%。
- `ReaderPagerView` 使用 `UIPageViewController(transitionStyle: .scroll)` 横向翻页；点击左右区调用 `turnPage`，页面边界调用 `onBoundary` 加载上一章/下一章。
- 顶栏为两行浮动玻璃面板。第一行：返回、书名与章节名、书签、目录；第二行：Aa、听书、搜索本书、本卷评论、滚动/分页、上一章、下一章。常规动态字号下每个按钮 44×44pt。
- 底栏为浮动玻璃面板，包含 `第 x / y 页` 页码、阅读百分比、`Slider`。页码标签的 XCUITest frame 为 60×15pt，滑杆 frame 为 354×31pt。
- 页码标签不是按钮，没有页码输入、页码网格或其他直接跳页入口；滑杆是唯一章内跳页控件。
- 控制栏默认 `isChromeVisible = true`。中间点按切换显隐，顶栏和底栏以 `move + opacity` 过渡，时长为 0.2s，Reduce Motion 时关闭动画。
- 顶栏与底栏覆盖在正文之上，正文布局不因控制栏显隐重排。

### 滚动模式

- `scrollReader` 由 `VStack` 组成：`topBar(overlay: false)`、离线横幅、分隔线、正文 `ScrollView`、听书迷你条。
- 顶栏始终显示，不是浮动覆盖层；没有底栏，也没有中间点按显隐控制栏的手势。
- 正文使用 `ScrollView` + `LazyVStack`，`scrollPosition(id:anchor:.top)` 跟踪段落块；段评角标只在段落末尾显示。
- 模式切换按钮位于顶栏第二行；切到滚动后按钮文字变为“分页”。

### 目录、设置与次级功能

- 目录与书签共用一个 sheet，segmented control 切换“目录/书签”。目录顶部有“继续阅读”、已读章数、当前卷与进度条；当前章节显示“在读”，已读章节显示勾选，锁定章节显示锁与轻币价格。
- 设置 sheet 包含字号 14...24、行高 1.2...2.2、主题（白色/纸张/灰色/深色）、内容宽度（窄/标准/宽）、繁体中文开关。
- 听书 sheet 包含上一句、播放/暂停、下一句、停止、语速、语音、定时关闭。
- 划词通过 `UITextViewDelegate` 的 `editMenuForTextIn` 注入自定义菜单项：高亮、写笔记、查词典、分享摘录、发表段评，再接系统 `suggestedActions`。
- 本卷评论、全书搜索、笔记与书摘、段评均已有独立 sheet 或入口。

## 2. 模拟器实测记录

测试脚本：`LKSUITests/ReaderInteractionAuditUITests.swift`。运行命令：

```bash
xcodebuild test -project LKS.xcodeproj -scheme LKS \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath /tmp/lks-audit-dd \
  -only-testing:LKSUITests/ReaderInteractionAuditUITests/testCurrentReaderStatesOnPhone
```

实测数据（`/tmp/lks-reader-audit/current-measurements.json`）：

| 项目 | 实测值 |
| --- | --- |
| 屏幕 | 402×874pt |
| `reader-pager` | 402×778pt |
| 左/中/右点击区 | 120.7 / 160.7 / 120.7pt |
| 顶栏按钮 | 全部 44×44pt |
| 页码标签 | 60×15pt |
| 进度滑杆 | 354×31pt |
| 滚动模式底栏 | 不存在 |
| 顶栏设置按钮距屏幕底部 | 约 710pt |
| 顶栏下一章按钮距屏幕底部 | 约 710pt |
| 底栏滑杆距屏幕底部 | 约 56pt |

### 观察到的状态

| 状态 | 观察 | 证据 |
| --- | --- | --- |
| 分页 + 控制栏显示 | 两行顶栏 + 底栏页码/滑杆同时覆盖正文，页面为卷首信息，共 4 页 | `current/current-01-paged-chrome.png` |
| 分页 + 控制栏隐藏 | 顶栏和底栏完全移除，正文占满；中间点按可恢复 | `current/current-02-paged-chrome-hidden.png` |
| 分页翻页 | 右侧 85% 位置点按后页码从第 1 页变为第 2 页 | `current/current-04-paged-next-page.png` |
| 滚动模式 | 顶栏仍固定显示，底栏消失；正文可滚动；模式按钮变为“分页” | `current/current-05-scroll-mode.png` |
| 目录 | 约 1s 后加载完成；显示继续阅读、已读 0/103 章、当前卷与章节列表 | `current/current-06-contents.png` |
| 书签页 | 目录 sheet 内切换到“书签”，空状态提示“暂无书签” | `current/current-07-contents-bookmarks.png` |
| 设置 | 字号、行距、主题分段控件可见；medium detent 下内容宽度与繁体开关在下方 | `current/current-08-settings.png` |
| 听书 | 播放控制、语速、语音、定时关闭可见 | `current/current-09-read-aloud.png` |
| 本卷评论 | 当前卷评论列表与游客登录提示可见 | `current/current-10-volume-comments.png` |
| 书签反馈 | 点击书签后底部出现“已添加书签”toast | `current/current-11-bookmark-toast.png` |
| 划词菜单 | 长按选中文字后，菜单首屏显示“发表段评、拷贝、查询、翻译、更多”，未直接看到高亮/写笔记/查词典/分享摘录 | `current/current-12-text-selection-menu.png` |
| iPad 双页 | iPad Pro 11-inch (M5) 上以 regular width 双页 spread 显示，左右两页并排，底栏页码为“第 1 / 2 页” | `current/current-15-ipad-spread.png` |

### 数据问题记录

段评角标在采样书籍上未出现。核对接口响应（2026-12-30）：

- 书籍 `15526`、章节 `156086` 的 `paragraphs` 中 `comment_count` 非零：段落 54 为 1，段落 55 为 2，段落 56 为 2。
- 同一响应的 `selection_nodes` 中所有 `comment_count` 为 0。
- `BFFDTOs.blocks(_:)` 优先使用 `selection_nodes`，因此 `ParagraphBlock.commentCount` 全部为 0，`ParagraphBadgeMapper` 不会生成角标。
- 现有 `ParagraphCommentsUITests` 在找不到角标时使用 `XCTSkip`，所以该问题不会被测试发现。

该问题属于现有默认阅读器的数据映射缺陷，本次不修改默认阅读器行为；已纳入实现计划的回归清单和前置修复项。

## 3. 当前交互问题清单

1. **控制栏顶部过重**：顶栏两行 7 个功能按钮加 4 个导航/状态控件，常用设置、听书、切章都在距底部约 710pt 的顶部，单手操作需要换握。
2. **底部空间利用不足**：底栏只承载页码、百分比和滑杆；切章、设置、目录等高频操作没有下移。
3. **章内跳页精度与触控尺寸不足**：滑杆高度实测 31pt，低于 44pt 触控目标；页码标签 60×15pt 不可点按；长章节中靠滑杆精确到页困难，且没有页码网格或输入回退。
4. **中间点击区偏窄**：中间区 160.7pt，两侧各 120.7pt；想点中间开关控制栏时，手指偏移超过 80pt 就会翻页。
5. **滚动模式交互不一致**：滚动模式没有底栏、没有中心点按显隐控制栏，切章和设置只能回到顶栏；与分页模式的状态模型不统一。
6. **划词菜单可发现性不稳定**：实测菜单首屏只显示“发表段评 + 系统项”，自定义高亮/写笔记/查词典/分享摘录未直接可见；需进一步确认 `resolveAnnotationSelection` 的返回与菜单优先级。
7. **段评角标数据链断裂**：`selection_nodes` 与 `paragraphs` 的 `comment_count` 不一致时，当前实现选择了错误来源，导致段评入口消失。
8. **目录/设置/听书均为 medium detent 起步**：信息密度尚可，但设置的主要调节项分散在多个 section，调字号/主题需要滚动；本次实验聚焦阅读主界面，未将其作为主实验变量。
