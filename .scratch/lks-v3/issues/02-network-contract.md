# 02: 网络契约层 — 第三版新增端点、DTO 与假客户端

**What to build:** 现有 `APIClient` 协议、`BFFAPIClient` 实现、DTO 与 `FakeAPIClient` 扩展到第三版全部新接口，使各功能票只在业务层消费稳定契约。涵盖签到状态与领取、动态投票发布与提交、动态转发、勋章中心五接口、个人资料更新与头像上传、书签三接口、热搜。全部走主 BFF，写请求不重试，读请求保留一次瞬时重试。

**Blocked by:** None (can start immediately).

**Status:** ready-for-agent

- [ ] `APIClient` 新增：`signInDetail()`、`claimSignIn()`、`submitPollVote(dynamicID:optionIDs:)`、`publishRepost(_:)`、`myMedalCenter(page:pageSize:)`、`myMedals()`、`toggleMedal(medalID:act:)`、`claimMedal(taskID:)`、`exchangeMedal(goodsID:)`、`updateMyProfile(nickname:signature:)`、`uploadMyAvatar(_:)`、`bookmarks(bookID:)`、`addBookmark(_:)`、`deleteBookmark(bookmarkID:)`、`hotSearch()`。
- [ ] 新增 DTO 与映射覆盖签到详情与七日奖励、领取结果、投票多写法、转发引用与 `unavailable`、勋章字段与分页、书签列表、热搜、个人资料错误码，以及动态项与用户项中的勋章图片字段。
- [ ] `FakeAPIClient` 同步实现全部新方法并记录调用参数，供单元测试断言请求体。
- [ ] DTO 映射单元测试覆盖上列兼容写法，测试通过。
