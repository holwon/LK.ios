# 06 — 合规与分发可行性

- 调研日期：2026-12-26（Asia/Shanghai）
- 项目：LK iOS 客户端（Swift + SwiftUI，iOS 26+，个人侧载，只使用 lightnovel.fun 公开 Web BFF）
- 结论摘要：**个人侧载（Xcode 直接签名）可行，风险中低；AltStore/SideStore 仅适合个人便利使用，风险中；TrollStore 在 iOS 26+ 不可用；TestFlight 只适合内部小范围，外部 TestFlight 风险极高；App Store（中国大陆及其他地区）在当前“保留全站内容”的定位下不可行。**
- 一句话理由：站点内容以用户上传的日轻翻译/原创为主，含大量 R18 作品且无实际年龄门槛；站点政策页在当前新版网站上已 404；版权链不完整（2016 年站点运营者曾因侵犯著作权被批捕）；Apple 1.1.4、5.2、4.2、3.1.1、5.1、2.1 均会构成实质性阻碍；中国大陆 App Store 还要求 ICP 备案与《网络出版服务许可证》。

---

## 1. 调研方法与边界

本调研只做公开信息核查，不登录站点、不抓取正文、不绕过任何登录/付费/验证码/风控。核查对象包括：

1. **Apple 一手规则**：App Store Review Guidelines、Apple Developer Program License Agreement、Apple Developer Help、App Store Connect Help。
2. **站点一手页面**：lightnovel.fun 的首页、书籍页、阅读页、搜索页、robots.txt、官方 Android 客户端页。
3. **站点政策页的存档**：当前新版网站已无法访问政策页；使用 Internet Archive 对旧版官方页面的快照（2026-05-15 / 2026-05-19）还原「隐私政策」「分级规定」「LK站规」的实际内容。
4. **公开法律资料**：中国《著作权法》《网络出版服务管理规定》《反不正当竞争法》《商标法》、台湾旧《电脑网路内容分级处理办法》，以及最高人民检察院 2016 年关于「轻之国度」运营者侵犯著作权案的通报。
5. **分发工具一手文档**：AltStore、SideStore、TrollStore 官方文档/仓库。

> 说明：站点当前为 Nuxt 新版（`lknuxt`），旧版政策路由 `/agreement`、`/siteinfo`、`/site_rule` 在 2026-12-26 实测全部返回 404；因此「站点政策」部分同时记录**存档内容**与**当前不可访问**两种状态。存档只能说明历史页面内容，不能当然视为当前有效条款。

---

## 2. Apple App Store Review Guidelines 逐条分析

Apple 规则页面（访问于 2026-12-26，页面标注更新 2026-10-16）：
<https://developer.apple.com/app-store/review/guidelines/>

### 2.1 Guideline 1.1.4 — 成人/色情内容

原文（1.1.4）：

> “Overtly sexual or pornographic material, defined as ‘explicit descriptions or displays of sexual organs or activities intended to stimulate erotic rather than aesthetic or emotional feelings.’ This includes ‘hookup’ apps and other apps that may include pornography or be used to facilitate prostitution, or human trafficking and exploitation.”

链接：<https://developer.apple.com/app-store/review/guidelines/#1.1.4>

**对 LK 客户端的含义**：

- 站点搜索 `R18` 可直接返回多部 R18 作品（见 §3.1），阅读页正文包含明确的成人性描写；这已经落入 1.1.4 的“overtly sexual or pornographic material”射程。
- 1.1.4 是**内容本身**的禁止，不是“加一个 18+ 年龄确认”就能解决。即使 App 增加年龄门、17+/18+ 分级，Apple 仍可拒绝或下架。
- App Store 的年龄分级（如 17+）不能把色情内容合法化；Apple 对 1.1.4 的执行是内容层面的。
- TestFlight 外部测试也要经过 App Review（见 §5.2），同样会面对 1.1.4。

### 2.2 Guideline 1.2 — 用户生成内容（补充但关键）

原文要点：

> “Apps with user-generated content or services that end up being used primarily for pornographic content, Chatroulette-style experiences, random or anonymous chat, objectification of real people … do not belong on the App Store and may be removed without notice. If your app includes user-generated content from a web-based service, it may display incidental mature ‘NSFW’ content, provided that the content is hidden by default and only displayed when the user turns it on via your website.”

同时要求 UGC App 具备：过滤机制、举报机制、拉黑用户能力、公开联系方式。

链接：<https://developer.apple.com/app-store/review/guidelines/#1.2>

**对 LK 客户端的含义**：

- 站点作品、翻译、插图、评论均属于用户上传内容（站点《LK站规》明确“所有内容全部由用户自行上传”，见 §3.4）。
- 1.2 的“incidental mature NSFW”例外非常窄：只适用于**附带出现**的成人内容，且必须默认隐藏、由用户在网站上主动开启。LK 的 R18 作品是站点目录的一部分，不是 incidental；不能依赖该例外。
- 如果 App 显示评论/段评，必须实现过滤、举报、拉黑、联系方式；如果 v1 不做评论写操作，建议直接**不显示评论区**或只读且提供举报入口，以降低 1.2 适用范围。

### 2.3 Guideline 5.2 — 第三方内容/知识产权

原文（5.2 开头）：

> “Make sure your app only includes content that you created or that you have a license to use. Your app may be removed if you’ve stepped over the line and used content without permission.”

5.2.1：

> “Don’t use protected third-party material such as trademarks, copyrighted works, or patented ideas in your app without permission, and don’t include misleading, false, or copycat representations, names, or metadata in your app bundle or developer name. Apps should be submitted by the person or legal entity that owns or has licensed the intellectual property and other relevant rights.”

5.2.2：

> “If your app uses, accesses, monetizes access to, or displays content from a third-party service, ensure that you are specifically permitted to do so under the service’s terms of use. Authorization must be provided upon request.”

5.2.3：

> “Apps should not facilitate illegal file sharing or include the ability to save, convert, or download media from third-party sources … without explicit authorization from those sources.”

链接：<https://developer.apple.com/app-store/review/guidelines/#5.2>

**对 LK 客户端的含义**：

- 5.2.1 是**最致命的一条**：App 展示的书籍正文、翻译、插图、封面均非开发者创作，也没有看到开发者取得的授权；而且 5.2.1 明确要求“App 应由拥有或获授权知识产权的主体提交”。个人第三方客户端不符合这一主体要求。
- 5.2.2 要求“具体被服务条款允许”，并“应要求提供授权”。站点当前没有可访问的 API 使用条款，也没有公开开发者 API；robots.txt 的 `Allow: /` 不等于授权。**没有授权 = 5.2.2 不满足**。
- 5.2.3 虽然字面针对音视频，但其原则（不得在无授权情况下提供保存/转换/下载第三方内容）可直接类比到 EPUB 导出、整本离线缓存。**EPUB 导出是高风险功能**（见 §4.3）。
- 即使 App 不下载、只展示，5.2.1/5.2.2 仍然适用；Apple 审查时会要求提供站点授权文件，拿不出来就可能拒绝。

### 2.4 Guideline 4.2 — 最低功能

原文（4.2）：

> “Your app should include features, content, and UI that elevate it beyond a repackaged website. If your app is not particularly useful, unique, or ‘app-like,’ it doesn’t belong on the App Store. If your App doesn’t provide some sort of lasting entertainment value or adequate utility, it may not be accepted.”

4.2.2：

> “Other than catalogs, apps shouldn’t primarily be marketing materials, advertisements, web clippings, content aggregators, or a collection of links.”

