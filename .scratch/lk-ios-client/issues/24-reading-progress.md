# 24: 阅读进度与恢复

**What to build:** 阅读器自动保存本地阅读进度（800ms 防抖），重新打开时恢复到上次位置；登录用户通过 `save-book-history` 同步，并用站点 `reading-text-v1` 的 `absolute_text_offset` 作为跨排版锚点；处理 code point 与 UTF-16 转换、`body_version`/`text_sha256` 校验与失败降级。

**Blocked by:** 20, 22.

**Status:** resolved

- [ ] 翻页/滚动后 800ms 内保存进度；杀进程重开回到同一位置。
- [ ] 字号/行高/内容宽度变化后仍能回到大致同一段落位置。
- [ ] 登录用户进度与站点同步；退出登录后游客进度保留。
- [ ] `body_version`/`text_sha256` 不匹配时降级到段落/百分比，不崩溃。
- [ ] 单元测试覆盖 code point↔UTF-16、锚点恢复、版本不匹配；UI 测试覆盖退出重进续读。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`34396f1`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
