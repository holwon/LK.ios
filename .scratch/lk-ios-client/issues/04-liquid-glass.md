# 04 — iOS 26+ Liquid Glass SwiftUI 能力与组件映射

Type: research
Status: resolved
Blocked by:

## Question

研究 iOS 26+（Xcode 26/27）SwiftUI 的 Liquid Glass API 与限制，给出本 App 的组件映射与代码模式：

- 可用 API：`.glassEffect`、`GlassEffectContainer`、`.buttonStyle(.glass)`、工具栏/标签栏/导航栏的玻璃效果、sheet、popover、scroll edge effect、morphing、`ToolbarSpacer`、tab bar minimize 等。
- 版本与构建要求：最低 iOS、Xcode、Swift 版本；在 iOS 18/26 上的降级策略（若需要）。
- 可访问性：Reduce Transparency、Increase Contrast、VoiceOver、动态字体下的玻璃可读性。
- 性能：玻璃层数量、滚动列表中的开销、图片背景上的模糊、低电量模式。
- 组件映射：底部 TabBar、导航栏、书籍卡片、书架网格、阅读器浮动控制条、设置面板、进度 HUD、搜索栏、筛选 chips。
- 反模式：玻璃叠玻璃、文字对比度不足、过多透明层。
- 给出可直接编译的 SwiftUI 最小示例（每个组件 10–30 行）。

产出：`.scratch/lk-ios-client/research/04-liquid-glass.md`，附 Apple 官方文档/WWDC 链接与示例代码。

## Answer

1. **核心 API 已核实**：iOS 26.0+ 提供 `Glass`（`.regular` / `.clear` / `.identity`，`.tint(_:)`、`.interactive(_:)`）、`.glassEffect(_:in:)`（默认 regular + capsule）、`GlassEffectContainer(spacing:content:)`、`glassEffectID(_:in:)`、`glassEffectUnion(id:namespace:)`、`GlassEffectTransition`（`.matchedGeometry` / `.materialize` / `.identity`）与 `.buttonStyle(.glass)` / `.glassProminent`；这些 API 在 visionOS 不可用。
2. **系统组件自动玻璃**：iOS 26 SDK 起 TabView、导航栏、工具栏、sheet、popover、搜索栏自动采用 Liquid Glass；不要给 bar 叠自定义玻璃，也不要保留旧的 `presentationBackground`、visual effect view 或自定义 bar 背景。工具栏分组用 `ToolbarSpacer(.fixed/.flexible)`，单个项可用 `sharedBackgroundVisibility(.hidden)` 去掉共享玻璃背景。
3. **容器是性能与正确性的关键**：多个自定义玻璃控件放进一个 `GlassEffectContainer`；只合并尺寸相近、位置相邻的控件。容器会按整片区域重绘，跨屏分组或大小混放会浪费性能；玻璃之间无法互相采样，玻璃叠玻璃会出现视觉不一致。
4. **Regular vs Clear**：`Glass.regular` 是默认通用选择；`Glass.clear` 只用于照片/视频等媒体背景，并且亮背景需要约 35% 黑色 dimming layer；两者不要混用。
5. **iOS 27 增强**：`ToolbarOverflowMenu`、`.visibilityPriority(_:)`、`.topBarPinnedTrailing`、`.toolbarMinimizationBehavior(_:for:)`（注意不是 WWDC26 口述的 `toolbarMinimizeBehavior`）、`TabRole.prominent`。当前 Xcode 27.3 / iOS 27.3 SDK 已验证这些符号。
6. **构建配置**：部署目标设为 iOS 26.0；推荐 Xcode 27.3（Swift 6.4、iOS 27.3 SDK，macOS Tahoe 26.6+、Apple silicon）。iOS 27-only API 用 `#available(iOS 27.0, *)` 渐进增强；`UIDesignRequiresCompatibility` 在 iOS 27 SDK 下会被忽略，不能长期降级。
7. **可访问性**：Reduce Transparency 会让玻璃更磨砂/更不透明，Increase Contrast 会把元素推向黑白并加对比边框，Reduce Motion 会降低弹性与部分动效，系统自动应用；自定义透明度/颜色/动画仍需用 `accessibilityReduceTransparency`、`colorSchemeContrast`、`accessibilityReduceMotion` 适配。文字对比度按 WCAG AA（≤17 pt 4.5:1，18 pt/粗体 3:1），Dynamic Type 建议支持至少 200%，VoiceOver 需给自定义玻璃控件加标签。
8. **性能**：限制同屏玻璃数量；内容层（书架网格、书籍卡片、列表行、正文背景）不用玻璃，改用 `.regularMaterial` / 纯色 / 图片；玻璃容器只包固定小簇，不包滚动内容；玻璃下不可见的动画应暂停；纯色静态背景的 scroll view 用 `.scrollContentBackground(.visible)` 优化 scroll edge effect；Low Power Mode 无 Apple 自动降级文档，需用 `ProcessInfo.isLowPowerModeEnabled` 自行处理。
9. **组件映射结论**：底部 TabBar、导航栏、设置 sheet、搜索栏用系统玻璃；书籍卡片、书架网格用内容层标准材质；阅读器浮动控制条、进度 HUD、筛选 chips 用自定义玻璃并尽量各只用一个容器。完整映射表与 10+ 个可编译 SwiftUI 示例见报告。
10. **完整报告**：[research/04-liquid-glass.md](../research/04-liquid-glass.md)
