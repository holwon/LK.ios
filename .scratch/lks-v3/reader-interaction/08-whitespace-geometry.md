# 阅读器留白与页面几何实验

目标：定位分页模式留白来源，把“控制栏显示时的避让”和“控制栏隐藏时的可用区域”分开建模，在 iPhone 18 Pro 与 iPad 双页上实测同一章节，给出推荐方案。用户确认后已按 `reflowScaled` 方案落地；后续反馈要求切换控制栏不得挤动正文，已改为固定正文高度 + 控制栏悬浮覆盖，见 [09-feedback-adjustments.md](./09-feedback-adjustments.md)。

实验章节：`bookID = 1338`，`chapterID = 276838`（25,126 字，含 3 张插图页）。字号 24、行高 1.8、内容宽度标准，与当前模拟器正式阅读器设置一致。

## 1. 现状实测

### 1.1 正式阅读器 iPhone 18 Pro（402 × 874 pt）

| 项目 | 实测值 |
| --- | --- |
| 窗口 | 402 × 874 pt |
| 安全区 | 顶部 62 pt，底部 34 pt |
| 分页容器 | x 0, y 62, 402 × 778 pt |
| 顶栏面板 | 高 60 pt（y 68–128），距安全区顶 6 pt，外扩占用 66 pt |
| 底栏面板 | 高约 126.7 pt（y 705.3–832），距安全区底 8 pt，外扩占用 135 pt |
| 正文区域 | x 20, y 148, 362 × 556 pt |
| `ReaderPageMetrics` | top 86，bottom 136 |
| 分页高度 | 778 − 86 − 136 = 556 pt，与 `ReaderTextPageView.textView` 高度 556 pt 一致 |
| 每页行数 | 首屏 12 行（平均 11.84 行） |
| 每页字数 | 首屏 158 字（行文本合计；`UITextView` 含换行 169 字符），平均 145.05 字 |
| 页码 | 第 1 / 183 页 |
| 内容区剩余 | 12 × 43.2 = 518.4 pt，内容框内底部剩 37.6 pt |
| 顶部留白 | 148 pt（屏幕 16.9%） |
| 底部留白 | 207.6 pt（屏幕 23.8%） |
| 总留白占比 | 40.7% |

结论：

- 分页模式**不存在重复扣减**：分页器收到的尺寸是 556 pt，`ReaderPageView` / `ReaderTextPageView` 用 778 pt 容器减去 86 + 136 也是 556 pt。问题来自控制栏隐藏时仍固定保留 222 pt、顶栏上方额外留了 20 pt 间距，以及行高取整后剩余 37.6 pt。
- 现有代码用 `layoutSize(for:)` 和 `contentInsets(for:)` 两套独立公式表达同一组 86/136 常量，属于重复建模，后续任一处改动会造成分页与渲染不一致。
- 滚动模式另有问题：`ScrollView` 铺满 874 pt，首段实测 y = 62，落在顶栏（y 68–128）下方；`.scrollPosition(anchor: .top)` 会覆盖内容顶部 padding，控制栏显示时正文会被顶栏遮挡，隐藏时顶部仍保留 86 pt 起点。正式阅读器滚动模式截图为 `formal-before-scroll-chrome-visible.png`。

### 1.2 与用户截图对应

用户截图对应控制栏隐藏状态：正文从 y ≈ 148 开始，到 y ≈ 666 结束，屏幕上下共 355.6 pt 没有正文。按字号 24、行高 1.8 计算，屏幕高度可容纳 18 行，当前只排 12 行；回收控制栏占位后可以排 17–18 行。

## 2. 原型与建模

原型视图：`LKS/Features/ReaderPrototype/ReaderGeometryPrototypeView.swift`，启动参数 `-reader-geometry-prototype`，不经过正式 `ReaderView`。使用真实 `CoreTextPaginator` 与真实章节文本，页面绘制复用同一套 `ReaderLine` 几何。

统一几何模型 `ReaderGeometryLayoutSnapshot`：

