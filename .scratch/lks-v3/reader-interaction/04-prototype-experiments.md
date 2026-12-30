# 原型与实验记录

实验时间：2026-12-30。设备：iPhone 18 Pro 模拟器（402×874pt，iOS 27.3）。原始数据：`.audit/screenshots/reader-interaction/experiments/experiments.json`，每组配置保留同名 JSON。

## 1. 原型范围

原型代码：

- `LKS/Features/ReaderPrototype/ReaderPrototypeConfig.swift`：配置解析、样例书、纯状态模型 `ReaderPrototypeState`
- `LKS/Features/ReaderPrototype/ReaderPrototypeView.swift`：分页/滚动、点击分区、三种控制栏结构、三种跳页控件、切章/设置位置、划词菜单、mock sheets
- `LKS/App/LKSApp.swift`：仅在 `-reader-prototype` 参数存在时进入原型，默认 App 路径不变

原型可运行参数：

```text
-prototype-tap 30|25|20
-prototype-chrome twoRowTopBottom|compactTopBottom|singleBottomPanel
-prototype-jump slider|grid|input
-prototype-chapter topBar|bottomPanel|boundaryOnly
-prototype-settings topBar|bottomPanel
-prototype-mode paged|scroll
```

原型包含的可验证入口：返回、书签、目录/书签、设置、听书、搜索本书、本卷评论、笔记与书摘、段评、划词菜单（高亮/写笔记/查词典/分享/段评）、模式切换、上一章/下一章、章内跳页。原型使用 mock 章节数据与 mock sheet，验证交互路径和触控尺寸，不替代正式迁移后的真实数据联调。

## 2. 实验设计

固定任务序列，每组配置冷启动一次原型，依次执行：

1. `turnOrScroll`：分页点按右侧区翻到第 2 页；滚动模式向上拖动一屏。
2. `tapZoneBoundary`（仅分页）：在左/中边界和右/中边界两侧各 3pt 处点按，验证分区边界。
3. `toggleChrome`：中心区点按隐藏控制栏。
4. `nextChapter`：使用按钮切到下一章；`boundaryOnly` 配置连续点按右侧区直到章末进入下一章。
5. `jumpToPage9`：从新章第 1 页跳到第 9 页；滑杆拖动、网格选页、输入页码三种实验路径。
6. `openSettings`：打开设置 sheet。
7. `toggleBookmark`：添加书签并观察按钮标签变化。
8. `openContents`：打开目录 sheet。
9. `selectionMenu`：隐藏控制栏后长按正文，验证划词菜单出现且页码不变。

测量项：

- **动作数**：点按/拖动/长按次数；输入页码的键盘输入不计入点按，但计入耗时。
- **耗时**：从执行动作到目标状态出现的墙钟时间，包含 XCUITest 事件合成、系统动画与轮询间隔。绝对耗时受 UI 测试框架影响，配置间比较使用同一套测量方式。
- **误触数**：目标状态未达成计 1；边界探测每处不符计 1。
- **触控尺寸**：XCUITest 读取的 accessibility frame 宽高；最小边长 <44pt 记入 `under44`。
- **拇指可达性**：控件 frame 距屏幕底部的距离 `distanceFromBottom`。
- **无障碍**：核心按钮标签非空、可点按；推荐配置由 `ReaderPrototypeSmokeUITests` 逐项断言。

## 3. 配置与结果

16 组配置，全部 `misTaps = 0`，全部最小触控边长 ≥44pt。动作数与耗时：

