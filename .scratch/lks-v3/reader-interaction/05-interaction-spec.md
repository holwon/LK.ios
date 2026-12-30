# 阅读界面交互规格（推荐方案）

适用范围：LKS iOS 26+、Swift 6、SwiftUI/UIKit 混合阅读器。默认阅读模式为分页；滚动模式保留。本规格已应用到正式阅读器 `LKS/Features/Reader/ReaderView.swift`；原型实现保留在 `LKS/Features/ReaderPrototype/`，通过 `-reader-prototype` 启动参数进入，用于对比实验变体。

章内跳页采用与现有底栏一致的**滑杆直接拖拽**：底栏显示“第 x / y 页”、百分比和可拖动滑杆，不把页码网格作为主入口。页码网格和输入页码只保留为原型实验变体。

## 1. 状态机

```mermaid
stateDiagram-v2
    [*] --> Loading
    Loading --> PagedHidden: 加载完成（首次进入默认隐藏或按用户偏好）
    Loading --> PagedVisible: 首次引导/保留当前默认
    Loading --> Locked: 章节锁定
    Loading --> Failed: 加载失败

    PagedHidden --> PagedVisible: 中心区点按
    PagedVisible --> PagedHidden: 中心区点按
    PagedHidden --> PagedHidden: 左/右区点按或滑动翻页
    PagedVisible --> PagedVisible: 左/右区点按或滑动翻页
    PagedHidden --> PagedHidden: 章末翻到下一章/章首翻到上一章
    PagedVisible --> PagedVisible: 章末翻到下一章/章首翻到上一章
    PagedVisible --> PagedVisible: 拖动底栏滑杆跳到任意页

    PagedVisible --> ContentsSheet: 目录
    PagedVisible --> SettingsSheet: Aa
    PagedVisible --> ReadAloudSheet: 听书
    PagedVisible --> SearchSheet: 搜索本书
    PagedVisible --> VolumeCommentsSheet: 本卷评论
    PagedVisible --> AnnotationsSheet: 笔记与书摘
    PagedVisible --> ParagraphCommentsSheet: 段评角标/划词发表段评
    PagedVisible --> SelectionMenu: 长按正文
    SelectionMenu --> PagedVisible: 高亮/写笔记/查词典/分享/段评/点按外部
    PagedVisible --> Zoomed: 双指放大
    Zoomed --> PagedVisible: 还原/缩放回 1x

    PagedVisible --> ScrollVisible: 切换到滚动
    PagedHidden --> ScrollVisible: 切换到滚动
    ScrollVisible --> PagedHidden: 切换到分页
    ScrollVisible --> ScrollVisible: 上下拖动滚动
    ScrollVisible --> ScrollVisible: 中心区点按切换控制栏
    ScrollVisible --> ContentsSheet: 目录
    ScrollVisible --> SettingsSheet: Aa
    ScrollVisible --> ReadAloudSheet: 听书
    ScrollVisible --> SearchSheet: 搜索本书
    ScrollVisible --> VolumeCommentsSheet: 本卷评论

    PagedVisible --> Dismissed: 左边缘右滑/返回
    PagedHidden --> Dismissed: 左边缘右滑/返回
    ScrollVisible --> Dismissed: 左边缘右滑/返回
    Locked --> Dismissed: 返回
    Failed --> Dismissed: 返回
    Dismissed --> [*]
```

约束：

- 控制栏显隐只改变覆盖层，不触发布局重排，避免正文跳动。
- 进入任何 sheet 前记录当前模式、页码/滚动位置、控制栏显隐；关闭后恢复原状态。
- 滚动模式没有稳定页码，不提供页码滑杆；保留章节进度百分比与上一章/下一章。分页模式底栏必须保留章内任意页的直接拖动跳转。
- 首次进入是否默认隐藏控制栏作为产品偏好项，不在本规格强制；原型默认显示以便测试。

## 2. 点击分区

### 分页模式（手机竖屏）

以正文区域宽度为基准，不包含安全区外区域：

