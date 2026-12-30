# 实现计划与回归清单

状态：推荐方案已按用户确认应用到正式阅读器（`ReaderView`、`ReaderPagerView`、`ReaderPageView`、`BFFDTOs`），Phase 0 段评计数回退已修复。原型保留在 `LKS/Features/ReaderPrototype/`，通过 `-reader-prototype` 启动，用于继续对比实验变体。以下保留分阶段计划、改动文件、回归清单与验证命令，供后续迭代与复核使用。

## 1. 分阶段实现计划

### Phase 0 前置修复与基线

1. 修复段评角标数据链：`BFFDTOs.blocks(_:)` 在 `selection_nodes` 的 `comment_count` 为 0 时，用同 `paragraph_no` 的 `paragraphs` 计数补齐；或由 BFF 保证 `selection_nodes.comment_count` 正确。新增单元测试覆盖 `selection_nodes` 全 0、`paragraphs` 非 0 的场景。
2. 补充划词菜单测试：确认 `resolveAnnotationSelection` 在长按选词时返回非 nil；菜单一级项固定为“高亮、写笔记、发表段评、更多”，系统项收进“更多”。
3. 固化当前阅读器快照：现有 `ReaderPaginationViewModelTests`、`ReaderPageLayoutTests`、`ReaderPageViewTests`、`ReaderContentsUITests`、`ReaderBookmarkUITests`、`ReaderPaginationUITests`、`ParagraphCommentsUITests`、`ReadAloudUITests`、`AnnotationsUITests` 作为回归基线。

### Phase 1 交互状态模型

1. 新增 `ReaderInteractionState`（纯结构，Sendable）：
   - `mode: ReaderDisplayMode`
   - `chromeVisibility: ReaderChromeVisibility`
   - `presentedSheet: ReaderSheet?`
   - `tapLayout: ReaderTapLayout`（25/50/25）
   - `pageIndex`、`chapterID`
2. 用状态机替代散落在 `ReaderView` 的 `isChromeVisible`、`isSettingsPresented`、`isContentsPresented` 等布尔量；先保持现有行为，只做等价重构。
3. 为点击分区、翻页、切章、跳页、模式切换写单元测试，覆盖边界、章首/章末、锁定章节、滚动模式。

### Phase 2 分页控制栏与跳页

1. 新建 `ReaderTopBar`（单行）与 `ReaderBottomPanel`（两行），复用 `AdaptiveGlassPanel` 和 `LKSColor`/`LKSSize` 令牌。
2. 顶栏保留返回、章节上下文、书签、目录；底栏第一行上一章、跳页控件、下一章；第二行设置、听书、搜索、本卷评论、笔记、模式切换。
3. 底栏保留现有滑杆直接拖拽：显示“第 x / y 页”和百分比，绑定 `ReaderPaginationViewModel` 的 `sliderValue`、`sliderRange` 与 `goToPage`；不新建跳页 sheet。
4. 通过垂直 padding 或等效命中区扩展把滑杆可交互高度从 31pt 提升到 ≥44pt（原型实测 45pt），不改变原生滑杆视觉样式。
5. 动态字体大字号下使用紧凑菜单布局；所有按钮保持 44pt 命中区。
6. 保留 `ReaderPagerController` 点击分区改为 25/50/25；长按使用 `ExclusiveGesture` 避免翻页/控制栏切换。

### Phase 3 滚动模式一致性

1. 滚动模式改为与控制栏一致的覆盖层显隐，中心 50% 点按切换；上下拖动优先。
2. 底栏显示章节进度百分比与上一章/下一章，不显示页码滑杆；模式切换保留锚点。
3. 验证滚动模式下目录、设置、听书、搜索、本卷评论、笔记、划词均可打开，关闭后回到原滚动位置。

### Phase 4 iPad 双页与自适应

1. 保持 `ReaderSpreadPageViewController` 双页布局；点击分区按 spread 宽度计算，翻页步长 2。
2. 滑杆按单页页码计算，拖动到第 n 页时映射到包含该页的 spread；旋转/分屏/字号变化通过锚点恢复。
3. 验证 iPad 竖屏、横屏、Split View 下控制栏不溢出；大字号下无按钮压缩到 44pt 以下。

