Status: ready-for-agent

# LKS 第三版 — 阅读增强与站点补全规格

## Problem Statement

第二版完成后，LKS 已覆盖阅读核心、社区互动与消息。用户仍遇到以下缺口：

- 阅读时无法听书、选中文字做高亮与笔记、在本书内检索文字、把书籍或书摘分享成卡片，也看不到自己的阅读时长与阅读统计。
- 书签只保存在本机，换设备或重装后丢失；搜索页缺少站点热搜榜，发现新书的入口有限。
- 社区动态只能发短动态、点赞、收藏与评论，不能发起或参与投票，也不能转发并引用别人的动态。
- 个人中心只能查看昵称、头像与轻币余额，不能编辑昵称、签名或头像；站点已有的勋章无法查看、佩戴、领取任务勋章或用轻币兑换。
- 打开 App 时不会自动完成每日签到，也没有签到福利页面查看七日奖励与签到状态。
- App 只支持 iPhone 竖屏，在 iPad 与横屏下排版和阅读体验不佳。
- 第二版曾列入候选的站点能力需要评估：签到福利的 Web 页面入口不在当前站点路由，但签到 BFF 接口仍可用（匿名返回 guest 状态）；勇者答题没有入口或接口；长文文章是作者工作台与旧外链；个人页背景、通知偏好与黑名单管理没有完整读者接口。

用户希望在第三版补齐可行的阅读增强与站点能力，继续保持个人侧载、游客可浏览、登录后可写的定位，不引入站点后端改造或未验证的第三方服务。

## Solution

第三版主题为「阅读增强与站点补全」，包含以下功能域：

- **听书**：阅读器内使用系统语音朗读当前章节，支持从当前位置开始、句段高亮跟随、语速与音色选择、定时关闭、章节连续播放、后台播放与锁屏控制。
- **划词笔记与书摘**：选中的段落内文字可高亮、写笔记、查系统词典、分享摘录；每本书与全局都有笔记列表，支持跳转、编辑、删除与导出。
- **全书搜索**：在书籍内跨章节搜索关键词，展示分章结果与上下文，点击跳到对应位置并高亮命中。
- **分享卡片**：为书籍与书摘生成图片卡片，通过系统分享面板保存或发送，附带站点链接。
- **阅读统计**：本地记录阅读时长与读完章节，展示累计、连续天数、按周/月/年图表与年度总结。
- **书签同步与热搜**：登录用户的书签读写站点接口并在本地缓存，游客保持本地书签；搜索页空查询时展示热搜榜。
- **动态投票与转发**：发布短动态时可附带投票；动态卡片与详情可参与投票、查看结果；支持转发并引用原动态、附言与话题。
- **勋章中心与个人资料**：查看与佩戴勋章、领取任务勋章、用轻币兑换勋章；编辑昵称、签名与头像；用户主页与评论区展示佩戴勋章。
- **签到福利**：登录用户每次打开 App 自动检查并完成每日签到；今日已签到时不再触发签到；「我的」展示签到福利入口与今日状态，签到福利页展示七日签到奖励与当前进度，并支持手动补签。
- **iPad 与横屏适配**：启用 iPad，适配 iPhone 横屏与 iPad 全方向；自适应网格、可读最大宽度、阅读器双页并排与尺寸变化后的进度保持。

听书、划词笔记、全书搜索、分享卡片、阅读统计、本地书签与笔记对游客可用；签到、投票、转发、勋章领取/兑换/佩戴、个人资料修改、在线书签同步需要登录。触发写操作时展示登录页，登录后保留当前页面与输入内容。

## User Stories

### 听书

1. As a 读者, I want 在阅读器内打开听书播放器，so that 我可以在不方便看屏幕时继续阅读。
2. As a 读者, I want 从当前页面所在的段落开始朗读，so that 播放位置与我的阅读位置一致。
3. As a 读者, I want 选择系统提供的语音并优先展示中文语音，so that 我能挑选合适的朗读声音。
4. As a 读者, I want 调整朗读语速，so that 我能按自己的习惯听书。
5. As a 读者, I want 暂停、继续、跳到上一段或下一段，so that 我能控制朗读进度。
6. As a 读者, I want 朗读自动读完当前段落、当前章节并衔接下一章，so that 长章节不需要反复手动操作。
7. As a 读者, I want 锁屏或切到后台后继续播放并显示锁屏控制，so that 我能锁屏听书。
8. As a 读者, I want 设置 15、30、60 分钟或本章结束的定时关闭，so that 睡前听书不会整夜播放。
9. As a 读者, I want 朗读中的句子或段落在正文里高亮，页面自动跟随，so that 我能对照文字。
10. As a 读者, I want 手动翻页或点按正文时暂停朗读，so that 我临时阅读时不会与播放位置冲突。
11. As a 读者, I want 读到锁定章节时停在章节末尾并提示前往网页处理，so that 不会播放无权限内容。
12. As a 读者, I want 来电、其他音频中断或耳机断开时自动暂停，so that 音频行为符合系统习惯。
13. As a 读者, I want 关闭阅读器时停止朗读，so that 不在其他页面留下后台声音。
14. As a 读者, I want 听书只使用设备系统语音，so that 不依赖第三方在线语音服务。

### 划词笔记与书摘

15. As a 读者, I want 在正文中选中同一段落内的文字后看到「高亮」「写笔记」「查词典」「分享摘录」，so that 我能直接处理选中的文字。
16. As a 读者, I want 给选中文字选择高亮颜色，so that 我能区分不同类型的重点。
17. As a 读者, I want 给选中文字写一段笔记，so that 我能记录当时的想法。
18. As a 读者, I want 编辑或删除已有高亮与笔记，so that 我能修正记录。
19. As a 读者, I want 点击正文中的高亮打开详情或笔记，so that 我能快速回顾。
20. As a 读者, I want 在阅读器内查看本书的笔记列表并按章节排列，so that 我能浏览本书的所有记录。
21. As a 读者, I want 点击笔记列表中的条目跳到对应正文位置，so that 我能回到上下文。
22. As a 读者, I want 在「我的」查看所有书籍的笔记与书摘，so that 我能跨书回顾。
23. As a 读者, I want 选中文字后查询系统词典，so that 我能快速确认词义。
24. As a 读者, I want 从高亮或笔记生成书摘分享卡片，so that 我能把喜欢的句子分享出去。
25. As a 读者, I want 高亮与笔记按账号隔离保存在本机，so that 游客与不同账号的记录互不混淆。
26. As a 读者, I want 章节正文版本更新后仍尽量通过摘录文字重新定位高亮，so that 更新不会直接丢失笔记。
27. As a 读者, I want 无法重新定位的笔记标记为「正文已更新」，so that 我能知道位置可能变化并手动删除。
28. As a 读者, I want 跨段落选择时不出现高亮与笔记动作，so that 定位规则与段评一致、结果可控。
29. As a 读者, I want 把本书笔记导出为纯文本或 Markdown 并分享，so that 我能备份或整理笔记。

### 全书搜索

30. As a 读者, I want 从阅读器打开「搜索本书」，so that 我能查找本书里的文字。
31. As a 读者, I want 输入关键词后跨章节搜索，并看到搜索进度，so that 我知道还要等多久。
32. As a 读者, I want 已缓存的章节直接参与搜索，so that 离线或弱网时也能搜索已读内容。
33. As a 读者, I want 未缓存的章节按需加载后参与搜索，so that 不用预先读完整本书。
34. As a 读者, I want 锁定章节被跳过并在结果中说明，so that 搜索不会泄露无权限内容。
35. As a 读者, I want 修改关键词时取消上一次搜索，so that 结果与输入保持一致。
36. As a 读者, I want 搜索结果按章节分组并显示上下文片段，so that 我能快速判断哪条相关。
37. As a 读者, I want 点击搜索结果跳到对应章节并高亮命中文字，so that 我能直接阅读上下文。
38. As a 读者, I want 没有命中时看到明确的空结果提示，so that 我知道确实没有找到。
39. As a 读者, I want 搜索失败的部分章节给出提示并允许重试，so that 不因为少数章节失败丢弃全部结果。