链接：<https://developer.apple.com/app-store/review/guidelines/#4.2>

**对 LK 客户端的含义**：

- 纯 `WKWebView` 包壳、只加载 lightnovel.fun 的 App 会被 4.2 拒绝。
- 原生阅读器（书架、阅读进度、目录、左右翻页/滚动、字体/行距/背景、历史、搜索、有限离线缓存）能显著降低 4.2 风险；但 4.2.2 的“content aggregator”仍可能被引用，因为 App 的核心内容全部来自第三方站点。
- 4.2 不是“功能越多越好”，而是要有**App 特有的、原生体验的价值**；这需要产品设计上真正做出阅读器体验，而不是网页壳。

### 2.5 Guideline 3.1.1 / 3.1.3 — 数字内容与内购

原文（3.1.1 开头）：

> “If you want to unlock features or functionality within your app, (by way of example: subscriptions, in-game currencies, game levels, access to premium content, or unlocking a full version), you must use in-app purchase. Apps may not use their own mechanisms to unlock content or functionality, such as license keys, augmented reality markers, QR codes, cryptocurrencies and cryptocurrency wallets, etc.”

3.1.3(a) Reader Apps：

> “Apps may allow a user to access previously purchased content or content subscriptions (specifically: magazines, newspapers, books, audio, music, and video). Reader apps may offer account creation for free tiers, and account management functionality for existing customers. Reader app developers may apply for the External Link Account Entitlement to provide an informational link in their app to a web site the developer owns or maintains responsibility for in order to create or manage an account.”

链接：<https://developer.apple.com/app-store/review/guidelines/#3.1.1>、<https://developer.apple.com/app-store/review/guidelines/#3.1.3>

**对 LK 客户端的含义**：

- 如果 App 内出现“用轻币解锁章节”“购买会员/勇者权限”“付费阅读”等，Apple 很可能认定为数字内容解锁，必须走 IAP（3.1.1）。
- 3.1.3(a) 的 Reader App 例外只覆盖**用户此前已购买的内容**，并允许账号创建/管理；它不授权在 App 内卖新内容、卖轻币，也不允许随意外链购买（外部链接需要 entitlement，且分地区）。
- 如果 App 只展示**免费公开章节**、完全没有购买/解锁 UI，3.1.1 不触发；但这会与站点“轻币/勇者权限”体系冲突，且会减少大量内容。
- 对个人侧载，IAP 不是问题；对 App Store，这是必须提前决定的产品架构问题。

### 2.6 Guideline 5.1 — 隐私

原文（5.1.1(i)）要点：

> “All apps must include a link to their privacy policy in the App Store Connect metadata field and within the app in an easily accessible manner. The privacy policy must clearly and explicitly: identify what data … collects … confirm that any third party … will provide the same or equal protection … explain its data retention/deletion policies and describe how a user can revoke consent and/or request deletion…”

5.1.1(v)：

> “If your app doesn’t include significant account-based features, let people use it without a login. If your app supports account creation, you must also offer account deletion within the app.”

链接：<https://developer.apple.com/app-store/review/guidelines/#5.1>

**对 LK 客户端的含义**：

- App 必须有自己的隐私政策（不能拿站点存档的台湾隐私政策替代；且站点当前政策页 404）。
- 登录会处理邮箱、密码、`security_key`、书架/阅读进度等数据；必须说明收集目的、保存期限、共享对象、删除方式，并做数据最小化。
- 如果 App 提供注册（站点支持邮箱注册），Apple 5.1.1(v) 要求在 App 内提供**账号删除**入口，不能只让用户去网页联系客服。
- 密码和 `security_key` 应存 Keychain，不能写日志、不能进 iCloud 明文备份、不能提交仓库。
- 如果接入统计/崩溃/推送，需在隐私政策和 App Store 隐私标签中披露；若涉及跨 App 追踪，需要 ATT。

### 2.7 Guideline 2.1 — 完整性

原文（2.1(a)）要点：

> “Submissions to App Review … should be final versions with all necessary metadata and fully functional URLs included; placeholder text, empty websites, and other temporary content should be scrubbed before submission. Make sure your app has been tested on-device for bugs and stability before you submit it, and include demo account info (and turn on your back-end service!) if your app includes a login. … We will reject incomplete app bundles and binaries that crash or exhibit obvious technical problems.”

链接：<https://developer.apple.com/app-store/review/guidelines/#2.1>

**对 LK 客户端的含义**：

- App Review 需要一个可登录的 demo 账号；站点注册是邮箱+验证码，审核员可能无法收码。需要提前创建专用 demo 账号，或在审核备注中提供可用凭据；必要时做内置 demo 模式（需 Apple 事先批准）。
- 站点接口可能对海外 IP、频率、5xx 有限制；审核时若登录/目录加载失败，会按 2.1 拒绝。需要稳定的错误处理、重试和审核环境。
- 所有元数据、隐私政策 URL、支持 URL 必须可访问；不能有“占位”页面。

---

## 3. 站点内容性质与政策

### 3.1 内容性质：用户上传的日轻翻译/原创，含成人向作品

**（1）站点是 UGC 社区，内容以用户上传/翻译/录入为主。**

站点《LK站规》明确：

> “本站所有内容全部由用户自行上传，维护，请大家爱护和谐友好的社区氛围，基于公开，共享的互联网精神，本站对所有内容享有免责权利。”

存档链接：<https://web.archive.org/web/20260515235239/https://www.lightnovel.fun/site_rule>

阅读页的卷首信息也显示翻译/录入/扫图者署名，例如：

- <https://www.lightnovel.fun/reader/2032/167388>：
  > “轻之国度 http://www.lightnovel.fun 录入：肥王 插图提供：Exia 校对：WINTERER … 仅供个人学习交流使用，禁作商业用途 下载后请在24小时内删除，LK不负担任何责任”
- <https://www.lightnovel.fun/reader/11821/226611>：
  > “扫图：TennosAthena 录入：TennosAthena 修图：zydxn … 仅供个人学习交流使用，禁作商业用途 下载后请在24小时内删除，LK不负担任何责任”

这些署名和“仅供个人学习交流/24 小时内删除”的声明，本身就是**内容并非站点原始权利、也并非授权给第三方分发**的证据。

**（2）站点含大量 R18 作品。**

站点搜索 `R18` 可直接返回多部 R18 作品（2026-12-26 实测）：

- <https://www.lightnovel.fun/search?keyword=R18>
  - 「[あらおし悠] 百合色彩的学生公寓：室友是恋人 [R18]」
  - 「[催眠電波] 探究若用“兴趣改变APP”赋予了女孩子们色色兴趣会发生什么？的故事 [R18]」
  - 「[マサイ] 监禁王 [R18]」
  - 「[布施鉱平] 醜到爆的私 某天得到了黑髮少年 [R18]」
  - 「這樣才不算是百合啊! (部分具有 R18 情節，慎入)」

具体 R18 阅读页示例：

- <https://www.lightnovel.fun/reader/1456/297185>
  - 页面正文包含：「因为本文为非常健全的r18作品，涉及到一些“瑟瑟”的描写，所以一般都要设置勇者权限…」
  - 该页面 HTTP 200 直接返回完整正文，**没有年龄确认、没有登录拦截、没有 18+ 警告弹窗**。
- 对应书籍页 <https://www.lightnovel.fun/book/1456>：只显示“文库”标签，**没有 R18/限制级标签**，也没有年龄提示。