- 由屏幕尺寸、安全区、控制栏状态、控制栏实测高度、字号共同计算唯一的 `contentRect`。
- 分页器尺寸与页面渲染区域都从同一个 `contentRect` 派生，消除重复公式。
- 控制栏高度通过 `GeometryReader` 偏好值实测，包含 Dynamic Type 放大后的真实高度。
- 滚动模式把 `ScrollView` 的 frame 设为同一 `contentRect`，正文不再绘制在控制栏下方；控制栏显隐只改变 viewport，不改变内容层次。

对比变体：

| 变体 | 控制栏显示时 | 控制栏隐藏时 | 是否重排 |
| --- | --- | --- | --- |
| `legacy` | 固定 top 86 / bottom 136（当前实现） | 同显示时，仍保留 222 pt | 否 |
| `compactFixed` | 实测控制栏高度 + 4.8 pt 间距 | 同显示时，仍保留控制栏高度 | 否 |
| `reflowScaled` | 实测控制栏高度 + `max(4, 字号 × 0.2)` 间距 | 仅安全区 + `max(8, 字号 × 0.5)` 边距 | 是，保持锚点 |
| `reflowFullBleed` | 同 `reflowScaled` | 仅安全区，边距 0 | 是，保持锚点 |

字号缩放：24 pt 时隐藏边距 12 pt；18 pt 时 9 pt；30 pt 时 15 pt。显示时控制栏与正文间距为 4–6 pt。

## 3. 实测结果

### 3.1 iPhone 18 Pro（402 × 874，分页，字号 24）

| 变体 | 控制栏 | 正文区 y / 高 | 首屏行 / 平均行 | 首屏字 / 平均字 | 顶留白 | 底留白 | 留白占比 | 页数 | 重排 ms | 锚点稳定 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| legacy | 显示 | 148–704 / 556 | 12 / 11.84 | 158 / 145.1 | 148 | 207.6 | 40.7% | 183 | 0 | — |
| legacy | 隐藏 | 148–704 / 556 | 12 / 11.84 | 158 / 145.1 | 148 | 207.6 | 40.7% | 183 | 0 | 是 |
| compactFixed | 显示 | 132.8–700.5 / 567.7 | 13 / 12.92 | 173 / 158.2 | 132.8 | 179.6 | 35.7% | 168 | 0 | — |
| compactFixed | 隐藏 | 132.8–700.5 / 567.7 | 13 / 12.92 | 173 / 158.2 | 132.8 | 179.6 | 35.7% | 168 | 0 | 是 |
| reflowScaled | 显示 | 132.8–700.5 / 567.7 | 13 / 12.92 | 173 / 158.2 | 132.8 | 179.6 | 35.7% | 168 | 0 | — |
| reflowScaled | 隐藏 | 74–828 / 754 | 17 / 16.79 | 231 / 205.6 | 74 | 65.6 | 16.0% | 130 | 49.7 | 是 |
| reflowFullBleed | 显示 | 132.8–700.5 / 567.7 | 13 / 12.92 | 173 / 158.2 | 132.8 | 179.6 | 35.7% | 168 | 0 | — |
| reflowFullBleed | 隐藏 | 62–840 / 778 | 18 / 17.62 | 246 / 215.8 | 62 | 34.4 | 11.0% | 122 | 49.7 | 是 |

相对 `legacy` 隐藏态：`reflowScaled` 每页行数 +41.7%，平均字数 +41.8%，留白占比 40.7% → 16.0%，章节页数 183 → 130（−29.0%）；`reflowFullBleed` 再多 1 行，留白占比 11.0%。

控制栏显示时，`compactFixed` / `reflowScaled` / `reflowFullBleed` 比 `legacy` 多 1 行（12 → 13），来源是去掉顶栏上方多余的 20 pt 间距并采用实测栏高。全部状态 `chromeOverlap = false`。

### 3.2 iPhone 字号缩放（隐藏控制栏）

| 字号 | 隐藏边距 | 正文区 y / 高 | 首屏行 / 平均行 | 首屏字 / 平均字 | 留白占比 | 页数 |
| --- | --- | --- | --- | --- | --- | --- |
| 18 | 9 | 71–831 / 760 | 23 / 22.58 | 339 / 334.7 | 14.7% | 81 |
| 24 | 12 | 74–828 / 754 | 17 / 16.79 | 231 / 205.6 | 16.0% | 130 |
| 30 | 15 | 77–825 / 748 | 13 / 12.85 | 156 / 132.5 | 19.7% | 199 |

