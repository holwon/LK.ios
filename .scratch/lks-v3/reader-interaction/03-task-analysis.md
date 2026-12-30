# 当前交互任务分析与状态机

## 1. 关键任务

测量基准：iPhone 18 Pro 模拟器，402×874pt，控制栏默认显示。点击次数按“从阅读正文开始，到任务完成”计算；控制栏隐藏时先加一次中间点按。

| 任务 | 当前路径 | 点击/手势数 | 拇指可达性 | 误触风险 | 备注 |
| --- | --- | --- | --- | --- | --- |
| 翻到下一页 | 右侧 30% 区域点按 | 1 | 高，右侧 120.7pt 区在拇指舒适区 | 中，想点中间时偏右超过 80pt 会翻页 | 滑动手势由 `UIPageViewController` 提供 |
| 翻到上一页 | 左侧 30% 区域点按 | 1 | 高，左侧 120.7pt 区 | 中，与中间区边界相邻 | 左边缘右滑仍返回详情页 |
| 显示/隐藏控制栏 | 中间 40% 区域点按 | 1 | 高 | 中，中间区仅 160.7pt | 滚动模式没有该手势 |
| 切下一章 | 顶栏第二行“下一章” | 1（控制栏隐藏时 2） | 低，距底部约 710pt | 低，按钮 44×44pt | 也可翻到章末再翻页 |
| 切上一章 | 顶栏第二行“上一章” | 1（隐藏时 2） | 低，距底部约 710pt | 低 | 同上 |
| 章内跳到指定页 | 底栏滑杆拖动 | 1 次拖动 | 高，距底部约 56pt | 高，滑杆高 31pt 低于 44pt；长章节难以精确落页 | 没有页码输入或页码网格 |
| 打开目录/书签 | 顶栏第一行“目录” | 1（隐藏时 2） | 低，距底部约 710pt | 低 | sheet 内 segmented control 切换 |
| 打开设置 | 顶栏第二行“Aa” | 1（隐藏时 2） | 低，距底部约 710pt | 低 | sheet 为 medium/large detent |
| 添加/取消书签 | 顶栏第一行书签图标 | 1（隐藏时 2） | 低，距底部约 710pt | 低 | 底部 toast 反馈 |
| 听书 | 顶栏第二行耳机图标 | 1（隐藏时 2） | 低 | 低 | 打开听书 sheet |
| 搜索本书 | 顶栏第二行放大镜 | 1（隐藏时 2） | 低 | 低 | 打开搜索 sheet |
| 本卷评论 | 顶栏第二行双气泡 | 1（隐藏时 2） | 低 | 低 | 打开本卷评论 sheet |
| 划词/笔记 | 长按文字 → 菜单 | 1 次长按 | 中，取决于文字位置 | 中，菜单项溢出，首屏可能只显示部分动作 | 实测首屏为“发表段评、拷贝、查询、翻译、更多” |
| 滚动模式切章 | 顶栏第二行上一章/下一章 | 1 | 低 | 低 | 滚动模式无底栏 |
| 滚动模式调设置 | 顶栏第二行 Aa | 1 | 低 | 低 | 顶栏常驻 |

## 2. 当前阅读器状态机

```mermaid
stateDiagram-v2
    [*] --> Loading
    Loading --> PagedHidden: 文档加载完成
    Loading --> Locked: 章节锁定
    Loading --> Failed: 加载失败

    PagedHidden --> PagedVisible: 中间点按
    PagedVisible --> PagedHidden: 中间点按
    PagedHidden --> PagedHidden: 左/右点按翻页
    PagedVisible --> PagedVisible: 左/右点按翻页
    PagedHidden --> PagedHidden: 翻到章末进入下一章
    PagedVisible --> PagedVisible: 翻到章末进入下一章

    PagedVisible --> ContentsSheet: 目录
    PagedVisible --> SettingsSheet: Aa
    PagedVisible --> ReadAloudSheet: 听书
    PagedVisible --> SearchSheet: 搜索本书
    PagedVisible --> VolumeCommentsSheet: 本卷评论
    PagedVisible --> AnnotationsSheet: 笔记入口/划词写笔记
    PagedVisible --> AnnotationEditorSheet: 点击已有高亮
    PagedVisible --> ParagraphCommentsSheet: 段评角标/划词发表段评
    PagedVisible --> ShareCard: 划词分享摘录

    ContentsSheet --> PagedVisible: 完成/继续阅读/选章/选书签
    SettingsSheet --> PagedVisible: 完成
    ReadAloudSheet --> PagedVisible: 完成
    SearchSheet --> PagedVisible: 选搜索结果
    VolumeCommentsSheet --> PagedVisible: 完成
    AnnotationsSheet --> PagedVisible: 完成/跳转
    AnnotationEditorSheet --> PagedVisible: 保存/删除/关闭
    ParagraphCommentsSheet --> PagedVisible: 完成
    ShareCard --> PagedVisible: 关闭

    PagedVisible --> ScrollVisible: 切换到滚动
    PagedHidden --> ScrollVisible: 切换到滚动
    ScrollVisible --> PagedHidden: 切换到分页
    ScrollVisible --> ContentsSheet: 目录
    ScrollVisible --> SettingsSheet: Aa
    ScrollVisible --> ReadAloudSheet: 听书
    ScrollVisible --> SearchSheet: 搜索本书
    ScrollVisible --> VolumeCommentsSheet: 本卷评论

    PagedVisible --> Zoomed: 双指放大
    Zoomed --> PagedVisible: 还原
    PagedVisible --> Dismissed: 左边缘右滑/返回
    ScrollVisible --> Dismissed: 左边缘右滑/返回
    Locked --> Dismissed: 返回
    Failed --> Dismissed: 返回
    Dismissed --> [*]
```

说明：

- `PagedHidden` 与 `PagedVisible` 是分页模式的两个主状态；`ScrollVisible` 只有可见状态，没有对应的隐藏状态。
- `Loading` 阶段正文区域显示“正在排版…”，控制栏在加载完成后才出现。
- 所有 sheet 覆盖在阅读器之上，关闭后回到进入前的模式与控制栏状态。
- 听书播放时会在底部出现迷你控制条；手动翻页或切换模式会暂停播放。

## 3. 问题归因

1. **入口分布与拇指可达性冲突**：顶栏承担了大部分高频操作，而底栏只做进度显示。阅文设计团队对起点读书的拆解也指出顶部入口可达性差、底部操作点击率更高。
2. **章内跳页控件精度不足**：滑杆 31pt 高，低于 44pt 触控目标；没有可直接点按的页码入口；长章节中滑杆的每像素对应多页，精确跳页成本高。
3. **中心区容错不足**：30/40/30 分区下，中心区 160.7pt；从中心向两侧偏移 80pt 即进入翻页区。对于“点中间唤出控制栏”这一高频动作，容错偏小。
4. **滚动模式与分页模式状态不一致**：滚动模式没有控制栏显隐、没有底栏跳页/切章，导致模式切换后操作路径变化。
5. **次级功能与主操作混排**：搜索、本卷评论、听书、设置、切章同处顶栏第二行，视觉层级与使用频率不匹配。
6. **段评数据链**：当前 `selection_nodes` 的 `comment_count` 全为 0，`paragraphs` 有值；当前映射优先 `selection_nodes`，导致角标不显示。
7. **划词菜单**：自定义动作与系统动作混排，首屏只显示部分动作；需要明确主次与溢出策略。
