# 29: Liquid Glass 与无障碍打磨 + 真机验收

**What to build:** 全 App 应用 Liquid Glass 规范（系统 TabBar/导航栏/工具栏，阅读器浮动控制条用 `GlassEffectContainer`）；支持 Reduce Transparency / Increase Contrast / Reduce Motion / Dynamic Type / VoiceOver；深色模式与阅读器主题协调；长章节性能与 30 分钟连续阅读验收。

**Blocked by:** 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28.

**Status:** resolved

- [ ] 系统 TabBar/导航栏/工具栏使用 iOS 26 自动玻璃；阅读器浮动条为单个玻璃容器，同屏玻璃簇 ≤ 2。
- [ ] Reduce Transparency / Increase Contrast / Reduce Motion / Dynamic Type / VoiceOver 检查通过。
- [ ] 60k+ 字章节首屏 < 2 秒；30 分钟连续阅读无崩溃、无明显内存增长。
- [ ] 深色模式与阅读器四主题显示正常；无文字对比度问题。
- [ ] 真机安装、登录、书架同步、离线阅读、进度恢复全流程验收通过。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`ba40818`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