### Phase 5 动效、无障碍与验证

1. 控制栏/翻页/划词菜单接入 Reduce Motion；玻璃面板接入 Reduce Transparency/Increase Contrast。
2. VoiceOver 标签、值、自定义动作补齐；大字号、深色主题、高对比度截图回归。
3. 运行 `./scripts/verify.sh`、`RUN_UI_TESTS=1 ./scripts/verify.sh` 和新增 UI 测试。
4. 用 `xcrun simctl io booted recordVideo` 录制推荐方案交互演示，附截图路径。

## 2. 预计改动文件

| 文件 | 改动 |
| --- | --- |
| `LKS/Features/Reader/ReaderView.swift` | 接入新状态模型、控制栏组件；移除旧两行顶栏，底栏保留滑杆并扩到 ≥44pt 命中高度 |
| `LKS/Features/Reader/ReaderPagerView.swift` | 点击分区 25/50/25；长按 `ExclusiveGesture`；控件命中优先级；spread 分区 |
| `LKS/Features/Reader/ReaderTextPageView.swift` | 划词菜单主次调整；`resolveAnnotationSelection` 校验；菜单无障碍 |
| `LKS/Features/Reader/ReaderPaginationViewModel.swift` | 保持 `goToPage` 语义；补单元测试；必要时增加 spread 映射辅助 |
| `LKS/Features/Reader/ReaderContentsSheet.swift` | 保持现有目录/书签行为；适配新 sheet 状态模型 |
| `LKS/Features/Reader/ReaderSettingsSheet.swift` | 保持设置项；如 D6 选择“进入时显示控制栏”，增加设置项 |
| `LKS/Core/Networking/BFFDTOs.swift` | 段评 `comment_count` 回退读取 `paragraphs`（Phase 0） |
| `LKS/Features/ReaderPrototype/*` | 原型保留为设计验证资产；上线后可删除或移到 Debug 菜单 |

## 3. 回归清单

### 核心阅读

- [ ] 分页模式左/中/右点击分区 25/50/25；边界 ±3pt 探测 0 误触。
- [ ] 左/右点按翻页；左/右滑动翻页；章末/章首跨章；首章/末章边界不崩溃。
- [ ] 中心点按显示/隐藏控制栏；控制栏显隐不改变正文布局与页码。
- [ ] 滚动模式上下拖动、中心点按开关控制栏；左右点按不误翻页。
- [ ] 模式切换保留当前锚点/页码；字号、行高、主题、内容宽度变化后锚点不丢。
- [ ] 双指缩放、平移、还原；缩放时禁用翻页；左边缘右滑返回在未缩放时可用。
- [ ] 锁定章节显示锁定态与“去网页解锁”；不绕过权限。

### 章内跳页

- [ ] 分页底栏显示“第 x / y 页”、百分比和滑杆；1 页章节禁用滑杆。
- [ ] 直接拖动滑杆到任意页，页码、百分比与正文同步更新；松手后保持当前页。
- [ ] 滑杆可交互高度 ≥44pt；拖动滑杆不触发正文翻页或控制栏显隐。
- [ ] 跳页后进度防抖保存、锚点正确；重新进入恢复到跳转后位置。
- [ ] 滑杆与书签、搜索结果、笔记跳转互不干扰。
- [ ] 大字号/旋转/分屏后总页数变化，滑杆范围同步更新。

### 控制栏与功能入口

- [ ] 顶栏返回、书名、章节名、书签、目录可达；44×44pt。
- [ ] 底栏上一章/下一章、跳页、设置、听书、搜索本书、本卷评论、笔记、模式切换可达；44×44pt。
- [ ] 动态字体无障碍大字号下使用紧凑菜单布局，无控件低于 44pt。
- [ ] 深色/纸张/白色/灰色主题下文字与图标对比度合格；Reduce Transparency 回退不透明底。
- [ ] Reduce Motion 关闭动效；Increase Contrast 描边可见。
- [ ] 顶栏/底栏不溢出屏幕；iPhone 17e/18 Pro/Pro Max、iPad 竖横屏均验证。

### 书签与目录

