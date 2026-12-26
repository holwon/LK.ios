# 16: 步行骨架：发现页热门 + App 壳

**What to build:** App 能在 iPhone 上启动，显示三 Tab 壳（发现 / 书架 / 我的）；发现页从站点 `home-feed-v1` 拉取热门频道并展示书籍封面网格；有加载骨架、错误提示与重试；建立 `APIClient` 协议与 `AppEnvironment` 组合根，后续所有功能都通过这个边界接入。

**Blocked by:** None (can start immediately).

**Status:** resolved

- [x] App 在 iOS 26 模拟器/真机启动，默认进入「发现」Tab。
- [x] 发现页展示热门频道的书籍卡片（封面、标题、作者）；缺失封面显示占位图。
- [x] 首次加载显示骨架屏；失败显示可读错误与「重试」；重试成功后恢复。
- [x] 底部 TabBar 使用系统 Liquid Glass；书籍卡片/网格不使用玻璃。
- [x] 单元测试覆盖 `code=0`、业务错误码、网络错误与分页字段兼容；UI 测试能启动并看到「发现」。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`b606ec0`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
