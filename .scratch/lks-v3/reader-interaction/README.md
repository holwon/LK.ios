# 阅读界面交互重设计交付包

目标：重新设计 LKS iOS 阅读器分页与滚动交互，参考番茄小说、起点读书的阅读器交互，保留章内页数跳转与全部现有阅读功能。推荐方案已按用户确认应用到正式阅读器（`LKS/Features/Reader/ReaderView.swift`）；原型保留在 `LKS/Features/ReaderPrototype/`，通过 `-reader-prototype` 启动，用于继续对比实验变体。

## 交付物

| 文档 | 内容 |
| --- | --- |
| [01-current-audit.md](./01-current-audit.md) | 当前阅读器代码事实、模拟器截图、点击分区/控件尺寸/状态实测、问题清单 |
| [02-competitor-analysis.md](./02-competitor-analysis.md) | 番茄小说与起点读书公开图文拆解、来源、未知项 |
| [03-task-analysis.md](./03-task-analysis.md) | 关键任务点击数/拇指可达性/误触风险、当前状态机 |
| [04-prototype-experiments.md](./04-prototype-experiments.md) | 16 组可运行原型、任务测量、触控尺寸、边界探测、结论 |
| [05-interaction-spec.md](./05-interaction-spec.md) | 推荐交互规格：状态机、点击分区、控件尺寸、转场、手势冲突、无障碍 |
| [06-recommendation-and-decisions.md](./06-recommendation-and-decisions.md) | 推荐方案与 7 项待用户决定的产品/偏好取舍 |
| [07-implementation-plan.md](./07-implementation-plan.md) | 分阶段实现计划、预计改动文件、回归清单、验证命令 |
| [08-whitespace-geometry.md](./08-whitespace-geometry.md) | 分页留白实测、页面几何原型、iPhone/iPad 对比数据、推荐 `reflowScaled` 与待确认取舍 |
| [09-feedback-adjustments.md](./09-feedback-adjustments.md) | 后续反馈调整：固定正文高度 + 悬浮控制栏、阅读设置浮岛、移除高亮、搜索默认本章 |

## 推荐方案摘要

`tap=25`（25/50/25）、`chrome=compactTopBottom`（单行顶栏 + 底部主面板）、`jump=slider`（底栏直接拖拽滑杆，保留页码与百分比）、`chapter=bottomPanel`（底栏上一章/下一章）、`settings=bottomPanel`（底栏 Aa）、`mode=paged`（默认分页，保留滚动模式）。

- 顶栏：返回、书名/章节名、书签、目录。
- 底栏第一行：上一章、`第 x / y 页` + 百分比 + 可拖动滑杆、下一章。
- 底栏第二行：Aa、听书、搜索本书、本卷评论、笔记与书摘、滚动/分页。
- 所有按钮 ≥44×44pt；跳页滑杆通过 7pt 垂直 padding 把原生 31pt 命中高度扩到 45pt，满足 ≥44pt。页码网格/输入页码仅保留为原型实验变体，不进入推荐界面。
- 分页点击区 25/50/25，中心区 201pt；滚动模式中心点按开关控制栏，左右点按不翻页。
- 保留书签、目录、设置、听书、划词笔记、全书搜索、段评、本卷评论、进度保存与同步、iPad 双页。

## 正式落地（已应用）