同一字号下，`reflowScaled` 隐藏态相对 `legacy`：18 pt 从 17 行增加到 23 行，30 pt 从 10 行增加到 13 行。

### 3.3 iPad Pro 11-inch（M5，834 × 1210，双页）

安全区：顶部 32 pt，底部 20 pt；单页容器宽 409 pt，页间距 16 pt。

| 变体 | 控制栏 | 正文区 y / 高 | 首屏行 / 平均行 | 首屏字 / 平均字 | 留白占比 | 页数 | 重排 ms | 锚点稳定 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| legacy | 显示 | 118–1054 / 936 | 21 / 20.49 | 295 / 256.0 | 25.0% | 104 | 0 | — |
| legacy | 隐藏 | 118–1054 / 936 | 21 / 20.49 | 295 / 256.0 | 25.0% | 104 | 0 | 是 |
| compactFixed | 显示 / 隐藏 | 102.8–1050.2 / 947.4 | 21 / 20.49 | 295 / 256.0 | 25.0% | 104 | 0 | 是 |
| reflowScaled | 显示 | 102.8–1050.2 / 947.4 | 21 / 20.49 | 295 / 256.0 | 25.0% | 104 | 0 | — |
| reflowScaled | 隐藏 | 44–1178 / 1134 | 26 / 25.18 | 362 / 314.6 | 7.2% | 83 | 51.7 | 是 |
| reflowFullBleed | 显示 | 102.8–1050.2 / 947.4 | 21 / 20.49 | 295 / 256.0 | 25.0% | 104 | 0 | — |
| reflowFullBleed | 隐藏 | 32–1190 / 1158 | 26 / 25.18 | 362 / 314.6 | 7.2% | 83 | 51.2 | 是 |

iPad 上 `reflowScaled` 隐藏态行数 +23.8%，平均字数 +22.9%，留白占比 25.0% → 7.2%，页数 104 → 83（−20.2%）。受行高取整影响，`reflowFullBleed` 与 `reflowScaled` 同样排 26 行，`reflowFullBleed` 只把正文整体上移 12 pt，密度没有增加。

### 3.4 滚动模式

| 设备 | 变体 | 控制栏 | viewport y / 高 | 上下留白占比 | 遮挡 | 锚点稳定 |
| --- | --- | --- | --- | --- | --- | --- |
| iPhone | legacy | 显示 / 隐藏 | 148–704 / 556 | 36.4% | 否（原型 viewport 模型） | 是 |
| iPhone | reflowScaled | 显示 | 132.8–700.5 / 567.7 | 35.0% | 否 | 是 |
| iPhone | reflowScaled | 隐藏 | 74–828 / 754 | 13.7% | 否 | 是 |
| iPhone | reflowFullBleed | 隐藏 | 62–840 / 778 | 11.0% | 否 | 是 |
| iPad | legacy | 显示 / 隐藏 | 118–1054 / 936 | 22.6% | 否 | 是 |
| iPad | reflowScaled | 显示 | 102.8–1050.2 / 947.4 | 21.7% | 否 | 是 |
| iPad | reflowScaled | 隐藏 | 44–1178 / 1134 | 6.3% | 否 | 是 |
| iPad | reflowFullBleed | 隐藏 | 32–1190 / 1158 | 4.3% | 否 | 是 |

正式阅读器当前滚动模式实测首段 y = 62，落在顶栏下方（遮挡）；原型把 `ScrollView` frame 约束到 `contentRect`，首段起点在控制栏下缘之下，UI 测试断言通过。

### 3.5 锚点稳定性与重排耗时

- 锚点测试在中段执行（分页第 94 页、滚动 block 543 附近），不是首页 0 偏移。
- 分页切换控制栏：`reflowScaled` 锚点偏移 13756 → 新页下界 13550，原锚点仍在当前页内，`anchorStable = true`；页数 168 → 130，当前页 94 → 72。
- 字号 24 → 30 → 18：`reflowScaled` 锚点 13423 → 13383 → 13163，均保持当前页包含原锚点，`anchorStable = true`。
- 分页 ↔ 滚动：锚点 13104 ↔ block 543，切回分页后仍定位在同一内容，`anchorStable = true`。
- 重排耗时：25,126 字章节在 iPhone 模拟器约 45–55 ms，iPad 约 45–54 ms；一次分页耗时远小于 100 ms，切换控制栏不会造成可感知卡顿。

