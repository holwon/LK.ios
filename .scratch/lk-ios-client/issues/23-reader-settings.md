# 23: 阅读设置（本地 + 云同步）

**What to build:** 阅读器 Aa 面板支持字号（14–24，默认 18）、行高（1.2–2.2，默认 2.0）、主题（white/paper/gray/dark）、内容宽度（narrow/standard/wide）、简繁转换；修改即时生效；本地持久化；登录用户通过 `my-reader-settings-v1` / `save-my-reader-settings-v1` 同步。

**Blocked by:** 20, 22.

**Status:** ready-for-agent

- [ ] Aa 面板可调整五项设置，关闭后正文立即按新设置重排。
- [ ] 重启 App 后本地设置保留。
- [ ] 登录用户设置与站点同步；游客只存本地。
- [ ] 简繁转换只影响显示，不修改缓存原文；转换后阅读位置尽量保持。
- [ ] 单元测试覆盖设置范围、序列化、服务端字段映射；UI 测试覆盖改字号/主题并重启。
