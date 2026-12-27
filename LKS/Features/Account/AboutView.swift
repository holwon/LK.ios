import SwiftUI

struct AboutView: View {
    var body: some View {
        List {
            Section {
                VStack(spacing: 10) {
                    Image("BrandLogo")
                        .renderingMode(.template)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                        .foregroundStyle(LKSColor.primary)
                        .accessibilityHidden(true)

                    Text("LKS")
                        .font(.title2.bold())

                    Text("轻之国度 iOS 客户端")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text(versionText)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("about.version")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
            }

            Section("关于") {
                Text("LKS 是轻之国度（lightnovel.fun）的非官方 iOS 客户端，与站点及其运营方没有隶属关系。")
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
        .navigationTitle("关于 LKS")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var versionText: String {
        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "—"
        return "版本 \(shortVersion)（\(build)）"
    }

    private static let siteURL = URL(string: "https://www.lightnovel.fun")!
}
