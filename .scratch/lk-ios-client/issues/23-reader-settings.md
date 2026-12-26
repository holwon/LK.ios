# 23: 阅读设置（本地 + 云同步）

**What to build:** 阅读器 Aa 面板支持字号（14–24，默认 18）、行高（1.2–2.2，默认 2.0）、主题（white/paper/gray/dark）、内容宽度（narrow/standard/wide）、简繁转换；修改即时生效；本地持久化；登录用户通过 `my-reader-settings-v1` / `save-my-reader-settings-v1` 同步。

**Blocked by:** 20, 22.

**Status:** resolved

- [x] Aa 面板可调整五项设置，关闭后正文立即按新设置重排。
- [x] 重启 App 后本地设置保留。
- [x] 登录用户设置与站点同步；游客只存本地。
- [x] 简繁转换只影响显示，不修改缓存原文；转换后阅读位置尽量保持。
- [x] 单元测试覆盖设置范围、序列化、服务端字段映射；UI 测试覆盖改字号/主题并重启。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`34396f1`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