**（3）结论**：站点是“用户上传的轻小说翻译/原创”社区，且成人内容不是边角料，而是可以通过搜索直接发现、直接阅读的一部分。对 Apple 1.1.4/1.2 来说，这是高风险内容池。

### 3.2 「分级规定」实际内容与年龄门槛

**存档页面**（旧版官方页面，2026-05-19 快照）：
<https://web.archive.org/web/20260519163108/https://www.lightnovel.fun/cn/siteinfo>

全文只有一句：

> “本網站依網站內容分級規定，於網站首頁及各限制級網頁，依台灣規定作標示。”

并附一个链接：<https://i.win.org.tw/>（台湾网站分级推广基金会）。

**年龄门槛**：

- 该页本身**没有写出具体年龄数字**，只引用“台湾规定”。
- 台湾旧《电脑网路内容分级处理办法》（2004 年发布，2012 年废止）第 4 条曾规定：限制级内容“未满十八岁者不得浏览”。链接：<https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode=P0050021>
- 但站点**实际没有执行年龄门槛**：R18 阅读页直接返回全文，无年龄确认；注册接口字段只有 `email`、`captcha`、`nickname`、`password`（见站点 JS 中 `auth-email-register-v1` 的请求体），没有生日/年龄字段。
- **当前状态（2026-12-26）**：`https://www.lightnovel.fun/cn/siteinfo`、`https://www.lightnovel.fun/siteinfo` 均返回 404；新版网站 footer 中“分级规定”是 `<span>` 而不是链接。因此**当前站点没有可访问的分级规定页面；实际年龄门槛 = 未执行/未知**。

**结论**：分级规定只是“声明按台湾规定标示”，既没有具体年龄门槛，也没有实际执行；R18 内容可无门槛访问。对 Apple 1.1.4 来说，这不能构成有效的年龄保护。

### 3.3 「隐私政策」实际内容

**存档页面**（旧版官方页面，2026-05-15 快照）：
<https://web.archive.org/web/20260515235239/https://www.lightnovel.fun/agreement>

页面标题为「客戶隱私權政策」，生效日期：

> “本隱私權政策生效日期：公元 2020 年 6 月 1 日”

实际内容要点：

1. **收集方式**：注册会员、消费客户提供；或通过行销/异业结盟合法取得。
2. **收集种类**：加入会员时填写的基本个人资料；交易/物流/金融授权所需资料；浏览广告、消费纪录、cookie 等。
3. **收集目的**：商品销售、金融交易授权、物流配送、广告行销、保险行销、市场分析、赠奖活动、会员权益通知及相关服务。
4. **利用期间/地区**：公司营业存续期间及服务可达地区。
5. **揭露对象**：金融机构、合作厂商、物流商等服务提供者；符合《个人资料保护法》第 20 条但书等情形。
6. **保存/删除**：账号删除请求后，账号通常先停用，在用户注册数据库保留 **6 个月**后删除；备份可能继续保存一段时间。
7. **权利**：查询/阅览、复制本、补充/更正、停止搜集处理利用、删除。
8. **Cookie**：站点会设置并存取 cookie。
9. **修改**：可不经通告修订；重大变更时站内信或公告通知。

**年龄相关**：该隐私政策**没有儿童/未成年人年龄门槛或家长同意条款**；没有说明 App 场景下的数据收集。

**当前状态（2026-12-26）**：`https://www.lightnovel.fun/agreement` 返回 404；新版 footer 的“隐私政策”也是 `<span>`，无链接。**当前站点没有可访问的隐私政策；当前隐私实践未知。**

### 3.4 「LK站规」实际内容

**存档页面**（旧版官方页面，2026-05-15 快照）：
<https://web.archive.org/web/20260515235239/https://www.lightnovel.fun/site_rule>

页面日期：**2020 年 7 月 3 日**。实际内容要点：

- 关于轻之国度：基于阅读、交流、分享轻小说/动画/漫画/游戏等 ACGN 内容的泛文化社区。
- 用户须知：
  - 鼓励发布交流，但注意尺度；严禁刷版和攻击他人。
  - 优秀主题/回复奖励轻币（QB）。
  - **“资源帖相关的发布，请尊重版权，做为同好之间的分享和交流，拒绝任何收费行为（包含虚拟货币等任何有偿物品）”**
  - **“禁止恶意向外站导流和宣传外站（比如导向盗转小说站，同类型资源站等等）”**
- 关于回复：禁止复制粘贴、无意义回复、刷版。
- 关于版规：列出各版块版规链接。
- **免责声明**：
  > “本站所有内容全部由用户自行上传，维护，请大家爱护和谐友好的社区氛围，基于公开，共享的互联网精神，本站对所有内容享有免责权利。”

**对第三方客户端的含义**：

- 站规**没有**明确写“禁止第三方客户端”或“禁止 API 抓取”的条款。
- 但站规要求“尊重版权”“拒绝任何收费行为”“禁止恶意向外站导流”。一个第三方客户端如果：
  - 收费/内购/广告变现 → 直接违反“拒绝任何收费行为”；
  - 把用户导流到自己的 App/站点、替代原站 → 可能被认定为“恶意向外站导流”；
  - 大量缓存/导出/分发内容 → 与“尊重版权”冲突。
- **当前状态（2026-12-26）**：`https://www.lightnovel.fun/site_rule` 返回 404；新版 footer 的“LK站规”也是 `<span>`，无链接。**当前站点没有可访问的站规；当前规则未知。**

### 3.5 当前网站政策页为何重要

旧版 Nuxt 页面（2026-05-19 存档）的 footer 是真实链接：

> `<a href="/agreement">隱私政策</a> <a href="/siteinfo">分級規定</a> <a href="/site_rule">LK站規</a>`

存档首页：<https://web.archive.org/web/20260519163108/https://www.lightnovel.fun/>

但 2026-12-26 实测的新版首页 footer 是：

> `<span>隐私政策</span><span>分级规定</span><span>LK站规</span>`

没有 `href`；对应路由全部 404。这意味着：

- 站点当前**没有向用户提供可访问的隐私政策/分级规定/站规**；
- 即使按旧版存档，站规也是 2020 年的，隐私政策是 2020 年生效的，均可能不代表当前运营实践；
- 对 App Store 而言，不能依赖“站点有政策”来满足 5.1 或 5.2.2；App 必须有自己的政策，并向站点取得明确授权。

### 3.6 robots.txt、API 使用限制、是否有禁止第三方客户端/抓取条款

**（1）站点 robots.txt（2026-12-26 实测）**：<https://www.lightnovel.fun/robots.txt>

关键内容：

```
User-agent: *
Content-Signal: search=yes,ai-train=no,use=reference
Allow: /

User-agent: *
Disallow: /settings/
Disallow: /publish_mgr/
```

同时屏蔽了大量 AI/训练类爬虫（Applebot-Extended、GPTBot、ClaudeBot、Bytespider、Baiduspider、PetalBot、CCBot、Google-Extended 等）。

**（2）API 主机 robots.txt**：<https://api.lightnovel.fun/robots.txt>

内容与站点基本一致，但 `User-agent: *` 为 `Disallow:`（空白，即不禁止）。

**（3）解读**：

- robots.txt **没有**禁止普通浏览器/客户端访问；没有 `Crawl-delay`；没有明确禁止 `/api/`。
- 但它也不是授权：Cloudflare 的 `Content-Signal` 只表达“search=yes, ai-train=no, use=reference”，不是 API 许可。
- 站点**没有公开的开发者 API 文档、API 使用条款、API Key 申请流程**；`/api/pc-proxy/` 是网页内部 BFF。
- 站规**没有**“禁止第三方客户端”或“禁止抓取”的明文；但有“尊重版权”“拒绝任何收费”“禁止恶意向外站导流”的约束。
- **结论**：不能从 robots.txt 推导出“允许第三方客户端”；Apple 5.2.2 要求的是**服务条款下的具体许可**，而站点没有给出。若要在 App Store 提交，必须向站点运营方取得书面授权（或至少书面确认不反对 API 只读使用）。

