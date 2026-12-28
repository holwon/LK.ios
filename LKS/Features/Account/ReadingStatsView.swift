import SwiftUI
import Charts

struct ReadingStatsView: View {
    @Environment(AppEnvironment.self) private var environment
    @State private var model: ReadingStatsViewModel?
    @State private var showsClearConfirmation = false

    var body: some View {
        Group {
            if let model {
                content(model)
            } else {
                ProgressView("正在加载统计…")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .navigationTitle("阅读统计")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            guard model == nil else {
                return
            }
            model = ReadingStatsViewModel(store: environment.readingActivityStore)
            Task {
                await model?.load()
            }
        }
    }

    @ViewBuilder
    private func content(_ model: ReadingStatsViewModel) -> some View {
        List {
            Section {
                summaryGrid(model.snapshot)
            } header: {
                Text("概览")
            }

            Section {
                rangeTabs(model)
                chartCard(model)
            } header: {
                Text("时长趋势")
            }

            if !model.snapshot.topBooks.isEmpty {
                Section {
                    ForEach(model.snapshot.topBooks, id: \.bookID) { book in
                        topBookRow(book)
                    }
                } header: {
                    Text("最常阅读")
                }
            }

            Section {
                yearSummaryCard(model.yearSummary)
            } header: {
                Text("年度总结")
            } footer: {
                Text("只统计在本机前台阅读的时间，后台与超过 5 分钟无操作的时段不计入。")
            }

            Section {
                Button(role: .destructive) {
                    showsClearConfirmation = true
                } label: {
                    Text("清空统计")
                        .frame(maxWidth: .infinity)
                }
                .accessibilityIdentifier("reading-stats-clear")
            }
        }
        .listStyle(.insetGrouped)
        .refreshable {
            await model.load()
        }
        .alert("清空阅读统计", isPresented: $showsClearConfirmation) {
            Button("取消", role: .cancel) {}
            Button("清空", role: .destructive) {
                Task {
                    await model.clear()
                }
            }
        } message: {
            Text("将删除本机保存的阅读时长、连续天数与读完章节记录，且无法恢复。")
        }
    }

    private func summaryGrid(_ snapshot: ReadingStatsSnapshot) -> some View {
        LazyVGrid(
            columns: [GridItem(.flexible()), GridItem(.flexible())],
            spacing: LKSSpacing.sm
        ) {
            statCard("累计时长", snapshot.totalFormatted, identifier: "reading-stats-total")
            statCard("今日时长", snapshot.todayFormatted, identifier: "reading-stats-today")
            statCard("连续阅读", "\(snapshot.streakDays) 天", identifier: "reading-stats-streak")
            statCard("阅读天数", "\(snapshot.readingDays) 天", identifier: "reading-stats-days")
            statCard("读完章节", "\(snapshot.completedChapters) 章", identifier: "reading-stats-chapters")
        }
        .padding(.vertical, 4)
    }

    private func statCard(_ label: String, _ value: String, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.xs) {
            Text(value)
                .font(LKSFont.sectionTitle)
                .foregroundStyle(LKSColor.onSurface)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(LKSSpacing.md)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label) \(value)")
        .accessibilityIdentifier(identifier)
    }

    private func rangeTabs(_ model: ReadingStatsViewModel) -> some View {
        HStack(spacing: LKSSpacing.lg) {
            ForEach(ReadingStatsRange.allCases, id: \.self) { item in
                UnderlineTab(
                    title: item.title,
                    isSelected: model.range == item,
                    accessibilityLabel: "\(item.title)阅读时长",
                    accessibilityIdentifier: "reading-stats-range-\(item.rawValue)"
                ) {
                    Task {
                        await model.select(range: item)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LKSSpacing.screenMargin)
    }

    @ViewBuilder
    private func chartCard(_ model: ReadingStatsViewModel) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.md) {
            if model.hasData, !model.buckets.isEmpty {
                Chart(model.buckets) { bucket in
                    BarMark(
                        x: .value("区间", bucket.label),
                        y: .value("秒", bucket.seconds)
                    )
                    .foregroundStyle(LKSColor.primary)
                    .cornerRadius(3)
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine()
                            .foregroundStyle(LKSColor.outlineVariant)
                        AxisValueLabel() {
                            if let seconds = value.as(Int.self), seconds > 0 {
                                Text(Formatting.shortDuration(seconds: seconds))
                                    .font(LKSFont.badge)
                            }
                        }
                    }
                }
                .chartXAxis {
                    AxisMarks { value in
                        AxisValueLabel() {
                            if let label = value.as(String.self) {
                                Text(label)
                                    .font(LKSFont.badge)
                            }
                        }
                    }
                }
                .frame(height: 180)
                .foregroundStyle(LKSColor.onSurfaceVariant)
                .accessibilityLabel(model.chartSummary)
                .accessibilityIdentifier("reading-stats-chart")
            } else {
                EmptyStateView(
                    title: "暂无数据",
                    message: "开始阅读后会在这里看到时长变化。",
                    systemImage: "chart.bar"
                )
                .frame(minHeight: 180)
            }
        }
        .padding(LKSSpacing.md)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LKSColor.surfaceContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, 4)
    }

    private func topBookRow(_ book: ReadingTopBook) -> some View {
        HStack(spacing: LKSSpacing.md) {
            BookCoverView(url: book.coverURL)
                .frame(width: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(book.title)
                    .font(LKSFont.bodyMedium)
                    .foregroundStyle(LKSColor.onSurface)
                    .lineLimit(1)
                Text(Formatting.duration(seconds: book.seconds))
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
            }
            Spacer(minLength: 0)
        }
        .frame(minHeight: LKSSize.touchTarget)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(book.title)，阅读 \(Formatting.duration(seconds: book.seconds))")
        .accessibilityIdentifier("reading-stats-top-book-\(book.bookID)")
    }

    private func yearSummaryCard(_ summary: YearSummary) -> some View {
        VStack(alignment: .leading, spacing: LKSSpacing.sm) {
            Text("\(summary.year) 年")
                .font(LKSFont.caption)
                .foregroundStyle(LKSColor.onSurfaceVariant)
            Text(summary.totalFormatted)
                .font(LKSFont.pageTitle)
                .foregroundStyle(LKSColor.onSurface)
            HStack(spacing: LKSSpacing.xl) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("阅读天数")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Text("\(summary.readingDays)")
                        .font(LKSFont.headline)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("读完章节")
                        .font(LKSFont.badge)
                        .foregroundStyle(LKSColor.onSurfaceVariant)
                    Text("\(summary.completedChapters)")
                        .font(LKSFont.headline)
                }
            }
            if let topBook = summary.topBookTitle, !topBook.isEmpty {
                Text("最常阅读：\(topBook)")
                    .font(LKSFont.caption)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(LKSSpacing.lg)
        .background(LKSColor.primaryContainer, in: RoundedRectangle(cornerRadius: LKSRadius.card))
        .padding(.horizontal, LKSSpacing.screenMargin)
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(summary.year) 年共阅读 \(summary.totalFormatted)，阅读 \(summary.readingDays) 天，读完 \(summary.completedChapters) 章")
        .accessibilityIdentifier("reading-stats-year-summary")
    }
}