### 分享卡片

40. As a 读者, I want 在书籍详情页生成书籍分享卡片，so that 我能推荐这本书。
41. As a 读者, I want 从正文选中文字或笔记生成书摘卡片，so that 我能分享喜欢的句子与想法。
42. As a 读者, I want 书籍卡片包含封面、书名、作者与站点链接，so that 收到卡片的人能识别作品。
43. As a 读者, I want 书摘卡片包含摘录、书名、作者与章节信息，so that 分享内容有上下文。
44. As a 读者, I want 过长的摘录按字数截断并加省略号，so that 卡片排版保持可读。
45. As a 读者, I want 通过系统分享面板保存图片或发送给其他 App，so that 我能自由分享。
46. As a 读者, I want 封面加载失败时生成带书名的占位卡片，so that 分享不会因缺图失败。
47. As a 读者, I want 分享卡片预览提供无障碍描述，so that VoiceOver 用户也能理解内容。
48. As a 读者, I want 分享卡片只在本地生成，so that 内容不会被上传到第三方服务。

### 阅读统计

49. As a 读者, I want 在「我的」看到「阅读统计」入口，so that 我能查看自己的阅读情况。
50. As a 读者, I want 阅读器在前台可见时记录阅读时长，so that 统计反映实际阅读时间。
51. As a 读者, I want 应用进入后台或长时间无操作时停止计时，so that 挂机不会虚增时长。
52. As a 读者, I want 看到累计时长、今日时长、连续阅读天数与阅读天数，so that 我能了解阅读习惯。
53. As a 读者, I want 看到读完章节数，so that 我能看到阅读成果。
54. As a 读者, I want 在周、月、年、全部之间切换并看到时长柱状图，so that 我能观察变化趋势。
55. As a 读者, I want 看到当前年度总结，包括总时长、阅读天数、读完章节数与最常阅读的书，so that 我能回顾一年。
56. As a 读者, I want 阅读统计按账号隔离保存在本机，so that 游客与不同账号数据互不影响。
57. As a 读者, I want 清空自己的阅读统计前看到确认提示，so that 避免误删。
58. As a 读者, I want 阅读统计不上传站点，so that 阅读行为保持私密。
59. As a 读者, I want 图表提供无障碍朗读摘要，so that VoiceOver 能读出统计结果。

### 书签同步与热搜

60. As a 登录用户, I want 打开一本书时从站点读取我的书签，so that 换设备后书签仍在。
61. As a 登录用户, I want 在阅读器中新增书签时同步到站点，so that 我的书签跨设备可用。
62. As a 登录用户, I want 删除书签时同步删除站点书签，so that 两端保持一致。
63. As a 游客, I want 继续使用本地书签，so that 未登录也能记录位置。
64. As a 登录用户, I want 升级后首次同步时把本机已有书签上传到站点，so that 旧书签不丢失。
65. As a 读者, I want 书签列表显示章节标题或书签标签，so that 我能分辨不同书签。
66. As a 读者, I want 搜索页在关键词为空时展示热搜榜，so that 我能发现热门内容。
67. As a 读者, I want 点击热搜条目直接发起搜索，so that 少输入一次关键词。
68. As a 读者, I want 热搜加载失败时仍能正常搜索历史与输入，so that 不影响主流程。
69. As a 读者, I want 热搜结果在短时间重复进入时不反复请求，so that 节省网络与等待。

### 签到福利

70. As a 登录用户, I want 每次打开 App 时自动检查今日签到状态，so that 我不用记得手动签到。
71. As a 登录用户, I want 今日尚未签到时自动完成签到，so that 自动领取当日轻币奖励。
72. As a 登录用户, I want 今日已签到时不再触发签到请求，so that 不重复提交签到或产生多余请求。
73. As a 登录用户, I want 同一天内多次回到前台或切换页面时不重复签到，so that 行为稳定。
74. As a 登录用户, I want 跨过本地日期后再次打开或回到前台时重新检查签到状态，so that 新的一天能自动签到。
75. As a 登录用户, I want 自动签到成功后看到非阻塞提示并更新轻币余额，so that 我知道签到结果。
76. As a 登录用户, I want 自动签到失败时不阻塞启动与正常使用，so that 网络异常不影响使用。
77. As a 登录用户, I want 在「我的」看到签到福利入口与今日签到状态，so that 我能确认是否已签到。
78. As a 登录用户, I want 在签到福利页看到七日签到奖励、当前进度与已领/可领状态，so that 我了解签到规则。
79. As a 登录用户, I want 在自动签到失败或尚未签到时手动点击签到并看到结果或错误，so that 我能补签。
80. As a 游客, I want 在签到福利入口看到登录提示，so that 我知道登录后才能签到。
81. As a 登录用户, I want 切换账号后按新账号独立记录今日签到状态，so that 不同账号互不干扰。

### 动态投票

82. As a 登录用户, I want 在发布短动态时添加投票，so that 我能向社区征集意见。
83. As a 登录用户, I want 填写投票标题、说明、2–6 个选项、单选或多选与截止时间，so that 投票规则清晰。
84. As a 登录用户, I want 给投票选项添加可选图片，so that 选项表达更直观。
85. As a 登录用户, I want 发布前看到标题、选项数量、截止时间等校验结果，so that 我不会提交无效投票。
86. As a 游客, I want 在动态卡片看到投票入口、标题、参与人数与状态，so that 我了解这条动态带投票。
87. As a 游客, I want 在动态详情查看投票选项与结果，so that 我能看完整信息。
88. As a 登录用户, I want 选择单选或多选选项后提交投票，so that 我的选择被记录。
89. As a 登录用户, I want 投票后立即看到票数、百分比与「已参与」状态，so that 我知道结果。
90. As a 读者, I want 已到期投票显示结果且不能继续投票，so that 规则明确。
91. As a 游客, I want 点击投票时被引导登录，so that 我知道需要登录才能参与。
92. As a 登录用户, I want 投票失败时保留已选选项并显示原因，so that 我能重试。

### 动态转发

93. As a 读者, I want 在动态卡片底部看到转发按钮与转发数，so that 我能知道动态被转发的次数。
94. As a 登录用户, I want 打开转发面板看到被引用动态的摘要，so that 我确认转发的是哪条内容。
95. As a 登录用户, I want 填写最多 300 字的附言并选择话题，so that 我能补充自己的看法。
96. As a 登录用户, I want 不填附言也能直接转发，so that 快速分享。
97. As a 登录用户, I want 转发成功后新的动态出现在动态流中，so that 我能看到转发结果。
98. As a 读者, I want 转发动态以引用卡片展示原动态作者与内容，so that 上下文完整。
99. As a 读者, I want 点击引用卡片进入原动态详情，so that 我能查看完整讨论。
100. As a 读者, I want 原动态不可见时看到「原动态不可见」提示，so that 卡片不出现空白。
101. As a 登录用户, I want 自己的动态不显示转发入口，so that 与站点行为一致。
102. As a 游客, I want 点击转发时被引导登录，so that 我知道需要登录。
103. As a 登录用户, I want 转发失败时保留附言与话题选择，so that 我能重试。

### 勋章与个人资料

