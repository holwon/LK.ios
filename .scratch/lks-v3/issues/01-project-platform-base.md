# 01: 工程基座 — iPad、横屏与后台音频

**What to build:** App 可安装并运行在 iPad；iPhone 支持横屏；Info.plist 声明后台音频与相册添加权限；工程生成与构建在 iPhone 与 iPad 模拟器都通过。这是后续所有第三版功能的运行前提。

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] `project.yml` 的 `TARGETED_DEVICE_FAMILY` 为 `1,2`，iPhone 声明竖屏与两个横屏方向，iPad 声明四个方向。
- [ ] `Info.plist` 含 `UIBackgroundModes = ["audio"]`、`NSPhotoLibraryAddUsageDescription`、`CFBundleDisplayName`，并保留现有启动与场景配置所必需的键。
- [ ] `xcodegen generate` 后 `xcodebuild build` 在 iPhone 与 iPad 模拟器各自成功。
- [ ] 改动前已有的 `LKSTests` 全部通过，无警告新增。