| 区域 | 比例 | 402pt 屏宽对应宽度 | 行为 |
| --- | --- | --- | --- |
| 左区 | 25% | 约 100.5pt | 上一页；章首时进入上一章末页（若可翻） |
| 中心区 | 50% | 约 201pt | 切换控制栏显隐 |
| 右区 | 25% | 约 100.5pt | 下一页；章末时进入下一章首页（若可翻） |

- 选择 25/50/25 的理由：实测三种比例边界探测均 0 误触；25/50/25 把中心区从 160.7pt 扩大到 201pt，降低“点中间却翻页”的概率，同时左右区仍大于 44pt 且接近拇指舒适区。20/60/20 的左右区只有 80pt，边缘翻页过窄；30/40/30 中心容错不足。
- 顶部/底部控制栏覆盖在点击区之上，控件命中优先；控件之外的空白不拦截正文点击。
- 翻页滑动手势由 `UIPageViewController` 处理，方向与点击分区一致；左边缘右滑保留为返回上一级，不由翻页手势抢占。

### 分页模式（iPad 双页）

- 保持现有 `horizontalSizeClass == .regular` 双页布局，`ReaderSpreadPageViewController` 并排显示两页，翻页步长为 2。
- 点击分区按整个 spread 宽度计算：左 25% 上一 spread，右 25% 下一 spread，中间 50% 开关控制栏。
- 底栏滑杆按单页页码计算；拖动到第 n 页时定位到包含该页的 spread（`AdaptiveLayoutMetrics.spreadIndex(forPageIndex:)`）。
- 旋转、分屏、字号变化后通过 `preserveAnchorAcrossSizeChange()` 保留锚点，不丢阅读位置。

### 滚动模式

- 上下拖动滚动正文；中心 50% 点按切换控制栏显隐；左右区点按不翻页。
- 不启用左右滑动翻页；底栏显示章节进度百分比与上一章/下一章，不提供页码滑杆。
- 正文 `ScrollView` 的拖动手势优先于点按手势；使用 `SpatialTapGesture` 同时识别点按与拖动，点按只在没有明显位移时触发。

## 3. 控制栏结构

采用“单行顶栏 + 底部主面板”（原型 `compactTopBottom`）。

### 顶栏（一个 GlassEffectContainer）

单行布局，高度约 60pt，包含：

- 返回按钮 44×44pt
- 书名（caption）与章节名（16pt semibold，单行，最小缩放 0.7）
- 书签按钮 44×44pt（添加/取消，图标填充态区分）
- 目录按钮 44×44pt

顶栏只保留“退出/上下文/书签/目录”四类信息，不再放第二行工具按钮。

### 底栏（一个 GlassEffectContainer）

两行布局，高度约 128pt，包含：

第一行：上一章 44×44pt、章内跳页控件、下一章 44×44pt。

- 上一章/下一章紧邻跳页控件两端，符合番茄/起点底部切章习惯，且距屏幕底部约 108pt（实测），单手可达。
- 跳页控件与现有底栏一致：第一行显示“第 x / y 页”和百分比；第二行是可直接拖动的 `Slider`，范围 `0...(pageCount - 1)`，步长 1。
- 拖动时通过 `ReaderPaginationViewModel.goToPage(Int(value.rounded()))` 更新当前页、页码、百分比和进度保存；不改变章节。
- 滑杆原生高度约 31pt，必须通过 `.padding(.vertical, 7)` 或等效命中区扩展把可交互高度提升到 ≥44pt（原型实测 45pt）。
- 章节只有 1 页时禁用滑杆并保留“第 1 / 1 页”。
- 页码标签只展示信息，不做“跳页”按钮；不打开页码网格 sheet。

第二行：Aa 设置、听书、搜索本书、本卷评论、笔记与书摘、滚动/分页。每个按钮 44×44pt。

- 设置入口从顶栏移到第二行首位，距底部约 50pt（实测），单手可达。
- 搜索、本卷评论、听书、笔记保留在一级面板；若用户选择更克制的控制栏，可将搜索/本卷评论/笔记收进“更多”菜单（见产品决策文档）。