104. As a 登录用户, I want 在「我的」看到已佩戴勋章与「勋章」入口，so that 我能管理勋章。
105. As a 登录用户, I want 在勋章中心看到佩戴上限、已佩戴数量、我的勋章、任务勋章与兑换勋章，so that 我能了解全部勋章信息。
106. As a 登录用户, I want 佩戴或卸下勋章，并在达到上限时看到提示，so that 我能控制个人展示。
107. As a 登录用户, I want 查看任务勋章的分组、条件文案与状态，so that 我知道如何获得。
108. As a 登录用户, I want 领取可领取的任务勋章并看到结果，so that 获得的新勋章可用。
109. As a 登录用户, I want 分页浏览兑换勋章、看到轻币价格并确认兑换，so that 我能用轻币换取勋章。
110. As a 登录用户, I want 兑换成功后刷新勋章列表与轻币余额，so that 状态保持一致。
111. As a 游客, I want 打开勋章中心时看到登录提示，so that 我知道需要登录。
112. As a 读者, I want 在用户主页与评论作者行看到佩戴勋章图片，so that 我能识别作者荣誉。
113. As a 登录用户, I want 编辑昵称，校验 2–16 字并显示被占用或长度错误，so that 我能正确修改昵称。
114. As a 登录用户, I want 编辑个人签名，最多 48 字并显示长度错误，so that 我能介绍自己。
115. As a 登录用户, I want 选择图片并裁剪为方形后上传头像，so that 新头像展示在「我的」与主页。
116. As a 登录用户, I want 资料修改成功后「我的」与公开主页立即更新，so that 不用重启 App 或手动刷新缓存。

### iPad 与横屏

117. As a 用户, I want 在 iPad 上安装并运行 LKS，so that 我能用平板阅读。
118. As a 用户, I want iPhone 支持横屏、iPad 支持全部方向，so that 旋转设备时页面可用。
119. As a 用户, I want iPad 使用系统自适应 Tab 栏或侧边栏，so that 三 Tab 导航在平板仍顺手。
120. As a 用户, I want 书籍网格随屏幕宽度增加列数，so that 平板不浪费横向空间。
121. As a 用户, I want 列表、详情、评论与消息内容限制最大可读宽度并居中，so that 长行不会影响阅读。
122. As a 用户, I want 在 iPad 宽屏上以双页并排阅读分页内容，so that 阅读体验接近纸书。
123. As a 用户, I want 旋转屏幕或调整窗口大小后保持当前阅读位置，so that 不会丢失进度。
124. As a 用户, I want 听书、笔记、搜索、投票、勋章与设置页面在 iPad 上布局正常，so that 新功能在平板可用。

### 跨功能

125. As a 用户, I want 游客可用的功能在未登录时正常打开，写操作展示登录页并在登录后留在当前页面，so that 不丢上下文。
126. As a 用户, I want 会话失效时按现有机制提示重新登录，so that 我能恢复。
127. As a 用户, I want 列表与面板在加载中显示骨架或进度、空状态与错误重试，so that 状态清晰。
128. As a 用户, I want 内容层不使用 Liquid Glass，功能层玻璃遵循 Reduce Transparency 回退，so that 可读性与性能稳定。
129. As a 用户, I want 支持 Dynamic Type、VoiceOver、Reduce Motion 与深色模式，so that 无障碍可用。
130. As a 用户, I want 日志与仓库不出现 `security_key`、密码或站点正文，so that 隐私安全。

## Implementation Decisions

### 范围与导航

- 第三版主题为「阅读增强与站点补全」，覆盖听书、划词笔记与书摘、全书搜索、分享卡片、阅读统计、书签同步、热搜、签到福利与自动签到、动态投票、动态转发、勋章中心、个人资料编辑、iPad 与横屏适配。
- 保持三 Tab 信息架构：发现、书架、我的。
  - 阅读器顶部控制条新增「听书」按钮与「更多」菜单；完整布局下「更多」菜单包含「搜索本书」「笔记与书摘」，紧凑布局并入现有更多菜单；听书播放时在底部显示迷你控制条，点击打开播放器面板。
  - 阅读器文字选择菜单在现有「发表段评」之外增加「高亮」「写笔记」「查词典」「分享摘录」；动作只对同一段落内的非空选区出现。
  - 「我的」新增「阅读统计」「笔记与书摘」入口，游客也可进入；登录用户新增「签到福利」入口与今日签到状态、新增「勋章」入口与已佩戴勋章条，个人资料区提供「编辑资料」入口。
  - 搜索页在查询为空时增加「热搜榜」区块，搜索历史保留。
  - 动态卡片底部新增转发按钮与转发数、投票入口行与引用卡片；动态详情复用同一投票面板与引用卡片；发布动态面板新增投票配置。
  - 用户主页与评论作者行展示佩戴勋章图片，无图片时回退现有徽章文字或徽章名称。
- 新增导航目的地：签到福利、勋章中心、阅读统计、笔记与书摘、编辑资料；阅读器内新增听书面板、本书搜索、笔记列表、笔记编辑 sheet；动态新增投票面板与转发面板。
- 游客态与登录态：听书、划词笔记、全书搜索、分享卡片、阅读统计、本地书签与笔记对游客开放；签到、投票、转发、勋章中心写操作、个人资料修改、在线书签同步需要登录；无会话时展示登录页，登录后回到原页面。
- App 启动或会话恢复为登录态时运行自动签到检查；游客跳过自动签到，不发起签到请求。

### API 契约

- 新增接口全部走主 BFF `https://www.lightnovel.fun/api/pc-proxy`，`POST application/json`，`security_key` 放在请求体顶层；成功响应 `{code: 0, data, t}`；读请求保留一次瞬时错误重试，写请求不重试。接口契约明细见 [research/01-site-remaining-api.md](research/01-site-remaining-api.md)。
- 动态投票：
  - 发布复用 `/api/dynamic/publish-short-post-v1`，在原短动态字段基础上增加 `poll_json`（JSON 字符串）：`{title, description, deadline_at, allow_multiple, max_choices, options: [{id, text, image, image_url}]}`；`deadline_at` 格式 `YYYY-MM-DD HH:mm:ss`；单选 `max_choices = 1`，多选 `max_choices = options.count`；投票标题 ≤32 字、说明 ≤80 字、选项 2–6 个、选项文本 ≤20 字、截止时间不早于当前时间 + 30 分钟。
  - 投票：`/api/dynamic/submit-poll-vote-v1`，请求 `security_key`、`dynamic_id`、`option_ids`（数组）、`request_id`（`poll-vote-<dynamicID>-<timestamp>`）；响应中的动态或投票对象按动态投票字段解析并写回动态详情与动态流缓存。
  - 动态项解析增加投票字段：来源 `poll` / `vote` / `poll_json`；字段 `id`、`title`、`description`、`deadline_at`、`participant_count`、`ended`、`viewer_voted`、`allow_multiple`、`options[]`；选项字段 `id`、`text`、`image`、`vote_count`、`percent`、`voted`，兼容站点双写法（`options` / `vote_options`、`participant_count` / `vote_user_count` / `total_votes`、`allow_multiple` / `multiple` 等）。
- 动态转发：
  - `/api/dynamic/publish-repost-v1`，请求 `security_key`、`quote_dynamic_id`、`content`（≤300 字，可空）、可选 `topic_tags`、`feed_scope: "follow"`、`request_id`（`repost-<timestamp>-<random>`）；响应 `{dynamic_id, quote_dynamic_id, noop, dynamic}`。
  - 动态项增加 `repost_count` 与 `quote_dynamic`；`quote_dynamic` 解析 `dynamic_id`、`author.nickname`、`event_text`、`title`、`summary`、`unavailable`；兼容 `repost_count` / `share_count`、`quote_dynamic` / `quoteDynamic` 写法与 `dynamic_reposted` 等事件文案。
- 勋章中心：
  - `/api/bff/my-medal-center-v1`（`security_key, page, pageSize`，`pageSize ≤ 50`，商城每页 24）返回 `equipped_limit`、`equipped_count`、`equipped_items`/`equipped_medals`、`task_medals` 分组（`group_id`、`title`、`description`、`items[]`）、`exchange_medals`（`list`、`page_info`）或 `goods`。
  - `/api/bff/my-medals-v1` 返回 `list`；`/api/bff/toggle-my-medal-v1`（`security_key, medal_id, act` 取 `equip` 或 `unequip`）；`/api/bff/claim-my-medal-v1`（`security_key, task_id`，取值使用勋章条目 id）；`/api/bff/exchange-my-medal-v1`（`security_key, goods_id`，缺失时回退勋章 id）。
  - 勋章字段兼容：`medal_id`/`id`/`goods_id`、`name`/`title`、`image`/`img`/`icon`/`icon_url`、`equipped`/`equip`、`can_equip`、`owned`/`has_owned`/`obtained`、`claimable`/`can_claim`/`can_exchange`、`status_text`/`state_text`、`coin_price`/`price`/`cost`/`coin`、`description`/`condition_text`/`condition`/`requirement`、`validity_text`、`group_key`、`group_title`、`goods_id`。