---

## 4. 版权风险

### 4.1 中国《著作权法》的相关权利

《中华人民共和国著作权法》（2020 年修正，2021-06-01 施行）：
<https://www.gov.cn/guoqing/2021-10/29/content_5647633.htm>

关键条款：

- **第 10 条**：
  - 第（五）项 **复制权**：“以印刷、复印、拓印、录音、录像、翻录、翻拍、数字化等方式将作品制作一份或者多份的权利”；
  - 第（十二）项 **信息网络传播权**：“以有线或者无线方式向公众提供，使公众可以在其选定的时间和地点获得作品的权利”；
  - 第（十四）项 **改编权**；
  - 第（十五）项 **翻译权**：“将作品从一种语言文字转换成另一种语言文字的权利”。
- **第 24 条第（一）项**：为个人学习、研究或者欣赏，使用他人已经发表的作品，可以不经许可、不支付报酬，但应当指明作者姓名/名称、作品名称，且不得影响该作品的正常使用，也不得不合理地损害著作权人的合法权益。
- **第 52 条第（六）项**：未经著作权人许可，以改编、翻译、注释等方式使用作品的，承担停止侵害、消除影响、赔礼道歉、赔偿损失等民事责任（本法另有规定的除外）。
- **第 53 条第（一）项**：未经著作权人许可，复制、发行、表演、放映、广播、汇编、通过信息网络向公众传播其作品的，除民事责任外，还可能被行政处罚；构成犯罪的，依法追究刑事责任。

**对 LK 客户端的含义**：

- 站点上的日轻翻译，涉及原作者的**翻译权**、**复制权**、**信息网络传播权**；插图涉及复制权/信息网络传播权。
- App 通过 API 拉取正文并渲染，至少会在内存/本地缓存中形成复制，并向用户呈现；这可能构成新的复制/信息网络传播行为，而不是“只是显示”。
- 第 24 条第（一）项的“个人学习、研究或者欣赏”是**个人使用**例外，范围有限：它不等于“可以开发一个 App 分发给其他人”；也不允许影响作品正常使用或损害权利人利益。个人侧载、仅自己使用，风险相对低；一旦公开发布 IPA、上架 TestFlight/App Store、或收费/广告，就不能再依赖该例外。
- 站点内容本身如果是未经授权的翻译，**站点没有权利授权给你**；你从站点 API 取得内容，不等于取得著作权许可。

### 4.2 站点自身的版权状态与 2016 年刑事案例

最高人民检察院 2016-01-22 通报：
<https://www.spp.gov.cn/spp/dfjcdt/201601/t20160122_111494.shtml>

要点：

- “轻之国度”和“轻之文库”网站运营者林文勇、马骏因涉嫌**侵犯著作权罪**被四川省双流县检察院批准逮捕。
- 2015-06-01，日本株式会社 KADOKAWA 将其享有著作权的《魔法的禁书目录》等 **33 个系列共 400 余部**日本原著文学作品之简体中文版本在中国（除港澳台）范围内的**信息网络传播权独家授予**广州天闻角川动漫有限公司；天闻角川又授权腾讯公司独家行使。
- 经查，林文勇通过“轻之国度”论坛发布**未经日本原著著作权人授权的“轻小说”**，吸引广告商投放广告谋取利益；马骏**制作了“轻之国度在线轻小说”网站手机安卓 APP，并向公众开放**，导致大量著作权人的信息网络传播权受到侵犯。
- 林文勇通过广告非法获利 23 万余元；马骏通过“轻之文库”转让费获利 10 万元、广告获利 5 万余元。

**对 LK 客户端的含义**：

- 这是“站点内容并非合法授权”的强证据：至少历史上，站点内容被司法机关认定为未经授权的日轻翻译/传播。
- 案例中**App 本身也被认定为侵权链条的一部分**（马骏制作安卓 App 并向公众开放）。因此“客户端只是展示、不下载、不分发”**不能当然免责**。
- 当然，2016 年案件针对的是站点运营者，不是第三方客户端开发者；个人自用阅读与“向公众开放”是不同量级。但它足以说明：内容版权链不完整，不能假设站点有授权。

### 4.3 “只展示、不下载/不分发”是否降低风险？

**结论：会降低“直接镜像/分发”的风险，但不能消除风险。**

- **降低的部分**：
  - 不把整本正文打包进 App、不提供公开下载、不做镜像站，避免了最直接的“复制+发行”行为。
  - 个人侧载、仅自己阅读，较可能落入《著作权法》第 24 条第（一）项的个人使用例外（但仍需指明作者/作品名称，且不得影响正常使用）。
- **不能消除的部分**：
  - API 拉取+渲染仍涉及复制（内存/磁盘缓存）和信息网络传播（向用户提供作品）。
  - App 开发者如果公开分发 IPA、上架 TestFlight/App Store，或收费/广告，就超出个人使用例外。
  - 站点内容本身可能未经授权；App 开发者不能以“内容来自第三方站点”为由免责，Apple 5.2.2 也明确要求第三方服务授权。
  - 2016 年案例显示，App 向公众开放本身就被纳入侵权评价。

### 4.4 离线缓存与 EPUB 导出

**离线缓存（章节级）**：

- 低风险做法：只缓存用户当前阅读的章节，限制大小/时间（例如 7 天、LRU 上限），加密存储，不导出、不分享，退出登录清理。
- 中高风险做法：整本缓存、长期保存、可被其他 App 读取、可导出。
- 法律上，缓存仍是复制；但个人使用例外可能覆盖“个人阅读所必需的临时复制”。一旦缓存可被分享/导出，风险显著上升。

**EPUB 导出**：

- **高风险**：EPUB 会把整本正文、插图、封面、翻译打包成可自由传播的文件，直接触发复制权/发行权/信息网络传播权风险。
- 站点站规明确“拒绝任何收费行为”“尊重版权”，站点卷首也写“仅供个人学习交流使用，禁作商业用途，下载后请在24小时内删除”；EPUB 导出与这些声明冲突。
- Apple 5.2.3 的原则（不得在无授权情况下提供保存/转换/下载第三方内容）也会被援引。
- **建议**：v1 **不做 EPUB 导出、不做整本离线下载**（地图已把“整本离线下载与 EPUB 导出”列为 out of scope，本调研支持该决定）。如果未来要做，只能针对**公有领域/已授权**内容，且需要单独合规评估。

---

## 5. 分发路径分析

### 5.1 个人侧载

#### 5.1.1 Xcode 直接安装（Personal Team / 免费 Apple ID）

Apple 官方《Developer account overview》：
<https://developer.apple.com/help/account/basics/about-your-developer-account/>

原文：

> “To install and test your apps on a personal device, you’ll need to sign in to your Apple Account in Xcode. If your account is not associated with a developer program membership, Xcode will indicate it’s a Personal Team. … You can register up to 10 App IDs, which expire after 7 days. You can register up to 3 devices, which expire after 7 days. You can install up to 3 apps per device. Provisioning profiles that enable apps to be installed on a device will expire 7 days from issuance. You’ll need to rebuild and reinstall your app to your device after expiration.”

**评价**：

