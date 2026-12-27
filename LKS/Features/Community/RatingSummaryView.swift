import SwiftUI

struct RatingSummaryView: View {
    let summary: RatingSummary?
    var compact = false
    var accessibilityIdentifier: String?

    var body: some View {
        Group {
            if let summary, summary.displayable, let average = summary.average {
                HStack(spacing: compact ? LKSSpacing.xs : LKSSpacing.md) {
                    stars(fraction: min(max(average / 5, 0), 1))
                    if compact {
                        Text("\(Self.formatted(average)) · \(summary.count) 人评分")
                            .font(LKSFont.captionMedium)
                            .foregroundStyle(LKSColor.onSurface)
                            .monospacedDigit()
                    } else {
                        Text(Self.formatted(average))
                            .font(LKSFont.headline)
                            .foregroundStyle(LKSColor.onSurface)
                            .monospacedDigit()
                        Text("\(summary.count) 人评分")
                            .font(LKSFont.caption)
                            .foregroundStyle(LKSColor.onSurfaceVariant)
                            .monospacedDigit()
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("评分 \(Self.formatted(average)) 分，共 \(summary.count) 人评分")
            } else {
                Text("暂无评分")
                    .font(compact ? LKSFont.caption : LKSFont.body)
                    .foregroundStyle(LKSColor.onSurfaceVariant)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("暂无评分")
            }
        }
        .accessibilityIdentifier(accessibilityIdentifier ?? "rating-summary")
    }

    private func stars(fraction: Double) -> some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { _ in
                Image(systemName: "star")
                    .foregroundStyle(LKSColor.outline)
            }
        }
        .font(compact ? LKSFont.caption : LKSFont.body)
        .overlay(alignment: .leading) {
            GeometryReader { proxy in
                HStack(spacing: 2) {
                    ForEach(0..<5, id: \.self) { _ in
                        Image(systemName: "star.fill")
                    }
                }
                .foregroundStyle(LKSColor.star)
                .frame(width: proxy.size.width, alignment: .leading)
                .mask(alignment: .leading) {
                    Rectangle()
                        .frame(width: proxy.size.width * fraction)
                }
            }
        }
        .fixedSize()
        .accessibilityHidden(true)
    }

    static func formatted(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if abs(value - rounded) < 0.005 {
            return String(format: "%.1f", value)
        }
        return String(format: "%.2f", value)
    }
}