- 个人资料：
  - `/api/bff/update-my-profile-v1`，请求 `security_key` 加 `nickname` 或 `signature`；昵称 2–16 字、签名 ≤48 字；错误码 `1006` 映射「昵称已被使用」，`1007` 映射「昵称长度不符合要求」，`1009` 映射「签名长度不符合要求」。
  - `/api/bff/upload-my-avatar-v1`，multipart 字段 `security_key`、`file`、`scene=user_avatar`；站点在配置签名密钥时使用签名 multipart，App 先按普通 multipart 发送，失败展示接口错误信息并记录待复核。
- 书签同步：
  - `/api/bff/get-bookmarks-v1`（`security_key, book_id`）返回 `list[{id, chapter_id, chapter_title, position, label, created_at}]`。
  - `/api/bff/add-bookmark-v1`（`security_key, book_id, chapter_id, position` 四舍五入整数、`label`）；响应 `{id}`。
  - `/api/bff/delete-bookmark-v1`（`security_key, bookmark_id`）。
  - `position` 使用当前阅读进度的 `reading-text-v1` 绝对文本偏移；发布前用真实账号复核站点对 `position` 的坐标口径。
- 热门搜索：`/api/dynamic/hot-search-v1`，请求 `{}`，响应兼容 `list`、`items` 或数组，条目取 `title`/`keyword`/`word`/`name`、可选 `badge`/`tag`/`label`、`url`/`link`；不需要登录。
- 签到福利：
  - 签到状态：`/api/bff/welfare-sign-detail-v1`，请求 `{security_key}`（登录用户必须带）；响应包含 `enabled`、`title`、`sub_title`、`status`、`button_text`、`button_action`、`claimable`、`claimed`、`progress`、`total_progress`、`current_day`、`campaign_key`、`campaign_mode`、`popup`、`rewards[{day, reward_amount, claimed, claimable}]`、`last_success_date`、`request_id`、`server_time`；兼容 `signed`/`is_signed`/`signed_today`/`today_claimed`/`today_signed` 等状态写法。
  - 领取今日签到：`/api/bff/claim-welfare-sign-v1`，请求 `{security_key}`；站点实际响应包含 `already_claimed`、`wallet{coin,balance,today_coin}` 与完整 `sign_in`，兼容 `reward_amount`、`balance`、`streak_days` 写法，字段缺失时按 0/空处理并在领取后重新拉取签到状态。
  - 判定已签到：`claimed == 1`、`status` 为 `signed`/`claimed`/`completed`、`button_action` 为 `claimed`/`signed`，或当前天奖励 `claimed == 1`；已签到时禁止调用领取接口。
  - 判定可签到：`enabled == 1`、未签到且 `claimable == 1`（或 `button_action` 明确为 `claim`/`sign_in`）；不满足时不自动调用领取接口。
  - 第三版不调用 `welfare-home-v1` 的浏览赚轻币、睡觉赚轻币、宝箱与普通任务模块。
- 动态 DTO 与消息、用户主页、评论作者映射补充勋章图片字段：从 `medals`、`medal_list`、`medal_image_urls` 提取图片 URL，保留现有名称回退。

### 数据模型与持久化

- `DynamicPoll`：`id`、`title`、`description`、`deadlineAt`、`participantCount`、`ended`、`voted`、`allowsMultiple`、`selectedOptionIDs`、`options`；`DynamicPollOption`：`id`、`text`、`imageURL`、`voteCount`、`percent`、`selected`。
- `DynamicPollDraft`：`title`、`description`、`deadline`、`allowsMultiple`、`options`（`id`、`text`、`imageURL`）；`DynamicPublishDraft` 增加可选 `poll`。
- `QuoteDynamic`：`id`、`authorName`、`eventText`、`title`、`summary`、`unavailable`；`DynamicItem` 增加 `poll`、`repostCount`、`quoteDynamic`。
- `RepostDraft`：`quoteDynamicID`、`content`、`topicTags`；`RepostResult`：`dynamicID`、`quoteDynamicID`、`noop`、`dynamic`。
- `Medal`：`id`、`name`、`imageURL`、`equipped`、`canEquip`、`owned`、`canClaim`、`statusText`、`price`、`conditionText`、`validityText`、`groupKey`、`groupTitle`、`goodsID`；`MedalGroup`：`id`、`title`、`description`、`medals`；`MedalCenter`：`equippedLimit`、`equippedCount`、`equippedMedals`、`taskGroups`、`shopMedals`、`shopPage`、`shopPageSize`、`shopTotal`。
- `PublicUser` 与 `CommentAuthor` 的勋章从名称数组扩展为带名称与图片 URL 的徽章列表；保留 `badges`/名称兼容旧响应。
- `Bookmark` 增加 `serverID: String?` 与 `label: String?`；现有 `absoluteTextOffset`、`progressPercent`、`chapterTitle`、`volumeTitle` 保留。游客书签用本地 UUID；登录用户书签以 `serverID` 为准，并在本地缓存一份。
- `Annotation`：`id`、`bookID`、`chapterID`、`volumeID`、`chapterTitle`、`bodyVersion`、`paragraphNo`、`paragraphHash`、`anchorCoordinate`（`reading-text-v1` 或 `paragraph-utf16`）、`anchorStart`、`anchorEnd`、`paragraphStartUTF16`、`paragraphEndUTF16`、`quote`、`note`、`color`、`createdAt`、`updatedAt`、`orphaned`；`AnnotationColor` 取 `yellow`、`green`、`blue`、`pink`；锚点优先使用 `reading-text-v1` 绝对偏移，缺失时回退段落号 + 段落内 UTF-16 范围；笔记最长 500 字。
- `AnnotationStore` 为按 UID 作用域隔离的 JSON 文件仓库（`annotations.json`），读采用内存缓存、写采用原子替换；退出登录切换作用域，不删除数据；游客使用 `guest` 作用域。
- `ReadingActivityStore` 按 UID 作用域保存 `reading-stats.json`：`dailySeconds: [yyyy-MM-dd: Int]`、`bookSeconds: [bookID: Int]`、`completedChapters: Set<String>`（`bookID:chapterID`）；同时记录 `bookTitles` 供统计页显示书名。写入节流到每 30 秒与暂停/退出时落盘。
- `ReadingStatsSnapshot` 与聚合器输出：范围总时长、每日时长序列、连续天数、阅读天数、读完章节数、年度汇总、最常阅读书籍。
- `ReadAloudSettings`：`voiceIdentifier`、`rate`（0.5–2.0，默认 1.0）；保存在本机 UserDefaults，不随站点阅读设置同步；定时关闭与当前播放位置只在会话内保留。
- `ShareCardContent`：书籍卡片与书摘卡片内容结构（封面 URL、书名、作者、摘录、章节、站点链接、占位标题）；渲染使用 SwiftUI `ImageRenderer`，输出 PNG。
- `HotSearchItem`：`id`、`title`、`badge`、`url`；`BookSearchHit`：`chapterID`、`chapterTitle`、`paragraphNo`、`anchorOffset`、`snippet`、`matchRange`；`BookSearchResult`：`hitsByChapter`、`searchedCount`、`skippedLockedCount`、`failedCount`。
- `ProfileEditDraft`：`nickname`、`signature`、`avatarData`；`ProfileUpdateResult`：更新后的昵称、签名、头像 URL。
- `SignInDetail`：`enabled`、`title`、`subtitle`、`status`、`buttonText`、`buttonAction`、`claimable`、`claimed`、`progress`、`totalProgress`、`currentDay`、`campaignKey`、`campaignMode`、`rewards`、`lastSuccessDate`、`serverTime`；`SignInDay`：`day`、`rewardAmount`、`claimed`、`claimable`；`SignInClaimResult`：`rewardAmount`、`balance`、`streakDays`。
- `SignInStateStore` 按 UID 作用域保存本地签到状态（`sign-in-state.json`）：`lastSignedDate`、`lastCheckedDate`、`lastServerDate`、`lastRewardAmount`、`lastBalance`；用于同一天跳过重复请求与跨日重新检查；退出登录切换作用域，不删除数据。
- `DailySignInCoordinator` 由 `AppEnvironment` 持有，串行执行自动签到与手动签到，维护当前 `SignInDetail`、进行中任务与最近一次结果；向界面发布状态变化与成功提示事件。

