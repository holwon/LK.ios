# LKS 第二版 — Wayfinder 地图

## Destination

一份可直接开工的《LKS 第二版》开发规格：在个人侧载前提下，把站点已有的社区互动能力（作品评论、评分、本卷评论、段评、消息中心与私信、用户主页与关注、动态社区、举报）带进 LKS，全部数据来自 lightnovel.fun 的公开 Web BFF 接口。

## Notes

- 本次按用户指示直接进入 `to-spec`，不逐票展开决策；采用推荐默认值：保持三 Tab、游客可读/登录可写、评论读取走 `pc-comment-proxy`、消息与私信不落盘、第二版动态仅支持短动态。
- 设计约束沿用第一版：Swift 6 / SwiftUI / iOS 26+ / Liquid Glass 只用于功能层 / Google Play Books 布局；领域语言见根目录 `GLOSSARY.md`。
- 开发规格：[spec.md](spec.md)（`Status: ready-for-agent`，按 `to-spec` 模板）；视觉补充：[design-plan.md](design-plan.md)。
- 实施票：`issues/01-*.md` 至 `issues/14-*.md`（`to-tickets` 垂直切片）。实施状态：票 01–13 已 `resolved`；票 14 代码与自动化验收完成，真实账号人工验收待办（`ready-for-human`）。全部实现已合入集成分支 `feat/lks-v2`（2026-12-27）。
- 站点事实（2026-12-27 复核）：评论读取走 `https://api.lightnovel.fun/pc-comment-proxy`（无签名），写操作走主 BFF `https://www.lightnovel.fun/api/pc-proxy`；书籍详情评论为书级，阅读器内为「本卷评论」（按 `volume_id`，`chapter_id: 0`）；评分需星级与文字，每人每书一次，展示受 `rating_displayable` 限制；段评按段落 hash 定位，hash 过期时用最新 `selection_body_version` 与 `selection_hash` 重试；@ 提及候选来自当前用户关注列表；举报原因与字数限制由 `report-reasons-v1` 返回。
- 实施期实测校正：`public-user-home-v1` 与 `public-user-bookshelf-v1` 实为 1 起页（page=0 与 page=1 均返回 `cur: 1`，page=2 返回 `cur: 2`）；`publish-short-post-v1` 的关联书籍位于 `extension.quote_book`（顶层 `quote_book` 不存在，配合 `target_type: "book"` 与 `target_id`）；`dm-conversations-v1` / `dm-messages-v1` 站点 JS 固定传 `page: 1`，客户端按响应 `page_info` 自适应 0/1 起页并在遇到 `cur` 时锁定。评论表情列表与举报原因匿名 `{}` 可用。
- 禁止：绕过登录/付费/验证码/风控；批量抓取；把 `security_key`、密码或正文提交到仓库。

## Decisions so far

- [LKS 第二版 — 社区与消息规格](spec.md): 第二版范围锁定为社区与消息，包含作品评论与评分、本卷评论、段评、消息中心与私信、用户主页与关注、动态社区与举报；三 Tab 不变，发现页新增「动态」入口，我的页新增「消息」与「我的主页」入口。
- [API 契约](spec.md): 评论读取走评论代理并回退主 BFF；写操作走主 BFF；消息、用户、动态使用站点现有 Web BFF 接口；分页差异由网络层封装。
- [数据模型与缓存](spec.md): 新增评论、段评、消息、私信、用户、动态、举报模型；公共内容内存缓存 30 分钟，消息与私信仅内存缓存 30 秒且不落盘，退出登录清空。
- [测试 seam](spec.md): 唯一新增 seam 为现有 `APIClient` 协议，复用 `FakeAPIClient` 与 `MockURLProtocol`，不新增协议 seam。
- [视觉补充计划](design-plan.md): 社区页面沿用第一版令牌、下划线分类 Tab、胶囊按钮与玻璃边界规则，内容层不使用 Liquid Glass。
- 实施与审查结论：14 张票垂直切片已实现并合入 `feat/lks-v2`；代码审查（Standards + Spec 双轴）发现的导航混用、`code: 8` 重复处理、根评论删除参数、消息中心默认标记私信已读、焦点评论分页、段评滚动布局、画像动态刷新错误与网页操作入口等问题已修复（提交 `2779370`）。

## Not yet specified

- 第二版发布后的后续能力：TTS 听书、划词笔记、全文搜索、分享卡片、iPad 与横屏适配、小组件与 Live Activity、消息推送（APNs）。
- 站点其余功能（签到福利、勋章中心、勇者答题、长文文章、动态投票与转发）是否进入第三版，待第二版交付后再评估。

## Out of scope

- App Store 上架、TestFlight 与公开分发。
- 修改或搭建站点后端、绕过登录/付费/验证码/风控、批量抓取或分发站点内容。
- 整本离线下载与 EPUB 导出。
- 内购、轻币支付与章节解锁。
- 多语言界面。
- 消息推送（APNs）与后台刷新。