- 这是 Apple **明确允许**的个人设备开发/测试路径，不需要 App Review，不涉及 App Store 分发。
- 免费 Apple ID：7 天证书、3 台设备、每台最多 3 个 App、10 个 App ID；到期需要重新 build/install。
- 适合：开发者自己使用、频繁迭代；不适合：给朋友长期使用、公开分发。
- **风险：低-中**。法律上属于个人使用；但仍需注意站点内容版权（不要公开分发、不要 EPUB 导出）。

#### 5.1.2 付费 Apple Developer Program（$99/年）

Apple 官方：
<https://developer.apple.com/programs/enroll/>

> “The Apple Developer Program is 99 USD per membership year.”

Apple Developer Program License Agreement（当前版本，访问 2026-12-26）：
<https://developer.apple.com/support/downloads/terms/apple-developer-program/Apple-Developer-Program-License-Agreement-English.pdf>

§7 允许的 iOS App 分发方式：

> “Applications developed under this Agreement for iOS … can be distributed: (1) through the App Store, if selected by Apple, (2) through Ad Hoc distribution in accordance with Section 7.3, and (3) for beta testing through TestFlight in accordance with Section 7.4.”

§7.3 Ad Hoc：

> “You may also distribute Your Applications for iOS … to individuals within Your company, organization, educational institution, group, or who are otherwise affiliated with You for use on a limited number of Registered Devices…”

§7.6：

> “Except for … no other distribution of programs or applications developed using the Apple Software is authorized or permitted hereunder.”

**评价**：

- 付费账号可以显著降低重签频率（Ad Hoc 证书通常按年有效，具体以 Apple 账户实际为准），并可使用 TestFlight。
- Ad Hoc 只允许**注册设备**，且限于公司/组织/团体/附属人员；不适合公开分发。
- 对个人自用，付费账号是“更省心的 Xcode 直接安装”方案；但仍不是 App Store 分发。
- **风险：低-中**。

#### 5.1.3 AltStore Classic

AltStore 官方文档：
<https://faq.altstore.io/altstore-classic/your-altstore>

原文：

> “Apps installed with AltStore expire after 7 days, at which point they can no longer be opened. AltStore will attempt to ‘refresh’ your sideloaded apps in the background to prevent this from happening…”
>
> “Due to restrictions by Apple, you can only have 3 sideloaded apps installed on a device at a time.”

AltStore PAL vs Classic：
<https://faq.altstore.io/altstore-pal-v.-altstore-classic>

- AltStore PAL：仅 EU、Japan、Brazil；Apps don’t expire；无安装数量限制；但只安装 notarized apps。
- AltStore Classic：全球可用；安装任意 `.ipa`；**Apps expire after 7 days；3 app install limit**；需要 AltServer（电脑）。

**评价**：

- 在中国只能用 AltStore Classic（PAL 不在中国）。
- 需要电脑运行 AltServer，同一 Wi-Fi/USB；每 7 天刷新；最多 3 个 App。
- 对个人自用可行，但属于“用个人开发证书签名”的第三方工具，不是 Apple 官方分发渠道；**不要把签名后的 IPA 公开分发**，否则可能违反 Apple PLA §7.6。
- **风险：中**。

#### 5.1.4 SideStore

SideStore 官方 FAQ：
<https://docs.sidestore.io/docs/faq>

原文：

> “SideStore is an iOS application that allows you to sideload apps onto your iOS device using only your Apple ID. SideStore resigns apps with your personal development certificate … SideStore will periodically ‘refresh’ your apps in the background, to keep their normal 7-day development period from expiring.”
>
> “If using a free Apple Account, SideStore can only install 3 apps (including itself) at a time. Additionally, only 10 different apps may be installed in a week. (Referred to as App IDs).”
>
> “To remove this restriction (and also get a 365 day expiry), you can pay for a $99/year Apple Developer account.”

**评价**：

- 比 AltStore 更方便（只需电脑一次安装，之后可脱机刷新；需要 LocalDevVPN）。
- 免费账号同样 7 天、3 App、10 App ID/周；付费账号可 365 天。
- 同样属于个人签名工具，不是公开分发渠道。
- **风险：中**。

#### 5.1.5 TrollStore

TrollStore GitHub README：
<https://github.com/opa334/TrollStore>

原文：

> “Supported versions: 14.0 beta 2 - 16.6.1, 16.7 RC (20H18), 17.0”
>
> “16.7.x (excluding 16.7 RC) and 17.0.1+ will NEVER be supported (unless a third CoreTrust bug is discovered, which is unlikely).”

**评价**：

- TrollStore 依赖 CoreTrust/AMFI 漏洞，只支持 iOS 14.0–16.6.1、16.7 RC、17.0。
- 项目目标是 **iOS 26+**，TrollStore **完全不可用**。
- 即使可用，TrollStore 属于利用系统漏洞的非 Apple 授权方式，企业/个人使用均有额外风险。
- **结论：不适用，排除。**

#### 5.1.6 个人侧载小结

| 方式 | 免费/付费 | 有效期 | App 数量 | 需要电脑 | 风险 |
|---|---|---|---|---|---|
| Xcode 直接安装（Personal Team） | 免费 Apple ID | 7 天 | 每设备 3 个 | 是（Mac + Xcode） | 低-中 |
| Xcode 直接安装（付费账号） | $99/年 | 通常 1 年（以 Apple 账户为准） | 受 Ad Hoc 设备限制 | 是（Mac + Xcode） | 低-中 |
| AltStore Classic | 免费/付费账号均可 | 7 天（免费）/按账号 | 3 个活跃 | 需要 AltServer | 中 |
| SideStore | 免费/付费账号均可 | 7 天（免费）/365 天（付费） | 3 个（免费） | 仅安装时需要 | 中 |
| TrollStore | 免费 | 永久（permasigned） | 不限 | 否 | 不适用（iOS 26+ 不支持） |

**推荐**：Xcode 直接安装（免费或付费）是唯一“Apple 明确允许 + 个人使用 + 无需 App Review”的路径；AltStore/SideStore 可作为个人便利工具，但不要公开分发 IPA。

### 5.2 TestFlight

Apple 官方 TestFlight 帮助：
<https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/>

原文要点：

> “You can test a build for up to 90 days.”
>
> “After you’ve added builds to a group, you can add external testers (up to 10,000 people) and internal testers (up to 100 App Store Connect users with access to your content) to test your app. If you invite external testers, your beta build may require review. When you add the first build of your app to a group, the build gets sent to App Review to make sure it follows the App Review Guidelines. A review is required only for the first build. Subsequent builds may not require a full review.”

Apple Developer Program License Agreement §7.4(B)：

> “You may also use TestFlight for external distribution of pre-release versions of Your Applications to a limited number of Beta Testers … but solely for their testing and evaluation of such pre-release versions … You may not charge Your Beta Testers fees of any kind … You may not use TestFlight for purposes that are not related to improving the quality, performance, or usability of pre-release versions of Your Application (e.g., continuous distribution of demo versions …).”

**评价**：

- TestFlight 需要 Apple Developer Program 会员（$99/年）。
- 构建 **90 天**后对测试者不可用；不能作为永久分发。
- 外部测试（最多 10,000 人）首个 build 需要 App Review，适用 App Review Guidelines；**1.1.4/5.2 会直接命中**。
- 内部测试（最多 100 个 App Store Connect 用户）通常不经过完整 App Review，但仅限团队成员/有权限用户，不是公开分发；Apple 仍可随时要求停止。
- **风险**：
  - 内部小范围：**中高**（内容/版权风险仍在，但无公开审核）。
  - 外部 TestFlight：**极高**（等同 App Store 内容审查，且 TestFlight 只能用于测试，不能长期分发）。