- `LKS/Features/Reader/ReaderView.swift`：单行顶栏 + 两行底部主面板；顶栏保留返回、书名/章节名、书签、目录；底栏第一行上一章、页码/百分比/滑杆、下一章；底栏第二行 Aa、听书、搜索本书、本卷评论、笔记与书摘、滚动/分页。滚动模式改为覆盖层控制栏，中心 50% 点按显隐，底栏显示本章进度与上一章/下一章，不显示页码滑杆。模式切换保留当前锚点。
- `LKS/Features/Reader/ReaderPagerView.swift`：`ReaderTapZone` 统一 25/50/25 点击分区（左 25% 上一页、中 50% 开关控制栏、右 25% 下一页）；修复 `ReaderPagerController` 向页面控制器传递 `onAnnotationSelection/onAnnotationAction/onAnnotationTap`，恢复划词高亮、写笔记、查词典、分享摘录与已有高亮点击。
- `LKS/Features/Reader/ReaderTextPageView.swift`：划词菜单一级固定“高亮、写笔记、发表段评、更多”，查词典、分享摘录与系统项收进“更多”。
- `LKS/Features/Reader/ReaderPageView.swift`：`ReaderPageMetrics` 改为动态 top/bottom 实例，由 `ReaderView` 按实测控制栏高度、控制栏显隐和字号计算；分页与渲染共用同一套指标。
- `LKS/Features/Reader/ReaderView.swift`：正文固定全高（安全区 + 字号缩放边距），控制栏以 Liquid Glass 悬浮岛覆盖，切换控制栏不再重排或移动正文；阅读设置改为底部悬浮玻璃面板 `ReaderSettingsPanel`（非抽屉、无遮罩、实时预览）；划词菜单移除高亮；搜索默认本章并支持切换全书。
- `LKS/Core/Networking/BFFDTOs.swift`：段评角标 `selection_nodes.comment_count` 为 0 时回退同段 `paragraphs.comment_count`（Phase 0）。
- `LKSTests/ReaderTapZoneTests.swift`、`LKSTests/ParagraphMetadataMappingTests.swift`：补充点击分区与段评计数回退单测。
- `LKSUITests/ReaderInteractionUITests.swift`：验证新布局、控件 ≥44pt、滑杆命中高度 ≥44pt、25/50/25 边界、滑杆跳页、划词一级菜单、滚动模式中心点按与模式切换锚点。
- `LKSUITests/ReaderAppliedScreenshotUITests.swift`：生成正式阅读器截图。

## 原型运行

原型位于 `LKS/Features/ReaderPrototype/`，由 `LKSApp` 在检测到 `-reader-prototype` 参数时直接进入，不经过现有 `ReaderView`。

```bash
xcodegen generate
xcodebuild build -project LKS.xcodeproj -scheme LKS \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath /tmp/lks-proto-dd
xcrun simctl install booted /tmp/lks-proto-dd/Build/Products/Debug-iphonesimulator/LKS.app
xcrun simctl launch booted app.lks.reader \
  -reader-prototype -ui-testing \
  -prototype-tap 25 \
  -prototype-chrome compactTopBottom \
  -prototype-jump slider \
  -prototype-chapter bottomPanel \
  -prototype-settings bottomPanel \
  -prototype-mode paged
```

可用参数：

- `-prototype-tap 30|25|20`
- `-prototype-chrome twoRowTopBottom|compactTopBottom|singleBottomPanel`
- `-prototype-jump slider|grid|input`（推荐 `slider`；`grid`/`input` 为实验变体）
- `-prototype-chapter topBar|bottomPanel|boundaryOnly`
- `-prototype-settings topBar|bottomPanel`
- `-prototype-mode paged|scroll`

## 证据路径

- 当前阅读器截图（改造前）：`.audit/screenshots/reader-interaction/current/`
- 当前阅读器录屏（改造前）：`.audit/screenshots/reader-interaction/video/current-reader.mp4`
- 正式阅读器截图（已应用）：`.audit/screenshots/reader-interaction/applied/`
- 原型截图：`.audit/screenshots/reader-interaction/prototype/`（页码网格/输入页码实验变体在 `prototype/alternatives/`）
- 留白几何实验截图与数据：`.audit/screenshots/reader-interaction/whitespace/`（`formal-before-*`、`iphone-*`、`ipad-*`、`measurements-*.json`、`font-scaling-iphone.json`）
- 原型录屏：`.audit/screenshots/reader-interaction/video/prototype-recommended.mp4`
- 实验原始数据：`.audit/screenshots/reader-interaction/experiments/experiments.json`（同时保留每组配置的 JSON）

## 测试

```bash
./scripts/verify.sh
RUN_UI_TESTS=1 ./scripts/verify.sh

xcodebuild test -project LKS.xcodeproj -scheme LKS \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath /tmp/lks-proto-dd \
  -only-testing:LKSUITests/ReaderPrototypeSmokeUITests

xcodebuild test -project LKS.xcodeproj -scheme LKS \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath /tmp/lks-proto-dd \
  -only-testing:LKSUITests/ReaderPrototypeExperimentUITests

xcodebuild test -project LKS.xcodeproj -scheme LKS \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath /tmp/lks-proto-dd \
  -only-testing:LKSUITests/ReaderPrototypeScreenshotUITests

xcodebuild test -project LKS.xcodeproj -scheme LKS \
  -destination 'platform=iOS Simulator,name=iPhone 18 Pro' \
  -derivedDataPath /tmp/lks-audit-dd \
  -only-testing:LKSUITests/ReaderInteractionAuditUITests/testCurrentReaderStatesOnPhone
```

