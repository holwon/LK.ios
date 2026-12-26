# 25: 本地书签

**What to build:** 阅读器支持添加/删除本地书签；Contents 面板显示书签列表；点击书签跳转到对应章节与位置；书签按 `uid/book/chapter` 本地持久化。

**Blocked by:** 22.

**Status:** resolved

- [x] 阅读器顶部书签按钮可添加/取消当前页书签，并有轻量反馈。
- [x] Contents 面板显示书签列表（章节名、位置、创建时间）。
- [x] 点击书签跳转到对应章节/位置；左滑或菜单删除。
- [x] 重启 App 后书签保留；退出登录不丢失游客书签。
- [x] 单元测试覆盖书签存取与排序；UI 测试覆盖添加→列表→跳转→删除。


## Answer

已实现并合入 `integration/lk-ios`。主要提交：`8f6d00f`；视觉系统提交：`250d1ea`。最终验证：`xcodebuild build` 通过，`xcodebuild test` 通过（111 个单元测试 + 7 个 UI 测试，iPhone 17e 模拟器）。真机与真实登录成功路径未验证，见 README 的「限制」。