### 动态字体与紧凑布局

- 常规字号使用上述两行底栏。
- `dynamicTypeSize.isAccessibilitySize` 时，顶栏保留返回、章节名、书签、目录、设置和“更多”菜单；底栏保留上一章、滑杆、下一章。听书、搜索、本卷评论、笔记收进“更多”菜单，避免按钮被压缩到 44pt 以下。
- 所有按钮使用 `@ScaledMetric` 或系统文本样式，但命中区不小于 44×44pt；底栏按钮间距不小于 4pt。

## 4. 章内页数跳转规格

1. 触发：分页模式底栏的滑杆直接拖拽，不经过任何弹窗或中间页。
2. 滑杆参数：
   - 范围 `0...Double(max(pageCount - 1, 1))`，步长 1；值对应当前章页索引。
   - 绑定 get 为 `Double(pagination.currentPageIndex)`，set 为 `pagination.goToPage(Int($0.rounded()))`。
   - 页面切换时滑杆位置、页码文本、百分比同步更新。
3. 触控与可访问性：
   - 滑杆可交互高度 ≥44pt；视觉轨道保持原生样式，不因扩大命中区改变排版。
   - 无障碍标签“章内页码”，值“第 x / y 页”；VoiceOver 增减动作对应上一页/下一页。
4. 状态保存：
   - 拖动改变页码后沿用现有 `scheduleProgressSave()` 的 800ms 防抖，保存锚点偏移与百分比。
   - 从书签/搜索结果/笔记跳转仍走 `goToAnchor`，与滑杆共用 `ReaderPaginationViewModel`。
5. 滚动模式：
   - 不显示页码滑杆；底栏显示章节进度百分比与上一章/下一章。若用户从滚动切回分页，按当前锚点恢复对应页。
6. 可选增强：
   - 页码网格和输入页码仅保留在原型实验变体中（`-prototype-jump grid|input`），不进入推荐界面。若后续需要精确输入，应作为滑杆旁的附加入口，不替代滑杆直接拖拽。

## 5. 控件尺寸与视觉规则

| 控件 | 最小尺寸 | 说明 |
| --- | --- | --- |
| 顶栏/底栏图标按钮 | 44×44pt | 实测全部 44×44pt |
| 跳页滑杆 | 44pt 高 | 推荐主控件；原型用 `.padding(.vertical, 7)` 把原生 31pt 高度扩到 45pt |
| 页码跳页控件（实验变体） | 最小高度 44pt | grid/input 变体实测 386×60pt，不进入推荐界面 |
| 页码网格单元格（实验变体） | 52×52pt | 实测 78×50pt |
| 输入框/跳转按钮（实验变体） | 设计 48pt 高 | UIKit 包装后实测 46.1pt / 59.5pt，均 ≥44pt |
| 底栏/顶栏圆角 | 22pt | 沿用 `AdaptiveGlassPanel` |
| 正文边距 | 20pt（标准宽度） | 沿用 `ReaderLayoutMetrics` |

Liquid Glass 规则沿用 `.scratch/lk-ios-client/design-plan.md`：

- 仅顶栏、底栏使用 `GlassEffectContainer` + `AdaptiveGlassPanel`，同屏最多 2 簇，使用 `Glass.regular`。
- 正文、目录列表、设置表单、评论内容不使用玻璃。
- Reduce Transparency 时 `AdaptiveGlassPanel` 回退为 `theme.backgroundColor` 不透明底。
- Increase Contrast 时增加 1pt 描边。
- Reduce Motion 时关闭翻页/控制栏过渡，使用淡入或瞬时切换。

## 6. 转场

