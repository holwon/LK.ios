# 20: 登录与会话

**What to build:** 支持用户名/邮箱 + 密码登录；登录成功后把 `security_key` 存入 Keychain；启动时用 `auth-session-v1` 恢复会话；会话失效时清理并引导重新登录；支持退出登录与游客态；注册/改密用系统浏览器打开站点网页。

**Blocked by:** 16.

**Status:** ready-for-agent

- [ ] 登录 sheet 可输入用户名/密码；错误时显示可读提示（`code:1001` 等）。
- [ ] 登录成功后 `security_key` 只存 Keychain，不写 UserDefaults/文件/日志。
- [ ] 重启 App 后自动恢复登录态；无效会话回到游客态并提示。
- [ ] 退出登录清理 Keychain 会话与按 UID 隔离的私有缓存。
- [ ] 注册/改密按钮打开站点网页，不在 App 内实现验证码。
- [ ] 单元测试覆盖登录/恢复/失效/退出状态机；UI 测试覆盖游客→登录→退出。