### 3.6 触控与无障碍

- 顶栏与底栏 11 个按钮均 ≥ 44 × 44 pt，跳页滑杆命中高度 45 pt。
- 页面视图 `accessibilityLabel` 为当前页正文，`accessibilityValue` 为页码；控件均有中文无障碍标签。
- Dynamic Type Accessibility XL：
  - iPhone：顶栏实测高 82 pt（外扩 88），底栏第二行隐藏后外扩 108.7 pt；正文区 154.8–726.5，13 行，`chromeOverlap = false`。
  - iPad：顶栏外扩 105 pt，底栏外扩 108.5 pt；正文区 141.8–1076.7，21 行，`chromeOverlap = false`。
  - 隐藏控制栏后锚点保持稳定。

## 4. 推荐方案

推荐 `reflowScaled`：

1. 控制栏显示时，正文避让高度取**实测控制栏高度**加字号缩放间距（`max(4, 字号 × 0.2)`），去掉当前顶栏上方 20 pt 固定富余。
2. 控制栏隐藏时，正文区域从安全区顶部到底部，仅保留 `max(8, 字号 × 0.5)` 边距（24 pt 字号为 12 pt），并重新分页。
3. 重新分页时记录当前页锚点偏移，新页包含原锚点，页码随页数更新；滚动模式使用同一几何 viewport 并恢复顶部 block。
4. 分页器与页面渲染共用同一个 `contentRect`，控制栏高度由实际视图测量，Dynamic Type 放大后自动适配。

选择依据：

- iPhone 隐藏态从 12 行 / 158 字提升到 17 行 / 231 字，留白占比 40.7% → 16.0%，页数减少 29%。
- iPad 双页隐藏态从 21 行 / 295 字提升到 26 行 / 362 字，留白占比 25.0% → 7.2%，页数减少 20%。
- `reflowFullBleed` 在 iPhone 只多 1 行（17 → 18），但正文贴到安全区边缘（距状态栏与 Home 指示条 0 pt）；在 iPad 行数、字数、留白占比与 `reflowScaled` 完全相同，只把正文整体上移。`reflowScaled` 以 12 pt 边距保留呼吸空间，密度损失很小。
- 重排耗时约 50 ms，锚点全部稳定；控制栏显示时不遮挡正文，滚动模式同样适用。

## 5. 待确认的产品取舍

| 决策 | 选项 | 代价 | 建议 |
| --- | --- | --- | --- |
| 控制栏隐藏时是否允许重排 | 允许 / 不允许 | 允许：密度最大，切控制栏时页码与分页边界变化（约 50 ms）；不允许：用 `compactFixed`，隐藏时仍留 213 pt | 允许，采用 `reflowScaled` |
| 隐藏时边距 | 12 pt（按字号缩放）/ 0 pt / 16–20 pt | 0 pt 每屏多 1 行但贴边；更大边距每屏少 1 行 | 12 pt 缩放 |
| 顶部是否隐藏状态栏 | 保持 / 隐藏 | 隐藏可再回收约 62 pt（约 1.4 行），但失去时间、电量与信号；切换时布局变化 | 保持显示 |
| 行距舒适度 | 保持用户设置 1.8 / 降低默认值 | 降低行距增加每页行数，但改变现有用户设置与舒适度 | 保持用户设置，不自动改行距 |
| 默认字号密度 | 保持当前 24 或系统默认 18 | 降低字号增加每屏字数，影响可读性与无障碍 | 保持用户当前设置 |
| 滚动模式控制栏显示方式 | viewport 避让 / 覆盖层 | viewport 避让正文不被遮挡；覆盖层保持滚动连续性但遮挡正文 | viewport 避让 |

## 6. 实现结果（已落地）

已按 `reflowScaled` 修改正式阅读器：

