# 14: 社区体验打磨与真机验收

**What to build:** 社区与消息全流程在真机或模拟器验收：无障碍、深色模式、Reduce Transparency/Motion、Dynamic Type、性能与长列表滚动；用测试账号逐项验证写接口（发表、回复、点赞、删除、评分、段评、举报、关注、私信、发布动态、上传图片）；修复验收发现的问题。

**Blocked by:** 01, 02, 03, 04, 05, 06, 07, 08, 09, 10, 11, 12, 13.

**Status:** ready-for-human

- [x] 所有社区页面内容层不使用 Liquid Glass；功能层玻璃在 Reduce Transparency 下回退为不透明底色。
- [x] Dynamic Type、VoiceOver、Reduce Motion、深色模式下作品评论、评分、本卷评论、段评、消息、私信、用户主页与动态页面可用；交互命中区不小于 44pt。
- [x] 长列表滚动流畅；评论、动态与消息缓存命中生效；图片九宫格与长评论无明显卡顿。
- [ ] 用测试账号在真机或模拟器手动验证：发表/回复/点赞/删除作品评论、评分、本卷评论、段评、举报、关注/取关、私信发送、发布/删除动态、图片上传。
- [ ] 游客态与登录态切换、会话失效、退出登录清理缓存与消息数据回归通过。
- [x] 全量单元测试与 UI 测试通过；日志与仓库中不出现 `security_key`、密码或站点正文。

## Answer

已完成代码打磨与自动化验收并合入 `feat/lks-v2`（提交 `1ddd6a2`、`4868302`、`9a5a97b`，代码审查修复 `2779370`）：
- 实测匿名读接口并修正 1 起页分页与动态 `target_brief` 映射；统一 `code: 8` 会话失效处理；修复评论作者导航、焦点评论参数、消息中心打开即标记私信已读、段评角标布局、公开动态刷新错误提示等问题。
- 完成 Dynamic Type、VoiceOver 标签、≥44pt 命中区、Reduce Motion、Reduce Transparency、深色模式与内容层无 Liquid Glass 核查；截图见工作树 `.audit/screenshots/v2/`（未入库）。
- 验证：`LKSTests` 523 通过；`LKSUITests` 61 执行、11 跳过（真实账号或特定在线数据依赖）、0 失败；`build-for-testing` 通过；仓库未发现硬编码 `security_key`/密码/站点正文，也没有 `print` 日志输出。
- 仍待人工验收：用测试账号在真机或模拟器逐项验证写接口（发表/回复/点赞/删除、评分、段评、举报、关注、私信、发布/删除动态、图片上传）与登录态切换回归。当前环境无 `LKS_UI_TEST_USERNAME`/`LKS_UI_TEST_PASSWORD`，相关 UI 用例按预期 `XCTSkip`，故本票保留为 `ready-for-human`。
