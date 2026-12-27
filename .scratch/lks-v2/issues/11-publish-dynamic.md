# 11: 发布动态

**What to build:** 登录用户可发布短动态：文字、话题标签、最多 9 张图片与关联书籍；发布后出现在动态流；可删除自己的动态。

**Blocked by:** 04, 10.

**Status:** ready-for-agent

- [ ] 动态流提供发布入口；游客点击走登录门禁。
- [ ] 发布 sheet 支持输入正文、选择话题（来自 `get-topic-tags-v1`）、选择图片（复用图片压缩上传）与关联书籍。
- [ ] 提交调用 `publish-short-post-v1`，`content` 与 `summary`、`media_json`、`topic_tags`、`quote_book`、`feed_scope: follow`、`visibility: public`、`request_id` 正确；成功后关闭并刷新动态流。
- [ ] 发布失败保留输入并提示重试；图片上传失败可单独重试；正文为空时不可提交。
- [ ] 仅自己的动态显示删除入口；删除调用 `delete-dynamic-v1` 并从列表移除；失败提示。
- [ ] 交互控件命中区不小于 44pt；支持 Dynamic Type 与深色模式；内容层不使用 Liquid Glass。
- [ ] 单元测试覆盖发布参数、校验与删除状态；UI 测试覆盖打开发布 sheet。