- **建议**：如果只是自己/少数人测试，用 Xcode 直接安装或内部 TestFlight；**不要做公开 TestFlight 链接**。

### 5.3 App Store

#### 5.3.1 内容过滤

若要在 App Store 上架，必须至少：

- **完全移除 R18/色情内容**：1.1.4 是硬性禁止，不是年龄分级能解决。
- 对非 R18 但“擦边/成熟”内容：默认隐藏，用户必须在网站上主动开启（1.2 的窄例外）；但 Apple 仍可能认为核心内容不适合。
- **UGC 治理**：如果保留评论/段评，必须实现过滤、举报、拉黑、公开联系方式（1.2）；建议 v1 直接关闭评论，减少合规面。
- **内容来源**：仅过滤 R18 不够，5.2.1 要求对**所有**内容有授权；站点翻译本身可能未授权，必须取得权利人/站点授权，或只使用公有领域/官方授权内容。

#### 5.3.2 IAP

- 如果 App 内销售/解锁任何数字内容（章节、会员、轻币），必须使用 Apple IAP（3.1.1）。
- Reader App 例外（3.1.3(a)）只适用于“此前已购买的内容”，且允许账号创建/管理；不允许在 App 内卖新内容，也不允许随意外链购买。
- 如果 App 只展示免费内容、无任何购买入口，3.1.1 不触发；但会与站点轻币/勇者权限体系冲突。
- **建议**：App Store 版本若要做，只做“免费公开章节阅读器”，移除全部购买/解锁/轻币 UI；否则必须接 IAP 并接受 Apple 30% 分成/规则。

#### 5.3.3 隐私

- 必须有 App 自己的隐私政策（5.1.1(i)）。
- 如果支持注册，必须提供 App 内账号删除（5.1.1(v)）。
- 数据最小化：只收集登录/书架/进度必需的数据；不采集通讯录/位置/广告 ID。
- 如果使用统计/崩溃/推送，需披露并遵守 ATT（如涉及追踪）。
- 站点存档的台湾隐私政策不能直接复用；它没有覆盖 App 的数据处理，且当前已 404。

#### 5.3.4 中国大陆 App Store 的额外许可

Apple 官方《App 信息与合规信息》：
<https://developer.apple.com/cn/help/app-store-connect/reference/app-information/app-and-compliance-information/>

原文要点：

> “中国工业和信息化部（MIIT）要求部分 App 必须具备有效的互联网信息服务提供者（ICP）备案号。‘App 信息’页面上的 ICP 编号和元数据应与中国工业和信息化部的备案信息一致。… 图书和报刊杂志 App 必须持有中国国家新闻出版署（NPPA）颁发的《网络出版服务许可证》。”

工信部《关于开展移动互联网应用程序备案工作的通知》（工信部信管〔2023〕105 号）：
<https://www.gov.cn/zhengce/zhengceku/202308/content_6897341.htm>

> “在中华人民共和国境内从事互联网信息服务的APP主办者，应当依照《中华人民共和国反电信网络诈骗法》《互联网信息服务管理办法》（国务院令第292号）等规定履行备案手续，未履行备案手续的，不得从事APP互联网信息服务。”
>
> “从事新闻、出版、教育、影视、宗教等APP互联网信息服务的主办者，在履行备案手续时，还应向其住所所在地省级通信管理局提交相关主管部门审核同意的文件。”

《网络出版服务管理规定》（国家新闻出版广电总局、工信部令第 5 号）：
<https://www.gov.cn/gongbao/content/2016/content_5074079.htm>

- 第 2 条：网络出版服务 = 通过信息网络向公众提供网络出版物；网络出版物包括“文学、艺术、科学等领域内具有知识性、思想性的文字、图片……原创数字化作品”以及“与已出版的图书、报纸、期刊……内容相一致的数字化作品”。
- 第 7 条：**“从事网络出版服务，必须依法经过出版行政主管部门批准，取得《网络出版服务许可证》。”**
- 第 9 条：其他单位从事网络出版服务需要具备若干条件，包括 8 名以上具有出版及相关专业技术职业资格的专职编辑出版人员等。
- 第 24 条第（七）项：网络出版物不得含有“宣扬淫秽、色情、赌博、暴力或者教唆犯罪的”内容。
- 第 25 条：不得含有危害未成年人身心健康的内容。

**结论**：

- 中国大陆 App Store 上架“图书/阅读”类 App，Apple 明确要求《网络出版服务许可证》；个人开发者几乎不可能取得（需要单位、8 名以上编辑等条件）。
- 即使取得许可证，站点 R18 内容也违反《网络出版服务管理规定》第 24 条；App 不能保留全站内容。
- ICP/App 备案也是硬性要求；未备案不得从事 App 互联网信息服务。
- **因此：中国大陆 App Store 路径在当前产品定位下不可行。**

#### 5.3.5 其他地区 App Store

- 不需要中国 NPPA 许可证，但 Apple 1.1.4/5.2 仍然适用；R18 内容和未授权翻译仍会被拒。
- 如果只上架非中国区，中文内容市场有限，且版权方仍可在当地主张权利（伯尔尼公约成员国互认）。
- **结论：同样不可行，除非转为完全合法授权内容 + 全年龄。**

---

## 6. 商标/名称：使用「轻之国度」「LK」是否可行

### 6.1 法律风险

- **《反不正当竞争法》（2025 修订）第 7 条**：
  > “经营者不得实施下列混淆行为，引人误认为是他人商品或者与他人存在特定联系：（一）擅自使用与他人有一定影响的商品名称、包装、装潢等相同或者近似的标识；（二）擅自使用他人有一定影响的名称（包括简称、字号等）、姓名（包括笔名、艺名、网名、译名等）；（三）擅自使用他人有一定影响的域名主体部分、网站名称、网页、新媒体账号名称、应用程序名称或者图标等；（四）其他足以引人误认为是他人商品或者与他人存在特定联系的混淆行为。… 经营者不得帮助他人实施混淆行为。”
  链接：<https://www.cnipa.gov.cn/art/2026/5/20/art_104_206437.html>
- **《商标法》第 57 条**：未经许可，在同一种/类似商品上使用与注册商标相同/近似商标，容易导致混淆的，属侵犯注册商标专用权。
  链接：<https://sbj.cnipa.gov.cn/sbj/zcwj/202106/t20210609_6488.html>
- **Apple 5.2.1**：不得使用第三方商标、受版权保护作品等；App 应由知识产权所有者/被许可人提交。

**对「轻之国度」「LK」的判断**：

- “轻之国度”是运营近 20 年的知名社区名称（站点自称 Copyright©2026；2016 年案件也显示其知名度）；即使没有查到注册商标，也可能构成《反不正当竞争法》第 7 条保护的“有一定影响的名称/网站名称/应用程序名称”。
- “LK”是“轻之国度”的通用简称，站点官方 Android 包名就是 `net.lk.qingguo`，官方 App 页面称“魔王轻文学社区（原LK）”；使用“LK”作为 App 名称/图标/Bundle ID 很可能造成混淆。
- **结论：不建议在 App 名称、图标、Bundle ID、App Store 元数据中使用「轻之国度」或「LK」**。即使加免责声明，Apple 5.2.1 仍可能以“使用第三方商标/仿冒名称”为由拒绝；权利人也可能主张不正当竞争。
- **商标查询限制**：CNIPA 商标查询需要登录/验证码，本次未能完成；无法确认「轻之国度」「LK」的注册状态。建议在定名前做一次正式商标检索（第 9 类、第 41 类、第 42 类）。