1. `ReaderPageMetrics` 从静态 86/136 改为实例结构（top/bottom），分页器尺寸与页面渲染区域都从同一组 `pageMetrics` 派生。
2. `ReaderView`：
   - 用 `GeometryReader` 偏好值实测顶栏与底栏高度，替换固定 86/136；Dynamic Type 变化后自动更新。
   - 控制栏显示时避让高度为“实测栏高 + `max(4, 字号 × 0.2)`”，隐藏时为 `max(8, 字号 × 0.5)` 边距。
   - 控制栏显隐、字号/设置变化、栏高变化触发重新分页，并保持当前锚点。
   - 新增 `layoutAnchorOffset` 记录布局重排锚点，避免连续切换控制栏时页码逐次漂移；用户翻页/拖滑杆/跳转时更新或清除该锚点。
   - 滚动模式把 `ScrollView` viewport 约束到正文可用区域，首段不再落到顶栏下方；控制栏显隐时回收/避让高度并保持顶部 block。
3. `ReaderPagerView` / `ReaderPageViewController` / `ReaderSpreadPageViewController`：传递并更新 `pageMetrics`，下一章入口按底栏实际高度定位。
4. `ReaderPageView` / `ReaderTextPageView`：使用注入的 `pageMetrics` 计算 `contentRect`，图片页边距同步适配。
5. 测试更新：
   - `LKSTests/ReaderPageLayoutTests.swift`：新增动态 metrics 单测。
   - `LKSUITests/ReaderInteractionUITests.swift`：新增控制栏隐藏后分页正文高度回收、滚动模式 viewport 高度回收断言。
   - `LKSUITests/ReaderGeometryPrototypeUITests.swift`：保留为 iPhone/iPad 几何实验测试。

落地后 iPhone 实测（book 1338，字号 24）：

- 分页显示控制栏：正文 `y=132.8, 高=567.4`，第 5 / 168 页。
- 分页隐藏控制栏：正文 `y=74, 高=754`；重新显示后回到第 5 / 168 页，页码无漂移。
- 滚动显示控制栏：viewport `y=132.67, 高=584.67`（滚动模式底栏更矮）；隐藏后 `y=74, 高=754`，顶部段落保持同一段。
- iPad Pro 11-inch (M5) 双页：`ReaderInteractionAuditUITests/testCurrentIPadSpread` 通过。

验证：

- `./scripts/verify.sh`：通过。
- `ReaderInteractionUITests`：通过（2 项因发现页书籍文本位置条件跳过，0 失败）。
- `ReaderPaginationUITests`：通过（1 项单页章节条件跳过，0 失败）。
- `ReaderAppliedScreenshotUITests`：通过，更新 `applied/` 截图。
- `ReaderInteractionAuditUITests/testCurrentIPadSpread`：通过。

## 7. 证据路径

目录：`.audit/screenshots/reader-interaction/whitespace/`

- 正式阅读器基线（book 1338，字号 24）：`formal-before-1338-paged-visible.png`、`formal-before-1338-paged-hidden.png`
- 正式阅读器 book 1351 基线：`formal-before-paged-chrome-visible.png`、`formal-before-paged-chrome-hidden.png`、`formal-before-scroll-chrome-visible.png`、`formal-before-scroll-chrome-hidden.png`
- 原型 iPhone：`iphone-{legacy,compactFixed,reflowScaled,reflowFullBleed}-paged-{visible,hidden,mid,font18,font30}.png`、`iphone-*-scroll-{visible,hidden}.png`
- 原型 iPad 双页：`ipad-{legacy,compactFixed,reflowScaled,reflowFullBleed}-*.png`
- Dynamic Type：`iphone-reflowScaled-accessibility-{visible,hidden}.png`、`ipad-reflowScaled-accessibility-{visible,hidden}.png`
- 落地后截图：`applied-after-paged-visible.png`、`applied-after-paged-hidden.png`、`applied-after-scroll-visible.png`、`applied-after-scroll-hidden.png`；正式截图在 `.audit/screenshots/reader-interaction/applied/`
- 原始数据：`measurements-iphone.json`、`measurements-ipad.json`、`font-scaling-iphone.json`
