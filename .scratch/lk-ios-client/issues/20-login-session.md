# 20: 登录与会话

**What to build:** 支持用户名/邮箱 + 密码登录；登录成功后把 `security_key` 存入 Keychain；启动时用 `auth-session-v1` 恢复会话；会话失效时清理并引导重新登录；支持退出登录与游客态；注册/改密用系统浏览器打开站点网页。

**Blocked by:** 16.

**Status:** resolved

- [x] 登录 sheet 可输入用户名/密码；错误时显示可读提示（`code:1001` 等）。
- [x] 登录成功后 `security_key` 只存 Keychain，不写 UserDefaults/文件/日志。
- [x] 重启 App 后自动恢复登录态；无效会话回到游客态并提示。
- [x] 退出登录清理 Keychain 会话与按 UID 隔离的私有缓存。
- [x] 注册/改密按钮打开站点网页，不在 App 内实现验证码。
- [x] 单元测试覆盖登录/恢复/失效/退出状态机；UI 测试覆盖游客→登录→退出。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`516c79f`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
