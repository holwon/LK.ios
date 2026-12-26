import SwiftUI

struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image(systemName: "book.closed.fill")
                        .font(.system(size: 44))
                        .foregroundStyle(FuyueColor.accent)

                    Text("浮页")
                        .font(.title2.bold())

                    Text(versionText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("about.version")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            Section("关于") {
                Text("浮页是一个非官方客户端，与轻之国度（lightnovel.fun）及其运营方没有隶属关系。")
                Text("所有小说、封面与插图的内容版权归站点与原作者所有。")
                Text("本应用仅供个人学习与阅读使用，不提供任何内容，也不提供任何解锁或付费绕过功能。")
            }

            Section("站点") {
                Link(destination: Self.siteURL) {
                    LabeledContent("轻之国度", value: "www.lightnovel.fun")
                }
                .accessibilityIdentifier("about.site")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("关于浮页")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var versionText: String {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "版本 \(shortVersion)（\(build)）"
    }

    private static let siteURL = URL(string: "https://www.lightnovel.fun")!
}