### 6.2 建议的 App 名称与免责声明

**名称建议**（需先做商标检索）：

- 首选：**「浮页」** / **「浮页阅读」**（原创、与站点无关，暗示阅读）。
- 备选：**「轻阅」**（需查商标；可能已有注册）、**「纸间」**、**「页舟」**。
- 不建议：任何包含“轻之国度”“LK”“轻国”“官方”“正版”的名称。
- App Store 副标题：**「第三方轻小说阅读器（非官方）」**。
- Bundle ID：`com.<yourname>.reader` 或 `com.<yourname>.fuyereader`，**不要用 `net.lk.*`**。
- 图标：原创图标，不使用 LK logo、站点 logo、官方 App 图标、书籍封面做图标。
- 截图/预览：不要使用站点封面/插图作为主要宣传图；如需展示，使用原创占位图或取得授权。

**免责声明（建议放在「关于」页 + App Store 描述）**：

> 本应用为个人开发的非官方第三方客户端，与轻之国度（lightnovel.fun）及其运营方无任何隶属、合作、授权或背书关系。「轻之国度」「LK」等名称、站点标识、书籍封面、正文、翻译、插图、评论等权利归其各自权利人所有。本应用不长期存储、不镜像、不分发任何作品内容，仅根据用户请求从站点公开接口读取并在本机展示；缓存仅用于阅读连续性，保存在用户设备本地。若权利人认为内容侵权，请联系 [你的联系邮箱]，我们会及时处理。

**注意**：

- 免责声明不能替代授权；Apple 5.2.1/5.2.2 仍可能要求提供站点/权利人授权。
- 不要在 App Store 描述中写“官方”“正版”“授权”“合作”等字样。
- 不要在 App 内使用站点 logo、官方 App 图标、官方名称作为品牌露出。

---

## 7. 风险矩阵（路径 × 风险等级）

> 风险等级为主观综合判断（基于公开规则与站点事实），不是法律意见；App Store 审核具有裁量权，实际结果可能不同。

| 分发路径 | Apple 条款/审核 | 站点 ToS/API | 版权 | 成人内容/年龄 | 运营可持续性 | 综合 |
|---|---|---|---|---|---|---|
| **Xcode 直接安装（免费 Personal Team）** | 低（Apple 允许个人设备测试） | 低-中（个人使用；不公开分发） | 中（个人使用例外；内容未授权） | 低（无 App Review） | 中（7 天重签、3 App/设备） | **中低；推荐** |
| **Xcode 直接安装（付费开发者账号）** | 低 | 低-中 | 中 | 低 | 低（证书期长、可 Ad Hoc） | **低-中；推荐（愿付 $99/年）** |
| **AltStore Classic / SideStore（自己 Apple ID 签名）** | 中（第三方签名工具；公开分发违反 PLA §7.6） | 低-中（个人使用） | 中 | 低（无 App Review） | 中（7 天刷新、3 App、需电脑/VPN） | **中；可作个人便利方案** |
| **TrollStore** | 高（利用 CoreTrust 漏洞；非 Apple 授权） | 中 | 中 | 低 | **不可行（iOS 26+ 不支持）** | **不可行** |
| **TestFlight 内部测试** | 中（$99 账号；仅测试；90 天） | 中（无明确授权） | 高（公开传播风险） | 中-高（内部不审但 Apple 可抽查） | 中（90 天过期；内部 100 人上限） | **中高；仅自己/小团队** |
| **TestFlight 外部测试** | 高（外部 Beta Review 适用 App Review Guidelines） | 高（无授权） | 高 | 极高（1.1.4） | 低（90 天；仅测试用途） | **极高；不建议** |
| **App Store（中国大陆）** | 极高（1.1.4、5.2、4.2、3.1.1、5.1、2.1） | 极高（无授权） | 极高（2016 刑事案例） | 极高（R18 违反《网络出版服务管理规定》第 24 条） | 极低（ICP + NPPA 许可证） | **不可行** |
| **App Store（其他地区）** | 极高（1.1.4、5.2） | 极高（无授权） | 极高 | 极高 | 低（市场/版权） | **不可行** |

---

## 8. 推荐路径与决策

### 8.1 推荐：个人侧载，Xcode 直接安装

**首选方案**：

1. **Xcode 直接 build & install** 到自己的 iPhone（Personal Team 或付费开发者账号）。
2. 代码开源可以，但**不要公开分发签名后的 IPA**；让每个用户用自己的 Apple ID 从源码 build。
3. App 内**不打包任何站点内容**；不提供整本离线、不提供 EPUB 导出；只做章节级、有限期、本机缓存。
4. 不做收费/广告/内购；遵守站点“拒绝任何收费行为”的站规。
5. 登录凭证/`security_key` 存 Keychain；不写日志；不提交仓库。
6. 限速、只读公开接口；不绕过登录/付费/验证码/风控；不批量抓取。

**备选**：AltStore Classic / SideStore 仅作为个人便利工具（7 天刷新、3 App 限制）；同样不要公开分发 IPA。

### 8.2 不推荐：TrollStore

- iOS 26+ 不支持；且属于系统漏洞利用，不是 Apple 授权路径。直接排除。

### 8.3 不推荐：TestFlight 外部测试

- 外部 TestFlight 首个 build 需要 App Review，适用 App Review Guidelines；1.1.4/5.2 会命中。
- TestFlight 仅限测试用途，90 天过期；不能作为长期分发。
- 如确实需要远程安装，只做**内部 TestFlight**（自己/小团队，最多 100 个 App Store Connect 用户），并接受 90 天周期和内容风险。

### 8.4 不建议：App Store（当前定位）

在当前“保持全站内容（含 R18）”的定位下，App Store 不可行。若未来要做 App Store，必须同时满足：

1. **内容**：完全移除 R18/色情；只保留全年龄、已授权内容；UGC 评论要么关闭，要么完整治理（1.2）。
2. **版权**：取得站点运营方和原始权利人（日本出版社/中文授权方）的书面授权；否则 5.2.1/5.2.2 无法通过。
3. **中国大陆许可**：ICP/App 备案 + 《网络出版服务许可证》（个人几乎不可能）。
4. **IAP**：所有数字内容购买/解锁走 Apple IAP；不做外链购买（除非有 entitlement）。
5. **隐私**：自有隐私政策、App 内账号删除、数据最小化、ATT（如追踪）。
6. **完整性**：demo 账号、稳定接口、完整元数据、无崩溃（2.1）。
7. **名称/商标**：改名、换图标、明确免责声明（5.2.1 + 反不正当竞争法）。
8. **最低功能**：原生阅读器体验，不是网页壳（4.2）。

这实际上是一个**不同的产品**（合法授权、全年龄、官方合作），不是当前“个人侧载、保留全站内容”的 LK 客户端。地图已将 App Store 上架与内容过滤整改列为 out of scope；本调研支持该决定。

---

## 9. Gaps 与不确定性

