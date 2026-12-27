# 05: 评论举报

**What to build:** 评论与回复的操作菜单提供「举报」；举报面板从站点加载原因列表与字数规则，要求填写说明，可选拉黑对方；提交后反馈结果。举报面板作为共享组件供评分、段评与动态复用。

**Blocked by:** 02.

**Status:** ready-for-agent

- [ ] 举报面板的原因列表、说明最小/最大长度与占位文案来自 `report-reasons-v1`；接口失败时显示错误与重试。
- [ ] 说明不满足最小长度时禁止提交并提示；提交调用 `submit-report-v1`，`target_type`、`target_id`、`parent_id`、`book_id`、`volume_id`、`chapter_id`、`dynamic_id`、`reason_code`、`reason_text`、`content_snapshot`、`block_user` 按目标正确填充。
- [ ] 提交成功显示反馈并关闭面板；失败保留输入并提示重试。
- [ ] 作品评论与回复可举报；举报面板支持 `book_comment`、`rating_comment`、`paragraph_comment`、`dynamic`、`dynamic_comment` 等目标类型，供后续票直接复用。
- [ ] 游客触发举报走登录门禁；登录用户提交成功或失败后页面状态保持正确。
- [ ] 交互控件命中区不小于 44pt；支持 Dynamic Type 与深色模式；内容层不使用 Liquid Glass。
- [ ] 单元测试覆盖表单校验、请求参数与目标类型映射；UI 测试覆盖打开举报面板（依赖网络时 `XCTSkip`）。
