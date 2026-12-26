# 11 — 网络层与容灾策略

Type: grilling
Status: open
Blocked by: 01, 06

## Question

确定网络层架构：

- 直连 `https://www.lightnovel.fun/api/pc-proxy/` 还是自建代理；推荐直连 + 可切换代理。
- 请求封装：统一信封解析、错误码映射、超时、重试、取消、并发限制。
- CDN/Cloudflare：是否需要自定义 DNS/HTTP3、备用域名、图片域名策略；iOS 上 `URLSession` 是否足够。
- 缓存：URLCache、图片缓存（Nuke/Kingfisher）、API 响应缓存、ETag。
- 监控：日志脱敏、错误上报（本地）、站点改版检测。
- 安全：ATS、证书校验、禁止明文、`security_key` 不落日志。

产出：网络层协议与类图、重试/降级策略、验收用例。
