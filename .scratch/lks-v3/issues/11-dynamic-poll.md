# 11: 动态投票

**What to build:** 发布短动态时可配置投票（标题 ≤32、说明 ≤80、2–6 个选项、单选/多选、截止不早于当前 +30 分钟、选项可带图片），以 `poll_json` 提交；动态卡片显示投票入口行与参与人数、状态；详情与卡片可打开投票 sheet 查看选项与结果并提交；提交后票数、百分比与「已参与」立即可见；到期只读；失败保留已选；游客点击引导登录。

**Blocked by:** 02 网络契约层 — 第三版新增端点、DTO 与假客户端

**Status:** ready-for-agent

- [ ] `DynamicPoll`/`DynamicPollOption`/`DynamicPollDraft` 模型与草稿挂入 `DynamicPublishDraft`。
- [ ] 投票配置 sheet 完整校验并保留输入；选项图片复用 `upload-image-v1`。
- [ ] `publish-short-post-v1` 携带 `poll_json` 字符串。
- [ ] 动态项解析兼容 `poll`/`vote`/`poll_json` 与双写法，卡片显示入口行，详情复用投票 sheet。
- [ ] `submit-poll-vote-v1` 提交后更新详情与动态流缓存；失败保留选项。
- [ ] 单元测试覆盖校验、payload 与多写法映射、投票状态更新；UI 测试覆盖配置校验与引用展示。