- 控制栏显隐：0.2s ease-in-out，顶栏从顶部 move+fade，底栏从底部 move+fade；Reduce Motion 时仅 opacity 或瞬时。
- 翻页：0.16–0.2s 横向滑动；Reduce Motion 时交叉淡入或瞬时。
- 滑杆跳页：不引入额外转场；拖动时页码与正文即时更新，松手后保持当前页。
- 划词菜单：淡入 + 轻微缩放（0.98→1.0），0.15s；Reduce Motion 时仅淡入。
- 章切换：保留现有加载态“正在进入上一章/下一章…”，加载完成后回到新章第 1 页或上一章末页；不要用空白闪烁。
- 设置变更：保留锚点并重建分页，控制栏状态不变；字号/行高变化后滑杆范围同步更新。

## 7. 手势冲突处理

| 冲突 | 处理 |
| --- | --- |
| 点按翻页/开关控制栏 vs 长按划词 | 使用 `ExclusiveGesture(LongPressGesture(minimumDuration: 0.55), TapGesture)`；长按只打开划词菜单，不触发翻页或控制栏切换。控件（按钮、段评角标、滑杆）命中时 `gestureRecognizer(_:shouldReceive:)` 返回 false |
| 滑杆拖动 vs 正文点按/翻页 | 滑杆位于底栏玻璃面板内，命中优先；拖动滑杆不触发正文点击区翻页或控制栏显隐 |
| 翻页横滑 vs 左边缘返回 | 保留 `ReaderNavigationPopGestureEnabler`；翻页 `scrollPan.require(toFail: pop)`；仅屏幕左边缘开始的右滑触发返回，正文中部右滑翻页 |
| 双指缩放 vs 翻页拖动 | 缩放 >1.05 时禁用 `pagingScrollView`，启用单指平移；点击翻页在缩放 >1.01 时禁用；点“还原”恢复 |
| 滚动拖动 vs 中心点按 | `ScrollView` 拖动优先；`SpatialTapGesture` 只在无明显位移时识别；中心 50% 点按切换控制栏，左右区不响应 |
| 文本选择 vs 页面点按 | `textView` 保持 `isSelectable = true`、`cancelsTouchesInView = false`；文本选择激活时暂停点击分区翻页；选择菜单由 `editMenuForTextIn` 提供 |
| 划词菜单动作溢出 | 一级菜单固定显示“高亮、写笔记、发表段评、更多”；“更多”内放“查词典、分享摘录、拷贝、查询、翻译”等系统项；避免自定义动作被系统 `suggestedActions` 挤出首屏 |
| 段评角标 vs 翻页 | 角标是 `UIControl`，点击命中角标时页面 tap 手势不接收；点击后只打开段评 sheet，不翻页 |
| 听书播放 vs 手动翻页 | 手动翻页/切模式/打开设置继续沿用 `pauseReadAloudForManualInteraction()`，避免音频与页面错位 |
| 章末翻页 vs 下一章按钮 | 两者都进入下一章第 1 页；按钮是显式直达，章末翻页保留连续阅读；章节锁定时都进入 locked 状态，不绕过权限 |
| iPad 双页 vs 单页滑杆 | 点击分区按 spread 宽度计算；翻页步长 2；滑杆按单页页码映射到 spread；旋转/分屏保留锚点 |

## 8. 无障碍

- 所有按钮提供中文 `accessibilityLabel`，状态按钮提供动态标签（“添加书签/取消书签”“切换到滚动模式/切换到分页模式”）。
- 滑杆 `accessibilityLabel = "章内页码"`，`accessibilityValue = "第 x / y 页"`；支持 VoiceOver 增减。
- 正文页保留 `accessibilityLabel = page.text`，并提供自定义动作“上一页、下一页、显示或隐藏控制栏”，让 VoiceOver 用户不依赖空间点按分区。
- 底栏按钮顺序按视觉顺序；装饰图标 `accessibilityHidden(true)`。
- 颜色不作为唯一状态提示：书签用图标填充 + 标签，当前页用页码文本 + 百分比 + 滑杆位置，锁定章节用锁图标 + 文案。
- 支持 Dynamic Type、Increase Contrast、Reduce Motion、Reduce Transparency；大字号下使用紧凑菜单布局。
- 所有可交互控件命中区 ≥44×44pt；实测推荐原型最小边长 44pt，滑杆 45pt。
