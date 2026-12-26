# 27: 缓存与离线阅读

**What to build:** 已读章节的正文 JSON 与插图/封面进入本地缓存；断网时可打开已缓存章节；设置页/我的页显示缓存大小并支持清理；缓存按 UID 隔离、排除 iCloud 备份、按 LRU 淘汰。

**Blocked by:** 21, 23.

**Status:** resolved

- [x] 在线读完一章后，飞行模式可重新打开该章并完整显示正文/插图。
- [x] 缓存大小可见；清除缓存后已缓存章节不再离线可用。
- [x] 退出登录清理该 UID 的私有缓存；游客缓存独立。
- [x] 缓存目录排除 iCloud 备份；容量上限生效。
- [x] 单元测试覆盖缓存命中/过期/LRU/UID 隔离；UI 测试覆盖清理缓存。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`8f6d00f`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