- [ ] 顶栏书签添加/取消，图标与无障碍标签同步；toast 反馈。
- [ ] 目录 sheet 的目录/书签切换、继续阅读、已读章数、当前章“在读”、锁定章节显示正常。
- [ ] 书签列表左滑删除、点击跳转；目录选章跳转；关闭 sheet 回到原状态。
- [ ] 书签同步/本地回退逻辑不变；登录/游客路径均验证。

### 设置与听书

- [ ] 设置 sheet 字号 14...24、行高 1.2...2.2、主题、内容宽度、繁体开关正常；变更后分页重建且锚点保留。
- [ ] 听书 sheet 播放/暂停/上一句/下一句/停止/语速/语音/定时正常；手动翻页暂停播放。
- [ ] 听书迷你条不遮挡底栏跳页控件；关闭听书后布局恢复。

### 划词与笔记

- [ ] 长按选词打开菜单；一级显示“高亮、写笔记、发表段评、更多”；长按不翻页。
- [ ] 高亮保存、写笔记打开编辑器、编辑/删除/分享摘录正常。
- [ ] 查词典无释义时 toast；系统词典弹出不破坏阅读状态。
- [ ] 已有高亮点击打开编辑器；笔记列表跳转锚点正确。
- [ ] 文本选择激活时点击分区不翻页；菜单关闭后恢复。

### 段评与本卷评论

- [ ] 段评角标在有评论段落显示；点击角标打开段评 sheet，不翻页；返回后页码不变。
- [ ] `selection_nodes` 计数为 0 时回退 `paragraphs` 计数（Phase 0 修复）。
- [ ] 段评发表、回复、点赞、删除、举报、@、表情、图片路径不回归。
- [ ] 本卷评论 sheet 打开/关闭、游客提示、热门/最新切换正常。

### 搜索与进度

- [ ] 全书搜索结果点击跳转并高亮命中；返回阅读状态正确。
- [ ] 进度保存 800ms 防抖、切后台 flush、恢复锚点；登录同步与游客本地路径不变。
- [ ] 阅读时长统计、章节完成标记、离线横幅、缓存/预取逻辑不变。
- [ ] 不新增后端接口；不修改无关模块。

### iPad 与无障碍

- [ ] iPad 双页 spread 并排显示、翻页步长 2、章内跳页映射正确。
- [ ] iPad 旋转/分屏/窗口变化保留锚点；控制栏不溢出。
- [ ] VoiceOver 遍历顺序合理；正文自定义动作“上一页/下一页/显示或隐藏控制栏/跳到页码”可用。
- [ ] 所有交互控件命中区 ≥44×44pt；推荐界面跳页滑杆 45pt 高。
- [ ] 动态字体最大字号下无文字截断到不可读、无控件重叠。

## 4. 验证命令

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
  -derivedDataPath /tmp/lks-audit-dd \
  -only-testing:LKSUITests/ReaderInteractionAuditUITests/testCurrentReaderStatesOnPhone
```

## 5. 风险与缓解

| 风险 | 缓解 |
| --- | --- |
| 控制栏下移后底栏高度增加，遮挡正文 | 顶/底栏覆盖不重排；正文底部保留 `ReaderPageMetrics.bottom`；必要时底栏收起为单行或“更多”菜单 |
| 滑杆在超长章节中精确到单页成本高 | 保留滑杆直接拖拽与页码/百分比读数；后续可在 D7 选择增加可选“输入页码”附加入口，不替代滑杆 |
| 25/50/25 左右区比当前窄 20pt | 左右区仍 100.5pt，远大于 44pt；真机拇指测试后再定最终比例 |
| 滚动模式与控制栏覆盖层冲突 | 使用 `SpatialTapGesture` 与 ScrollView 拖动并存；实测中心点按和拖动均可触发 |
| 段评计数修复影响现有数据 | 仅当 `selection_nodes` 计数为 0 且 `paragraphs` 有值时回退；补单元测试覆盖 |
| 动态字体大字号下底栏溢出 | 使用紧凑菜单布局；按钮保持 44pt；实机验证最大字号 |
| 原型代码进入正式 target | 原型仅通过 `-reader-prototype` 参数进入；正式迁移前保持默认 `ReaderView` 路径不变，确认后删除或移入 Debug 菜单 |