1. **商标注册状态未知**：CNIPA 商标查询需要登录/验证码，本次未能完成；无法确认「轻之国度」「LK」是否已注册、注册类别、权利人。建议定名前做正式商标检索（第 9/41/42 类）。
2. **当前站点政策未知**：`/agreement`、`/siteinfo`、`/site_rule` 在 2026-12-26 均 404；本调研只能引用 2026-05 的 Wayback 存档。存档可能不代表当前运营实践；当前隐私政策/站规/分级规定应视为“不可访问/未知”。
3. **站点运营方授权未知**：未发现站点对第三方客户端的书面授权；也未发现公开 API 使用条款。无法确认运营方是否愿意授权只读 API。建议书面联系运营方。
4. **当前版权授权状态未知**：2016 年案件证明历史上内容未经授权；无法确认 2026 年运营方是否取得了新的授权。基于站点“用户自行上传”的站规和卷首声明，默认按“未授权”评估。
5. **App Store 审核结果不可预测**：本报告的风险等级是基于公开规则的判断；Apple 有裁量权，实际审核可能因审核员、地区、时机不同。
6. **中国法律/监管动态**：本报告基于 2026-12-26 可访问的公开法规；后续法规变化可能影响结论。
7. **未测试真实提交**：没有实际提交 App Store/TestFlight，无法给出“必然被拒/必然通过”的保证。
8. **未检查 APK 内嵌隐私政策**：第三方下载站标注“隐私政策：点击查看”，但未取得 APK 或其内嵌政策；官方站点也没有提供隐私政策链接。当前 Android 官方 App 的隐私实践未知。

---

## 10. 主要来源清单

### Apple

- App Store Review Guidelines（2026-10-16 更新；2026-12-26 访问）：<https://developer.apple.com/app-store/review/guidelines/>
  - 1.1.4：<https://developer.apple.com/app-store/review/guidelines/#1.1.4>
  - 1.2：<https://developer.apple.com/app-store/review/guidelines/#1.2>
  - 4.2：<https://developer.apple.com/app-store/review/guidelines/#4.2>
  - 3.1.1：<https://developer.apple.com/app-store/review/guidelines/#3.1.1>
  - 3.1.3：<https://developer.apple.com/app-store/review/guidelines/#3.1.3>
  - 5.1：<https://developer.apple.com/app-store/review/guidelines/#5.1>
  - 5.2：<https://developer.apple.com/app-store/review/guidelines/#5.2>
  - 2.1：<https://developer.apple.com/app-store/review/guidelines/#2.1>
- Apple Developer Program License Agreement（English PDF）：<https://developer.apple.com/support/downloads/terms/apple-developer-program/Apple-Developer-Program-License-Agreement-English.pdf>
- Apple Developer Program（$99/年）：<https://developer.apple.com/programs/enroll/>
- Developer account overview（Personal Team / 7 天限制）：<https://developer.apple.com/help/account/basics/about-your-developer-account/>
- TestFlight overview（90 天、10,000 外部/100 内部、外部审核）：<https://developer.apple.com/help/app-store-connect/test-a-beta-version/testflight-overview/>
- App 信息与合规信息（中国大陆 ICP/网络出版服务许可证）：<https://developer.apple.com/cn/help/app-store-connect/reference/app-information/app-and-compliance-information/>

### 站点

- 首页（2026-12-26）：<https://www.lightnovel.fun/>
- 官方 Android 客户端页（“魔王轻文学社区（原LK）”）：<https://www.lightnovel.fun/app>
- R18 搜索：<https://www.lightnovel.fun/search?keyword=R18>
- R18 阅读页示例：<https://www.lightnovel.fun/reader/1456/297185>
- R18 书籍页示例：<https://www.lightnovel.fun/book/1456>
- 普通阅读页卷首（翻译/录入声明）：<https://www.lightnovel.fun/reader/2032/167388>
- 普通阅读页卷首（扫图/录入声明）：<https://www.lightnovel.fun/reader/11821/226611>
- robots.txt：<https://www.lightnovel.fun/robots.txt>
- API robots.txt：<https://api.lightnovel.fun/robots.txt>
- 旧版隐私政策（Wayback，2026-05-15）：<https://web.archive.org/web/20260515235239/https://www.lightnovel.fun/agreement>
- 旧版 LK站规（Wayback，2026-05-15）：<https://web.archive.org/web/20260515235239/https://www.lightnovel.fun/site_rule>
- 旧版分级规定（Wayback，2026-05-19）：<https://web.archive.org/web/20260519163108/https://www.lightnovel.fun/cn/siteinfo>
- 旧版首页 footer 链接（Wayback，2026-05-19）：<https://web.archive.org/web/20260519163108/https://www.lightnovel.fun/>

### 中国法律/监管

- 《中华人民共和国著作权法》（2020 修正）：<https://www.gov.cn/guoqing/2021-10/29/content_5647633.htm>
- 《网络出版服务管理规定》（广电总局、工信部令第 5 号）：<https://www.gov.cn/gongbao/content/2016/content_5074079.htm>
- 工信部《关于开展移动互联网应用程序备案工作的通知》（工信部信管〔2023〕105 号）：<https://www.gov.cn/zhengce/zhengceku/202308/content_6897341.htm>
- 《中华人民共和国反不正当竞争法》（2025 修订）：<https://www.cnipa.gov.cn/art/2026/5/20/art_104_206437.html>
- 《中华人民共和国商标法》（2019 修正）：<https://sbj.cnipa.gov.cn/sbj/zcwj/202106/t20210609_6488.html>
- 最高人民检察院 2016-01-22「轻之国度」运营者侵犯著作权案通报：<https://www.spp.gov.cn/spp/dfjcdt/201601/t20160122_111494.shtml>

### 台湾分级

- 《电脑网路内容分级处理办法》（已废止）：<https://law.moj.gov.tw/LawClass/LawAll.aspx?pcode=P0050021>
- 台湾网站分级推广基金会：<https://i.win.org.tw/>

### 分发工具

- AltStore Classic 文档（7 天/3 App）：<https://faq.altstore.io/altstore-classic/your-altstore>
- AltStore PAL vs Classic：<https://faq.altstore.io/altstore-pal-v.-altstore-classic>
- SideStore FAQ（7 天、3 App、10 App ID/周、付费 365 天）：<https://docs.sidestore.io/docs/faq>
- TrollStore README（支持版本 14.0–17.0）：<https://github.com/opa334/TrollStore>

---

## 11. 最终结论（给产品/工程的 8 条）

1. **个人侧载是唯一稳妥路径**：Xcode 直接安装（免费或 $99/年付费账号），不公开分发 IPA；AltStore/SideStore 仅作个人便利工具。
2. **TrollStore 不适用**：iOS 26+ 不在支持范围（14.0–17.0）。
3. **TestFlight 外部测试不可行**：首个 build 需要 App Review，1.1.4/5.2 会命中；TestFlight 只能测试，90 天过期。
4. **App Store 不可行**：内容（R18）、版权（未授权翻译）、商标（轻之国度/LK）、IAP、隐私、2.1、4.2 多重阻碍；中国大陆还要求 ICP + 《网络出版服务许可证》。
5. **站点政策当前不可访问**：`/agreement`、`/siteinfo`、`/site_rule` 全部 404；旧版存档显示隐私政策（2020-06-01）、站规（2020-07-03）、分级规定（仅一句台湾规定），但均无实际年龄门槛。
6. **站点实际无年龄门槛**：R18 阅读页直接可读，注册字段无生日；分级规定只是声明。
7. **版权风险高**：2016 年站点运营者因未经授权日轻翻译被批捕，App 也被认定为侵权链条一部分；只展示/不下载只能降低直接分发风险，不能消除。
8. **产品建议**：v1 保持“个人侧载 + 原生阅读器 + 章节级缓存 + 无 EPUB/整本离线 + 免费无内购”；App 名称避开「轻之国度」「LK」，使用原创名称与明确免责声明；不要做公开 TestFlight 或 App Store 提交。