### 交互与行为

#### 听书

- 使用 `AVSpeechSynthesizer` 与系统 `AVSpeechSynthesisVoice`，不接入在线或第三方语音；语音列表默认优先 `zh-CN`、`zh-TW`、`zh-HK`，同时允许选择其他系统语音；未选中语音时选择系统默认中文语音。
- 朗读以段落为队列单位，按中文句末标点与换行切分为句子，逐句合成并在正文高亮当前句子；段落切换时更新章节内进度。
- 从当前页首个段落开始；每章结束自动衔接下一章（可用已有章节导航与预取），遇到锁定章节或无权限章节停止并提示前往网页处理。
- 播放状态机包含 idle、playing、paused、finished、interrupted；进入阅读器后打开面板不会自动开始，用户点击播放后开始；暂停、继续、上一段、下一段、章节切换均可用。
- 音频会话使用 `.playback` + `.spokenAudio`，首次播放时激活；`Info.plist` 增加 `UIBackgroundModes = ["audio"]`；配置 `MPNowPlayingInfoCenter`（书名、章节名、封面、播放状态）与 `MPRemoteCommandCenter`（播放、暂停、上一章、下一章）；观察到中断时暂停，耳机拔出时暂停。
- 播放期间正文页自动翻到当前朗读段落所在页；用户手动翻页、点击正文或修改阅读设置时暂停朗读；关闭阅读器、弹出系统音频中断或播放结束停止会话。
- 定时关闭支持 15/30/60 分钟与本章结束；到点暂停并保留播放位置；定时器使用可注入时钟以便测试。
- 语音无可用中文语音时展示系统提示并允许选择其他语音；语音切换对后续句子生效，语速调整立即对后续句子生效。
- 听书迷你条显示书名/章节、播放暂停、停止与展开按钮；不遮挡底部阅读器控制条，内容层不使用玻璃。

#### 划词笔记与书摘

- 仅在单段落选区显示高亮、写笔记、查词典、分享摘录；跨段落选区仅保留系统复制等动作；继续保留现有「发表段评」条件。
- 高亮渲染在正文 attributed string 上叠加半透明背景色，不改变行高、分页与文本选择行为；分页与滚动模式都支持；点击高亮文字打开笔记详情/编辑器。
- 新增高亮默认使用上次选择的颜色（默认黄色）；「写笔记」打开编辑器并预填摘录；编辑器支持颜色切换、摘录预览、最多 500 字笔记、保存、删除与分享。
- 锚点解析顺序：同 `bodyVersion` 且 `reading-text-v1` 锚点可用时按绝对偏移定位；否则按段落号 + 段落 hash 与摘录文字在该章节段落中查找匹配（优先唯一匹配）；仍找不到时标记 `orphaned = true`，正文不渲染，列表显示「正文已更新」。
- 笔记列表按章节与锚点排序；点击条目加载对应章节并跳转到包含锚点的页面，短暂闪烁高亮；支持删除；全局「笔记与书摘」按书籍分组，点击进入该书的笔记列表。
- 查词典调用 `UIReferenceLibraryViewController`；仅在系统 `dictionaryHasDefinition(forTerm:)` 为真时展示，否则提示「系统词典暂无释义」；查询词去掉首尾空白与常见标点。
- 导出使用系统分享面板输出 Markdown/纯文本：按书分组，包含章节标题、摘录与笔记。
- 本地持久化按 UID 隔离，退出登录不清空数据；游客数据放在 `guest` 作用域；不写入站点、不写日志。

#### 全书搜索

- 搜索入口在阅读器「更多」菜单；打开后为 sheet，顶部搜索框，下方进度与结果；输入防抖 250ms，关键词去除首尾空白后至少 1 个字符。
- 搜索范围为该书全部章节；先查 `ChapterCache` 中已缓存章节并立即展示部分结果，再对未缓存的公开可读章节按并发 3 加载章节正文并搜索；锁定章节（轻币未解锁、勇者权限不足）跳过并计入 `skippedLockedCount`。
- 停止条件：用户修改关键词、清空输入或关闭面板时取消进行中的加载与搜索任务；单个章节加载失败计入 `failedCount` 并在结果顶部提示，可点击重试失败章节。
- 匹配规则：普通文本子串匹配；中文按字面匹配，拉丁字母大小写不敏感；忽略 `[res]` 图片占位与图片块；返回每个命中所在章节、段落号、段落文本偏移、上下文片段与命中范围；全书最多保留 200 条命中，按目录顺序分章展示。
- 结果行显示章节标题、上下文片段与高亮关键词；点击结果关闭搜索面板，加载目标章节到包含命中锚点的页面，并临时高亮命中文字 2 秒。
- 空白状态区分「未输入」「搜索中」「无结果」「全部章节失败」；已缓存章节的离线搜索可直接完成。

#### 分享卡片

- 书籍卡片入口在书籍详情页导航栏「分享」；书摘卡片入口在阅读器选区「分享摘录」、笔记详情与笔记列表。
- 卡片尺寸固定 360×480pt，使用 `ImageRenderer` 以 3x 生成 1080×1440 PNG；卡片固定浅色纸张底与深色文字，不随 App 深色模式变化；书籍卡片包含封面、书名、作者、站点链接 `https://www.lightnovel.fun/book/<bookID>` 与「LKS」标识；书摘卡片包含摘录（最多 160 字，超出截断加省略号）、书名、作者、章节标题（可选）与站点链接。
- 封面优先取图片缓存，未命中时先加载；加载失败或超时使用带书名的纯色占位；渲染过程不阻塞主线程。
- 分享流程把 PNG 写入临时目录或 `Caches/ShareCards/`，通过 `UIActivityViewController`/`ShareLink` 分享，同时附带站点链接文本；分享完成后按需清理临时文件；不上传任何内容到站点或第三方。
- 卡片预览提供无障碍标签，包含书名、作者与「分享卡片」说明；卡片文本支持长书名自动缩小字号但不截断书名。

#### 阅读统计

- 计时条件：阅读器处于前台且可见、App 处于 active；应用进入后台、退出阅读器或超过 5 分钟没有翻页/滚动/点击/设置变更时暂停计时；下一次交互恢复计时。
- 「读完章节」在阅读器到达章节末页后翻页进入下一章或退出阅读器时记录一次；同一 `bookID:chapterID` 去重；锁定章节与无法加载的章节不计入。
- 日期分桶使用本地日历 `yyyy-MM-dd`；连续天数按最近有阅读记录的日期向过去连续计算；阅读天数按去重日期数计算。
- 统计页结构：顶部摘要卡片（累计时长、今日时长、连续天数、阅读天数、读完章节数）；范围分段（本周/本月/本年/全部）；柱状图（Swift Charts，按日/周/月聚合）；最常阅读书籍前三；年度总结卡片（当前年份总时长、阅读天数、读完章节数、最常阅读的书）；底部「清空统计」按钮带二次确认。
- 统计页不请求站点接口；所有聚合在本地完成，切换范围只重算内存快照；数据按 UID 作用域保存，退出登录不删除；清空只影响当前作用域。

#### 书签同步