| 配置 | 关键差异 | 翻页/滚动 | 开关控制栏 | 下一章 | 跳第 9 页 | 设置 | 书签 | 目录 | 划词 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| tap-30 | 30/40/30 | 1 / 0.36s | 1 / 0.35s | 1 / 1.47s | 1 / 3.31s | 1 / 1.46s | 1 / 0.35s | 1 / 1.84s | 1 / 2.39s |
| tap-25 | 25/50/25 | 1 / 0.34s | 1 / 0.34s | 1 / 1.46s | 1 / 3.29s | 1 / 1.52s | 1 / 0.38s | 1 / 1.81s | 1 / 2.38s |
| tap-20 | 20/60/20 | 1 / 0.34s | 1 / 0.34s | 1 / 1.48s | 1 / 3.33s | 1 / 1.54s | 1 / 0.36s | 1 / 1.79s | 1 / 2.33s |
| chrome-two-row | 双行顶栏 + 底栏 | 1 / 0.34s | 1 / 0.34s | 1 / 1.44s | 1 / 3.23s | 1 / 1.48s | 1 / 0.35s | 1 / 1.78s | 1 / 2.35s |
| chrome-compact | 单行顶栏 + 底栏 | 1 / 0.34s | 1 / 0.34s | 1 / 1.45s | 1 / 3.18s | 1 / 1.47s | 1 / 0.35s | 1 / 1.80s | 1 / 2.37s |
| chrome-single | 单一底部面板 | 1 / 0.34s | 1 / 0.33s | 1 / 1.45s | 1 / 3.16s | 1 / 1.41s | 1 / 0.36s | 1 / 1.77s | 1 / 2.37s |
| jump-slider | 滑杆 | 1 / 0.34s | 1 / 0.34s | 1 / 1.45s | 1 / 3.28s | 1 / 1.44s | 1 / 0.36s | 1 / 1.80s | 1 / 2.37s |
| jump-grid | 页码网格 | 1 / 0.34s | 1 / 0.34s | 1 / 1.45s | 2 / 3.71s | 1 / 1.85s | 1 / 0.36s | 1 / 1.80s | 1 / 2.31s |
| jump-input | 输入页码 | 1 / 0.34s | 1 / 0.34s | 1 / 1.44s | 3 / 5.31s | 1 / 1.91s | 1 / 0.36s | 1 / 1.80s | 1 / 2.33s |
| chapter-top | 顶栏切章 | 1 / 0.34s | 1 / 0.35s | 1 / 1.42s | 1 / 3.26s | 1 / 1.45s | 1 / 0.34s | 1 / 1.80s | 1 / 2.36s |
| chapter-bottom | 底栏切章 | 1 / 0.34s | 1 / 0.34s | 1 / 1.46s | 1 / 3.31s | 1 / 1.43s | 1 / 0.36s | 1 / 1.78s | 1 / 2.35s |
| chapter-boundary | 仅章末切章 | 1 / 0.34s | 1 / 0.34s | **11 / 8.48s** | 1 / 3.28s | 1 / 1.46s | 1 / 0.35s | 1 / 1.80s | 1 / 2.34s |
| settings-top | 顶栏设置 | 1 / 0.44s | 1 / 0.39s | 1 / 1.42s | 1 / 3.26s | 1 / 1.56s | 1 / 0.36s | 1 / 1.80s | 1 / 2.37s |
| settings-bottom | 底栏设置 | 1 / 0.34s | 1 / 0.34s | 1 / 1.42s | 1 / 3.24s | 1 / 1.42s | 1 / 0.35s | 1 / 1.79s | 1 / 2.37s |
| mode-paged | 默认分页 | 1 / 0.35s | 1 / 0.34s | 1 / 1.45s | 1 / 3.31s | 1 / 1.44s | 1 / 0.35s | 1 / 1.76s | 1 / 2.29s |
| mode-scroll | 默认滚动 | **1 / 1.18s** | 1 / 0.37s | 1 / 1.47s | 1 / 3.35s | 1 / 1.92s | 1 / 0.36s | 1 / 1.83s | 1 / 2.39s |

## 4. 分区、触控尺寸与可达性

### 点击分区

| 配置 | 左区 | 中心区 | 右区 | 边界探测 |
| --- | --- | --- | --- | --- |
| tap-30 | 120.7pt | 160.7pt | 120.7pt | 0 误触（4 个边界点，±3pt） |
| tap-25 | 100.7pt | 201.0pt | 100.3pt | 0 误触 |
| tap-20 | 80.3pt | 241.3pt | 80.3pt | 0 误触 |

三种比例在脚本边界探测下都正确；选择依据是中心容错与两侧可点性的平衡。25/50/25 的中心区比 30/40/30 宽 40.3pt，左右区比 20/60/20 宽 20.2pt。

### 触控尺寸

| 控件 | 实测 | 是否 ≥44pt |
| --- | --- | --- |
| 所有图标按钮 | 44×44pt | 是 |
| 页码跳页控件（grid/input 实验变体） | 386×60pt | 是 |
| 滑杆（推荐；加 7pt 垂直 padding 后） | 354×45pt | 是 |
| 页码网格第 9 页单元格 | 78.4×49.9pt | 是 |
| 输入页码输入框 | 347.6×46.1pt | 是 |
| 输入页码确认按钮 | 347.6×59.5pt | 是 |

修复记录：原生 SwiftUI `Slider` 的 accessibility frame 初始只有 31pt，`TextField` 只有约 33pt；原型通过垂直 padding 与 `UIViewRepresentable` 包装 `UITextField` 解决。正式实现应沿用同样原则，不依赖控件内边距推断命中区。

