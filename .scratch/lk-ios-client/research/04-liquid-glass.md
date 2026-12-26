# 04 — iOS 26+ Liquid Glass：SwiftUI API、兼容性与组件映射

> 研究日期：2026-12-26
> 验证环境：Xcode 27.3（27C47）、iOS 27.3 SDK、Swift 6.4.4。文中示例均在 `arm64-apple-ios27.0-simulator` 下通过 `swiftc -typecheck`；另用 `arm64-apple-ios26.0-simulator` 验证了 iOS 26 可用子集。
> 范围：LK iOS 客户端（iPhone 竖屏、iOS 26+、个人侧载）。不涉及 App Store 上架与 iPad 专属布局。

## 结论摘要

- Liquid Glass 在 iOS 26.0 起有完整的 SwiftUI 一等 API：`Glass`、`.glassEffect(_:in:)`、`GlassEffectContainer`、`glassEffectID`、`glassEffectUnion`、`glassEffectTransition`、`.buttonStyle(.glass)` / `.glassProminent`。这些 API 在 visionOS 上不可用。
- 系统组件（TabView / 导航栏 / 工具栏 / sheet / popover / 搜索栏）在 iOS 26 SDK 起自动采用 Liquid Glass；不要给系统 bar 再套自定义玻璃，也不要保留旧的 `presentationBackground`、visual effect view 或自定义 bar 背景。
- 自定义玻璃只用于“内容层之上的功能层”，并且多个玻璃控件应放进一个 `GlassEffectContainer`：同尺寸、相邻的才分组；容器会按整个区域重绘，跨屏分组会浪费性能。
- `Glass.regular` 是默认、通用选择；`Glass.clear` 只用于照片/视频等媒体背景之上，并且需要 35% 左右的暗色 dimming layer。Regular 与 Clear 不要混用，也不要玻璃叠玻璃。
- iOS 27 增加了工具栏增强：`ToolbarOverflowMenu`、`.visibilityPriority(_:)`、`.topBarPinnedTrailing`、`.toolbarMinimizationBehavior(_:for:)`、`TabRole.prominent`。注意 WWDC26 口述的 `toolbarMinimizeBehavior` 在当前 Xcode 27.3 SDK 中实际为 `toolbarMinimizationBehavior(_:for:)`。
- 构建建议：`IPHONEOS_DEPLOYMENT_TARGET = 26.0`，用 Xcode 27.3 / Swift 6.4 构建；iOS 27-only API 用 `#available(iOS 27.0, *)` 渐进增强。`UIDesignRequiresCompatibility` 在 iOS 27 SDK 下会被忽略，不能作为长期降级方案。
- 可访问性由系统自动处理：Reduce Transparency 让玻璃更“磨砂/更不透明”，Increase Contrast 把元素推向黑白并加对比边框，Reduce Motion 降低弹性与部分动效；自定义透明度、颜色、动画仍需用环境值自行适配。
- 性能上最重要的三条：限制同屏玻璃数量；内容层（书架网格、书籍卡片、列表行）不用玻璃；玻璃容器只包住固定的小簇控件，不包滚动内容。
- Low Power Mode 下 Apple 没有公开文档说明 Liquid Glass 会自动降级；如需省电，应通过 `ProcessInfo.isLowPowerModeEnabled` 自行减少自定义玻璃与 morph 动画。

## 1. 版本与构建要求

### 1.1 最低部署版本

Liquid Glass 的 SwiftUI API 全部标注为 iOS 26.0+（`Glass`、`glassEffect`、`GlassEffectContainer`、`glassEffectID` 等）。因此本项目的部署目标应为 **iOS 26.0**。