- 登录用户进入阅读器或目录时调用 `get-bookmarks-v1` 读取该书书签，成功后用站点结果覆盖本地 `bookmarkStore` 中该书缓存并刷新列表；读取失败时使用本地缓存并保留重试入口。
- 登录用户新增书签先调用 `add-bookmark-v1`，成功后把返回的 `id` 写入 `serverID` 并更新本地缓存；失败时提示原因且不新增本地记录（保留原页面）。
- 登录用户删除书签调用 `delete-bookmark-v1`；成功后删除本地记录；失败时保留并提供提示。
- 游客保持现有本地增删流程，不改用站点接口。
- 升级首次同步：登录用户在本地作用域已有旧书签且站点该书记录为空时，把本地书签逐条上传（`position` 取 `absoluteTextOffset`，`label` 取章节标题或「未命名书签」），全部成功后以站点列表覆盖本地缓存；站点已有记录时以站点列表为准，本地旧缓存仅保留为离线兜底。
- 书签标签默认使用章节标题；目录/书签列表显示标签，无标签显示章节标题。

#### 热门搜索

- 搜索页查询为空时展示「热搜榜」；首次进入请求 `hot-search-v1`，结果在内存中缓存 10 分钟；下拉刷新或缓存过期时重新请求。
- 条目展示序号、标题与可选角标；点击条目把标题填入搜索框并立即执行搜索；请求失败隐藏热搜区块并保留搜索历史与输入，不弹出阻塞错误；再次下拉刷新重试。
- 热搜接口不需要登录；游客与登录用户都请求并展示。

#### 签到福利与自动签到

- 触发时机：App 启动并完成会话恢复后（登录态）、会话从游客或恢复中变为登录态后，以及 App 回到前台且本地日期已变化时；同一自然日内每个账号最多执行一次自动签到流程；同一天内重复回到前台、切换页面或重复点击不重复触发。
- 自动签到流程由 `DailySignInCoordinator` 串行执行，带单飞保护：
  1. 游客直接跳过，不请求签到接口。
  2. 读取当前 UID 的 `SignInStateStore`；若 `lastSignedDate` 等于今天（优先使用上次响应 `server_time` 的日期，缺失时用本地日历日期），直接视为今日已签到，不请求签到状态与领取接口。
  3. 请求 `welfare-sign-detail-v1` 获取状态并更新界面。若判定已签到，写入 `lastSignedDate`、`lastCheckedDate`、`lastServerDate`，不调用领取接口。
  4. 若未签到且判定可签到，调用一次 `claim-welfare-sign-v1`；成功后写入 `lastSignedDate`、`lastCheckedDate`，用响应更新轻币余额（缺失时刷新 `myProfile`），并发布成功提示事件「签到成功，获得 X 轻币」；随后重新拉取签到状态或按响应更新七日格子。
  5. 若未签到但不可签到（如活动未开始或服务端返回不可领），记录 `lastCheckedDate`，不调用领取接口，界面展示服务端状态文案。
- 已签到判定与可签到判定按 API 契约执行；任何已签到信号都阻止领取请求。领取接口返回「已签到」「重复领取」等业务错误时视为今日已签到，刷新状态并按已签到处理，不展示错误弹窗。
- 自动流程失败（网络错误、超时或非会话失效错误）不阻塞启动与页面使用，不弹阻塞对话框，不写入 `lastSignedDate`；同一次启动不自动重试，下次启动或跨日后再次尝试，签到福利页与「我的」卡片提供手动重试。
- 手动签到：签到福利页主按钮「立即签到」在已签到或不可签到时禁用；可签到时点击调用领取接口，展示加载状态，成功后刷新状态、轻币余额与七日格子并提示奖励，失败时在按钮上方展示错误信息并保留重试。
- 签到福利页面：ScrollView 内容最大宽 820pt 居中；顶部显示服务端 `title` 与 `sub_title`；今日状态卡展示今日状态（已签到 / 可签到 / 暂不可签到）、今日奖励或已领奖励、明日提示、轻币余额、本轮进度 `progress / totalProgress` 与分段进度条、最近成功日期（存在时），右侧为签到印章；七日奖励格按宽度自适应（紧凑 4+3、iPad 常规宽度 7 列、辅助功能字号 2 列），按 `rewards` 的 day 排序，每格显示第 N 天、轻币奖励数与已领/可领/未到状态，当前天高亮；下方为可展开的签到规则说明；主按钮通过 `safeAreaInset` 固定在 Tab 栏上方，无需滚动即可触达。进入页面时刷新签到状态，不自动调用领取接口；加载中显示骨架，加载失败显示重试，已有数据刷新失败时保留内容并内联重试；游客显示登录引导并打开登录页。
- 「我的」签到福利入口：显示标题、今日状态与轻币余额；登录用户可点击进入签到福利页，游客显示「登录后签到」并点击打开登录页；自动签到成功后入口状态与余额立即更新。
- 会话切换：退出登录、切换账号时重置协调器与内存状态，并按新 UID 读取本地签到状态；不同账号的 `lastSignedDate`、`lastCheckedDate` 互不影响。
- 自动签到请求只发送 `security_key`，不携带其他用户数据；不调用 `welfare-home-v1` 的浏览赚轻币、睡觉赚轻币、宝箱与普通任务模块。

#### 动态投票

- 发布动态面板新增「投票」入口，打开投票配置 sheet：标题（≤32 字）、说明（≤80 字，选填）、2–6 个选项（文本 ≤20 字，可附带 1 张选项图片）、单选/多选、截止时间（默认明天同一时间，最小当前时间 + 30 分钟）。
- 校验未通过时在投票 sheet 内显示明确错误并保留输入：标题必填、有效选项至少 2 个、选项数不超过 6、截止时间满足最小时间；选项图片上传复用 `upload-image-v1`（`scene=dynamic`），单张失败可重试或移除。
- 投票配置保存到发布草稿；发布时把 `poll_json` 作为 JSON 字符串传给 `publish-short-post-v1`；发布成功后关闭面板并刷新动态流；失败保留草稿与投票配置。
- 动态卡片显示投票入口行：标题、参与人数与状态（未参与「参与」、已参与「已参与」、已到期「已到期」与「查看投票」）；动态详情完整显示投票选项与结果。
- 投票面板为 sheet：显示投票标题、说明、发起人、参与人数、单选/多选标记、截止状态、选项与结果；未投票且未到期时可选择，单选仅选一项，多选最多选择选项总数；提交前校验至少选择一项；提交调用 `submit-poll-vote-v1`，成功后用响应投票对象更新详情与动态流缓存，失败保留已选选项并显示原因。
- 已投票或已到期状态只读展示各选项票数、百分比与进度条；`participantCount` 与选项百分比由接口返回，缺失百分比时按票数/总票数计算；投票结束时间到达后自动切换已到期状态。
- 游客点击投票入口或提交投票时展示登录页；登录成功后回到动态详情并保留当前滚动位置。

#### 动态转发

- 动态卡片底部在点赞、评论、收藏之外新增转发按钮与 `repostCount`（为 0 时只显示图标或「转发」）；自己的动态不显示转发按钮。
- 转发面板为 sheet：顶部原动态预览（作者头像/昵称、正文摘要、图片缩略图或关联书籍），附言多行输入（≤300 字）、话题选择（复用 `get-topic-tags-v1`），可选表情；提交按钮「转发」。
- 提交调用 `publish-repost-v1`；`noop` 为真时不增加转发数并关闭面板；成功且 `noop` 为假时把返回动态插入动态流顶部（如动态流存在）、更新原动态 `repostCount` 并刷新详情缓存；失败保留附言与话题并显示原因。
- 转发后的动态在动态流与详情显示事件文案（「转发了动态」）与引用卡片：显示原动态作者、事件文案或标题/摘要；点击引用卡片进入原动态详情；`unavailable` 为真时显示「原动态不可见」。
- 游客点击转发展示登录页；自己的动态、被删除或不可见的动态不显示可点击的转发入口。

#### 勋章中心与个人资料

