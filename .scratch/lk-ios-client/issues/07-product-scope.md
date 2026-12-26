# 07 — 产品定位、分发方式与 v1 范围

Type: grilling
Status: claimed
Blocked by: 06

## Question

在合规研究结论的基础上，与用户确认：

- 「套壳」的含义：原生 SwiftUI 界面 + 站点 Web BFF 数据（推荐，才能实现 Liquid Glass 与 Google Play Books 式交互），还是 WKWebView 包壳 + 注入样式/脚本。两者工作量、可维护性、合规风险差异很大。
- 产品定位：个人自用/侧载、TestFlight 小范围、App Store 上架三选一（或组合）。
- v1 范围：阅读核心（登录、发现/排行/搜索、详情/目录、阅读器、书架/历史）是否就是全部；社区/消息/签到福利/EPUB 是否明确排除。
- 内容策略：保持全站内容、过滤成人内容、仅书架内容。
- 成功标准：能安装到自己的 iPhone、能登录、能连续阅读 30 分钟不崩、书架与进度同步等。

产出：更新 Destination 与 Notes；把不在 v1 的功能写入 Out of scope。
