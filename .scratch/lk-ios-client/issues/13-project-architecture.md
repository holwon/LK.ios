# 13 — 工程结构与技术选型

Type: grilling
Status: open
Blocked by: 04, 05, 12

## Question

确定 Xcode 工程结构：

- 架构：MVVM + Repository（推荐）vs TCA vs 轻量 Redux；Swift 6 并发（async/await、@MainActor、Sendable）。
- 模块：单 Target + 按功能分组（推荐）vs SPM 多模块；依赖注入方式。
- 依赖：网络（URLSession 原生 vs Alamofire）、图片（Nuke/Kingfisher/SDWebImage）、数据库（SwiftData/GRDB）、日志、Lint（SwiftLint/SwiftFormat）。
- 测试：单元测试（解析、状态机）、UI 测试（关键流程）、快照测试；CI（GitHub Actions + xcodebuild）。
- 目录结构、命名规范、错误处理约定。
- 最低 iOS 26 / Xcode 27 的构建设置。

产出：工程目录树、依赖清单与理由、测试金字塔、CI 草案。