- 「我的」资料区展示已佩戴勋章图标（最多 `equippedLimit` 个，默认 5 个）；点击「勋章」进入勋章中心。
- 勋章中心页面分三个分段/区域：
  - 佩戴：显示已佩戴数量/上限与全部我的勋章；点击勋章切换佩戴状态，逐项调用 `toggle-my-medal-v1`；超过上限时拒绝操作并提示；保存失败回滚状态并提示。
  - 任务：按 `task_medals` 分组展示标题、条件文案、状态文案与领取按钮；可领取且未拥有时显示「领取」，调用 `claim-my-medal-v1`（`task_id` 使用勋章条目 id）；成功刷新中心并提示新徽章，失败提示原因；已领取显示「已获得」，未达成显示状态文案。
  - 兑换：分页（每页 24）展示商城勋章、名称、条件/描述与轻币价格；点击未拥有的勋章弹出确认对话框（显示消耗轻币与余额），确认后调用 `exchange-my-medal-v1`（`goods_id`）；成功后刷新勋章中心与轻币余额并提示，失败展示接口消息；加载到底部加载下一页。
- 勋章中心与个人资料修改需要登录；游客打开勋章中心显示登录引导；`my-medal-center-v1` 首次加载失败显示错误与重试。
- 公开用户主页与评论作者行展示佩戴勋章图片：优先使用 `medal_image_urls` 或 `medals[].image`，最多展示 5 个；无图片 URL 时保留现有文字徽章或隐藏空项；图片使用缓存与占位，不阻塞页面。
- 个人资料编辑：
  - 昵称输入 2–16 字，提交前本地校验；服务端错误码 1006/1007 映射到对应中文提示；成功后更新会话资料与「我的」显示，并使该用户的公开主页缓存失效。
  - 签名最多 48 字，允许为空；错误码 1009 映射提示；成功更新会话资料。
  - 头像选择使用系统相册选择器，进入方形裁剪界面（拖动与缩放），输出 1024×1024 JPEG（质量 0.9）；上传调用 `upload-my-avatar-v1`（multipart：`security_key`、`file`、`scene=user_avatar`）；上传失败提示接口错误并保留预览可重试；成功后更新会话头像与缓存。
  - 编辑页取消不发请求；有未保存修改时二次确认放弃；保存中禁用重复提交。

#### iPad 与横屏

- 工程启用 iPad：`TARGETED_DEVICE_FAMILY = "1,2"`；iPhone 支持竖屏与左右横屏；iPad 支持竖屏、倒置与左右横屏。
- 主导航保持三 Tab；在 iPad 上使用系统自适应 Tab 栏/侧边栏（`.tabViewStyle(.sidebarAdaptable)`），iPhone 保持现有底部 Tab 栏。
- 网格类页面（发现、搜索、书架、用户主页书籍与公开书架、其他版本）改为自适应列数：封面最小宽度 112pt，随可用宽度增加列数；间距沿用 12/20。
- 纵向内容页面（书籍详情、评论列表、动态、消息、私信、设置、统计、笔记、勋章、编辑资料、投票/转发面板）在 regular 宽度下限制内容最大宽度 820pt 并居中；iPhone 保持现有边距。
- 阅读器在 regular 水平尺寸类下使用双页并排模式：按半幅页宽重新分页，两页之间保留 16pt 中缝；翻页以跨页为单位；iPhone 与非 regular 宽度保持单页模式；上下滚动模式在宽屏下限制正文列宽 680pt 并居中。
- 尺寸变化（旋转、分屏、Stage Manager 调整）后重新分页并使用当前锚点恢复页面位置；不丢失阅读进度、当前章节与听书当前位置；搜索/笔记 sheet 保持打开状态。
- 听书播放器、笔记列表、全书搜索、投票/转发面板、勋章中心与个人资料编辑在 iPad 采用系统自适应 sheet 宽度，不出现内容截断；iPad 上系统返回手势与现有阅读器翻页手势不冲突。
- iPad 与横屏适配不新增多窗口场景声明；支持系统 Split View/Stage Manager 按窗口大小自适应。

### 网络、缓存与错误

- 扩展 `APIClient` 协议：签到（状态、领取）、动态投票、动态转发、勋章中心（获取、我的勋章、佩戴、领取、兑换）、个人资料（更新、上传头像）、书签（读取、新增、删除）、热门搜索方法；`BFFAPIClient` 实现，`FakeAPIClient` 同步扩展记录调用参数。
- 新增 DTO 映射测试覆盖签到详情与七日奖励、签到领取结果、投票、转发引用、勋章、书签、热搜、个人资料错误码、勋章图片 URL 的双写法兼容与分页换算。
- 签到状态由 `DailySignInCoordinator` 在内存持有，供「我的」卡片与签到福利页共享；`SignInStateStore` 按 UID 持久化 `lastSignedDate`、`lastCheckedDate`、`lastServerDate` 与最近奖励/余额；签到状态读取允许一次瞬时错误重试，领取请求不重试；自动流程失败不写 `lastSignedDate`，下次启动重试。
- 动态缓存：投票提交与转发成功后使对应动态详情与动态流缓存失效；勋章中心不进入长期缓存，页面进入与操作后重新请求，保留上次数据用于加载中展示；热搜内存缓存 10 分钟；书签使用本地缓存与站点同步。
- 错误与空状态：所有新列表与面板提供加载中、空状态、错误重试；投票/转发/勋章/资料保存失败均保留输入或原状态并显示接口消息；签到自动流程失败不阻塞启动，手动签到失败显示错误并可重试；`code: 8` 沿用 `SessionManager` 清理会话并提示重新登录。
- 图片上传复用现有 `ImageCompressor`：选项图片最长边不超过 1600 像素并转 JPEG；头像裁剪上传 1024×1024 JPEG；单张失败可重试。
- 全书搜索的章节加载复用 `ChapterCache` 与 `chapterDetail`/`chapterParagraphs` 请求；搜索任务可取消；失败章节单独计数并允许重试。

### 隐私与安全

- 笔记与阅读统计按 UID 作用域保存在本机；听书语速与音色保存在本机 UserDefaults；两类数据都不写入站点、不记录到日志。
- 签到状态与领取请求只发送 `security_key`；本地只保存签到日期、奖励与余额，不保存 `request_id` 等请求标识；`server_time` 仅用于推导签到日期。
- 书签同步只在登录后发送 `book_id`、`chapter_id`、`position`、`label` 等必要字段，不发送正文。
- 分享卡片在本地渲染，只把用户选择的图片交给系统分享面板；封面从站点图片地址加载，不携带 `security_key` 或 Cookie。
- 日志、测试快照与仓库不保存 `security_key`、密码、站点正文或笔记正文；示例数据使用假数据。

## Testing Decisions

- 好测试只验证外部行为：给定假 API 响应、临时存储目录或纯输入，断言 ViewModel 状态、领域模型输出、调用参数与用户可见结果；不测试私有方法、布局细节或实现细节。
- 首选并保留现有测试 seam：
  - 网络统一走现有 `APIClient` 协议；`FakeAPIClient` 扩展新方法并记录调用参数；DTO 映射使用现有 `MockURLProtocol` 固定 JSON fixtures。
  - 本地存储沿用 `FileStore` 与可注入 `directory` 的仓库初始化方式（参考 `BookmarkStoreTests`），测试使用临时目录并清理。
  - 纯逻辑抽为无状态引擎：`BookSearchEngine`、`AnnotationAnchorResolver`、`ReadingStatsAggregator`、`TTSPlaybackController`、`ShareCardContentBuilder`、自适应布局计算；不依赖 SwiftUI 视图即可测试。
  - 听书通过 `SpeechEngine` 轻量包装隔离 `AVSpeechSynthesizer`，测试注入假引擎与假时钟；这是本版唯一新增的本地测试 seam，不新增网络协议。