| 项目 | 要求 | 依据 |
|---|---|---|
| 最低 iOS | 26.0（Liquid Glass API 的引入版本） | [glassEffect(_:in:)](<https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)>)；[Glass](https://developer.apple.com/documentation/swiftui/glass)；[GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer) |
| 构建 SDK | iOS 26 SDK 起；当前建议 iOS 27.3 SDK | [Xcode 26 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes)；[Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes) |
| Xcode 26 | 含 Swift 6.2、iOS 26 SDK；需 macOS Sequoia 15.6+ | [Xcode 26 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes) |
| Xcode 27 | 含 Swift 6.4、iOS 27 SDK；需 macOS Tahoe 26.6+，且仅 Apple silicon Mac | [Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)；[SDK and system requirements](https://developer.apple.com/xcode/system-requirements/) |
| Swift 语言模式 | Swift 6（Xcode 27 编译器为 Swift 6.4） | [SDK and system requirements](https://developer.apple.com/xcode/system-requirements/) |
| Xcode 27 部署范围 | iOS 15–27（本项目只需 26–27） | [SDK and system requirements](https://developer.apple.com/xcode/system-requirements/) |

推荐构建设置：

```xcconfig
IPHONEOS_DEPLOYMENT_TARGET = 26.0
SWIFT_VERSION = 6.0
// Xcode 27.3 / iOS 27.3 SDK
```

### 1.2 如果用户设备可能是 iOS 26 或 iOS 27

- 只发一个包：部署目标保持 **26.0**；iOS 26 的全部 Liquid Glass API 在 iOS 27 上继续可用。
- iOS 27 专属能力（`ToolbarOverflowMenu`、`visibilityPriority`、`topBarPinnedTrailing`、`toolbarMinimizationBehavior`、`TabRole.prominent`）必须用 `if #available(iOS 27.0, *)` 或 `@available(iOS 27.0, *)` 包裹；iOS 26 上回退到普通 `ToolbarItemGroup` / `ToolbarSpacer`。
- iOS 27 会对 Liquid Glass 做“refined look”，并新增系统级 Liquid Glass tint 滑杆（用户可调）；不要硬编码颜色/透明度或按像素对齐，按语义色与标准组件构建。WWDC26 明确说“无需改一行代码即可获得更新后的外观”。来源：[What’s new in SwiftUI — WWDC26](https://developer.apple.com/videos/play/wwdc2026/269/)
- iOS 27 还让 iPhone App 可调整窗口大小；虽然 v1 只做 iPhone 竖屏，仍建议避免写死屏幕宽度、用 size class / 可用宽度布局。来源：同上。

### 1.3 降级到 iOS 18 或更早（如果将来需要）

本项目不需要支持 iOS 18。如果未来必须支持，所有玻璃 API 都要 `#available(iOS 26.0, *)`，并用 `Material` / `.ultraThinMaterial` 作为 fallback：

```swift
extension View {
    @ViewBuilder
    func lkGlass(cornerRadius: CGFloat = 16) -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular, in: .rect(cornerRadius: cornerRadius))
        } else {
            background(.ultraThinMaterial, in: .rect(cornerRadius: cornerRadius))
        }
    }
}
```

`UIDesignRequiresCompatibility` 是 Apple 提供的临时兼容开关：设为 `YES` 时，用 iOS 26 SDK 构建的 App 会以旧版 UI 外观运行；但 **用 iOS 27 或更高 SDK 构建时系统会忽略此 key**。因此它不能作为长期降级策略，只适合迁移期临时对照。来源：[UIDesignRequiresCompatibility](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility)

## 2. SwiftUI Liquid Glass API 一览

### 2.1 自定义玻璃：核心类型与修饰符

| 能力 | 类型 / 修饰符 | 准确签名 | 可用版本 |
|---|---|---|---|
| 玻璃配置 | `Glass` | `struct Glass: Equatable, Sendable`；`static var regular`、`static var clear`、`static var identity`；`func tint(_ color: Color?) -> Glass`；`func interactive(_ isEnabled: Bool = true) -> Glass` | iOS 26.0+（visionOS unavailable） |
| 应用玻璃 | `View.glassEffect(_:in:)` | `nonisolated func glassEffect(_ glass: Glass = .regular, in shape: some Shape = DefaultGlassEffectShape()) -> some View` | iOS 26.0+（visionOS unavailable） |
| 玻璃容器 | `GlassEffectContainer<Content>` | `init(spacing: CGFloat? = nil, @ContentBuilder content: () -> Content)` | iOS 26.0+（visionOS unavailable） |
| 玻璃身份（morph） | `View.glassEffectID(_:in:)` | `func glassEffectID(_ id: (some Hashable & Sendable)?, in namespace: Namespace.ID) -> some View` | iOS 26.0+ |
| 玻璃并集 | `View.glassEffectUnion(id:namespace:)` | `func glassEffectUnion(id: (some Hashable & Sendable)?, namespace: Namespace.ID) -> some View` | iOS 26.0+ |
| 玻璃转场 | `GlassEffectTransition` | `.matchedGeometry`、`.materialize`、`.identity`；配合 `View.glassEffectTransition(_:)` | iOS 26.0+ |
| 默认形状 | `DefaultGlassEffectShape` | 默认参数形状，实际为 capsule | iOS 26.0+ |

关键语义（来自 Apple 文档与 WWDC25）：

- `Glass.regular`：默认变体，会模糊并调节背景亮度，保证文字可读；大多数系统组件使用它。`Glass.clear`：高度透明、没有自适应行为，只适合媒体背景；使用时要加 dimming layer（亮背景建议 35% 黑色）。来源：[Materials — HIG](https://developer.apple.com/design/human-interface-guidelines/materials)、[Glass.clear](https://developer.apple.com/documentation/swiftui/glass/clear)
- `GlassEffectContainer` 会把容器内每个玻璃形状一起渲染，提升性能并允许形状互相融合/morph；`spacing` 越大，形状越早开始融合。来源：[GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer)、[Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)
- `glassEffectID` / `glassEffectTransition` 只在视图层级发生添加/移除或动画时生效；容器内、间距内的默认转场是 `.matchedGeometry`，距离超过容器 `spacing` 时用 `.materialize` 更自然。来源：[glassEffectID](<https://developer.apple.com/documentation/swiftui/view/glasseffectid(_:in:)>)；[glassEffectTransition](<https://developer.apple.com/documentation/swiftui/view/glasseffecttransition(_:)>)；[Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)
- `glassEffectUnion` 用于让多个视图贡献到同一个玻璃胶囊（相同形状 + 相同玻璃变体 + 相同 id 才会合并），适合动态生成的徽章/工具项。来源：[glassEffectUnion](<https://developer.apple.com/documentation/swiftui/view/glasseffectunion(id:namespace:)>)；[Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)

### 2.2 按钮样式

| 样式 | 类型 | 说明 | 可用版本 |
|---|---|---|---|
| `.buttonStyle(.glass)` | `GlassButtonStyle` | 按按钮上下文应用 Liquid Glass；标准按钮首选 | iOS 26.0+ |
| `.buttonStyle(.glassProminent)` | `GlassProminentButtonStyle` | 更强调的玻璃按钮，适合主操作 | iOS 26.0+ |
| `.buttonStyle(.glass(_ glass: Glass))` | `PrimitiveButtonStyle.glass(_:)` | 用自定义 `Glass` 配置玻璃按钮（`GlassButtonStyle.init(_:)` 本身为 iOS 26.1+，但静态 `.glass(_:)` 便捷入口为 iOS 26.0+） | iOS 26.0+ |

来源：[PrimitiveButtonStyle.glass](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle/glass)、[PrimitiveButtonStyle.glass(_:)](<https://developer.apple.com/documentation/swiftui/primitivebuttonstyle/glass(_:)>) 、[PrimitiveButtonStyle.glassProminent](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle/glassprominent)、[GlassButtonStyle](https://developer.apple.com/documentation/swiftui/glassbuttonstyle)。

### 2.3 工具栏 / 导航栏

| 能力 | 类型 / 修饰符 | 准确签名 / 取值 | 可用版本 |
|---|---|---|---|
| 工具栏分组 | `ToolbarSpacer` | `init(_ sizing: SpacerSizing = .flexible, placement: ToolbarItemPlacement = .automatic)`；`SpacerSizing.fixed` / `.flexible` | iOS 26.0+（iOS/iPadOS/macOS） |
| 隐藏共享玻璃背景 | `ToolbarContent.sharedBackgroundVisibility(_:)` | `func sharedBackgroundVisibility(_ visibility: Visibility) -> some ToolbarContent`；`.hidden` 让该项独立成组、无共享玻璃背景 | iOS 26.0+ |
| 工具栏背景可见性 | `View.toolbarBackgroundVisibility(_:for:)` | `func toolbarBackgroundVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View` | iOS 18.0+（既有 API） |
| 工具栏项可见性优先级 | `ToolbarItemVisibilityPriority` + `.visibilityPriority(_:)` | `.automatic`、`.low`、`.high`；`init(lowerThan:)` / `init(higherThan:)`；`func visibilityPriority(_ priority: ToolbarItemVisibilityPriority) -> some ToolbarContent` | iOS 27.0+（macOS 26.1+） |
| 溢出菜单 | `ToolbarOverflowMenu<Content>` | `init(@ContentBuilder content: () -> Content)`；内容始终放入工具栏 overflow menu | iOS 27.0+ |
| 固定尾部 | `ToolbarItemPlacement.topBarPinnedTrailing` | 将项固定在 trailing 边缘；空间不足时通常仍保留，搜索激活时例外 | iOS 27.0+ |
| 导航栏滚动最小化 | `ToolbarMinimizationBehavior` + `.toolbarMinimizationBehavior(_:for:)` | `.automatic`、`.onScrollDown`、`.onScrollUp`、`.never`；`for: .navigationBar` | iOS 27.0+ |
| 最小化安全区调整 | `.toolbarMinimizationSafeAreaAdjustment(_:for:)` | `.automatic`、`.enabled`、`.disabled` | iOS 27.0+ |
| 最小化恢复 | `.toolbarMinimizationRestoration(_:for:)` | `.automatic`、`.atScrollEdge` | iOS 27.0+ |

来源：[ToolbarSpacer](https://developer.apple.com/documentation/swiftui/toolbarspacer)、[sharedBackgroundVisibility](<https://developer.apple.com/documentation/swiftui/toolbarcontent/sharedbackgroundvisibility(_:)>) 、[ToolbarItemVisibilityPriority](https://developer.apple.com/documentation/swiftui/toolbaritemvisibilitypriority)、[ToolbarOverflowMenu](https://developer.apple.com/documentation/swiftui/toolbaroverflowmenu)、[topBarPinnedTrailing](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/topbarpinnedtrailing)、[toolbarMinimizationBehavior](<https://developer.apple.com/documentation/swiftui/view/toolbarminimizationbehavior(_:for:)>) 。

注意：WWDC26 演示中口述的是 `toolbarMinimizeBehavior`，但 Xcode 27.3 SDK 的实际符号是 `toolbarMinimizationBehavior(_:for:)`。以 SDK 为准；网上仍能看到旧名称的文章，不要照抄。

### 2.4 Tab bar

| 能力 | 类型 / 修饰符 | 取值 / 说明 | 可用版本 |
|---|---|---|---|
| Tab bar 最小化 | `TabBarMinimizeBehavior` + `.tabBarMinimizeBehavior(_:)` | `.automatic`、`.onScrollDown`、`.onScrollUp`、`.never` | iOS 26.0+（iPhone） |
| Tab bar 底部附件 | `View.tabViewBottomAccessory(content:)` | 在 tab bar 上方/内联显示持久附件，如“继续阅读”条 | iOS 26.0+（iOS/iPadOS/Mac Catalyst） |
| 附件位置 | `TabViewBottomAccessoryPlacement` | `.inline` / `.expanded`，通过 `@Environment(\.tabViewBottomAccessoryPlacement)` 读取 | iOS 26.0+ |
| 搜索 tab | `Tab(role: .search)` | 系统自动把搜索 tab 放到 trailing 端并特殊处理 | iOS 18.0+ |
| 强调 tab | `TabRole.prominent` | 仅一个 tab 可获得强调视觉；用于购物车等主操作 | iOS 27.0+ |

来源：[TabBarMinimizeBehavior](https://developer.apple.com/documentation/swiftui/tabbarminimizebehavior)、[tabBarMinimizeBehavior(_:)](<https://developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)>) 、[tabViewBottomAccessory](<https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(content:)>) 、[TabRole.prominent](https://developer.apple.com/documentation/swiftui/tabrole/prominent)。

### 2.5 搜索

| 能力 | 类型 / 修饰符 | 取值 / 说明 | 可用版本 |
|---|---|---|---|
| 搜索栏最小化为按钮 | `SearchToolbarBehavior` + `.searchToolbarBehavior(_:)` | `.automatic`、`.minimize`（不是 `.minimized`） | iOS 26.0+ |
| 搜索 tab | `Tab(role: .search)` + `.searchable` | 选中时搜索栏替代 tab bar | iOS 18.0+ |

来源：[SearchToolbarBehavior](https://developer.apple.com/documentation/swiftui/searchtoolbarbehavior)、[searchToolbarBehavior(_:)](<https://developer.apple.com/documentation/swiftui/view/searchtoolbarbehavior(_:)>) 。Xcode 27.3 SDK 中静态属性为 `.minimize`；Apple 文档示例里出现的 `.minimized` 是文档笔误。

### 2.6 Scroll edge effect

| 能力 | 类型 / 修饰符 | 取值 / 说明 | 可用版本 |
|---|---|---|---|
| 边缘效果样式 | `ScrollEdgeEffectStyle` | `.automatic`、`.soft`、`.hard` | iOS 26.0+ |
| 设置样式 | `View.scrollEdgeEffectStyle(_:for:)` | `func scrollEdgeEffectStyle(_ style: ScrollEdgeEffectStyle?, for edges: Edge.Set) -> some View` | iOS 26.0+ |
| 隐藏边缘效果 | `View.scrollEdgeEffectHidden(_:for:)` | `func scrollEdgeEffectHidden(_ hidden: Bool = true, for edges: Edge.Set = .all) -> some View` | iOS 26.0+ |
| 滚动背景性能优化 | `View.scrollContentBackground(_:)` | `.visible` 让系统在“不透明、静态、纯色”背景下更高效地渲染 scroll edge effect | iOS 16.0+ |

来源：[ScrollEdgeEffectStyle](https://developer.apple.com/documentation/swiftui/scrolledgeeffectstyle)、[scrollEdgeEffectStyle(_:for:)](<https://developer.apple.com/documentation/swiftui/view/scrolledgeeffectstyle(_:for:)>) 、[scrollEdgeEffectHidden(_:for:)](<https://developer.apple.com/documentation/swiftui/view/scrolledgeeffecthidden(_:for:)>) 、[Scroll views — HIG](https://developer.apple.com/design/human-interface-guidelines/scroll-views)。

HIG 当前建议：优先使用 `.automatic`；`.hard` 只用于顶部工具栏控件很多、玻璃外有文字、或 pinned table header 等需要更强分隔的场景；`.soft` 要仔细测试可读性。每个视图只应用一种 scroll edge effect，不要叠加。来源：[Scroll views — HIG](https://developer.apple.com/design/human-interface-guidelines/scroll-views)

### 2.7 Sheet、popover 与转场

| 能力 | 类型 / 修饰符 | 说明 | 可用版本 |
|---|---|---|---|
| Sheet 尺寸 | `.presentationDetents(_:)` | `.medium` / `.large` / `.fraction` / `.height` | iOS 16.0+ |
| Sheet 拖拽指示 | `.presentationDragIndicator(_:)` | `.visible` / `.hidden` | iOS 16.0+ |
| Sheet 圆角 | `.presentationCornerRadius(_:)` | 自定义圆角 | iOS 16.4+ |
| Sheet 背景 | `.presentationBackground(_:)` / `.presentationBackground(alignment:content:)` | 接受 `ShapeStyle` 或自定义 View；`Glass` **不是** `ShapeStyle`，不存在 `.presentationBackground(.glass)` | iOS 16.4+ |
| Popover | `.popover(isPresented:attachmentAnchor:arrowEdge:content:)` | iPhone 上默认会适配成 sheet；用 `.presentationCompactAdaptation(.popover)` 强制 popover | iOS 13.0+ / 适配 iOS 16.4+ |
| 缩放转场 | `.matchedTransitionSource(id:in:)` + `.navigationTransition(.zoom(sourceID:in:))` | 让 sheet/popover 从来源控件“长出” | iOS 18.0+ |

来源：[presentationDetents](<https://developer.apple.com/documentation/swiftui/view/presentationdetents(_:)>) 、[presentationDragIndicator](<https://developer.apple.com/documentation/swiftui/view/presentationdragindicator(_:)>) 、[presentationCornerRadius](<https://developer.apple.com/documentation/swiftui/view/presentationcornerradius(_:)>) 、[presentationBackground](<https://developer.apple.com/documentation/swiftui/view/presentationbackground(_:)>) 、[popover](<https://developer.apple.com/documentation/swiftui/view/popover(ispresented:attachmentanchor:arrowedge:content:)>) 、[matchedTransitionSource](<https://developer.apple.com/documentation/swiftui/view/matchedtransitionsource(id:in:)>) 、[navigationTransition](<https://developer.apple.com/documentation/swiftui/view/navigationtransition(_:)>) 。

iOS 26 的 sheet 默认就是 Liquid Glass：部分高度 sheet 会从屏幕边缘内缩，展开到全高时玻璃背景逐渐变为不透明并贴边。Apple 明确建议：如果以前用 `presentationBackground` 给 sheet 加自定义背景，考虑移除，让系统玻璃生效。来源：[Build a SwiftUI app with the new design — WWDC25](https://developer.apple.com/videos/play/wwdc2025/323/)、[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)

### 2.8 其他相关 API

| 能力 | API | 说明 | 可用版本 |
|---|---|---|---|
| 背景延伸 | `View.backgroundExtensionEffect()` | 把视图复制到安全区外并加模糊，适合 hero 图；会产生额外渲染成本 | iOS 26.0+ |
| 减少透明度 | `@Environment(\.accessibilityReduceTransparency)` | `Bool` | iOS 13.0+ |
| 减少动态 | `@Environment(\.accessibilityReduceMotion)` | `Bool` | iOS 13.0+ |
| 提高对比度 | `@Environment(\.colorSchemeContrast)` | `.standard` / `.increased` | iOS 13.0+ |
| 动态字体 | `@Environment(\.dynamicTypeSize)` | `DynamicTypeSize` | iOS 15.0+ |

来源：[backgroundExtensionEffect](<https://developer.apple.com/documentation/swiftui/view/backgroundextensioneffect()>) 、[accessibilityReduceTransparency](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducetransparency)、[accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion)、[colorSchemeContrast](https://developer.apple.com/documentation/swiftui/environmentvalues/colorschemecontrast)、[dynamicTypeSize](https://developer.apple.com/documentation/swiftui/environmentvalues/dynamictypesize)。

## 3. 可访问性

### 3.1 系统自动降级

WWDC25 “Meet Liquid Glass” 明确说明：Reduce Transparency、Increase Contrast、Reduce Motion 都是 Liquid Glass 的“material modifiers”，系统会自动应用：

- **Reduce Transparency**：玻璃变得更磨砂（frostier），遮挡更多背后内容。
- **Increase Contrast**：元素变为以黑/白为主，并加对比边框。
- **Reduce Motion**：降低部分效果的强度，并禁用玻璃的弹性（elastic）行为。

这些行为“whenever you use the new material … across the board”，即标准组件和 `.glassEffect` 自定义玻璃都会自动获得。来源：[Meet Liquid Glass — WWDC25](https://developer.apple.com/videos/play/wwdc2025/219/)

HIG Materials 也说明：`Glass.regular` 和 `Glass.clear` 的外观会随系统设置（包括 Reduce Transparency、Increase Contrast、用户选择的 Liquid Glass 外观）而变化。来源：[Materials — HIG](https://developer.apple.com/design/human-interface-guidelines/materials)

### 3.2 文字对比度

- HIG Accessibility 的 WCAG AA 参考：≤17 pt 文本 4.5:1；18 pt 文本 3:1；粗体 3:1。若默认达不到，至少在 Increase Contrast 开启时提供更高对比配色。来源：[Accessibility — HIG](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- 玻璃上的文字应使用系统前景样式（SwiftUI 会自动给玻璃内容使用 vibrancy/自适应颜色），不要硬编码 `.black` / `.white`。Apple 在 WWDC25 323 中说明：“SwiftUI automatically uses a vibrant text color that adapts to maintain legibility against colorful backgrounds.” 来源：[Build a SwiftUI app with the new design — WWDC25](https://developer.apple.com/videos/play/wwdc2025/323/)
- 自定义颜色必须提供 light / dark / increased contrast 三套变体；否则在 Increase Contrast 下可能不可读。来源：[Color — HIG](https://developer.apple.com/design/human-interface-guidelines/color)

### 3.3 VoiceOver

- 标准 `Button` + `.buttonStyle(.glass)` 自动获得按钮 trait 与可访问性；不要用 `onTapGesture` 模拟按钮。
- 自定义 `.glassEffect` 若只是装饰，加 `.accessibilityHidden(true)`；若是交互元素，必须给 `.accessibilityLabel`，必要时 `.accessibilityValue` / `.accessibilityHint`。
- 多个视觉元素组成一个玻璃控件时，用 `.accessibilityElement(children: .combine)` 合并，避免 VoiceOver 逐个子元素朗读。来源：[VoiceOver — HIG](https://developer.apple.com/design/human-interface-guidelines/voiceover)

### 3.4 Dynamic Type

- 使用 `.font(.body)` 等文本样式，不要用固定字号；玻璃胶囊会随内容尺寸增长。
- 固定尺寸的图标按钮用 `@ScaledMetric(relativeTo: .body)` 缩放；至少测试 AX1–AX5。
- HIG 建议支持至少 200% 文本放大（watchOS 140%）。来源：[Accessibility — HIG](https://developer.apple.com/design/human-interface-guidelines/accessibility)、[Typography — HIG](https://developer.apple.com/design/human-interface-guidelines/typography)

### 3.5 自定义玻璃的自适应模板

```swift
struct AdaptiveGlassPanel<Content: View>: View {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @ViewBuilder var content: Content

    var body: some View {
        Group {
            if reduceTransparency {
                content.padding()
                    .background(Color(.secondarySystemBackground), in: .rect(cornerRadius: 16))
            } else {
                content.padding()
                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
            }
        }
        .overlay {
            if contrast == .increased {
                RoundedRectangle(cornerRadius: 16)
                    .stroke(.primary, lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }
}
```

> 说明：系统自带的 Liquid Glass 已经会自动响应这些设置；上面这段主要用于你自己叠加的透明度、边框、颜色或非系统材质。不要因为 Reduce Transparency 就把系统玻璃替换成完全不透明的黑色块——先让系统材质处理，再处理你的自定义层。

## 4. 性能

### 4.1 玻璃层数量与容器

Apple 的官方指导非常直接：

- “Creating too many Liquid Glass effect containers and applying too many effects to views outside of containers can degrade performance. Limit the use of Liquid Glass effects onscreen at the same time.” 来源：[Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)、[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- `GlassEffectContainer` 会把多个玻璃形状一起渲染，提升渲染性能；但容器不是越多越好。来源：[GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer)

Apple 的 “Optimize your app's speed and efficiency” 进一步给出两条容易踩坑的规则：

1. **尺寸要相近**：小玻璃元素与大玻璃元素放同一容器，系统会按大元素处理，给整个容器加不必要的高成本效果。不要把键盘和文本框放一个容器。
2. **位置要相邻**：容器会计算元素之间的整个区域；区域内任何变化都会触发容器内所有玻璃元素重绘。把左上角天气和右下角按钮放一个容器，中间地图一动，两边都会重绘。来源：[Optimize your app's speed and efficiency — Apple Developer](https://www.youtube.com/watch?v=yXAQTIKR8fk)

### 4.2 滚动列表中的开销

- **内容层不要用玻璃**。HIG 明确：“Don’t use Liquid Glass in the content layer … use standard materials for elements in the content layer.” 书架网格、书籍卡片、列表行都属于内容层，应使用 `.regularMaterial`、纯色或图片本身，不要每行 `.glassEffect`。来源：[Materials — HIG](https://developer.apple.com/design/human-interface-guidelines/materials)
- 如果要在滚动内容上浮一条控制条，把 `GlassEffectContainer` 放在 `ScrollView` 外面的 `.overlay` / `safeAreaInset`，不要放在 `LazyVStack` 内部随内容滚动。
- `LazyVGrid` / `LazyVStack` 本身会延迟创建屏幕外视图；但玻璃容器仍会为可见区域做采样与合成，所以保持“一个固定小簇”而不是“整个网格一个大容器”。

### 4.3 图片背景与模糊

- `glassEffect` 会对背后内容做采样、模糊、折射；背后是复杂图片时成本高于纯色背景。`Glass.clear` 更透明、更适合媒体，但也更需要 dimming layer。
- `backgroundExtensionEffect()` 会把视图复制到安全区外并加模糊；适合书籍详情页 hero 封面，不适合书架网格的每个卡片。来源：[backgroundExtensionEffect](<https://developer.apple.com/documentation/swiftui/view/backgroundextensioneffect()>) 、[Build a SwiftUI app with the new design — WWDC25](https://developer.apple.com/videos/play/wwdc2025/323/)
- 若必须用封面做背景，优先使用预模糊/缓存的图片资源，而不是在滚动时实时 `.blur()`；这属于工程建议（推断），Apple 未给出具体阈值。

### 4.4 玻璃下的动画重绘

Apple 的性能 session 给了一个真实例子：sheet 覆盖在一个每秒更新的进度动画上，虽然动画在玻璃下几乎不可见，但 sheet 仍每帧重绘，导致约 9% vs 6% 的每小时耗电差异。建议用 Xcode 的 **Flash Updated Regions** 找到不可见的重绘区域，用 **Power Profiler** 验证优化效果。来源：[Optimize your app's speed and efficiency — Apple Developer](https://www.youtube.com/watch?v=yXAQTIKR8fk)

对本 App：阅读器 HUD 的进度动画、书架封面的 shimmer/加载动画，在 sheet 或玻璃浮层覆盖时应暂停；不要为了“看起来高级”让玻璃下面的动画一直跑。

### 4.5 Scroll edge effect 的性能

- 当 scroll view 的背景是“不透明、静态、纯色”时，调用 `.scrollContentBackground(.visible)` 可以让系统用更高效的方式渲染 scroll edge effect；动态内容不影响这个优化，只要背景本身是静态纯色。来源：[Optimize your app's speed and efficiency — Apple Developer](https://www.youtube.com/watch?v=yXAQTIKR8fk)、[scrollContentBackground](<https://developer.apple.com/documentation/swiftui/view/scrollcontentbackground(_:)>) 。
- 每个视图只应用一个 scroll edge effect，不要叠加 soft/hard。来源：[Scroll views — HIG](https://developer.apple.com/design/human-interface-guidelines/scroll-views)

### 4.6 Low Power Mode

**未找到 Apple 官方文档说明 Liquid Glass 在 Low Power Mode 下会自动关闭或降级。** 这属于不确定项。可用的官方 API 是：

- `ProcessInfo.processInfo.isLowPowerModeEnabled`（iOS 9.0+）读取当前状态。来源：[isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled)
- iOS 26 起可用 `NotificationCenter` 的 `ProcessInfo.PowerStateDidChangeMessage` / `.powerStateDidChange` 监听变化；旧系统可用 `Notification.Name.NSProcessInfoPowerStateDidChange`。

建议：在 Low Power Mode 下减少自定义玻璃的 morph 动画、减少同屏玻璃数量、把非关键玻璃换成不透明 `Material`；不要假设系统会自动帮你做。该策略是工程推断，需在真机用 Power Profiler 验证。

## 5. 组件映射（LK iOS 客户端）

| LK 组件 | 推荐实现 | 玻璃用量 | 关键 API / 注意事项 |
|---|---|---|---|
| 底部 TabBar | 系统 `TabView` + `Tab`；4 个主 tab + 搜索 tab | 系统自动玻璃，**不要自定义** | `Tab(role: .search)`；`.tabBarMinimizeBehavior(.onScrollDown)`；`.tabViewBottomAccessory { ContinueReadingBar() }` |
| 导航栏 | `NavigationStack` + `.toolbar`；按功能分组 | 系统自动玻璃，**不要自定义** | `ToolbarSpacer(.fixed)` 分组；`sharedBackgroundVisibility(.hidden)` 用于头像等无背景项；iOS 27 可加 `visibilityPriority` / `ToolbarOverflowMenu` / `topBarPinnedTrailing` |
| 书籍卡片 | 封面图 + 标题 + 作者；圆角矩形 + `.regularMaterial` 或纯色 | 无（内容层） | 不要 `.glassEffect`；用 `.background(.regularMaterial, in: .rect(...))`；封面异步加载要有占位 |
| 书架网格 | `ScrollView` + `LazyVGrid` | 无（内容层） | 不要给每个 cell 加玻璃；`.scrollContentBackground(.visible)`（纯色背景时）；`.scrollEdgeEffectStyle(.automatic, for: .top)` 或默认 |
| 阅读器浮动控制条 | 底部/侧边浮动按钮组（目录、排版、进度等） | 自定义玻璃，一个容器 | `GlassEffectContainer` + `.glassEffect(.regular.interactive(), in: .circle)` + `.glassEffectID` + `.glassEffectTransition`；放在 `ScrollView` 外面 |
| 设置面板 | `.sheet` + `Form` | 系统 sheet 玻璃，内容层无玻璃 | `.presentationDetents([.medium, .large])`、`.presentationDragIndicator(.visible)`；不要设置自定义 `presentationBackground`；表单控件用系统样式 |
| 进度 HUD | 小胶囊：`ProgressView` + 百分比文字 | 自定义玻璃，单个元素 | `.glassEffect(.regular, in: .capsule)`；`.accessibilityElement(children: .combine)`；自动淡出；不要每帧重建玻璃 |
| 搜索栏 | `.searchable`；或搜索 tab | 系统自动玻璃，**不要自定义** | `.searchToolbarBehavior(.minimize)`（搜索不是主功能时）；`Tab(role: .search)`；不要自绘玻璃搜索框 |
| 筛选 chips | 横向一排 `Button`，放在 `GlassEffectContainer` 中 | 自定义玻璃，一个小容器 | `.buttonStyle(.glass)`；不要每个 chip 单独一个容器；数量多时用“筛选”popover/menu 而不是无限玻璃 chips |
| 书籍详情 hero | 封面图 + `backgroundExtensionEffect()`（可选） | 图片本身，非玻璃 | 仅用于详情页大图；不要用于网格；背后内容复杂时注意成本 |
| 阅读器背景 | 纯色/纹理；阅读正文不使用玻璃 | 无 | 正文必须最高对比度；玻璃只用于浮动控制，不用于正文区域 |

## 6. 反模式

| 反模式 | 为什么错 | 正确做法 |
|---|---|---|
| 玻璃叠玻璃 | WWDC25 219：“always avoid glass on glass. Stacking Liquid Glass elements on top of each other can quickly make the interface feel cluttered and confusing.” 玻璃之间无法互相采样，视觉会不一致 | 只让最外层功能层是玻璃；上层内容用 fill / transparency / vibrancy，不要再加 `.glassEffect` |
| 在内容层使用 Liquid Glass | HIG：Liquid Glass 是功能层，内容层用它会“unnecessary complexity and confusing visual hierarchy” | 书籍卡片、书架网格、列表行、正文背景使用标准 `Material`、纯色或图片 |
| 过多透明层 / 多个玻璃容器 | Apple 文档明确会降低性能；容器区域越大、变化越多，重绘越贵 | 同屏只保留 1–2 个玻璃簇；一个逻辑簇一个 `GlassEffectContainer` |
| 把大小差异很大的玻璃元素放同一容器 | 系统按大元素处理，给小元素加不可见的高成本效果 | 只合并尺寸相近、位置相邻的元素 |
| 把相距很远的玻璃元素放同一容器 | 容器覆盖的整片区域任何变化都会重绘所有元素 | 按空间分组；不要跨屏合并 |
| 在 sheet / popover 上再叠自定义 `presentationBackground` 或 visual effect view | iOS 26 系统 sheet/popover 自带 Liquid Glass；自定义背景会遮挡或干扰 | 移除旧背景；让系统玻璃显示；需要特殊背景时才用 `presentationBackground` |
| 给 toolbar / tab bar 加自定义背景、边框、渐变 | 系统 bar 已经浮在玻璃上；自定义背景会破坏 scroll edge effect 与自适应 | 删除自定义 bar 背景；用 `ToolbarSpacer` / `sharedBackgroundVisibility` 做分组 |
| Clear 玻璃不加 dimming layer | Clear 没有自适应行为；亮背景上文字会不可读 | 亮背景加 35% 黑色 dimming；只在媒体背景上使用 Clear |
| Regular 与 Clear 混用 | WWDC25 219：“They should never be mixed” | 整个 App 选择一种变体；默认 Regular |
| 所有按钮都 tint | HIG：tint 只用于强调主操作；全部 tint 就没有重点 | 只给主操作 tint；其余用系统单色 |
| 固定颜色文字压在玻璃上 | 玻璃会随背景明暗变化；固定黑/白可能失去对比 | 用 `.primary` / `.secondary` 或系统 vibrancy；自定义颜色提供三套变体 |
| 把 scroll edge effect 当装饰，或叠加 soft + hard | HIG：scroll edge effect 不是装饰，不应在无浮动 UI 处使用；每个视图只应用一种 | 只在有浮动 bar 的 scroll view 使用；优先 `.automatic` |
| 每行/每个卡片都加 `.glassEffect` | 内容层玻璃 + 大量玻璃层 = 性能与视觉灾难 | 内容层不用玻璃；浮动控制条只用一个容器 |

## 7. 可直接编译的 SwiftUI 最小示例

以下示例共享一个最小 `Book` 模型；每个示例都是独立 `View`，可直接粘进 SwiftUI 项目。所有代码已用 Xcode 27.3 / iOS 27.3 SDK 做过类型检查；标注 `@available(iOS 27.0, *)` 的示例仅 iOS 27+ 可编译。

```swift
import SwiftUI

struct Book: Identifiable, Hashable {
    let id = UUID()
    let title: String
    let author: String
    let coverURL: URL?
}

// 仅用于让示例独立编译的占位视图；实际项目替换为真实实现。
struct BookshelfView: View { var body: some View { Text("书架") } }
struct DiscoverView: View { var body: some View { Text("发现") } }
struct HistoryView: View { var body: some View { Text("历史") } }
struct SearchView: View { var body: some View { Text("搜索") } }
```

### 7.1 底部 TabBar（系统玻璃 + 最小化 + 继续阅读附件）

```swift
struct LKRootTabView: View {
    var body: some View {
        TabView {
            Tab("书架", systemImage: "books.vertical") { BookshelfView() }
            Tab("发现", systemImage: "safari") { DiscoverView() }
            Tab("历史", systemImage: "clock") { HistoryView() }
            Tab(role: .search) { SearchView() }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory { ContinueReadingBar() }
    }
}

struct ContinueReadingBar: View {
    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "book.fill")
            VStack(alignment: .leading, spacing: 2) {
                Text("继续阅读").font(.caption2).foregroundStyle(.secondary)
                Text("第一章 · 68%").font(.caption.weight(.semibold))
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("继续阅读，第一章，百分之六十八")
    }
}
```

### 7.2 导航栏（ToolbarSpacer 分组 + 隐藏头像共享背景）

```swift
struct BookDetailScreen: View {
    var body: some View {
        NavigationStack {
            Text("正文")
                .navigationTitle("书名")
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        Image(systemName: "person.crop.circle")
                    }
                    .sharedBackgroundVisibility(.hidden)

                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("收藏", systemImage: "heart") {}
                        Button("分享", systemImage: "square.and.arrow.up") {}
                    }
                    ToolbarSpacer(.fixed)
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("更多", systemImage: "ellipsis") {}
                    }
                }
        }
    }
}
```

### 7.3 书籍卡片（内容层，不使用玻璃）

```swift
struct BookCard: View {
    let book: Book

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            AsyncImage(url: book.coverURL) { image in
                image.resizable().scaledToFill()
            } placeholder: {
                Color.secondary.opacity(0.2)
            }
            .frame(width: 112, height: 160)
            .clipShape(.rect(cornerRadius: 10, style: .continuous))

            Text(book.title).font(.subheadline.weight(.semibold)).lineLimit(2)
            Text(book.author).font(.caption).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(10)
        .background(.regularMaterial, in: .rect(cornerRadius: 16, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title)，\(book.author)")
    }
}
```

### 7.4 书架网格（LazyVGrid + scroll edge effect）

```swift
struct BookshelfGrid: View {
    let books: [Book]

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 112), spacing: 16)],
                spacing: 20
            ) {
                ForEach(books) { BookCard(book: $0) }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 96)
        }
        .background(Color(.systemGroupedBackground))
        .scrollEdgeEffectStyle(.automatic, for: .top)
        .scrollContentBackground(.visible)
    }
}
```

### 7.5 阅读器浮动控制条（GlassEffectContainer + morph）

```swift
struct ReaderControls: View {
    @Namespace private var ns
    @State private var showChapters = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer(spacing: 16) {
            HStack(spacing: 16) {
                control("list.bullet", "chapters", "目录") {
                    withAnimation(reduceMotion ? nil : .snappy) { showChapters.toggle() }
                }
                control("textformat.size", "type", "排版") {}
                if showChapters {
                    control("xmark", "close", "收起") { showChapters = false }
                        .glassEffectTransition(.matchedGeometry)
                }
            }.padding(8)
        }
    }

    private func control(_ symbol: String, _ id: String, _ label: String,
                         action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.medium))
                .frame(width: 44, height: 44).contentShape(.circle)
                .glassEffect(.regular.interactive(), in: .circle)
                .glassEffectID(id, in: ns)
        }
        .buttonStyle(.plain).accessibilityLabel(label)
    }
}
```

### 7.6 设置面板（系统 sheet 玻璃）

```swift
struct ReaderSettingsSheet: View {
    @State private var fontSize = 18.0
    @State private var convert = false

    var body: some View {
        NavigationStack {
            Form {
                Section("排版") {
                    Slider(value: $fontSize, in: 14...28) { Text("字号") }
                    Toggle("简繁转换", isOn: $convert)
                }
            }
            .navigationTitle("阅读设置")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {}
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
```

### 7.7 阅读进度 HUD（小玻璃胶囊）

```swift
struct ReadingProgressHUD: View {
    let progress: Double

    var body: some View {
        HStack(spacing: 10) {
            ProgressView(value: progress).frame(width: 72)
            Text(progress, format: .percent.precision(.fractionLength(0)))
                .font(.footnote.monospacedDigit())
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .glassEffect(.regular, in: .capsule)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("阅读进度")
        .accessibilityValue(Text(progress, format: .percent))
    }
}
```

### 7.8 搜索栏（系统搜索 + 最小化）

```swift
struct LibrarySearchView: View {
    @State private var query = ""

    var body: some View {
        NavigationStack {
            List { Text("搜索结果") }
                .searchable(text: $query, prompt: "搜索书名、作者")
                .searchToolbarBehavior(.minimize)
        }
    }
}
```

### 7.9 筛选 chips（一个玻璃容器内多个 glass 按钮）

```swift
struct FilterChips: View {
    @State private var selected = "全部"
    private let tags = ["全部", "玄幻", "恋爱", "完结"]

    var body: some View {
        GlassEffectContainer(spacing: 8) {
            HStack(spacing: 8) {
                ForEach(tags, id: \.self) { tag in
                    Button(tag) { selected = tag }
                        .buttonStyle(.glass)
                        .fontWeight(selected == tag ? .semibold : .regular)
                }
            }
            .padding(.horizontal, 4)
        }
    }
}
```

### 7.10 筛选 popover（系统 popover 玻璃）

```swift
struct TagFilterPopover: View {
    @State private var show = false

    var body: some View {
        Button("筛选") { show.toggle() }
            .popover(isPresented: $show) {
                VStack(alignment: .leading, spacing: 12) {
                    Text("筛选条件").font(.headline)
                    Toggle("仅看完结", isOn: .constant(false))
                }
                .padding(20)
                .presentationCompactAdaptation(.popover)
            }
    }
}
```

### 7.11 iOS 27 工具栏增强（Overflow / 优先级 / 固定尾部 / 导航栏最小化）

```swift
@available(iOS 27.0, *)
struct BookDetailToolbar27: View {
    var body: some View {
        NavigationStack {
            Text("正文")
                .navigationTitle("书名")
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("收藏", systemImage: "heart") {}
                    }
                    .visibilityPriority(.high)

                    ToolbarOverflowMenu {
                        Button("导出", systemImage: "square.and.arrow.down") {}
                    }
                    ToolbarItem(placement: .topBarPinnedTrailing) {
                        Button("更多", systemImage: "ellipsis") {}
                    }
                }
                .toolbarMinimizationBehavior(.onScrollDown, for: .navigationBar)
        }
    }
}
```

### 7.12 iOS 27 强调 Tab（可选）

```swift
@available(iOS 27.0, *)
struct ProminentTabView: View {
    var body: some View {
        TabView {
            Tab("书架", systemImage: "books.vertical") { BookshelfView() }
            Tab("发现", systemImage: "safari") { DiscoverView() }
            Tab(role: .prominent) { Text("主操作") }
        }
    }
}
```

### 7.13 iOS 26 / iOS 27 单包兼容写法

```swift
struct BookDetailToolbarCompat: View {
    var body: some View {
        NavigationStack {
            Text("正文")
                .navigationTitle("书名")
                .toolbar {
                    ToolbarItemGroup(placement: .topBarTrailing) {
                        Button("收藏", systemImage: "heart") {}
                    }
                    if #available(iOS 27.0, *) {
                        ToolbarOverflowMenu {
                            Button("导出", systemImage: "square.and.arrow.down") {}
                        }
                        ToolbarItem(placement: .topBarPinnedTrailing) {
                            Button("更多", systemImage: "ellipsis") {}
                        }
                    }
                }
        }
    }
}
```

## 8. 落地建议（按优先级）

1. **先删旧装饰**：移除 toolbar/tab bar 的自定义背景、边框、渐变；移除 sheet/popover 的 `presentationBackground` 和 visual effect view。让 iOS 26 系统组件自动接管玻璃。
2. **搭骨架**：`TabView` + `Tab` + `Tab(role: .search)`；`NavigationStack` + `.toolbar`；`TabViewBottomAccessory` 做“继续阅读”。
3. **阅读器浮条**：一个 `GlassEffectContainer` 包住 3–5 个 `.glassEffect(.regular.interactive())` 按钮；用 `glassEffectID` 做目录展开/收起 morph；把容器放在 `ScrollView` 之外。
4. **内容层保持“哑”**：书籍卡片、书架网格、列表行使用 `.regularMaterial` / 纯色 / 图片，不加玻璃。
5. **可访问性**：所有自定义玻璃按钮加 `.accessibilityLabel`；支持 Dynamic Type；在 Reduce Motion 下关闭 morph；在 Reduce Transparency 下检查自定义 dimming/border。
6. **性能验证**：用 Xcode 的 Flash Updated Regions 找不可见重绘；用 Power Profiler 测滚动/阅读场景；确保同屏玻璃簇 ≤ 2。
7. **iOS 27 渐进增强**：用 `#available(iOS 27.0, *)` 加 `ToolbarOverflowMenu` / `visibilityPriority` / `topBarPinnedTrailing` / `toolbarMinimizationBehavior`；iOS 26 回退到普通 toolbar。

## 9. 参考来源

### Apple 官方文档

- [Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views)
- [Glass](https://developer.apple.com/documentation/swiftui/glass)
- [glassEffect(_:in:)](<https://developer.apple.com/documentation/swiftui/view/glasseffect(_:in:)>)
- [GlassEffectContainer](https://developer.apple.com/documentation/swiftui/glasseffectcontainer)
- [glassEffectID(_:in:)](<https://developer.apple.com/documentation/swiftui/view/glasseffectid(_:in:)>)
- [glassEffectUnion(id:namespace:)](<https://developer.apple.com/documentation/swiftui/view/glasseffectunion(id:namespace:)>)
- [glassEffectTransition(_:)](<https://developer.apple.com/documentation/swiftui/view/glasseffecttransition(_:)>) / [GlassEffectTransition](https://developer.apple.com/documentation/swiftui/glasseffecttransition)
- [PrimitiveButtonStyle.glass](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle/glass) / [glassProminent](https://developer.apple.com/documentation/swiftui/primitivebuttonstyle/glassprominent)
- [GlassButtonStyle](https://developer.apple.com/documentation/swiftui/glassbuttonstyle)
- [ToolbarSpacer](https://developer.apple.com/documentation/swiftui/toolbarspacer)
- [sharedBackgroundVisibility(_:)](<https://developer.apple.com/documentation/swiftui/toolbarcontent/sharedbackgroundvisibility(_:)>)
- [toolbarBackgroundVisibility(_:for:)](<https://developer.apple.com/documentation/swiftui/view/toolbarbackgroundvisibility(_:for:)>)
- [TabBarMinimizeBehavior](https://developer.apple.com/documentation/swiftui/tabbarminimizebehavior)
- [tabBarMinimizeBehavior(_:)](<https://developer.apple.com/documentation/swiftui/view/tabbarminimizebehavior(_:)>)
- [tabViewBottomAccessory(content:)](<https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(content:)>)
- [TabViewBottomAccessoryPlacement](https://developer.apple.com/documentation/swiftui/tabviewbottomaccessoryplacement)
- [SearchToolbarBehavior](https://developer.apple.com/documentation/swiftui/searchtoolbarbehavior)
- [searchToolbarBehavior(_:)](<https://developer.apple.com/documentation/swiftui/view/searchtoolbarbehavior(_:)>)
- [ScrollEdgeEffectStyle](https://developer.apple.com/documentation/swiftui/scrolledgeeffectstyle)
- [scrollEdgeEffectStyle(_:for:)](<https://developer.apple.com/documentation/swiftui/view/scrolledgeeffectstyle(_:for:)>)
- [scrollEdgeEffectHidden(_:for:)](<https://developer.apple.com/documentation/swiftui/view/scrolledgeeffecthidden(_:for:)>)
- [presentationBackground(_:)](<https://developer.apple.com/documentation/swiftui/view/presentationbackground(_:)>)
- [presentationDetents(_:)](<https://developer.apple.com/documentation/swiftui/view/presentationdetents(_:)>)
- [presentationDragIndicator(_:)](<https://developer.apple.com/documentation/swiftui/view/presentationdragindicator(_:)>)
- [popover(isPresented:attachmentAnchor:arrowEdge:content:)](<https://developer.apple.com/documentation/swiftui/view/popover(ispresented:attachmentanchor:arrowedge:content:)>)
- [matchedTransitionSource(id:in:)](<https://developer.apple.com/documentation/swiftui/view/matchedtransitionsource(id:in:)>)
- [navigationTransition(_:)](<https://developer.apple.com/documentation/swiftui/view/navigationtransition(_:)>)
- [backgroundExtensionEffect()](<https://developer.apple.com/documentation/swiftui/view/backgroundextensioneffect()>)
- [accessibilityReduceTransparency](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducetransparency)
- [accessibilityReduceMotion](https://developer.apple.com/documentation/swiftui/environmentvalues/accessibilityreducemotion)
- [colorSchemeContrast](https://developer.apple.com/documentation/swiftui/environmentvalues/colorschemecontrast)
- [dynamicTypeSize](https://developer.apple.com/documentation/swiftui/environmentvalues/dynamictypesize)

### iOS 27 新 API

- [ToolbarOverflowMenu](https://developer.apple.com/documentation/swiftui/toolbaroverflowmenu)
- [visibilityPriority(_:)](<https://developer.apple.com/documentation/swiftui/toolbarcontent/visibilitypriority(_:)>) / [ToolbarItemVisibilityPriority](https://developer.apple.com/documentation/swiftui/toolbaritemvisibilitypriority)
- [topBarPinnedTrailing](https://developer.apple.com/documentation/swiftui/toolbaritemplacement/topbarpinnedtrailing)
- [toolbarMinimizationBehavior(_:for:)](<https://developer.apple.com/documentation/swiftui/view/toolbarminimizationbehavior(_:for:)>) / [ToolbarMinimizationBehavior](https://developer.apple.com/documentation/swiftui/toolbarminimizationbehavior)
- [toolbarMinimizationSafeAreaAdjustment(_:for:)](<https://developer.apple.com/documentation/swiftui/view/toolbarminimizationsafeareaadjustment(_:for:)>)
- [TabRole.prominent](https://developer.apple.com/documentation/swiftui/tabrole/prominent)

### Xcode / SDK

- [Xcode 27 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-27-release-notes)
- [Xcode 26 Release Notes](https://developer.apple.com/documentation/xcode-release-notes/xcode-26-release-notes)
- [SDK and system requirements](https://developer.apple.com/xcode/system-requirements/)
- [UIDesignRequiresCompatibility](https://developer.apple.com/documentation/bundleresources/information-property-list/uidesignrequirescompatibility)
- [ProcessInfo.isLowPowerModeEnabled](https://developer.apple.com/documentation/foundation/processinfo/islowpowermodeenabled)

### Human Interface Guidelines

- [Materials](https://developer.apple.com/design/human-interface-guidelines/materials)
- [Color](https://developer.apple.com/design/human-interface-guidelines/color)
- [Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- [Typography](https://developer.apple.com/design/human-interface-guidelines/typography)
- [VoiceOver](https://developer.apple.com/design/human-interface-guidelines/voiceover)
- [Scroll views](https://developer.apple.com/design/human-interface-guidelines/scroll-views)
- [Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)
- [Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)

### WWDC / Apple Developer 视频

- [Meet Liquid Glass — WWDC25 session 219](https://developer.apple.com/videos/play/wwdc2025/219/)
- [Build a SwiftUI app with the new design — WWDC25 session 323](https://developer.apple.com/videos/play/wwdc2025/323/)
- [Get to know the new design system — WWDC25 session 356](https://developer.apple.com/videos/play/wwdc2025/356/)
- [What’s new in SwiftUI — WWDC26 session 269](https://developer.apple.com/videos/play/wwdc2026/269/)
- [WWDC26 SwiftUI guide](https://developer.apple.com/wwdc26/guides/swiftui/)
- [Optimize your app's speed and efficiency — Apple Developer](https://www.youtube.com/watch?v=yXAQTIKR8fk)

## 10. 验证记录与不确定项

- **已验证**：Xcode 27.3（27C47）/ iOS 27.3 SDK / Swift 6.4.4 下，文中示例通过 `swiftc -typecheck`；iOS 26.0 部署目标下，iOS 26 子集（TabView、ToolbarSpacer、glassEffect、GlassEffectContainer、presentation 等）通过类型检查。
- **已验证**：`toolbarMinimizationBehavior` 是 Xcode 27.3 SDK 的实际名称；WWDC26 视频中的 `toolbarMinimizeBehavior` 不是当前 SDK 符号。
- **已验证**：`SearchToolbarBehavior.minimize` 是实际静态属性；Apple 文档示例中的 `.minimized` 与 SDK 不一致，按 SDK 使用 `.minimize`。
- **未找到官方说明**：Liquid Glass 在 Low Power Mode 下是否自动降级。不要假设会自动降级；用 `ProcessInfo.isLowPowerModeEnabled` 自行处理并实测。
- **推断（非 Apple 原文）**：预模糊封面图、控制玻璃簇数量 ≤ 2、把玻璃容器放在滚动内容之外，这些是基于 Apple 性能原则的工程建议，具体阈值需用 Instruments/Power Profiler 在真机验证。
- **未覆盖**：UIKit 的 `UIGlassEffect` / `UIVisualEffectView` 等 UIKit Liquid Glass API（本项目以 SwiftUI 为主）；iPadOS 多窗口/侧边栏玻璃；watchOS/tvOS 的 Liquid Glass 差异。