原型纯状态模型单元测试：`LKSTests/ReaderPrototypeStateTests.swift`（随 `./scripts/verify.sh` 运行）。

留白几何原型（独立视图，不经过正式阅读器）：

```bash
xcrun simctl launch booted app.lks.reader \
  -ui-testing -reader-geometry-prototype \
  -geometry-variant reflowScaled \
  -geometry-mode paged \
  -geometry-font 24 \
  -geometry-line-height 1.8 \
  -geometry-chrome 1 \
  -geometry-chapter 1338:276838
```

可用变体：`legacy`、`compactFixed`、`reflowScaled`、`reflowFullBleed`。实验 UI 测试：`LKSUITests/ReaderGeometryPrototypeUITests.swift`（iPhone 18 Pro 与 iPad Pro 11-inch (M5) 双页）。

## 已知边界

- 番茄小说与起点读书未在本机安装，竞品拆解基于公开图文/官方页面，未观察项已标注“未知”。
- 段评角标数据映射问题（`selection_nodes.comment_count` 为 0，`paragraphs` 有值）已按 Phase 0 修复并补单测。
- 原型为交互验证资产，未接入真实章节数据、真实听书引擎、真实社区接口与真实进度存储；正式阅读器已应用新交互并保留现有功能实现。

## 验证结果（2026-12-30）

- `./scripts/verify.sh`：构建成功，单元测试全部通过，安装并启动成功。
- 正式阅读器 UI 测试 `LKSUITests/ReaderInteractionUITests`：通过。覆盖新布局控件 ≥44pt、滑杆命中高度 ≥44pt、25/50/25 点击边界、滑杆跳页、划词一级菜单（高亮/写笔记/发表段评/更多）、写笔记打开编辑器、滚动模式中心点按与左右点按无效、分页/滚动切换锚点保留。
- 正式阅读器截图 `LKSUITests/ReaderAppliedScreenshotUITests`：通过，生成 `.audit/screenshots/reader-interaction/applied/` 下 8 张手机截图与 1 张 iPad 双页截图。
- 划词复制回归 `ReaderPaginationUITests/testLongPressTextCopiesToPasteboard`：通过（拷贝位于“更多”子菜单）。
- 阅读相关 UI 回归：`BookDetailUITests`、`BookSearchUITests`、`GlassAccessibilityUITests`、`ReadAloudUITests`、`ReaderBackGestureUITests`、`ReaderBookmarkUITests`、`ReaderContentsUITests`、`ReaderPaginationUITests`、`VolumeCommentsUITests` 共 21 项通过，3 项按数据条件跳过（段评角标数据 2 项、单页章节翻页 1 项），0 失败。
- `ReaderInteractionAuditUITests/testCurrentParagraphCommentsOnPhone`：通过，段评角标在书 15526 第 11 页显示并打开段评 sheet，验证 Phase 0 计数回退生效。
- iPad Pro 11-inch (M5) `ReaderInteractionAuditUITests/testCurrentIPadSpread`：通过。
- `LKSUITests/ReaderPrototypeSmokeUITests`：通过。覆盖推荐原型核心控件 ≥44pt、翻页、控制栏显隐、滑杆直接拖拽跳页、切章、书签、目录、设置、听书、搜索、本卷评论、笔记、划词段评、滚动模式。
- `LKSUITests/ReaderPrototypeExperimentUITests`：通过。16 组配置全部完成，`misTaps = 0`，最小触控边长 44pt。
- `LKSUITests/ReaderPrototypeScreenshotUITests`：通过。生成原型截图与推荐方案录屏。
- 既有失败：`AnnotationsUITests.testGlobalAnnotationsEntryShowsEmptyState` 在 `account.annotations` 等待处失败，单独重跑同样失败。该测试未滚动“我的”页面，而“笔记与书摘”入口位于 `readingStatsSection`，与本次阅读器改动无关；未修改该无关测试。