- 模块与测试范围：
  - DTO 映射：签到详情与七日奖励、签到领取结果、动态投票多写法、转发引用与 `unavailable`、勋章中心字段与分页、书签列表、热搜、动态/用户勋章图片字段、个人资料错误码。
  - ViewModel 与协调器：`DailySignInCoordinator`/`SignInViewModel`（游客跳过、本地当日已签到跳过、状态已签到不调用领取、可签到调用一次领取、并发单飞、不可签到不领取、领取返回已签到按已签到处理、网络失败不阻塞且下次启动重试、跨日重新检查、账号切换隔离、成功后更新余额与提示、手动签到重试与禁用态）、`PublishDynamicViewModel`（投票校验与 payload）、`DynamicFeedViewModel`/`DynamicDetailViewModel`（投票、转发、计数与缓存失效）、`MedalCenterViewModel`（佩戴上限、领取、兑换、分页、游客）、`AccountViewModel`（资料编辑与错误映射、签到状态展示）、`SearchViewModel`（热搜加载与点击）、`ReaderViewModel`（书签同步与迁移）、`AnnotationEditorViewModel`、`BookSearchViewModel`。
  - 引擎：`BookSearchEngine`（中文子串、拉丁大小写、上下文片段、命中上限、锁定跳过）、`AnnotationAnchorResolver`（版本一致、摘录回退、孤立映射）、`ReadingStatsAggregator`（每日分桶、连续天数、范围聚合、章节去重、5 分钟不活跃暂停）、`TTSPlaybackController`（队列推进、章节切换、定时关闭、暂停/恢复、中断）、`ShareCardContentBuilder`（截断、链接、无障碍文本）、签到已签到/可签到判定、布局计算（网格列数、双页分页配对与锚点恢复）。
  - 存储：`SignInStateStore`（按 UID 隔离、跨日、迁移与清空）、`AnnotationStore`、`ReadingActivityStore`、`BookmarkStore` 新字段与迁移、缓存失效与退出登录作用域隔离。
- 既有测试模式可直接复用：`DynamicAPIMappingTests`、`PublishDynamicAPIMappingTests`、`PublishDynamicViewModelTests`、`DynamicFeedViewModelTests`、`DynamicDetailViewModelTests`、`BookmarkStoreTests`、`ReaderPaginationViewModelTests`、`ReaderPageLayoutTests`、`ReaderViewModelCacheTests`、`SearchViewModelTests`、`AccountViewModelTests`、`CommunityAPIMappingTests`、`UserProfileCacheTests`。
- UI 测试：签到福利入口的游客登录提示、签到福利页七日奖励格与手动签到按钮状态（依赖真实账号的签到提交用例保留 `XCTSkip`）、阅读器打开本书搜索并跳转命中、打开听书面板看到控制项与迷你条、笔记列表从预置数据进入并跳转、书籍详情分享入口打开卡片预览、搜索页热搜点击、发布投票校验、转发面板与引用卡片、勋章中心游客登录提示、资料编辑校验、iPad 模拟器启动与阅读器双页冒烟；依赖真实账号、真实音频输出或在线数据的用例保留 `XCTSkip`。
- 写接口（签到领取、投票发布与提交、转发、勋章佩戴/领取/兑换、昵称签名修改、头像上传、书签同步）在单元测试中用假客户端验证请求参数与失败分支；发布前用真实测试账号在真机或模拟器逐项手动验证一次。
- 听书后台播放、锁屏控制、音频中断，分享卡片实际渲染尺寸与 iPad 双页布局需要模拟器或真机手动验收；自动签到需在冷启动、重复前台激活、跨日与已签到账号下手动验证请求次数。

## Out of Scope

- 勇者答题：当前站点 Web 路由与生产 bundle 未发现对应入口或接口，不实现。
- 签到福利中的浏览赚轻币、睡觉赚轻币、宝箱与普通任务模块：依赖官方客户端计时/心跳或额外活动规则，第三版只做每日签到与自动签到。
- 长文文章发布、编辑、作者中心、文书管理工作台与长文原生阅读；长文条目继续通过站点网页查看。
- 个人页背景购买与更换、通知偏好设置、在线状态、用户黑名单管理（继续保留举报面板中的拉黑选项）。
- 消息推送（APNs）、后台刷新、小组件、Live Activity、Handoff。
- 整本离线下载与 EPUB 导出（站点网页的 EPUB 下载不集成到 App）。
- App Store 上架、TestFlight、公开分发与多语言界面。
- 内购、轻币充值、章节解锁；轻币仅用于调用站点已有的勋章兑换与签到接口，均需用户确认或符合用户指定的自动签到规则。
- 在线或第三方 TTS 语音服务（包括 Edge 等非官方接口）；听书只使用系统语音。
- 听书离线文件合成、音色克隆与自定义 SSML。
- 笔记与书签的站点端同步（站点没有笔记接口）；笔记只保存在本机。
- 阅读统计跨设备同步与云端备份。

## Further Notes

- 研究依据：[第一版 API 契约与现有客户端研究](../../lk-ios-client/research/01-api-contract.md)、[第二版社区接口复核](../lks-v2/research/01-community-api.md) 与 2026-12-28 对站点当前生产 bundle、BFF 与第三方客户端契约的复核（[第三版站点剩余能力接口复核](research/01-site-remaining-api.md)）。
- 站点事实（2026-12-28 复核）：签到福利通过 `welfare-sign-detail-v1` 读取状态、`claim-welfare-sign-v1` 领取；匿名调用签到详情返回 `code=0` 与 `status: "guest"`、七日奖励与 `server_time`，匿名调用领取返回 `code=8`；登录后的 `claimed`/`claimable`/`status`/`button_action` 与领取响应 `reward_amount`/`balance`/`streak_days` 来自站点旧版与第三方客户端契约。动态投票通过 `publish-short-post-v1` 的 `poll_json` 创建、`submit-poll-vote-v1` 投票；动态转发通过 `publish-repost-v1`，响应含 `noop` 与 `quote_dynamic`；勋章中心提供 `my-medal-center-v1`、`my-medals-v1`、`toggle-my-medal-v1`、`claim-my-medal-v1`、`exchange-my-medal-v1`；个人资料使用 `update-my-profile-v1` 与 `upload-my-avatar-v1`；书签使用 `get-bookmarks-v1`、`add-bookmark-v1`、`delete-bookmark-v1`；热搜使用 `hot-search-v1`。当前站点 Web 端没有勇者答题入口，长文写作与审核位于 `/write`、`/scribe` 与 `author-center-*` 作者工具。
- 风险与待复核：
  - 签到登录态状态字段与领取响应、投票发布/投票、转发、勋章领取/兑换/佩戴、个人资料修改、头像上传与书签同步仅依据站点契约与第三方客户端，尚未使用真实账号调用；发布前需用测试账号逐项验证请求字段、错误码与响应结构。
  - 自动签到依赖已签到判定字段；若服务端在已签到时仍返回 `claimable = 1` 或错误信息变化，需以真实账号复核并确保不会重复调用领取接口。
  - 书签 `position` 是否与客户端 `reading-text-v1` 绝对文本偏移完全一致需真实账号复核；头像上传在站点使用签名 multipart 的分支需确认服务器是否接受普通 multipart。
  - 系统语音的可用音色随设备与系统语言变化；后台播放、锁屏控制与音频中断行为需真机验证。
  - 分享卡片固定浅色纸张方案需在深色模式、高对比度与 Dynamic Type 下检查可读性。
  - iPad 双页分页依赖现有 `CoreTextPaginator` 以半幅页宽重新分页，需验证锚点恢复与旋转后翻页手势；Stage Manager/Split View 宽度变化需在模拟器验证。
  - 阅读统计依赖本地计时定义（前台、5 分钟无操作暂停、章节完成判定），不同设备与用户习惯下数值有偏差，界面需说明统计口径。
- 验证要求：单元测试与 UI 测试通过；手动验证自动签到（冷启动、重复前台激活、跨日、已签到账号、网络失败）、手动签到、听书（系统语音、后台、锁屏、中断、定时）、划词笔记（新增、跳转、版本变化、词典、导出）、全书搜索（缓存与在线、锁定跳过、取消、跳转）、分享卡片（书籍与书摘）、阅读统计、书签同步与迁移、热搜、投票发布与投票、转发与引用、勋章佩戴/领取/兑换、昵称签名与头像修改，以及 iPad 与横屏布局；不提交 `security_key`、密码、站点正文或笔记正文。
