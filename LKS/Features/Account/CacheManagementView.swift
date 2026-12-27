import SwiftUI

struct CacheManagementView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var model = CacheManagementViewModel()
    @State private var showsClearConfirmation = false

    var body: some View {
        List {
            Section("章节缓存") {
                LabeledContent("章节数", value: model.chapterCountText)
                    .accessibilityIdentifier("cache.chapterCount")
                LabeledContent("占用空间", value: model.chapterSizeText)
                    .accessibilityIdentifier("cache.chapterSize")
            }

            Section("图片缓存") {
                LabeledContent("图片数", value: model.imageCountText)
                    .accessibilityIdentifier("cache.imageCount")
                LabeledContent("占用空间", value: model.imageSizeText)
                    .accessibilityIdentifier("cache.imageSize")
            }

            Section {
                LabeledContent("合计占用", value: model.totalSizeText)
                    .fontWeight(.semibold)
                    .accessibilityIdentifier("cache.totalSize")
            }

            if let feedback = model.feedback {
                Section {
                    Text(feedback)
                        .font(.footnote)
                        .foregroundStyle(.green)
                        .accessibilityIdentifier("cache.feedback")
                }
            }

            if let errorMessage = model.errorMessage {
                Section {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(LKSColor.error)
                        .accessibilityIdentifier("cache.error")
                }
            }

            Section {
                Button("清除全部缓存", role: .destructive) {
                    showsClearConfirmation = true
                }
                .disabled(model.isClearing || model.isLoading)
                .accessibilityIdentifier("cache.clearAll")
            } footer: {
                Text("章节缓存按章节保存，本地未记录书籍列表，因此暂不支持按书清理。清除全部会同时删除章节缓存与图片缓存。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("缓存管理")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if model.isLoading || model.isClearing {
                    ProgressView()
                }
            }
        }
        .refreshable {
            await model.load(chapterCache: environment.chapterCache, imageCache: environment.imageCache)
        }
        .task {
            await model.load(chapterCache: environment.chapterCache, imageCache: environment.imageCache)
        }
        .confirmationDialog("清除全部缓存？", isPresented: $showsClearConfirmation, titleVisibility: .visible) {
            Button("清除全部", role: .destructive) {
                Task {
                    await model.clearAll(chapterCache: environment.chapterCache, imageCache: environment.imageCache)
                }
            }
            Button("取消", role: .cancel) {}
        } message: {
            Text("将删除所有已缓存的章节与图片，且无法恢复。")
        }
    }
}