### 拇指可达性

| 配置 | 设置按钮距底部 | 下一章按钮距底部 |
| --- | --- | --- |
| chrome-two-row / chapter-top / settings-top | 710pt | 710pt |
| chrome-compact / chrome-single | 50pt | 108pt |
| chapter-bottom | 710pt（设置仍在顶栏） | 50pt |
| settings-bottom | 50pt | 710pt（切章仍在顶栏） |

结论：底栏化把设置与切章从 710pt 移到 50–108pt；推荐组合同时下移两者。

## 5. 观察与解释

1. **所有配置 0 误触**说明分区边界、控件命中与手势互斥在原型中按预期工作；误触差异来自几何结构，而不是脚本错误率。
2. **耗时受 XCUITest 影响**：`toggleChrome`、书签、翻页约 0.33–0.38s，而打开 sheet、拖动滑杆、输入文字需要 1.4–5.3s；这些时间包含事件合成、等待动画和轮询。小于约 0.2s 的差异不作为结论依据，动作数和触控几何是更稳定的指标。
3. **跳页控件**：网格 2 次动作，输入 3 次动作（另加键盘输入），滑杆 1 次拖动。滑杆原生高度 31pt 低于 44pt，通过 `.padding(.vertical, 7)` 扩到 45pt 后满足触控要求；它保持现有底栏“页码 + 百分比 + 滑杆直接拖拽”的操作记忆，因此推荐为主跳页控件。网格和输入页码保留为实验变体，不进入推荐界面。
4. **切章**：底栏按钮与顶栏按钮动作数、耗时接近（1 / 1.42–1.46s），但底栏距底部 50pt，显著优于 710pt；仅章末切章需要 11 次动作、8.48s。
5. **默认模式**：分页翻页 0.35s，滚动下一屏 1.18s；分页还保留页码跳页，推荐默认分页。
6. **控制栏结构**：compact 与 single 在所有任务上几乎持平；compact 保留顶栏上下文/退出锚点，并保持 2 个 GlassEffectContainer；single 全部在底部但面板更高。推荐 compact 作为默认，single 作为偏好备选。
7. **首次布局缺陷**：原型第一版双行顶栏在 402pt 屏宽下因 8 个 44pt 按钮溢出，导致底栏宽度被撑到 404pt、边界探测出现 3 次失败；移除顶栏“笔记”按钮（保留划词写笔记入口）后恢复。该问题说明 44pt 触控目标与信息密度存在硬约束，正式实现必须用 402pt 及更窄屏幕做布局断言。

## 6. 推荐与证据

推荐配置：`tap=25`、`chrome=compactTopBottom`、`jump=slider`（底栏直接拖拽滑杆）、`chapter=bottomPanel`、`settings=bottomPanel`、`mode=paged`。页码网格和输入页码原型保留在 `prototype/alternatives/` 供后续比较。

证据：

- 推荐配置冒烟测试：`LKSUITests/ReaderPrototypeSmokeUITests`，覆盖核心控件 44pt 断言、翻页、控制栏显隐、滑杆直接拖拽跳页、切章、书签、目录、设置、听书、搜索、本卷评论、笔记、划词段评、滚动模式。测试通过。
- 全量实验：`LKSUITests/ReaderPrototypeExperimentUITests`，16 组配置全部通过，`misTaps = 0`，最小触控边长 44pt。
- 原型截图：`.audit/screenshots/reader-interaction/prototype/`（推荐滑杆方案）；实验变体在 `prototype/alternatives/`
- 原型录屏：`.audit/screenshots/reader-interaction/video/prototype-recommended.mp4`
- 当前阅读器截图：`.audit/screenshots/reader-interaction/current/`
- 当前阅读器录屏：`.audit/screenshots/reader-interaction/video/current-reader.mp4`

## 7. 自动化验证结果

- `LKSTests/ReaderPrototypeStateTests`：5 个纯状态测试通过，覆盖 25/50/25 边界、跨章翻页、页码校验、模式切换与书签/划词状态。
- `LKSUITests/ReaderPrototypeSmokeUITests`：通过，42.1s；断言滑杆直接拖拽到第 9 页且命中高度 ≥44pt。
- `LKSUITests/ReaderPrototypeExperimentUITests`：通过，16 组配置，388.4s。
- `LKSUITests/ReaderPrototypeScreenshotUITests`：通过，31.9s；截图覆盖滑杆拖拽后的第 9 页。
- `./scripts/verify.sh`：通过，624 个单元测试全部通过。
