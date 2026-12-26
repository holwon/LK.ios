# 03 — Google Play Books iOS 界面与交互拆解（阅读器参考规范）
> 研究日期：2026-12-26（Asia/Shanghai）
> 参考版本：Google Play Books iOS **26.1204.00**（2026-12-09 上架；App Store 显示 78.2 MB、iOS 26.0+、4.4 分 / 9.7K 评分）[App Store](https://apps.apple.com/us/app/google-play-books/id400989007)；元数据交叉核对 [iTunes Lookup API](https://itunes.apple.com/lookup?id=400989007&country=us)
> 研究对象：iPhone 版为主；iPad 截图仅用于补充大屏布局。Android 版材料只用于补足 Google 未在 iOS 帮助页写明的交互，并逐条标注「Android/跨平台参考」。
> 目标：为 LK iOS 客户端（Swift + SwiftUI、iOS 26+、Liquid Glass、中文 UI、个人侧载）提供一份可执行的阅读体验参考，而不是复刻 Google 品牌。
> 证据标记：**[P]** = 一手（Google/Apple 官方页面、官方截图、官方帮助）；**[S]** = 二手（媒体、第三方指南、社区问答、UI 流程库）。未公开的数值一律标注「截图估算」或「推断」。
---
## 0. 结论摘要（给主 agent）

1. **当前 iOS 版是四个底部 Tab：Home、Library、Wishlist、Shop**。App Store 当前 iPhone 截图底部可辨认出 Home / Library / Wishlist / Shop，其中 Shop 处于选中态；Google 的 Android 平板手册与 Flownato 的流程索引也列出同一组四项。iOS 官方帮助页只零散提到 Home、Library、Wishlist，没有完整 tab 清单，建议真机复核（见 §1.2、§17）。**[P/S]**
2. **iOS 版确实有 Shop Tab，但不在 App 内完成购买**：图书详情通过「Get book」按钮跳到 Google Play 外部网页购买；这是 Apple Reader App 外部链接例外。LK 没有商城，v1 应省略 Shop，用「发现」或「分类」替代（见 §3.5、§14）。**[P]**
3. **Home 是「继续阅读 + 个性化推荐 + 榜单/新书」的发现流；Shop 是完整店面**：Shop 顶部是 Ebooks / Audiobooks / Comics 三个格式 tab，下面是 Genres、Top selling、Deals、New releases 等货架；Home 更偏「你的下一本」和「接着读」。**[P/S]**
4. **Library 的顶层是 Books / Shelves / Series 三个页签**（iPad 截图三项齐全；iPhone 截图可见 Books、Shelves，Series 可能需横向滑动或仅在 iPad 出现）。Books 内支持网格/列表、排序、按 genre/author/progress 过滤、下载状态、长按多选与「Add to shelf」。**[P/S]**
5. **书籍详情是「封面 + 元数据 + 评分 + 主操作」结构**：顶部返回 / 书签 / 分享；封面左对齐 2:3；标题、作者、`eBook · 496 pages`；`Ratings and reviews` 带 4.7 分、926 ratings 与 5→1 分布条；Family Library 等解释用底部 sheet。主 CTA 在首屏下方（截图中被 sheet 遮挡，按 Google Play 商店与 Android 版惯例推断为 Read / Continue reading；未购买为 Sample + Get book）。**[P/S]**
6. **阅读器是沉浸式全屏**：点页面中央显示/隐藏 chrome；顶部有搜索、Aa、书签、笔记、分享、更多；底部有页码/页范围、本章剩余时间、进度滑杆；左右滑动或点左右边缘翻页；支持 3D 翻页效果开关。**[P/S]**
7. **Aa / Display settings 分 Text 与 Tone 两组**：Text = 字体、字号（可捏合）、行距、对齐（Default / Left / Justify）；Tone = 亮度滑杆、Light / Dark / Sepia、Night Light。设置即时预览，按书/用户持久化。**[P]**
8. **Contents 是 Chapters / Bookmarks / Notes 三合一面板**：目录当前章高亮；书签点击页面右上角添加；笔记从长按选词进入，可改色、Add note、Translate、Copy、Search。**[P/S]**
9. **iOS 版没有 Android 式的内置 Read aloud**：官方 iOS 帮助明确说「打开 VoiceOver 后 Play Books 自动朗读」，即依赖系统 VoiceOver；真正的有声书是独立播放器（0.5–3x、睡眠定时、Smart Resume、书签、CarPlay、随书 PDF）。LK 若要 TTS，需自己用 `AVSpeechSynthesizer` 实现（见 §11）。**[P]**
10. **可移植性总原则**：导航结构、书架过滤器、详情页主操作层级、阅读器 chrome、Aa 面板结构可以「原样借鉴」；Material 的 ripple、Filled Button、底部导航样式、3D 翻页默认值、边缘手势、应用内亮度与全局主题必须按 Apple HIG / Liquid Glass 重做（见 §14）。**[P/S]**

---
## 1. 信息架构
### 1.1 全局结构（当前 iOS 版，按截图与帮助页还原）
```
Google Play Books iOS
├─ Home（Tab 1）
│  ├─ 搜索入口（Search Play Books）+ 头像
│  ├─ Let's find your next read / Shop for books
│  ├─ Pick up where you left off（继续阅读）
│  ├─ Recommended for you（横向封面）
│  └─ New Releases / Top selling / 分类入口
├─ Library（Tab 2）
│  ├─ Books（网格 / 列表；排序、过滤、下载状态）
│  ├─ Shelves（自定义书架；Create new；Unshelved）
│  ├─ Series（系列聚合；部分版本有 Upcoming）
│  └─ 长按多选：Add to shelf / Download / Remove download / Hide
├─ Wishlist（Tab 3）
│  └─ 收藏的电子书 / 有声书 / 漫画
├─ Shop（Tab 4）
│  ├─ Ebooks / Audiobooks / Comics（顶部格式 tab）
│  ├─ Genres / Top selling / Deals / New releases
│  ├─ 书籍详情（Get book 外链购买）
│  └─ 搜索
└─ 头像 / Profile
   ├─ 账号切换
   ├─ Play Books settings（下载、笔记、音频质量、3D 翻页）
   └─ Help & feedback
```

依据：App Store 当前 iPhone 截图（底部四项 + Shop 选中态）[App Store 截图 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/76/68/b5/7668b544-5fbd-da78-bcaa-065cd93cd826/APP_IPHONE_67-0.png/1290x2796bb.png)；Google 设备手册中的 Play Books 页（Navigation: Home; Library; Wishlist; Shop）[Manuals.plus/FUSION5](https://manuals.plus/m/bd3874236adfba93c34b69f0e652545229f5b3079dc51b919219a390cb496de6_optim.pdf)；Flownato 的 Android 流程索引同样列出 Home / Library / Wishlist / Shop [Flownato](https://www.flownato.com/apps/google-play-books)。**[P/S]**

> ⚠️ 版本差异：2020 年前后的资料常写「三 Tab：Home / Library / Shop」，因为 Wishlist 是 2022 年才加入 Android 底部导航的 [Chrome Unboxed](https://chromeunboxed.com/google-play-books-finally-adds-a-wishlist-button-to-its-bottom-navigation/)。当前 iOS 截图与 2026 年材料为四项；不要把旧资料的三 Tab 当作现状。**[S]**
### 1.2 底部导航逐项定义
| Tab | 角色 | 典型内容 | 对 LK v1 的映射 |
|---|---|---|---|
| Home | 个性化发现 / 继续阅读 | 搜索、格式 tab、推荐、新书、最近阅读 | 「首页」：继续阅读 + 推荐 + 榜单 |
| Library | 已拥有的书 | Books / Shelves / Series、过滤、排序、下载 | 「书架」：收藏 + 阅读历史 + 分组 |
| Wishlist | 想买/想读 | 收藏列表；降价提醒属 Google Play 商店侧，Play Books 未必提供 | 并入「书架」的「想看」分组，或独立「收藏」 |
| Shop | 店面 / 发现 | 格式 tab、Genres、榜单、Deals、详情、外链购买 | **省略**；用「发现」承接分类/排行/搜索 |

**为什么 iOS 仍有 Shop**：Google 在 2025-02 获得 Apple Reader App 外部链接例外，iOS 版增加「Get book」按钮，点击后离开 App 到 Google Play 网页完成购买；因此 iOS 可以保留店面浏览与价格展示，但交易不在 App 内。[Google 官方博客](https://blog.google/feed/google-play-books-ios-app/)；[TechCrunch](https://techcrunch.com/2025/02/18/google-play-books-purchases-on-ios-now-skirt-the-app-stores-commission/)；[9to5Google](https://9to5google.com/2025/02/18/google-play-books-ios/)。**[P]**
### 1.3 搜索与设置入口
- **全局搜索**：Home / Shop / Library 顶部都有 `Search Play Books` 搜索框，右侧是头像；点击进入搜索页。iOS 帮助页也把「在 Home 顶部搜索」作为找书方式。[Buy & read ebooks — iPhone & iPad](https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en)。**[P]**
- **Library 内搜索**：同一搜索框会过滤「我的书」，不是全站搜索；搜索范围随当前 tab（Books / Shelves / Series）变化。**[S]**
- **设置入口**：头像 → Play Books settings；常见项包括 `Download only over Wi-Fi`、`Save notes, highlights, and bookmarks`、`Audiobook playback → Audio quality`、`3D effect for page turns`。[离线阅读帮助](https://support.google.com/googleplay/answer/16914689?co=GENIE.Platform%3DiOS&hl=en)；[笔记帮助](https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en)；[有声书帮助](https://support.google.com/googleplay/answer/7572879?co=GENIE.Platform%3DiOS&hl=en)；[HardReset 3D 翻页](https://www.hardreset.info/devices/apps/apps-google-play-books-and-audiobooks/enable-3d-effect-page-turning/)。**[P/S]**
### 1.4 对 LK 的 IA 建议
| Play Books | LK v1 建议 | 理由 |
|---|---|---|
| Home | 首页 | 继续阅读 + 推荐 + 最近更新 |
| Library | 书架 | 收藏、历史、分组；对应站点「书架」 |
| Wishlist | 并入书架「想看」/ 或独立收藏 | LK 无购买，收藏与书架语义接近 |
| Shop | **删除**，改为「发现」 | 无交易；发现页承担分类、排行、搜索 |
| Profile / Settings | 「我的」Tab 或书架右上角入口 | 账号、阅读设置、缓存、关于 |
| 全局搜索 | 发现页顶部 + 书架内搜索 | 全站搜索与本地过滤分开 |

推荐 v1 采用 **4 Tab：首页 / 书架 / 发现 / 我的**，与 Play Books 的四项数量一致，但把 Shop 换成「发现」、Wishlist 换成「我的」。若想更贴近阅读，可把「发现」做成排行榜 + 分类 + 搜索三合一。**[推断]**
### 1.5 导航层级与呈现
- **Tab 内使用独立 `NavigationStack`**：每个 tab 保持自己的返回栈；从书架进入详情再进入阅读器，返回时回到原 tab、原滚动位置。
- **阅读器用全屏呈现**：`fullScreenCover` 或独立 `NavigationStack` + 隐藏 tab bar；退出阅读器时保存进度。
- **搜索用 modal 或 `.searchable`**：全局搜索是临时任务，建议 `.sheet` / `.fullScreenCover`；书架内搜索用 `.searchable`。
- **iPad**：iPadOS 26 的 tab bar 位于顶部，可转换为 sidebar；v1 只做 iPhone 竖屏，iPad 不在范围（与 04/05 票一致）。[Apple HIG Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)。**[P]**
---
## 2. 首页（Home）
### 2.1 布局
> 说明：App Store 当前第 1 张截图是 **Shop 选中态**（第四项蓝色 pill），所以它展示的是店面货架；Home 的独有内容是 `Let's find your next read` 与 `Pick up where you left off`，顶栏/卡片语言与 Shop 共用。下面按 Google 设备手册与 Android 流程还原 Home，并把货架细节放到 §3。
- **顶部**：安全区下方是搜索框（高约 44–48 pt，胶囊圆角，浅灰填充 #F1F3F4 近似），左侧放大镜，占位文字 `Search Play Books`；右侧 28–32 pt 圆形头像。搜索框下是格式 tab（Home 至少 `Ebooks | Audiobooks`；Shop 截图另有 `Comics`），选中项用 2 pt 蓝色下划线（截图估算）。
- **内容区**：纵向滚动，自上而下：
  1. **Hero / 引导**：`Let's find your next read` 大标题 + 副文案 + `Shop for books` 主按钮（Google 设备手册的描述；Android 与 iOS 视觉近似）。[Manuals.plus](https://manuals.plus/m/bd3874236adfba93c34b69f0e652545229f5b3079dc51b919219a390cb496de6_optim.pdf)
  2. **继续阅读**：横向卡片，封面 + 书名 + 作者 + 细进度条/百分比；点击直接回到上次位置。
  3. **Recommended for you**：横向封面卡片；卡片下方两行标题 + 一行作者。
  4. **New Releases / Top selling / 分类**：2 列 Genre 磁贴（蓝色圆角矩形，白字）或横向 carousel；`Genres` 磁贴在 iOS 截图中是 2 列、约 8–10 个。
  5. **底部**：四项 tab bar（Home / Library / Wishlist / Shop），Liquid Glass 悬浮（iOS 26 系统行为）。
- **卡片规格（截图估算）**：封面 2:3；圆角 4–6 pt；封面投影 `y=4, blur=10, opacity≈0.15`；标题 15–17 pt、2 行；作者 12–13 pt、1 行；卡片间距 12–16 pt。
- **空状态**：无推荐时保留搜索 + Genres + `Shop for books` 按钮；不要只显示空白。**[推断]**
### 2.2 交互
- 点击格式 tab：切换 Ebooks / Audiobooks / Comics 内容，保持滚动位置或回到顶部（建议回到顶部）。
- 点击 Genre 磁贴：push 到分类结果页；点击 `查看全部`：push 到完整列表。
- 点击书籍卡片：push 书籍详情；点击「继续阅读」：直接打开阅读器（跳过详情）。
- 下拉刷新：刷新推荐与榜单；滚动时搜索框可收起（iOS 26 `.searchToolbarBehavior(.minimize)`，或系统默认）。
- 头像：打开账号/设置菜单。
- 长按书籍卡片：上下文菜单（预览、加入书架、分享）；iOS 用 `contextMenu` + haptic。**[推断]**
### 2.3 动效
- 格式 tab 下划线：`matchedGeometryEffect`，约 0.2 s easeInOut。
- 卡片按压：缩放 0.97 + 轻微透明度，约 0.15 s；不要 Material ripple。
- 横向 carousel：分页滚动，松手吸附；卡片进入时轻微 fade/translate（可选）。
- 下拉刷新：系统 `refreshable` 的 spinner；不要自绘 Material 圆环。
- 页面 push：iOS 默认 slide；封面→详情可用 zoom transition（iOS 18+ `navigationTransition(.zoom)`）。
### 2.4 适配注意
- **搜索框**：优先用 `.searchable` 或系统 `UISearchBar` 外观，不要手绘 Material 胶囊；iOS 26 搜索可放在 tab bar（`Tab(role: .search)`）或 toolbar。[Apple HIG Search fields](https://developer.apple.com/design/human-interface-guidelines/search-fields)
- **底部 tab bar**：用系统 `TabView`，自动 Liquid Glass；不要给 tab bar 加自定义背景或阴影。滚动时可选用 `.tabBarMinimizeBehavior(.onScrollDown)`，但阅读类 App 建议保持可见（HIG：tab bar 应在各 section 可见）。[HIG Tab bars](https://developer.apple.com/design/human-interface-guidelines/tab-bars)
- **Dynamic Type**：标题、卡片文字必须支持；卡片高度用自适应而非固定，避免大字号截断。
- **中文**：`Search Play Books` → `搜索书名、作者`；`Ebooks/Audiobooks/Comics` → `电子书/有声书/漫画`（若 LK 没有有声书/漫画，可改为 `推荐/排行/分类`）。
- **色彩**：不要把 Google 蓝当品牌色大面积铺；用 LK 的品牌色或系统 accent，仅主按钮/选中态使用。
- **玻璃**：内容卡片、封面、列表行一律不叠玻璃；玻璃只用于 tab bar、导航栏、浮动控制条。
### 2.5 LK 落地要点
- Home 的「继续阅读」应优先于推荐：用户打开 App 的第一目标是接着读。
- 站点有「最近更新」「排行榜」「分类」；建议 Home 用「继续阅读 + 最近更新 + 排行榜」三段，避免照搬 Google 的付费货架。
- 若未登录：显示「登录后同步书架与进度」的轻提示 + 游客可浏览推荐；不要阻塞阅读。
---
## 3. 商店（Shop）
### 3.1 布局
- **顶部**：搜索框 + 头像；格式 tab：`Ebooks | Audiobooks | Comics`。
- **Genres**：2 列蓝色磁贴或横向 chips（iOS 截图）；Android 版是圆角胶囊/圆角矩形。
- **榜单区**：`Top selling`、`Deals`、`New releases`、`Top free` 等；每行是排名数字 + 小封面 + 标题 + 作者 + 评分 + 价格/折扣。
- **推荐区**：`Recommended for you`、编辑精选、月度好书等横向 carousel。
- **底部 tab bar**：Shop 选中时用蓝色 pill/实心图标（iOS 截图第四项蓝色高亮）。
- **书籍详情**：点击任意书进入详情；详情页的 `Get book` 是外链购买。

依据：App Store 当前截图（Shop 选中态的店面）[App Store 截图 1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/76/68/b5/7668b544-5fbd-da78-bcaa-065cd93cd826/APP_IPHONE_67-0.png/1290x2796bb.png)；Flownato Android Shop 截图（eBooks charts、Top selling/Deals/New releases、价格与排名）[Flownato](https://www.flownato.com/apps/google-play-books)；Google Play 商店页的「Topsellers under $10」「Top selling audiobooks」也反映同一货架逻辑 [Play Books](https://play.google.com/books)。**[P/S]**
### 3.2 交互
- 格式 tab 切换：Ebooks / Audiobooks / Comics。
- Genre 磁贴：进入分类列表；榜单「查看全部」：进入完整榜单。
- 点击书籍：详情页；点击价格/`Get book`：弹出「Finish getting your book」说明 sheet，再跳外部浏览器（iOS）。
- 加入 Wishlist：详情页书签图标；Wishlist tab 可查看。
- 下拉刷新；无限滚动加载更多。
### 3.3 动效
- 与 Home 相同的 tab 下划线、卡片按压、carousel 吸附。
- 价格/折扣标签出现时淡入；不要闪烁。
- `Get book` 外链前的 sheet 用系统 `.sheet`（medium detent）+ `SafariView` 或 `openURL`；系统会显示「即将离开 App」警告。
### 3.4 适配注意
- **不要做 App 内购买**：LK 没有交易；如果未来要放购买，必须遵循 Apple Reader App 外部链接例外，并显示系统警告。
- **不要照搬价格 UI**：中文阅读 App 的用户对「轻币」更熟悉；若只展示章节价格，应在阅读器/目录中处理，不要做商店。
- **榜单数字**：用等宽数字（`.monospacedDigit()`），排名变化不要用夸张动画。
- **空状态**：分类无结果时显示「暂无作品」+ 返回分类；不要空白页。
### 3.5 对 LK 的结论

**v1 省略 Shop Tab**。理由：
1. LK 没有站内购买，只有轻币章节解锁；做商店会引入 Apple IAP/外部链接合规问题（见 06 票）。
2. 站点内容通过 Web BFF 获取，书籍详情/目录/阅读器已能覆盖核心路径。
3. 用「发现」页承担分类、排行、搜索，保留发现能力但不做交易。

如果未来要做「发现」页，可借用 Shop 的「格式 tab + Genres + 榜单」骨架，把价格换成「状态/字数/更新时间」，把 `Get book` 换成「加入书架」。

---
## 4. 搜索（Search）
### 4.1 布局
- **入口**：Home / Shop / Library 顶部搜索框；点击后进入搜索页（或 `.searchable` 激活）。
- **搜索页顶部**：搜索框 + `Cancel`；下方是：
  1. **Recent searches**：最近搜索词，带删除按钮 / Clear all。
  2. **Trending / 热门搜索**：chips 或列表。
  3. **结果列表**：按类型分组（书籍 / 作者 / 系列 / 标签）；每行封面 40×60、标题、作者、评分/状态、匹配高亮。
- **结果为空**：`没有找到「xxx」` + 建议（检查拼写、换关键词、去分类浏览）。
- **Library 内搜索**：只过滤当前书架/书架分组，显示「在书架中搜索」占位；无结果时提示「去全站搜索」。

依据：Google Play Books 的搜索流在 Flownato 中有 Home → Search → Search results 的完整流程 [Flownato](https://www.flownato.com/apps/google-play-books)；iOS 帮助页说明可在 Home 顶部搜索 [Buy & read ebooks](https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en)。**[P/S]**
### 4.2 交互
- 输入防抖 250–300 ms；中文输入法组合期不要发请求。
- 提交后显示结果；点击结果 → 书籍详情；点击作者 → 作者页/筛选结果。
- 搜索历史本地保存（最多 10–20 条）；可单条删除/全部清空。
- 下拉刷新不必要；结果分页/无限滚动。
- 搜索范围切换：全部 / 书名 / 作者 / 标签（chips 或 segmented）。
- 取消：回到原页面并保留原滚动位置。
### 4.3 动效
- 搜索框聚焦：键盘弹出 + 搜索框上移，系统动画。
- 结果更新：crossfade 0.15–0.2 s；不要整页 loading。
- 清空按钮：淡入；历史删除：左滑/按钮，带 haptic。
### 4.4 适配注意
- 用 `.searchable` + `searchSuggestions` + `ContentUnavailableView.search`，不要自绘 Material 搜索栏。
- 键盘 avoidance：结果列表用 `safeAreaInset`/系统行为；不要遮住最后一行。
- 中文分词/拼音：站点搜索接口可能只支持关键词；客户端不要假装支持拼音，除非 BFF 支持。
- 搜索结果高亮：用 `AttributedString`，注意不要破坏中文断行。
---
## 5. 书架 / 图书馆（Library）
### 5.1 布局

**顶栏**：搜索框 + 头像；下方是三个页签 `Books | Shelves | Series`，选中项蓝色文字 + 2 pt 下划线（iPad 截图三项齐全；iPhone 截图可见 Books / Shelves）。

**Books 页签**
- 默认网格：3 列（iPhone；按 Android 版与常见 iOS 书架推断，官方截图未展示 Books 网格），封面 2:3，圆角 4–6 pt，轻投影；封面下方标题 2 行、作者 1 行；封面底部叠一条 2–3 pt 进度条 + 百分比。
- 列表模式：小封面 44×66、标题、作者、进度、下载状态、更多按钮。
- 工具：右上角「视图切换（网格/列表）」+「排序/筛选」；顶部可能有筛选 chips（All / Unfinished / Finished / Downloaded 或按类型/作者/进度）。
- 下载状态：未下载显示云/下载箭头；下载中显示进度环；已下载显示「Downloaded」图标（对勾）。[离线阅读帮助](https://support.google.com/googleplay/answer/16914689?co=GENIE.Platform%3DiOS&hl=en)

**Shelves 页签**
- 每行一张白色圆角卡片（约 84–88 pt 高，16–20 pt 圆角，轻阴影）：左侧是叠放的封面缩略图（前封面 + 后面错位的第二张），中间是书架名（20–22 pt）+ `6 books`（14–15 pt 灰色），右侧 chevron。
- 底部右下角 `Create new` 胶囊按钮（浅蓝底、蓝色铅笔 + 文字），约 44–48 pt 高。
- 系统书架：`Unshelved`（未分组）始终存在；长按书架可重命名/删除；进入书架后有 `Add books`。
- 依据：App Store iPad 截图 2（Books/Shelves/Series、卡片、Create new）[App Store 截图 iPad-2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1b/bf/c4/1bbfc47d-6a66-67e9-9f96-cf787b6dc3ed/APP_IPAD_PRO_3GEN_129-2.png/2048x2732bb.png)；Google 帮助页 iOS 的「Library > Shelves > Create new」「Add to shelf」[Organize & sort books](https://support.google.com/googleplay/answer/9402600?co=GENIE.Platform%3DiOS&hl=en)。**[P]**

**Series 页签**
- 按系列聚合，显示系列名、册数、已读/未读；点击进入系列详情，按卷顺序排列；可能有 `Upcoming`（预购/即将出版）。
- LK 没有系列模型；v1 不做（可用「同一书籍的其他版本」替代）。**[推断]**
### 5.2 交互
- 点击书籍：默认打开阅读器（已下载/已购买）；也可先进入详情（设置项）。Play Books 的帮助页说「Select your ebook」后直接打开阅读 [Buy & read ebooks](https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en)。
- 长按书籍：上下文菜单 `Add to shelf` / `Download` / `Remove download` / `Hide book` / `Delete from library`；iOS 用 `contextMenu` + haptic。
- 多选：长按进入选择模式，可批量加入书架、下载、移除下载、隐藏/删除。
- 排序：Recent / Title / Author（HardReset iOS 说明「Sort by」在书架内；Android 帮助列出的排序项为 recent/title/author）[HardReset](https://www.hardreset.info/devices/apps/apps-google-play-books-and-audiobooks/organize-books-in-bookshelves/)；[Android 帮助](https://support.google.com/googleplay/answer/9402600?co=GENIE.Platform%3DAndroid&hl=en)。
- 过滤：按 genre / author / progress（iOS 帮助明确支持）；Android 还支持 format/age/family library，iOS 是否全量以真机为准。[Organize & sort books](https://support.google.com/googleplay/answer/9402600?co=GENIE.Platform%3DiOS&hl=en)
- 下拉刷新：重新同步书架与封面。
- 网格/列表切换：工具栏按钮；Android 帮助明确有 List/Grid view，iOS 社区也有「List / Large Grid View」说法 [Android 帮助](https://support.google.com/googleplay/answer/9402600?co=GENIE.Platform%3DAndroid&hl=en)；[Google Play 社区](https://support.google.com/googleplay/thread/432152136/book-covers?hl=en)。**[P/S]**
### 5.3 动效
- 网格/列表切换：`matchedGeometryEffect` 或 crossfade，0.2–0.25 s。
- 卡片按压：scale 0.97 + 0.15 s；长按进入多选时轻微放大 + haptic。
- 书架卡片进入：淡入 + 上移 8 pt，错峰 20–30 ms（可选）。
- 下载进度：线性/环形进度，不要旋转 Material spinner。
- 删除/隐藏：系统 `confirmationDialog`，行移除用 `withAnimation(.easeInOut(duration:0.2))`。
### 5.4 适配注意
- **内容层不用玻璃**：书架网格、卡片、列表行都是内容，使用系统背景/白色卡片；玻璃只用于 tab bar/导航栏/浮动按钮。
- **网格列数**：iPhone 竖屏 3 列；大字号/iPhone SE 可降到 2 列；用 `GridItem(.adaptive(minimum: 96–104))`。
- **封面比例**：统一 2:3，`aspectRatio(2/3, contentMode: .fill)` + `clipShape`；不要因封面原图比例不同而跳动。
- **下载状态**：用图标 + 文案，不只靠颜色（HIG Accessibility：不要只用颜色传达信息）。[HIG Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
- **空状态**：见 §5.5。
- **动态字体**：标题 2 行→3 行自适应；列表行高度自适应；不要固定 44 pt 行高。
- **中文书名**：2 行后截断，保留完整书名在详情页；作者 1 行。
### 5.5 空状态与下载状态（重点）
| 状态 | 触发 | 建议 UI | 文案（中文） |
|---|---|---|---|
| 空书架 | 登录后无收藏 | 居中插图（书堆/书架）+ 主按钮 + 次按钮 | `书架还是空的` / `去发现好书` / `导入本地文件` |
| 空分组 | 分组内无书 | 同上，缩小版 | `这个分组还没有书` / `添加书籍` |
| 搜索无结果 | 书架内搜索 | `ContentUnavailableView.search` | `没有找到相关书籍` / `试试其他关键词` |
| 未下载 | 云端书籍 | 封面右下角下载箭头/云图标 | 点击下载；显示进度 |
| 下载中 | 正在缓存 | 进度环 + 百分比 | `正在下载…` |
| 已下载 | 本地可用 | 对勾/`已下载` 图标 | 长按可 `移除下载` |
| 下载失败 | 网络/存储 | 红色感叹号 + `重试` | `下载失败，请检查网络` |
| 同步中 | 登录/刷新 | 顶部细进度条或 skeleton | 不要全屏 loading |
| 游客态 | 未登录 | 书架本地可用 + 登录提示 | `登录后跨设备同步书架与进度` |
> 说明：Google 未公开空状态截图；以上为 LK 的设计建议（推断），不是 Play Books 事实。下载图标/`Downloaded` 状态有官方文字依据 [离线阅读帮助](https://support.google.com/googleplay/answer/16914689?co=GENIE.Platform%3DiOS&hl=en)。
---
## 6. 书籍详情（Book Detail）
### 6.1 布局
- **顶部导航**：`< Library` 返回（chevron + 上一级标题）、右侧 `书签` 与 `分享` 图标（App Store 截图为书签 + 分享；无「更多」）。[App Store 截图 iPad-3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1b/bf/c4/1bbfc47d-6a66-67e9-9f96-cf787b6dc3ed/APP_IPAD_PRO_3GEN_129-2.png/2048x2732bb.png)
- **头部**：
  - 左：封面 2:3（约 96×144 pt iPhone；iPad 截图约 140×210 px/2 = 70×105 pt），圆角 4–6 pt，投影。
  - 右：标题（22–24 pt，2–3 行）、作者（15–16 pt，蓝色/可点）、元数据 `eBook · 496 pages`（13–14 pt 灰色）。
  - Family Library / 其他徽章：浮动小卡（白底、圆角 16–20、蓝色 house/heart 图标）。
- **评分区**：`Ratings and reviews` 标题 + chevron；大号 `4.7`（约 36–40 pt）+ 星级 + `926 ratings`；5→1 分布条（蓝色填充、灰色轨道）。
- **简介**：3–4 行折叠 + `More`/`展开`；标签 chips（题材/状态）。
- **书籍信息**：作者、出版社、出版日期、页数、语言、ISBN 等（可折叠）。
- **相关书籍**：`喜欢这本书的人也喜欢` 横向 carousel；Google Play 网页版在书页底部列相关书名/作者/分类/价格 [Google Play 图书页示例](https://play.google.com/store/books/details/Chinua_Achebe_Arrow_of_God?id=CegZDQAAQBAJ)。**[P/S]**
- **底部 sheet**：Family Library 解释（标题、正文、`Got it` 描边胶囊、`Learn more` 蓝色填充胶囊；圆角约 24–28 pt）。[App Store 截图 iPad-3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1b/bf/c4/1bbfc47d-6a66-67e9-9f96-cf787b6dc3ed/APP_IPAD_PRO_3GEN_129-2.png/2048x2732bb.png)
### 6.2 交互
- 返回：回到来源页（Library / Home / Shop），保留滚动位置。
- 书签：加入/移出 Wishlist；带轻量 toast/haptic。
- 分享：系统 Share Sheet（链接/文本）。
- 封面：点击可全屏查看封面（可选）。
- 评分：点击 `Ratings and reviews` 进入全部评论/评分分布。
- 简介：`展开/收起`；标签可点击 → 分类结果。
- 目录：显示前 3–5 章 + `查看全部`；点击章节 → 阅读器跳到该章。
- 相关书籍：点击 → 另一本书详情；横向滚动。
- 主按钮：见 §6.5。
### 6.3 动效
- 从书架/搜索结果进入详情：封面 zoom transition（iOS 18+ `navigationTransition(.zoom)`），约 0.3 s；没有封面来源时用默认 push。
- Family Library sheet：系统 `.sheet` + medium detent；背景 dim。
- 简介展开：`withAnimation(.easeInOut(duration:0.2))`；箭头旋转 90°。
- 评分条：进入时从 0 增长到目标值（可选，0.4 s；Reduce Motion 时直接显示）。
- 书签切换：图标 bounce 0.2 s + `sensoryFeedback(.selection)`。
### 6.4 适配注意
- 用 `NavigationStack` + `.toolbar`；返回按钮用系统 chevron，不要自绘 Material 返回箭头。
- 主 CTA 只能有一个 primary；`Read/Continue` 用 `.borderedProminent` 或 `.glassProminent`；`Sample`/`加入书架` 用 `.bordered`/`.glass`。
- 封面不要用玻璃背景；封面本身是内容。
- 动态字体：标题最多 3 行，作者 1 行，元数据可换行；评分大数字用 `.monospacedDigit()`。
- 中文文案：`Ratings and reviews` → `评分与评论`；`eBook · 496 pages` → `电子书 · 496 页`；`Eligible for Family Library` → `支持家庭共享`（LK 可删）。
- 若书籍未上架/已下架：显示 `内容不可用` + 返回；不要空白。
### 6.5 主操作按钮层级（关键）
| 书籍状态 | 主按钮（Primary） | 次按钮（Secondary） | 第三级 |
|---|---|---|---|
| 未加入书架、免费/可读 | `开始阅读` | `加入书架` | `试读`（如有） |
| 已加入书架、未读 | `开始阅读` | `移出书架`（菜单） | `查看目录` |
| 在读 | `继续阅读`（显示章节/百分比） | `查看目录` | `加入书架`（若未收藏） |
| 已读完 | `重新阅读` | `查看目录` | `写书评`（可选） |
| 锁定章节/需轻币 | `解锁本章` / `查看目录` | `加入书架` | `举报` |
| 商店未购买（Google 式） | `Get book`（外链） | `Sample` | `Add to wishlist` |
> Google 的 iOS 详情页截图中主 CTA 被 Family Library sheet 遮挡，无法直接确认按钮文案与位置；上表综合 Google Play 网页版「Read sample / Buy / Add to wishlist」与 Android 版「Free Sample / Buy / Add to Library」推断 [Google Play 图书页](https://play.google.com/store/books/details/Chinua_Achebe_Arrow_of_God?id=CegZDQAAQBAJ)；[DAISY](https://daisy.org/guidance/info-help/guidance-training/reading-systems/google-play-books-app-overview/)。**[S/推断]**
---
## 7. 阅读器（Reader）
### 7.1 布局
- **全屏**：无 tab bar；状态栏可隐藏/半透明；内容从安全区下方开始，底部留出 home indicator 安全区。
- **顶部 chrome（默认隐藏）**：左侧返回 chevron；中间书名（单行截断，或章节名）；右侧一组图标：搜索（放大镜）、Aa（Display settings）、书签、笔记、分享、更多（`...`）。App Store 第 6 张截图的顶部右侧可见搜索、Aa、书签、笔记、分享、更多一组图标。[App Store 截图 iPad-6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/58/a5/3e/58a53e3b-69ba-a649-a39b-321db8afaebc/APP_IPAD_PRO_3GEN_129-5.png/2048x2732bb.png)
- **底部 chrome（默认隐藏）**：进度滑杆（全宽，左右留 16–20 pt）；下方/上方页码与本章剩余时间，如 `12-13 / 233`、`27.8 min left in chapter`（iPad 双页截图；iPhone 为单页页码 + 全书百分比）。Google 社区确认 iOS 底部显示页码 + 全书百分比，点击该信息可展开「本章剩余页数」。[Google Play 社区](https://support.google.com/googleplay/thread/279124807/is-there-a-setting-that-will-show-me-how-many-pages-are-left-in-the-chapter-i%E2%80%99m-reading?hl=en)
- **正文**：单页（iPhone 竖屏）；iPad 横屏双页；页边距约 20–28 pt（iPhone），行高 1.6–2.0；中文首行缩进 2 字符（站点正文已含 U+3000，避免重复缩进）。
- **页码**：底部居中；`12 / 233` 或 `12-13 / 233`；可点击展开本章剩余；不要用固定页码做进度锚点（重排后会变）。
### 7.2 交互
- **点按**：
  - 中间 40–50%：显示/隐藏 chrome（再点隐藏）。
  - 左边缘 25–30%：上一页；右边缘 25–30%：下一页；避开系统边缘返回手势区（左右各 ≥20 pt 不响应翻页）。Google 官方只明确「swipe / slider」，点边缘翻页见第三方指南与 Android 文档 [DAISY](https://daisy.org/guidance/info-help/guidance-training/reading-systems/google-play-books-app-overview/)；[Tecnobits](https://tecnobits.com/en/how-can-I-read-a-book-on-google-play-books/)；[Dummies](https://www.dummies.com/article/technology/electronics/tablets-e-readers/android-tablets/how-to-use-google-play-books-on-your-android-tablet-151173/)。**[P/S]**
- **滑动**：左右滑动翻页；拖动时页面跟手，松手按速度/位移决定翻页或回弹。
- **进度滑杆**：拖动时显示页码预览；松手跳转；滑杆轨道高度 ≥ 44 pt（HIG 触控目标），thumb 视觉 ≥ 28 pt。
- **捏合**：双指张开/捏合改变字号（Google 官方 iOS 帮助明确支持 pinch open to zoom）[Change an ebook's font size](https://support.google.com/googleplay/answer/9755756?co=GENIE.Platform%3DiOS&hl=en)。
- **3D 翻页**：设置中可开关 `3D effect for page turns`（iOS）[HardReset](https://www.hardreset.info/devices/apps/apps-google-play-books-and-audiobooks/enable-3d-effect-page-turning/)；关闭后用普通滑动/淡入。
- **跨章**：在章末继续滑动 → 自动加载下一章；章首反向 → 上一章；显示「下一章：xxx」轻提示。
- **点击链接/脚注**：正文内链接可点；外部链接用 `openURL`；脚注弹出小 sheet。
- **屏幕常亮**：阅读时 `UIApplication.shared.isIdleTimerDisabled = true`；退出恢复。
- **音量键翻页**：Android 版支持；iOS 未在官方帮助中确认，v1 不做（可用辅助功能/快捷指令替代）。
### 7.3 动效
- **翻页**：默认横向滑动 0.25–0.35 s，`easeInOut`；3D 效果可做 0.35–0.45 s 的页角卷曲/阴影；Reduce Motion 时改为 crossfade 0.15 s 或无动画。
- **Chrome**：淡入/淡出 0.15–0.2 s；顶部从上方 4 pt 滑入，底部从下方 4 pt 滑入（可选）。
- **进度滑杆**：拖动时实时更新页码；松手后轻微 spring（response 0.25, damping 0.9）。
- **章节切换**：章末卡片滑入 0.25 s；不要整页闪白。
- **高亮**：选中后颜色填充 0.15 s；笔记图标出现 0.2 s。
- **设置面板**：系统 sheet 弹簧（response 0.35–0.4, damping 0.86）；字体大小变化即时预览，不要每拖一次重建整章（用 debounce/预排版）。
### 7.4 适配注意
- **状态栏/安全区**：顶部刘海/灵动岛、底部 home indicator 必须留白；chrome 用 `safeAreaInset` 或 overlay + `ignoresSafeArea` 组合，避免正文被遮挡。
- **边缘手势冲突**：不要拦截屏幕最左侧/最右侧 20 pt 的 `interactivePopGestureRecognizer`；阅读器全屏时若隐藏导航栏，提供明确的返回按钮/下滑关闭。HIG：自定义手势必须可发现、不能是唯一方式，且避免与系统手势冲突。[HIG Gestures](https://developer.apple.com/design/human-interface-guidelines/gestures)
- **Dynamic Type**：正文默认不跟随系统字号（阅读器有独立字号），但 chrome/目录/设置必须支持 Dynamic Type；提供「跟随系统字号」开关可选。
- **VoiceOver**：每页正文用可访问文本容器；翻页后焦点回到正文开头；按钮 label 中文；进度滑杆 `accessibilityValue` 读「第 12 页，共 233 页，5%」。
- **Reduce Motion**：关闭 3D 翻页、缩放、弹簧；保留淡入淡出。
- **深色/OLED**：纯黑背景在 OLED 上省电但可能「smearing」；建议深灰 #121212 而非纯黑（Google 深色主题也是深灰）[9to5Google 2019](https://9to5google.com/2019/10/03/play-books-dark-theme/)。
- **亮度**：iOS 不允许 App 静默改系统亮度（`UIScreen.main.brightness` 可读写但不建议/可能被拒）；用阅读器内 dimming overlay 模拟「应用内亮度」，并提示系统亮度仍生效。**[推断]**
- **音频**：TTS/有声书需 `AVAudioSession` `.playback` + 后台音频能力；锁屏控制用 `MPNowPlayingInfoCenter`/`MPRemoteCommandCenter`。
- **内存**：长章节预分页/懒加载；翻页时不要保留全部页面视图（与 05 票一致）。
### 7.5 阅读进度与页码策略（LK 必须做对）
- Play Books 的页码是「排版页码」，会随字号/行距/屏幕变化；Google 帮助明确说同一页号可能出现多次、页数可能与详情页不同 [Fix missing page numbers](https://support.google.com/googleplay/answer/3238095?co=GENIE.Platform%3DAndroid&hl=en)。**[P]**
- 因此 LK 的持久进度必须用 **章节 + 文本偏移/百分比**（05 票的 `absolute_text_offset`），页码只用于展示。
- UI 建议同时显示：
  - `第 12 / 233 页`（当前排版页）
  - `全书 5%`
  - `本章剩余 8 页 · 约 6 分钟`（点击页码展开）
- 换字号/行距后：保持文本锚点，重新分页，页码可能变化；不要用页码恢复进度。
- 章节内进度条：细线 + 圆点；拖动时预览「第 x 页 / 本章 42%」。
### 7.6 阅读模式与翻页容器
| 模式 | Play Books | LK v1 建议 |
|---|---|---|
| Flowing text（可重排） | 大多数电子书；字体/字号/行距可调 | ✅ 默认；CoreText 分页（05 票） |
| Original pages（固定版式） | 部分 PDF/漫画/教科书；缩放、tap to scroll | ❌ v1 不做（站点是 HTML 正文） |
| 单页/双页 | iPhone 单页；iPad 横屏双页 | iPhone 单页；横屏 v2 |
| 翻页容器 | 横向滑动 + 可选 3D；skim filmstrip | `UIPageViewController(.scroll)` 或自定义 pager；点击左右 + 滑动 |
| 滚动模式 | 部分书支持垂直滚动 | 可选 v1.1；与分页共用锚点 |
---
## 8. 阅读设置（Aa / Display settings）
### 8.1 布局
- **入口**：阅读器顶部 `Aa` 图标（Google iOS 帮助称 `Display settings`；Android 称 `Display options`）。
- **容器**：底部 sheet（iPhone 中 detent / 大 detent；iPad 可用 popover），圆角 24–28 pt，顶部 grabber。
- **分组**：`Text` / `Tone` 两个 tab（iOS 官方命名）。
- **Text**：
  - 字体样式：字体列表（系统字体 + 书籍可用字体）。
  - 字号：`A-` / 滑块 / `A+`；也可在正文捏合。
  - 行距：`减小行距` / `增大行距`（图标 + 分段）。
  - 对齐：`Default / Left / Justify`。
  - （Android 版）页面布局：Auto / 1 page / 2 page；iOS 是否提供以真机为准。
- **Tone**：
  - 亮度滑杆（应用内）。
  - 配色：`Light / Dark / Sepia`（iOS 顺序可能为 Light/Dark/Sepia）。
  - `Night Light` 开关（按时间自动暖色）。
- **底部**：`Reset` / `完成`（可选）。
- 依据：Google iOS 帮助页逐项列出上述 Text/Tone 控件 [Change an ebook's font size, color, & more — iPhone & iPad](https://support.google.com/googleplay/answer/9755756?co=GENIE.Platform%3DiOS&hl=en)。**[P]**
### 8.2 交互
- 打开面板：阅读器暂停翻页手势？不暂停，但面板覆盖区域外的点击关闭。
- 字号/行距/对齐：即时预览；拖动时正文实时重排（debounce 100–150 ms）；松手后持久化。
- 字体：点击字体行 → 列表/菜单；选中后立即应用。
- 主题：点击 Light/Dark/Sepia 立即切换；Night Light 独立开关。
- 亮度：拖动滑杆实时改变 overlay 透明度；不要改系统亮度。
- 关闭：下滑 sheet 或点 `完成`；设置按用户/书保存。
- 重置：`Reset` 恢复默认（字号 18、行高 2.0、主题 white、对齐 justify）。
- 与站点同步：`save-my-reader-settings-v1`（05 票）。
### 8.3 动效
- Sheet 弹出：系统 spring；背景 dim 0.2 s。
- Text/Tone 切换：内容 crossfade 0.15 s；tab 下划线 matchedGeometry 0.2 s。
- 字号变化：正文重排不要闪烁；用 `UIView` 动画/透明度过渡掩盖。
- 主题切换：背景/文字颜色 0.2 s easeInOut；不要瞬间闪白。
- 亮度：跟手，无动画。
### 8.4 适配注意
- **不要做全局主题设置**：HIG 明确建议 App 不要提供独立外观模式，应跟随系统 Dark Mode；阅读器主题是「内容呈现」，可独立，但 App chrome 必须跟随系统。[HIG Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode)
- **中文正文字体**：Literata 不含 CJK，不能直接用于中文；建议 `PingFang SC`（黑体）与 `Songti SC`/`Source Han Serif`（宋体）二选一，或使用站点提供的字体。Google Play Books 的 Literata 是拉丁文默认字体 [9to5Google 2015](https://9to5google.com/2015/05/18/google-play-books-default-font-replace-droid-serif/)。
- **字号范围**：建议 14–24 pt（与站点 `fontSize=18` 默认一致，见 05 票）；步进 1 pt；滑块 + A-/A+ 双入口。
- **行高**：1.5–2.2；站点默认 2.0；中文建议 1.8–2.0。
- **对齐**：中文正文默认两端对齐；英文可选左对齐；避免强制两端对齐造成大字距。
- **Night Light**：不要伪造系统 Night Shift；用暖色 overlay 或主题变体，并在设置中说明。
- **亮度**：若使用 `UIScreen.main.brightness`，需在离开阅读器时恢复原值；更推荐 overlay。
- **Dynamic Type**：面板本身的文字跟随系统；正文滑块独立。
---
## 9. 目录 / 书签 / 笔记（Contents）
### 9.1 布局
- **入口**：阅读器底部 `Contents`（Google iOS 帮助说「At the bottom, tap Contents」）[Buy & read ebooks](https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en)。
- **容器**：底部 sheet，约 70–90% 高度；顶部 grabber；标题 `Contents`。
- **顶部信息**：小封面 + 书名 + 作者（Android Police 2018 的 TOC 截图描述；iOS 可能类似）。
- **三个 tab**：`Chapters` / `Bookmarks` / `Notes`（或 `目录 / 书签 / 笔记`）。
- **Chapters**：章节列表（卷 → 章），当前章高亮 + 当前页/百分比；章节右侧页码；点击跳转。
- **Bookmarks**：书签列表（章节名 + 页码 + 摘录/时间）；左滑删除；点击跳转。
- **Notes**：笔记/高亮列表（颜色条 + 摘录 + 笔记文本 + 页码）；点击跳转；可编辑/删除。
- 依据：Android Police 2018 对 Contents 的描述（封面/书名/作者、Chapters/Bookmarks/Notes、当前章高亮）[Android Police](https://www.androidpolice.com/2018/01/20/play-books-v4-prepares-to-launch-audiobooks-support-for-casting-and-android-auto-apk-teardown/)；Google iOS 帮助说「tap Notes」查看全部笔记 [Add bookmarks, notes & highlights](https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en)。**[P/S]**
### 9.2 交互
- 打开时默认 `Chapters`；当前章自动滚动到可视区域。
- 点击章节：关闭 sheet 并跳转；若章节未解锁/需轻币，显示锁图标 + 价格/提示。
- 书签：点击书签行跳转；左滑删除；长按可编辑标签（可选）。
- 笔记：点击跳转并高亮；点击编辑 → 笔记编辑器；删除需确认。
- 搜索：可在 Contents 顶部加搜索框，过滤章节/笔记（Google 可能在阅读器顶部搜索，不在此面板）。
- 下拉关闭：系统 sheet 行为。
### 9.3 动效
- Sheet 弹出：系统 spring；tab 切换 crossfade 0.15 s。
- 当前章高亮：淡入 0.2 s；列表滚动到当前章用 `scrollTo` 无动画（首次打开）。
- 删除：行移除 0.2 s；undo toast 可选。
### 9.4 适配注意
- 用系统 `.sheet` + `.presentationDetents([.medium, .large])` + `.presentationGrabber(.visible)`；HIG 建议支持滑动关闭与 grabber。[HIG Sheets](https://developer.apple.com/design/human-interface-guidelines/sheets)
- 目录层级：LK 是 Book → Volume → Chapter，用 `DisclosureGroup` 或分节；默认展开当前卷。
- 当前章高亮 + 锁图标 + 已读/未读状态；不要只用颜色。
- 笔记列表空状态：`还没有笔记` + `在正文中长按选词添加`。
- 书签空状态：`还没有书签` + `点击右上角书签图标添加`。
---
## 10. 划词、笔记与搜索
### 10.1 布局
- **触发**：长按正文单词/句子 → 选中（蓝色 selection handles）→ 弹出菜单。
- **菜单**（App Store 第 6 张截图）：白色圆角 popover，顶部 4 个颜色圆点（黄、橙红、绿、青蓝），下面是 `Add note`、`Translate`、`Copy`、`Search` 四行，每行左图标右文字。[App Store 截图 iPad-6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/58/a5/3e/58a53e3b-69ba-a649-a39b-321db8afaebc/APP_IPAD_PRO_3GEN_129-5.png/2048x2732bb.png)
- **笔记编辑器**：底部 sheet/alert，显示摘录 + 文本框 + `保存`/`取消`；可删除。
- **高亮**：选中后点颜色 → 立即高亮；点击已有高亮 → 菜单（改色/添加笔记/删除）。
- **搜索**：顶部 magnifier → 搜索页；结果列表（章节 + 摘录 + 页码）；点击跳转并高亮。
- 依据：Google iOS 帮助页明确长按选词、蓝色滑杆、`Add note`、`Translate`、`Search`、`Notes` 列表 [Add bookmarks, notes & highlights — iPhone & iPad](https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en)。**[P]**
### 10.2 交互
- 长按：选中单词；拖动蓝色手柄扩展；菜单出现。
- 点颜色：高亮；菜单切换为「改色/笔记/删除」。
- `Add note`：打开编辑器；保存后高亮 + 笔记图标。
- `Translate`：系统翻译/Google 翻译；`Copy`：系统剪贴板；`Search`：书内搜索或网页搜索（Google 提供「in the book or on the web」选择）。
- 点击高亮：打开菜单；编辑/删除。
- 书内搜索：输入 → 结果列表 → 点击跳转；高亮所有匹配；上一个/下一个。
- 笔记列表：Contents → Notes；点击跳转；左滑删除。
### 10.3 动效
- 选中：系统 selection handles；菜单从选择位置弹出（`UIEditMenuInteraction`）。
- 高亮：颜色填充 0.15 s；笔记图标 scale 0.2 s。
- 搜索跳转：页面 crossfade 0.2 s + 高亮脉冲 1 次（0.6 s）。
- 笔记保存：轻 toast + haptic。
### 10.4 适配注意
- **用系统文本选择**：`UITextView`/TextKit 2 的 `selectable` + `UIEditMenuInteraction`；不要自绘 selection handles。HIG 手势：自定义菜单必须可发现、可替代。
- **菜单项**：iOS 原生 `UIMenu` 优先级：复制、查询、翻译、分享；自定义「高亮颜色」可放第一组；`Add note` 自定义。
- **颜色**：4 色高亮要保证对比度；不要只用颜色区分笔记类型，加图标/下划线。
- **中文分词**：长按选择中文词时用系统分词；不要强行按字选。
- **段评**：LK 的段评是「段落级」而不是「划词级」；v1 建议在段落末尾放评论气泡，点击打开只读段评；不要做划词评论（避免与系统选择冲突）。
- **搜索**：书内搜索需要索引；长章节可用 `String.range`/`localizedStandardContains` 或预建倒排索引；结果高亮用 `AttributedString`。
---
## 11. 有声书 / TTS
### 11.1 布局
- **有声书播放器**（Google）：
  - 顶部：返回/收起、书名、更多。
  - 中部：大封面 + 书名 + 作者 + 章节名。
  - 进度：可拖动时间轴 + 当前/总时长。
  - 控制：后退 15/30 s、播放/暂停、前进 15/30 s；播放速度（0.5–3x）；睡眠定时（分钟/本章结束）；书签；章节列表；随书 PDF。
  - 底部：`Chapters` / `Bookmarks` / `More`。
- **TTS**（Google iOS）：没有独立 TTS 播放器；打开 VoiceOver 后由系统朗读。App Store 描述中的「listen to books aloud」属于儿童阅读工具（英文限定），不是通用 TTS。[Hear books read out loud — iPhone & iPad](https://support.google.com/googleplay/answer/11938821?co=GENIE.Platform%3DiOS&hl=en-GB)
- 依据：App Store 描述列出「可调播放速度、睡眠定时、书签、CarPlay、Siri」[App Store](https://apps.apple.com/us/app/google-play-books/id400989007)；Google 帮助页列书签/音频质量/随书 PDF [Audiobooks — iPhone & iPad](https://support.google.com/googleplay/answer/7572879?co=GENIE.Platform%3DiOS&hl=en)；2018 年更新说明列出 Smart Resume、睡眠定时、0.5–3x、CarPlay [iDownloadBlog](https://www.idownloadblog.com/2018/01/24/google-play-store-audiobooks/)；[9to5Google](https://9to5google.com/2018/03/29/google-play-books-audiobooks-update/)。**[P/S]**
### 11.2 交互
- 播放/暂停：点击中央大按钮；耳机/锁屏/车机远程控制。
- 快进/快退：15/30 s；长按可加速（可选）。
- 速度：0.5x、0.75x、1x、1.25x、1.5x、1.75x、2x、2.5x、3x（Google 2018 后支持 0.5–3x）。
- 睡眠定时：5/10/15/30/60 分钟或「本章结束」。
- 书签：顶部书签按钮；`Contents > Bookmarks` 删除。
- 章节：章节列表，显示真实章节名（不是 track 1/2）[App Store 描述]。
- Smart Resume：暂停后从句子开头继续（Google 2018）。
- 随书 PDF：`More > Open accompanying PDF`。
- 音频质量：标准/高质量（设置）。
- CarPlay：支持（App Store 描述；需 CarPlay entitlement）。
### 11.3 动效
- 播放器展开/收起：从底部 mini player 展开为全屏，`matchedGeometryEffect`/系统 sheet 0.3 s。
- 播放/暂停：图标切换 0.15 s；封面轻微 scale 1.02（可选）。
- 睡眠定时/速度菜单：系统 menu/sheet。
- 进度条：拖动跟手；播放时平滑推进，不要跳秒。
### 11.4 适配注意
- **v1 范围**：站点没有音频资源；TTS 可作为「朗读」实验功能，默认关闭；有声书不做（无数据）。
- **TTS 实现**：`AVSpeechSynthesizer` + `AVAudioSession` `.playback` + 后台音频；按段落朗读，当前段落高亮；语速 0.5–2x；中文语音 `zh-CN`/`zh-TW`；锁屏控制。
- **VoiceOver 冲突**：TTS 播放时若 VoiceOver 开启，避免双朗读；提供「使用系统 VoiceOver」开关。
- **CarPlay**：v1 不做；若未来做，需要 CarPlay Audio entitlement 与 `CPTemplate`。
- **Now Playing**：封面、书名、作者、章节、时长、进度；`MPRemoteCommandCenter` 处理 play/pause/skip。
- **HIG**：音频 App 要处理打断（电话/Siri）、路由变化（耳机拔出）、后台播放；用系统媒体控制。
---
## 12. 设置（Settings）
### 12.1 布局
- **入口**：Home / Library 顶部头像 → 菜单。
- **菜单**：
  - 账号（当前 Google 账号、切换账号、管理账号）。
  - `Play Books settings`。
  - `Help & feedback`。
- **Play Books settings**：
  - `Download only over Wi-Fi` 开关。
  - `Save notes, highlights, and bookmarks`（Google Drive 文件夹名）。
  - `Audiobook playback → Audio quality`（Standard/High）。
  - `3D effect for page turns` 开关。
  - 可能还有 `Auto read aloud`（Android）、`Show Hidden tab`（Android）等；iOS 以真机为准。
- **LK 设置建议**：
  - 账号：登录/退出、同步状态。
  - 阅读：字号、行高、主题、内容宽度、简繁转换（与 05 票 `ReaderSettings` 一致）。
  - 下载与缓存：仅 Wi-Fi、缓存大小、清理缓存。
  - 外观：跟随系统（不提供独立全局主题）。
  - 关于：版本、隐私、开源许可、反馈。
### 12.2 交互
- 开关：系统 `Toggle`；改变即时生效。
- 子页：`NavigationLink` push；返回保留。
- 危险操作（清缓存、退出登录）：`confirmationDialog`。
- 账号切换：列表 + 勾选；切换后刷新书架/进度。
### 12.3 动效
- 系统 push/pop；开关使用系统动画；不要自定义。
- 保存成功：轻 toast/haptic（可选）。
### 12.4 适配注意
- 用 `Form` + `Section` + 系统控件；不要自绘 Material 列表。
- 设置项文案中文；开关标签 1 行，说明放 footer。
- 隐私：不要在日志/分析中记录书名、正文、账号 token（与 06 票一致）。
- 清缓存要显示可释放空间；不要误删阅读进度/书签。
---
## 13. 视觉规范（可执行 Token）
> 说明：Google 不公开 iOS App 的设计 token。以下除标注 [P] 的官方事实外，均为 **App Store 官方截图估算**（基准：iPhone 6.7" 1290×2796 px / 3x = 430×932 pt；iPad 2048×2732 px / 2x = 1024×1366 pt）。不要把这些数值当成 Google 官方规范；它们用于 LK 的实现起点。
### 13.1 色彩
| Token | Light | Dark | 依据 |
|---|---|---|---|
| `accent` | `#0B57D0`（Google Blue 40 近似） | `#A8C7FA` | 截图取样（Shelves 选中文字/下划线、Create new、主按钮）；Material 3 常见蓝色 |
| `background` | `#FFFFFF` / `#F8F9FA` | `#131314` / `#1E1F20` | 截图 + Google 深色主题为深灰底、蓝色 accent [9to5Google 2019](https://9to5google.com/2019/10/03/play-books-dark-theme/) |
| `surface` | `#FFFFFF` | `#1E1F20` | 卡片/搜索框 |
| `surfaceVariant` | `#F1F3F4` | `#2D2E30` | 搜索框/输入底 |
| `textPrimary` | `#1F1F1F` | `#E3E3E3` | 截图取样 |
| `textSecondary` | `#5F6368` | `#9AA0A6` | 截图取样 |
| `divider` | `#E0E0E0` | `#444746` | 截图 |
| `success` | `#188038` | `#81C995` | 下载完成/正向状态（推断） |
| `warning` | `#E37400` | `#FDD663` | 轻币/未解锁提示（推断） |
| `error` | `#D93025` | `#F28B82` | 删除/失败（推断） |
| `highlightYellow` | `#FDD663` / 0.45 | 同左 | 划词颜色（截图 4 色圆点） |
| `highlightOrange` | `#F28B82` / 0.45 | 同左 | 同上 |
| `highlightGreen` | `#81C995` / 0.45 | 同左 | 同上 |
| `highlightBlue` | `#A8C7FA` / 0.45 | 同左 | 同上 |
### 13.2 字体层级
| 用途 | 字体 | 大小/行高（估算） | 字重 |
|---|---|---|---|
| 大标题 / Hero | Google Sans / SF Pro | 28–32 / 36–40 | Semibold |
| 页面标题 | Google Sans / SF Pro | 22–24 / 30–32 | Semibold |
| 卡片标题 / 书架名 | Google Sans / SF Pro | 20–22 / 28 | Medium |
| 列表标题 / 书名 | Roboto / SF Pro | 16–17 / 24 | Regular/Medium |
| 正文（UI） | Roboto / SF Pro | 16–17 / 22–24 | Regular |
| 辅助文字 | Roboto / SF Pro | 13–14 / 18–20 | Regular |
| 标签 / Caption | Roboto / SF Pro | 11–12 / 16 | Medium |
| 阅读正文（英文） | Literata | 18–20 / 1.6–2.0 | Regular |
| 阅读正文（中文） | Songti SC / Source Han Serif / PingFang SC | 18 / 1.8–2.0 | Regular |
- Google Play Books 的阅读正文默认字体为 Literata（2015 起，SIL OFL 开源；不含 CJK）[9to5Google](https://9to5google.com/2015/05/18/google-play-books-default-font-replace-droid-serif/)；[Wikipedia](https://en.wikipedia.org/wiki/Literata)。
- UI 字体观感接近 Google Sans / Roboto（截图判断）；LK 用 SF Pro + PingFang SC 即可。
- HIG：iOS 默认正文 17 pt，最小 11 pt；自定义字体必须支持 Dynamic Type。[HIG Typography](https://developer.apple.com/design/human-interface-guidelines/typography)
### 13.3 间距、圆角、阴影
| Token | 值（估算） | 用途 |
|---|---|---|
| `space1` | 4 pt | 图标与文字 |
| `space2` | 8 pt | 紧凑间距 |
| `space3` | 12 pt | 卡片内小间距 |
| `space4` | 16 pt | 页面左右边距 / 卡片 padding |
| `space5` | 20–24 pt | section 间距 |
| `space6` | 32 pt | 大区块间距 |
| `radiusCover` | 4–6 pt | 封面 |
| `radiusCard` | 16–20 pt | 书架卡片/推荐卡 |
| `radiusSheet` | 24–28 pt | 底部 sheet |
| `radiusButton` | Capsule（高度/2） | 主按钮/Create new |
| `shadowCard` | `y=2, blur=10, opacity=0.08` | 书架卡片 |
| `shadowCover` | `y=4, blur=12, opacity=0.15` | 封面 |
| `border` | 0.5–1 pt `#E0E0E0` | 搜索框/分隔 |
- 8 pt 基准网格；页面左右 16–20 pt；阅读器页边距 20–28 pt（iPhone）。
- 卡片/封面圆角与系统组件「concentric」：HIG 建议自定义组件圆角与 bar 圆角同心。[HIG Toolbars](https://developer.apple.com/design/human-interface-guidelines/toolbars)
### 13.4 封面
- 统一 **2:3**（宽:高 = 0.667）；网格用 `aspectRatio(2/3, contentMode: .fill)` + `clipShape(RoundedRectangle(cornerRadius: 4–6))`。
- 封面阴影：`y=4, blur=12, opacity=0.15`；hover/press 时 `scaleEffect(0.97)`。
- 封面占位：浅灰底 + 书名首字/渐变；加载失败显示占位，不要空白。
- 封面上的进度条：底部 2–3 pt，圆角 1 pt；已读部分用 accent，未读部分用 `#E0E0E0` 30% 透明。
- 封面上的下载徽标：右下角 20–24 pt 圆形/图标，白色底 + 阴影；状态：下载箭头/进度环/对勾/失败感叹号。
### 13.5 深色模式
- App chrome 跟随系统（HIG：不要提供独立全局外观设置）[HIG Dark Mode](https://developer.apple.com/design/human-interface-guidelines/dark-mode)。
- 阅读器主题独立：Light / Sepia / Dark（内容层），Night Light 作为暖色变体。
- Dark 背景建议 `#121212`–`#1E1F20`，文字 `#E3E3E3`，次级 `#9AA0A6`；对比度 ≥ 4.5:1（HIG Accessibility）。
- 封面/插图在 Dark 下不要自动反色；必要时加 10–15% 黑色 overlay 降低亮度。
- 状态栏样式随主题切换：Light → `.darkContent`；Dark → `.lightContent`。
### 13.6 动效
| 场景 | 时长 | 曲线 | 备注 |
|---|---|---|---|
| Tab 下划线 | 0.20 s | easeInOut | matchedGeometry |
| 卡片按压 | 0.15 s | easeOut | scale 0.97 |
| Chrome 显隐 | 0.18–0.20 s | easeInOut | 淡入 + 4 pt 位移 |
| 翻页（滑动） | 0.25–0.35 s | easeInOut | 跟手；Reduce Motion → crossfade |
| 翻页（3D） | 0.35–0.45 s | easeInOut | 可关闭；Reduce Motion 关闭 |
| Sheet 弹出 | 0.35–0.40 s | spring(response:0.35, damping:0.86) | 系统 sheet 自动 |
| 主题切换 | 0.20 s | easeInOut | 颜色过渡 |
| 高亮 | 0.15 s | easeOut | 填充 |
| 搜索跳转 | 0.20 s | easeInOut | crossfade + 高亮脉冲 |
| 下载进度 | 实时 | linear | 不假装平滑到 100% |
> 所有时长/曲线均为 **截图与通用 iOS 动效估算**，Google 未公开；实现时用系统默认动画优先。
### 13.7 图标映射（Material → SF Symbols）
| 功能 | Google Material | iOS SF Symbol |
|---|---|---|
| 导航 | home / menu_book / bookmark / shopping_bag | `house` / `books.vertical` / `bookmark` / `bag` |
| 通用 | search / arrow_back / more_vert / share | `magnifyingglass` / `chevron.left` / `ellipsis` / `square.and.arrow.up` |
| 阅读 | bookmark_border / edit_note / text_fields / toc | `bookmark` / `square.and.pencil` / `textformat.size` / `list.bullet` |
| 下载 | download / check_circle | `arrow.down.circle` / `checkmark.circle.fill` |
| 音频 | play_arrow / pause / bedtime / speed | `play.fill` / `pause.fill` / `moon.zzz` / `speedometer` |
### 13.8 Liquid Glass 使用规则
- **只用于功能层**：tab bar、导航栏、工具栏、阅读器浮动 chrome、浮动「Create new」按钮、筛选 popover。
- **不用于内容层**：书籍卡片、封面、书架网格、列表行、正文背景。
- **不要玻璃叠玻璃**：一个区域只一层玻璃；多个小控件放入 `GlassEffectContainer`。
- **系统组件优先**：`TabView`、`.toolbar`、`.searchable`、`.sheet` 自动采用 Liquid Glass；不要自绘背景。[Adopting Liquid Glass](https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass)
- **对比度**：玻璃上的文字用 `.primary`/`.secondary` 语义色；必要时加 `.scrollEdgeEffectStyle` 或 dimming。
- **Reduce Transparency**：系统会自动让玻璃更不透明；自定义玻璃要读 `@Environment(\.accessibilityReduceTransparency)`。[HIG Accessibility](https://developer.apple.com/design/human-interface-guidelines/accessibility)
---
## 14. 可移植性矩阵
> 判定：**✅ 原样移植** = 结构/交互可直接用；**🟡 需按 HIG 调整** = 保留意图，换 iOS 组件/手势/视觉；**🔴 需重做/不建议** = 与 iOS 或 LK 不兼容。
| # | Google Play Books 元素 / 交互 | Play Books 做法 | iOS 26 + Liquid Glass 方案 | 判定 |
|---|---|---|---|---|
| 1 | 底部四项导航 | Home / Library / Wishlist / Shop，选中态蓝色 pill | `TabView` + 4 `Tab`；系统 Liquid Glass tab bar；可选 `.tabBarMinimizeBehavior(.onScrollDown)` | ✅ 结构；🟡 视觉用系统 |
| 2 | 顶部格式 tab + 搜索/头像 | 下划线 tab；胶囊搜索 + 头像 | `Picker(.segmented)`/underline + `.searchable` + `.toolbar` 头像 | 🟡 |
| 3 | Genre / 推荐 carousel | 2 列磁贴 + 横向封面 | `LazyVGrid` + `ScrollView(.horizontal)` + `.scrollTargetBehavior(.viewAligned)` | ✅ 结构 |
| 4 | 书架网格 / 列表 | 3 列 2:3 封面、进度、下载徽标；列表小封面 | `LazyVGrid` / `List`；`aspectRatio` + overlay progress；内容层无玻璃 | ✅ |
| 5 | 书架卡片 / 长按菜单 | 叠放封面 + 名称 + 数量；Add to shelf/Download/Hide | 白色圆角卡片 + `contextMenu` + `.sensoryFeedback`；多选用 EditButton | ✅ |
| 6 | 过滤/排序 | genre/author/progress；recent/title/author | `.confirmationDialog`/sheet + `Picker`；chips 用横向 ScrollView | ✅ 结构 |
| 7 | 书籍详情 + 主 CTA | 封面/标题/评分/简介/相关；Read/Continue/Sample | `NavigationStack` + `ScrollView`；`.borderedProminent`/`.glassProminent` 一个 primary | ✅ 结构；🟡 样式 |
| 8 | Family Library sheet | 标题 + 正文 + 两个胶囊按钮 | `.sheet` + `.presentationDetents([.medium])` + grabber | ✅（LK 可删） |
| 9 | 阅读器全屏 + chrome | 隐藏 chrome，点中央切换 | `fullScreenCover` + overlay chrome；`safeAreaInset`；隐藏 tab bar | ✅ |
| 10 | 翻页（tap/swipe/3D） | 左/右 tap zone；横向滑动；可选 3D | 保留 25–30% tap zone，避开系统边缘 20 pt；`UIPageViewController(.scroll)`；3D 默认关闭/Reduce Motion | 🟡/🔴 |
| 11 | 底部进度滑杆 + 页码 | slider + page label | 自定义 `Slider` + `.monospacedDigit()`；触控目标 ≥ 44 pt | ✅ |
| 12 | Contents 三 tab + Aa 面板 | Chapters/Bookmarks/Notes；Text/Tone | 两个 `.sheet` + `Picker(.segmented)` + 列表/滑块/Toggle；实时预览 | ✅ 结构；🟡 亮度 |
| 13 | 划词菜单 + 书内搜索 | 4 色高亮 + Add note/Translate/Copy/Search | `UIEditMenuInteraction` + `UIMenu`；`.searchable` + `AttributedString` 高亮 | ✅ 结构；🟡 实现 |
| 14 | 阅读主题 / 亮度 | Light/Dark/Sepia + Night Light + Tone 滑杆 | 阅读器独立主题；App chrome 跟随系统；Night Light 用暖色 overlay；亮度用 dimming overlay | 🟡 |
| 15 | 有声书 / TTS | 播放器；iOS TTS 依赖 VoiceOver | `AVPlayer` + `MPNowPlayingInfoCenter`；TTS 用 `AVSpeechSynthesizer` + 后台音频 | ✅ 结构（LK 无数据则不做）；🔴 TTS 需自研 |
| 16 | 深色模式 / 动效 / 图标 | 跟随系统；Material ripple/Filled/Snackbar；Material Symbols | `ColorScheme` + 语义色；iOS highlight/scale/haptic、`.buttonStyle`、toast；SF Symbols | 🔴 重做（动效/图标） |
| 17 | Shop / 购买 / Family Library / Drive 笔记 | 外链 Get book；Google 生态 | LK 无交易/无 Google 账号：删除 Shop，改「发现」；Family Library/Drive 删除或本地导出 | 🔴 不建议 |
### 14.1 可原样移植（保留结构/信息架构）
- 四 tab 的信息架构（Shop→「发现」、Wishlist→「我的」）；Library 的 Books/Shelves/Series 与过滤/排序/网格/列表。
- 书籍详情的「封面 + 元数据 + 评分 + 简介 + 相关 + 主 CTA」结构。
- 阅读器的「中央点按呼出 chrome、左右翻页、底部进度、Contents、Aa」骨架；Aa 的 Text/Tone 分组与即时预览。
- 划词菜单的「选中 → 高亮/笔记/翻译/搜索」模式。
- 空状态/下载状态/错误状态的语义。
### 14.2 需按 HIG 调整
- **导航/搜索/按钮**：系统 `TabView` Liquid Glass、`.searchable`、`.borderedProminent`/`.glassProminent`；不要 Material 底部栏/胶囊/Filled Button。
- **Sheet**：系统 detents/grabber；不要 Material bottom sheet 的固定高度。
- **手势**：保留 tap zone 但避开边缘；不要覆盖系统返回手势；提供可见替代。
- **动效**：用系统 spring/ease；尊重 Reduce Motion；不要 Material ripple/snackbar。
- **亮度/主题**：App chrome 跟随系统；阅读器主题独立；亮度用 overlay。
- **字体/图标**：UI 用 SF Pro/PingFang，正文用中文字体（Literata 只用于英文）；图标用 SF Symbols。
### 14.3 需重做/不建议
- **3D 翻页默认开启**：默认滑动/淡入，3D 作为可选。
- **Material ripple / Filled Button / Snackbar**：与 iOS 视觉语言冲突。
- **Shop/购买、Family Library、Google Drive 笔记**：LK 无交易/无 Google 账号生态，删除或本地导出。
- **Bubble Zoom 漫画模式、应用内改系统亮度、音量键翻页**：LK 无资源/不符合 iOS，v1 不做。
- **Android 式 Read aloud**：iOS 需自研 AVSpeechSynthesizer，不是系统能力。
---
## 15. 截图与帮助页索引（逐屏）
| 屏幕 | App Store 官方截图（可核对） | Google 官方帮助页 |
|---|---|---|
| Home / Shop 店面 | [iPhone-1](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/76/68/b5/7668b544-5fbd-da78-bcaa-065cd93cd826/APP_IPHONE_67-0.png/1290x2796bb.png)（Shop 选中态、Ebooks/Audiobooks/Comics、Genres、Recommended、New Releases） | [Buy & read ebooks](https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en)（Home 搜索/样本） |
| 书架 Shelves | [iPhone-2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/67/34/6a/67346ab5-8995-400a-d1be-9a2d67017ed6/APP_IPHONE_67-1.png/1290x2796bb.png)；[iPad-2](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1b/bf/c4/1bbfc47d-6a66-67e9-9f96-cf787b6dc3ed/APP_IPAD_PRO_3GEN_129-2.png/2048x2732bb.png)（Books/Shelves/Series、Create new） | [Organize & sort books](https://support.google.com/googleplay/answer/9402600?co=GENIE.Platform%3DiOS&hl=en)；[Offline reading](https://support.google.com/googleplay/answer/16914689?co=GENIE.Platform%3DiOS&hl=en) |
| 书籍详情 / Family Library | [iPhone-3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/99/ec/82/99ec82ed-a7f0-b3bb-bbce-2b6fc6d94a16/APP_IPHONE_67-2.png/1290x2796bb.png)；[iPad-3](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/1b/bf/c4/1bbfc47d-6a66-67e9-9f96-cf787b6dc3ed/APP_IPAD_PRO_3GEN_129-2.png/2048x2732bb.png)（封面、标题、作者、eBook · 496 pages、4.7/926 ratings、Family Library sheet） | [Buy & read ebooks](https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en)；[Audiobooks](https://support.google.com/googleplay/answer/7572879?co=GENIE.Platform%3DiOS&hl=en)；[Wishlist](https://support.google.com/googleplay/answer/3460591?co=GENIE.Platform%3DiOS&hl=en) |
| 阅读器 / 儿童朗读 | [iPhone-4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/96/33/37/963337f9-c640-2325-eeb0-7cc1133320b3/APP_IPHONE_67-3.png/1290x2796bb.png)；[iPad-4](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/28/c4/6c/28c46cab-9e8b-285d-3d5b-a3f097800330/APP_IPAD_PRO_3GEN_129-3.png/2048x2732bb.png)（高亮句、浮动朗读/目录/书签 pill） | [Read aloud (iOS)](https://support.google.com/googleplay/answer/11938821?co=GENIE.Platform%3DiOS&hl=en-GB)；[Bookmarks/notes](https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en) |
| 漫画 / Bubble Zoom | [iPhone-5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/b4/a3/21/b4a32147-3eff-e783-3b35-cdbde5191e27/APP_IPHONE_67-4.png/1290x2796bb.png)；[iPad-5](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/6c/92/71/6c92718d-4f73-765d-31cb-b170376a92ec/APP_IPAD_PRO_3GEN_129-4.png/2048x2732bb.png)（气泡放大） | [Bubble Zoom](https://support.google.com/googleplay/answer/7059097?co=GENIE.Platform%3DiOS&hl=en) |
| 划词菜单 / 搜索 | [iPhone-6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/6f/ea/44/6fea44e1-4482-396c-7d5a-3267cee2ce1d/APP_IPHONE_67-5.png/1290x2796bb.png)；[iPad-6](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/58/a5/3e/58a53e3b-69ba-a649-a39b-321db8afaebc/APP_IPAD_PRO_3GEN_129-5.png/2048x2732bb.png)（4 色高亮 + Add note/Translate/Copy/Search） | [Bookmarks/notes](https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en)；[Search 社区问答](https://support.google.com/googleplay/thread/228963639/how-can-i-find-text-inside-of-a-book?hl=en) |
| 阅读设置 Aa | 无官方独立截图；见阅读器截图 | [Change font size/color](https://support.google.com/googleplay/answer/9755756?co=GENIE.Platform%3DiOS&hl=en) |
| 有声书 | 无官方独立截图；App Store 描述 + 帮助页 | [Audiobooks](https://support.google.com/googleplay/answer/7572879?co=GENIE.Platform%3DiOS&hl=en) |
| 设置 | 无官方截图 | [Offline](https://support.google.com/googleplay/answer/16914689?co=GENIE.Platform%3DiOS&hl=en)；[Notes](https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en)；[Audiobooks](https://support.google.com/googleplay/answer/7572879?co=GENIE.Platform%3DiOS&hl=en) |
### 15.1 App Store 截图完整附录（2026-12-26 抓取）

**iPhone（6.7"，1290×2796）**

1. `Read and listen everywhere` — [URL](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/76/68/b5/7668b544-5fbd-da78-bcaa-065cd93cd826/APP_IPHONE_67-0.png/1290x2796bb.png)
2. `Organize with Shelves` — [URL](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/67/34/6a/67346ab5-8995-400a-d1be-9a2d67017ed6/APP_IPHONE_67-1.png/1290x2796bb.png)
3. `Share with the whole family` — [URL](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/99/ec/82/99ec82ed-a7f0-b3bb-bbce-2b6fc6d94a16/APP_IPHONE_67-2.png/1290x2796bb.png)
4. `Kids can learn to read with confidence` — [URL](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource211/v4/96/33/37/963337f9-c640-2325-eeb0-7cc1133320b3/APP_IPHONE_67-3.png/1290x2796bb.png)
5. `Comics come alive with Bubble Zoom` — [URL](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/b4/a3/21/b4a32147-3eff-e783-3b35-cdbde5191e27/APP_IPHONE_67-4.png/1290x2796bb.png)
6. `Find just what you're looking for, instantly` — [URL](https://is1-ssl.mzstatic.com/image/thumb/PurpleSource221/v4/6f/ea/44/6fea44e1-4482-396c-7d5a-3267cee2ce1d/APP_IPHONE_67-5.png/1290x2796bb.png)

**iPad（12.9"，2048×2732）**：与 iPhone 同一组 6 张截图，仅尺寸不同；可在 [App Store 页面](https://apps.apple.com/us/app/google-play-books/id400989007) 切换 iPad 查看。

> App Store 截图会随版本/地区变化；上述 URL 为 2026-12-26 美国区当前版本。若链接失效，以 [App Store 页面](https://apps.apple.com/us/app/google-play-books/id400989007) 为准。
---
## 16. 来源与可信度
### 16.1 一手来源（Primary）
- **App Store / Apple**：App 页面 <https://apps.apple.com/us/app/google-play-books/id400989007>（版本/评分/iOS 26+/截图/版本历史）；iTunes Lookup <https://itunes.apple.com/lookup?id=400989007&country=us>（元数据与截图 URL）。
- **Google 官方帮助（iOS）**：Buy & read ebooks <https://support.google.com/googleplay/answer/185545?co=GENIE.Platform%3DiOS&hl=en>；Font/color <https://support.google.com/googleplay/answer/9755756?co=GENIE.Platform%3DiOS&hl=en>；Bookmarks/notes <https://support.google.com/googleplay/answer/3165868?co=GENIE.Platform%3DiOS&hl=en>；Organize/sort <https://support.google.com/googleplay/answer/9402600?co=GENIE.Platform%3DiOS&hl=en>；Offline <https://support.google.com/googleplay/answer/16914689?co=GENIE.Platform%3DiOS&hl=en>；Audiobooks <https://support.google.com/googleplay/answer/7572879?co=GENIE.Platform%3DiOS&hl=en>；Bubble Zoom <https://support.google.com/googleplay/answer/7059097?co=GENIE.Platform%3DiOS&hl=en>；Read aloud <https://support.google.com/googleplay/answer/11938821?co=GENIE.Platform%3DiOS&hl=en-GB>；Wishlist <https://support.google.com/googleplay/answer/3460591?co=GENIE.Platform%3DiOS&hl=en>；Fix problems <https://support.google.com/googleplay/answer/3238095?co=GENIE.Platform%3DiOS&hl=en>；Series <https://support.google.com/googleplay/answer/10054127?co=GENIE.Platform%3DiOS&hl=en>。
- **Google 官方商店/产品**：Play Store <https://play.google.com/store/apps/details?id=com.google.android.apps.books>；Play Books <https://play.google.com/books>；Get book 博客 <https://blog.google/feed/google-play-books-ios-app/>。
- **Apple 设计规范**：HIG Tab bars / Toolbars / Motion / Page controls / Search fields / Gestures / Sheets / Dark Mode / Accessibility / Typography（基址 `https://developer.apple.com/design/human-interface-guidelines/`，slug 分别为 `tab-bars`、`toolbars`、`motion`、`page-controls`、`search-fields`、`gestures`、`sheets`、`dark-mode`、`accessibility`、`typography`）；Adopting Liquid Glass <https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass>；WWDC25 323 <https://developer.apple.com/videos/play/wwdc2025/323/>。
### 16.2 二手来源（Secondary）
- **跨平台/Android 参考**：Flownato <https://www.flownato.com/apps/google-play-books>（Android 流程/截图）；Manuals.plus FUSION5 手册 <https://manuals.plus/m/bd3874236adfba93c34b69f0e652545229f5b3079dc51b919219a390cb496de6_optim.pdf>（Home 元素/四 tab）；DAISY <https://daisy.org/guidance/info-help/guidance-training/reading-systems/google-play-books-app-overview/>（手势/无障碍）。
- **媒体/评测**：The Verge 2014 Skim <https://www.theverge.com/2014/10/30/7109589/google-play-books-is-now-a-lot-better-for-reading-nonfiction-titles>；The Verge 2015 Night Light <https://www.theverge.com/2015/12/15/10240258/google-books-night-light-feature-announced>；9to5Google 2024 Material You <https://9to5google.com/2024/03/18/google-play-books-material-you-redesign/>；9to5Google 2019 dark theme <https://9to5google.com/2019/10/03/play-books-dark-theme/>；9to5Google 2015 Literata <https://9to5google.com/2015/05/18/google-play-books-default-font-replace-droid-serif/>；9to5Google 2018 audiobooks <https://9to5google.com/2018/03/29/google-play-books-audiobooks-update/>；iDownloadBlog 2018 audiobooks <https://www.idownloadblog.com/2018/01/24/google-play-store-audiobooks/>；Android Police 2018 TOC <https://www.androidpolice.com/2018/01/20/play-books-v4-prepares-to-launch-audiobooks-support-for-casting-and-android-auto-apk-teardown/>；Android Police 2023 library <https://www.androidpolice.com/google-supercharging-play-books-library-management/>；Chrome Unboxed 2022 Wishlist <https://chromeunboxed.com/google-play-books-finally-adds-a-wishlist-button-to-its-bottom-navigation/>；TechCrunch 2025 iOS purchase <https://techcrunch.com/2025/02/18/google-play-books-purchases-on-ios-now-skirt-the-app-stores-commission/>；NYT 2025 organize <https://www.nytimes.com/2025/07/02/technology/personaltech/organizing-kindle-apple-google-ebooks.html>。
- **How-to/历史**：HardReset 3D page turn <https://www.hardreset.info/devices/apps/apps-google-play-books-and-audiobooks/enable-3d-effect-page-turning/>；HardReset shelves <https://www.hardreset.info/devices/apps/apps-google-play-books-and-audiobooks/organize-books-in-bookshelves/>；TeleRead 2014 <https://teleread.com/app-review-google-play-books-for-android/index.html>；MakeUseOf 2014 <https://www.makeuseof.com/tag/google-play-books-review/>；Android Central 2018 <https://www.androidcentral.com/how-add-buy-and-read-book-google-play-books>；Tecnobits 2024 <https://tecnobits.com/en/how-can-I-read-a-book-on-google-play-books/>；Dummies <https://www.dummies.com/article/technology/electronics/tablets-e-readers/android-tablets/how-to-use-google-play-books-on-your-android-tablet-151173/>；Wikipedia <https://en.wikipedia.org/wiki/Google_Play_Books>；epubtest <https://www.epubtest.org/results/401/>；Jetstream <https://jetstream.buzz/archives/89633>。
- **截图镜像**：Screenies <https://screenies.app/apps/400989007-google-play-books-audiobooks>；iPa4Fun <https://www.ipa4fun.com/screenshot/293565/>（以 App Store 为准）。
> 可信度原则：功能/步骤优先 Google 官方帮助页；IA/视觉优先 App Store 官方截图；Android 材料只补足 iOS 未写明处并标注。无官方出处的精确数值均按截图估算。正文内联引用的 Google Play 社区问答、The Verge 2018、iDownloadBlog 2014/2015、Android Authority 2026 teardown 等，均为二手/社区来源，已在引用处标注。
## 17. Gaps and uncertainties

1. **底部 tab 的完整清单/顺序**：App Store 当前截图可见 Home / Library / Wishlist / Shop 四项，但官方 iOS 帮助页没有完整列出；Google 的 Android 手册与 Flownato 也列四项。仍建议在真机（iOS 26.1204.00）上复核：四个 tab 的顺序、Shop 是否始终存在、Wishlist 是否在某些地区隐藏。
2. **点按左右区域翻页的精确宽度**：Google 官方只明确「swipe / slider / tap to show stats」，没有公布 tap zone 比例；本报告的 25–30% / 40–50% 为设计建议，不是 Google 规范。需要在真机上测量或做可用性测试。
3. **精确视觉 token**：字体大小、间距、圆角、阴影、动画时长/曲线均为 App Store 营销截图估算，Google 未公开 iOS 设计规范；截图是 mockup，不是像素级截图。实现时以系统 HIG 和真机观感为准。
4. **Library 的网格/列表/排序/过滤完整 UI**：iOS 帮助页只写「选择过滤器」；网格/列表切换、排序菜单、下载状态的具体样式主要来自 Android 帮助/社区与 iPad 截图。iOS 是否提供全部筛选项（format/age/family library）需真机确认。
5. **书籍详情主 CTA 的文案与位置**：App Store 截图中 Family Library sheet 遮挡了主按钮；本报告按 Google Play 网页版（Read sample / Buy / Add to wishlist）与 Android 版（Free Sample / Buy / Add to Library）推断。iOS 实际可能是 `Read` / `Sample` / `Get book`，需真机确认。
6. **空状态设计**：Google 未公开空书架/空分组/搜索无结果的截图；§5.5 是 LK 的设计建议，不是 Play Books 事实。
7. **阅读器顶部图标顺序/语义**：App Store 第 6 张截图可见搜索、Aa、书签、笔记、分享、更多一组图标，但小图无法 100% 确认每个图标的语义/顺序；不同版本可能调整。
8. **3D 翻页的默认值与动画参数**：Wikipedia/HardReset 说明有 3D 效果且可开关，但默认值、时长、曲线未公开；本报告建议默认关闭/可选。
9. **TTS**：Google iOS 版没有 Android 式 Read aloud；仅 VoiceOver。未来版本可能增加；LK 的 TTS 需自研，不在 Play Books 参考范围内。
10. **有声书 UI 细节**：主要来自 2018 年发布说明与帮助页；2026 年播放器可能有更新（如 Sleep Timer 位置、章节列表样式），未逐屏核对。
11. **中文界面**：Google Play Books iOS 支持简体中文（App Store 语言列表含 Simplified Chinese），但本报告截图均为英文；中文文案/字体/断行需在 zh-Hans 环境复核。
12. **iPad/横屏**：本报告只把 iPad 截图用于补充双页/大屏布局；v1 不做 iPad 专属布局，横屏双栏在 05 票中列为 v2。
13. **Material You vs iOS 26 Liquid Glass**：Google Play Books iOS 本身仍是 Material 风格，不是 Liquid Glass App；本报告的「iOS 26 方案」是 LK 的目标实现，不是 Google 现状。
14. **商店/价格/合规**：LK 无交易；若未来加入轻币购买，需重新评估 Apple IAP/Reader App 外部链接规则（见 06 票）。
15. **数据接口**：本报告只研究 UI/UX，不涉及 lightnovel.fun BFF 契约；实际字段/状态映射见 01/05/12 票。

